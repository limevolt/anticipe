# Contributing to Anticipe

## 1. Privacy: nothing personal in the repository

The repository is public. Everything pushed to it (files, history, commit messages, issues,
pull requests, the `ci-logs` branch) can be read by anyone.

- Never real data: names, real schedules, addresses, emails, screenshots of a real device.
- Examples, tests and screenshots use **fictional** data only (see `Engine/Tests`).
- An issue describes a problem with the app, not someone's life.
- Personal rules (names, medicines, suppliers) are created in the app, on the phone.
  The rules shipped with the app stay generic.
- No secrets in the code. Signing keys live in the GitHub secrets.

## 2. Everything stays on the phone

No network connection, no third-party SDK, no analytics in the app. When in doubt, choose safety.
Only the repository tooling (CI, TestFlight upload, board sorting) uses the network, and it never
handles calendar data.

## 3. Write once, reuse

- Colors, sizes and radii come only from the tokens in `Anticipe/Design/`.
  `python3 scripts/check-design.py` checks them on every build.
- A piece of interface used twice becomes a component in `Anticipe/Design/Components.swift`.
- Business logic lives in `Engine/`, with a test for every rule and every bug fixed.

## 4. Language

- Code, comments, documentation, commits, issues and pull requests: English.
- Interface strings: English keys in the code (`String(localized:)`), translations in the
  `.xcstrings` catalogs.
- Words the engine reads in calendars and dictation: in a `Vocabulary`, one file per language.

## 5. Workflow

1. One issue per bug or idea (labels `bug` or `enhancement`, plus `engine`, `iPhone` or `design`).
2. One branch, one pull request that says what changes and what to test. Never push to `main` directly.
3. The build and the engine tests must be green, and review comments addressed.
4. After the merge, the build goes to TestFlight. Whoever made the change adds the `to test` label
   and keeps the issue open; it is closed only once validated on the phone.

## Project board

The "Anticipe" GitHub project board has four columns: **To do**, **In progress**, **To test**, **Done**.
Cards are sorted automatically (`.github/workflows/board.yml`) from their state and labels:
open PR or `in progress` → In progress; `to test` → To test; closed or `obsolete` → Done; otherwise To do.
