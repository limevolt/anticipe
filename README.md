# Anticipe

An iPhone assistant for people who forget things. It does the weekly review you never do:
it reads your calendars, works out what each event asks of you, and reminds you ahead of time,
insistently if needed, until it is done.

- **An assistant, not a calendar.** It does not replace your calendar app. It turns your events into
  things to do ("Saint-Nicolas Saturday: buy the gift", "Night shift Tuesday: leave work at 16:30"),
  and every task always says which event it is for.
- **Notifications first** (in progress: not scheduled yet). You should not have to open the app.
  Reminders will come early (days, weeks or months ahead), the evening before, and at the right
  moment. Each rule sets how insistent it is: Normal, Urgent (repeats until done) or Alarm
  (rings in silent mode).
- **Everything stays on the phone.** No account, no server, no analytics. Calendars are read
  read-only, straight from the iOS Calendar.
- **No AI.** Explicit, predictable, verifiable rules, dictated in one sentence:
  "when I see swimming, remind me to pack the bag the day before". An unknown event is offered "to sort".
- **Generic.** One calendar or several, shared or not, one person or a household. Work shifts
  (`8-18`, `18-8`, recovery, day off…) are one rule template among others: they work out who drops
  the child off, who picks them up and when to leave work.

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
