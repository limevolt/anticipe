# Anticipe

Une app iPhone qui lit ton agenda et te dit, à l'avance et avec insistance, ce que tu dois faire :
qui dépose et qui récupère l'enfant, quand quitter le boulot, quoi préparer avant chaque événement.

- **Tout reste sur le téléphone.** Pas de compte, pas de serveur, pas d'analytics. L'agenda est lu
  en lecture seule dans le Calendrier d'iOS.
- **Sans IA.** Des règles explicites, prévisibles et vérifiables.
- **Les horaires d'abord.** L'app part des postes de travail de l'autre parent (`8-18`, `18-8`,
  `Récup`, `Congé`…) pour en déduire qui fait quoi chaque jour.
- **Des règles par mots-clés**, dictées en une phrase :
  « Quand je vois piscine, rappelle-moi de préparer le sac la veille. »

> En développement. Nom provisoire.

## Organisation du dépôt

| Dossier | Contenu |
|---|---|
| `Engine/` | Le moteur (horaires, missions, règles, phrase dictée). Swift pur, testé sous Linux : `cd Engine && swift test`. |
| `Anticipe/` | L'app SwiftUI. `Design/` contient les jetons et les composants partagés. |
| `project.yml` | Projet Xcode, généré avec [XcodeGen](https://github.com/yonaskolb/XcodeGen) : `xcodegen generate`. |
| `.github/` | Compilation, tests du moteur, envoi TestFlight, rangement du tableau. |

Règles de contribution : [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

GNU GPL v3. La police Outfit est distribuée sous licence SIL Open Font License
(`Anticipe/Resources/Fonts/OFL-Outfit.txt`).
