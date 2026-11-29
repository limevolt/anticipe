#!/usr/bin/env bash
# Publishes a CI summary on the "ci-logs" branch, at <folder>/latest.txt.
# Shared by the build and TestFlight workflows.
#
# Usage: publish-log.sh <summary file> <folder>
# Environment: GH_TOKEN (contents: write), GITHUB_REPOSITORY, GITHUB_SHA.
# Runs concurrently with other workflows: a rejected push is retried on top of the new head.
set -euo pipefail

summary="$1"
folder="$2"
work="$(mktemp -d)"

git config --global user.name "anticipe-ci"
git config --global user.email "anticipe-ci@users.noreply.github.com"
remote="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"

if git ls-remote --exit-code --heads "$remote" ci-logs >/dev/null 2>&1; then
  git clone --quiet --depth 1 --branch ci-logs "$remote" "$work"
else
  git init --quiet "$work"
  git -C "$work" checkout --quiet --orphan ci-logs
  git -C "$work" remote add origin "$remote"
fi

mkdir -p "$work/$folder"
cp "$summary" "$work/$folder/latest.txt"
git -C "$work" add -A
git -C "$work" commit --quiet -m "Log ${folder} ${GITHUB_SHA::7}" || { echo "Log unchanged."; exit 0; }

for attempt in 1 2 3 4 5; do
  if git -C "$work" push --quiet origin ci-logs; then
    echo "Log published: ${folder}/latest.txt"
    exit 0
  fi
  echo "Push rejected (attempt ${attempt}), rebasing on the new head."
  git -C "$work" pull --quiet --rebase --depth 50 origin ci-logs || true
  sleep $((attempt * 2))
done

echo "error: could not publish the log after 5 attempts."
exit 1
