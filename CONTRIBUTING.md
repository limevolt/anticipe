# Contribuer à Anticipe

## 1. Vie privée : rien de personnel sur le dépôt

Le dépôt est public. Tout ce qui y est poussé (fichiers, historique, messages de commit, issues,
pull requests, branches `ci-logs`) peut être lu par n'importe qui.

- Jamais de données réelles : prénoms, horaires réels, adresses, e-mails, captures d'un vrai appareil.
- Exemples, tests et captures : uniquement des données **fictives** (voir `Engine/Tests`).
- Une issue décrit un problème de l'app, pas la vie de quelqu'un.
- Les règles personnelles (prénoms, médicaments, fournisseurs) se créent dans l'app, sur le
  téléphone. Les règles livrées avec l'app restent génériques.
- Aucun secret dans le code. Les clés de signature vivent dans les secrets GitHub.

## 2. Tout reste sur le téléphone

Aucune connexion réseau, aucun SDK tiers, aucune analytics. En cas de doute, on choisit la sécurité.

## 3. Écrire une fois, réutiliser

- Couleurs, tailles et rayons : uniquement les jetons de `Anticipe/Design/`.
  `python3 scripts/check-design.py` les vérifie à chaque compilation.
- Un élément d'interface qui sert deux fois devient un composant de `Anticipe/Design/Components.swift`.
- La logique métier vit dans `Engine/`, avec un test pour chaque règle et pour chaque bug corrigé.

## 4. Cycle

1. Une issue par bug ou idée (étiquettes `bug` ou `enhancement`, plus `moteur`, `iPhone` ou `design`).
2. Une branche, une pull request qui dit ce qui change et quoi tester. Jamais de push direct sur `main`.
3. La compilation et les tests du moteur doivent être verts, les remarques de relecture traitées.
4. Après fusion, la version part sur TestFlight ; l'issue passe en `à tester`, puis est fermée une
   fois validée sur le téléphone.

## Tableau

Le tableau GitHub « Anticipe » a quatre colonnes : **À faire**, **En cours**, **À tester**, **Fait**.
Les cartes se rangent toutes seules (`.github/workflows/tableau.yml`) d'après l'état et les étiquettes :
PR ouverte ou `en cours` → En cours ; `à tester` → À tester ; fermée ou `obsolète` → Fait ; sinon À faire.
