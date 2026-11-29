// Sorts the cards of the "Anticipe" GitHub project board from the state and labels
// of issues and pull requests. Run by .github/workflows/board.yml.
//
// Rules (the first that applies wins):
//   open pull request             → In progress
//   closed/merged pull request    → Done
//   closed issue or `obsolete`    → Done
//   `to test`                     → To test
//   `in progress` or open PR      → In progress
//   otherwise                     → To do

const TITLE = 'Anticipe';
const COLUMNS = {
  todo: 'To do',
  doing: 'In progress',
  test: 'To test',
  done: 'Done',
};

const STATUS = `projectItems(first: 10) { nodes { id project { id }
  fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { optionId } } } }`;
// Fields read for an issue and for a pull request. A list of issues can only hold
// issues, so it only asks for issue fields (and the other way round).
// A PR state is read as prState: GitHub rejects two "state" fields of different
// types in the same query (issue or PR).
const ISSUE = `__typename id number state labels(first: 20) { nodes { name } }
  closedByPullRequestsReferences(first: 5, includeClosedPrs: false) { nodes { state } }
  ${STATUS}`;
const PR = `__typename id number prState: state isDraft labels(first: 20) { nodes { name } }
  closingIssuesReferences(first: 10) { nodes { number repository { nameWithOwner } } }
  ${STATUS}`;
const FIELDS = { issues: ISSUE, pullRequests: PR };
const EITHER = `... on Issue { ${ISSUE} } ... on PullRequest { ${PR} }`;

function column(n) {
  const labels = n.labels.nodes.map((l) => l.name.toLowerCase());
  if (n.__typename === 'PullRequest') {
    return n.prState === 'OPEN' ? 'doing' : 'done';
  }
  if (n.state === 'CLOSED' || labels.includes('obsolete')) return 'done';
  if (labels.includes('to test')) return 'test';
  if (labels.includes('in progress')) return 'doing';
  if (n.closedByPullRequestsReferences.nodes.some((p) => p.state === 'OPEN')) return 'doing';
  return 'todo';
}

module.exports = async ({ github, context, core }) => {
  const { owner, repo } = context.repo;

  // 1. The board and its Status column
  const q = await github.graphql(
    `query($login: String!) { repositoryOwner(login: $login) {
      ... on User { projectsV2(first: 50) { nodes { id title } } }
      ... on Organization { projectsV2(first: 50) { nodes { id title } } } } }`,
    { login: owner }
  );
  const proj = q.repositoryOwner.projectsV2.nodes.find((p) => p.title === TITLE);
  if (!proj) return core.setFailed(`Board "${TITLE}" not found (check the PROJECT_TOKEN secret).`);

  const f = await github.graphql(
    `query($id: ID!) { node(id: $id) { ... on ProjectV2 {
      field(name: "Status") { ... on ProjectV2SingleSelectField { id options { id name } } } } } }`,
    { id: proj.id }
  );
  const status = f.node.field;
  const opt = {};
  for (const [k, name] of Object.entries(COLUMNS)) {
    const o = status.options.find((x) => x.name === name);
    if (!o) return core.setFailed(`Column "${name}" not found on the board.`);
    opt[k] = o.id;
  }

  // 2. Put an issue or a PR in the right column
  async function place(n) {
    const col = column(n);
    let item = n.projectItems.nodes.find((i) => i.project.id === proj.id);
    if (!item) {
      const r = await github.graphql(
        `mutation($p: ID!, $c: ID!) { addProjectV2ItemById(input: { projectId: $p, contentId: $c }) { item { id } } }`,
        { p: proj.id, c: n.id }
      );
      item = { id: r.addProjectV2ItemById.item.id, fieldValueByName: null };
    }
    if (item.fieldValueByName && item.fieldValueByName.optionId === opt[col]) return;
    await github.graphql(
      `mutation($p: ID!, $i: ID!, $f: ID!, $o: String!) { updateProjectV2ItemFieldValue(input: {
        projectId: $p, itemId: $i, fieldId: $f, value: { singleSelectOptionId: $o } }) { projectV2Item { id } } }`,
      { p: proj.id, i: item.id, f: status.id, o: opt[col] }
    );
    core.info(`#${n.number} → ${COLUMNS[col]}`);
  }

  async function one(number) {
    const r = await github.graphql(
      `query($o: String!, $r: String!, $n: Int!) { repository(owner: $o, name: $r) {
        issueOrPullRequest(number: $n) { ${EITHER} } } }`,
      { o: owner, r: repo, n: number }
    );
    return r.repository.issueOrPullRequest;
  }

  async function list(field, filter, all) {
    const res = [];
    let after = null;
    do {
      const r = await github.graphql(
        `query($o: String!, $r: String!, $a: String) { repository(owner: $o, name: $r) {
          ${field}(first: 50, after: $a, ${filter}) { pageInfo { hasNextPage endCursor } nodes { ${FIELDS[field]} } } } }`,
        { o: owner, r: repo, a: after }
      );
      const c = r.repository[field];
      res.push(...c.nodes);
      after = all && c.pageInfo.hasNextPage ? c.pageInfo.endCursor : null;
    } while (after);
    return res;
  }

  // 3. One item (event) or the whole board (manual run)
  const number = context.payload.issue?.number ?? context.payload.pull_request?.number;
  if (number && context.eventName !== 'workflow_dispatch') {
    const n = await one(number);
    if (!n) return;
    await place(n);
    if (n.__typename === 'PullRequest') {
      // Only issues of this repository: a reference to another repository's issue is skipped.
      const here = `${owner}/${repo}`;
      for (const i of n.closingIssuesReferences.nodes) {
        if (i.repository.nameWithOwner !== here) continue;
        const issue = await one(i.number);
        if (issue) await place(issue);
      }
    }
    return;
  }

  const recent = 'orderBy: { field: UPDATED_AT, direction: DESC }';
  const all = [
    ...(await list('issues', 'states: OPEN', true)),
    ...(await list('pullRequests', 'states: OPEN', true)),
    ...(await list('issues', `states: CLOSED, ${recent}`, true)),
    ...(await list('pullRequests', `states: [CLOSED, MERGED], ${recent}`, true)),
  ];
  for (const n of all) await place(n);
  core.info(`${all.length} items checked.`);
};
