# Anticipe

An iPhone app that reads your calendar and tells you, ahead of time and insistently, what you need to do:
who drops the child off and who picks them up, when to leave work, what to prepare before each event.

- **Everything stays on the phone.** No account, no server, no analytics. The calendar will be read
  read-only, straight from the iOS Calendar (in progress: the current build shows a fictional demo week).
- **No AI.** Explicit, predictable, verifiable rules.
- **Shifts first.** The app starts from the other parent's work shifts (`8-18`, `18-8`, recovery,
  day off…) to work out who does what each day.
- **Keyword rules**, dictated in one sentence: "when I see swimming, remind me to pack the bag the day before".

> Work in progress. Working title.

## Repository layout

| Folder | Content |
|---|---|
| `Engine/` | The engine (shifts, missions, rules, dictated sentences). Pure Swift, tested on Linux: `cd Engine && swift test`. |
| `Engine/Sources/AnticipeEngine/Vocabulary/` | The words the engine reads in calendar titles and dictation, one file per language. |
| `Anticipe/` | The SwiftUI app. `Design/` holds the tokens and shared components; `Resources/*.xcstrings` hold the translations. |
| `project.yml` | Xcode project, generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen): `xcodegen generate`. |
| `.github/` | Build, engine tests, TestFlight upload, project board sorting. |

## Languages

The code, comments and documentation are in English. The app currently ships in French:
its interface strings are translated in `Anticipe/Resources/Localizable.xcstrings`, and the engine
reads French calendars through `Vocabulary.french`. Adding a language means adding translations
and a vocabulary, without touching the code.

Contribution rules: [CONTRIBUTING.md](CONTRIBUTING.md).

## License

GNU GPL v3. The Outfit typeface is distributed under the SIL Open Font License
(`Anticipe/Resources/Fonts/OFL-Outfit.txt`).
