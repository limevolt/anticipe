#!/usr/bin/env python3
"""Garde-fou du design système.

Cherche dans les vues les valeurs tapées à la main au lieu des jetons
(couleurs, tailles de texte, rayons). Les jetons vivent dans Anticipe/Design/Tokens.swift
et Anticipe/Design/Typography.swift : un composant s'écrit une fois, puis se réutilise.

Exception ponctuelle : ajouter en fin de ligne `// design-ok: raison`.

Usage : python3 scripts/check-design.py   (sort avec 1 s'il reste un écart)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FOLDER = ROOT / "Anticipe"
SKIP = {"Design/Tokens.swift", "Design/Typography.swift"}

NUM = r"[0-9]+(?:\.[0-9]+)?"
RULES = [
    ("couleur en dur", re.compile(
        r"Color\((red|hex|white):|Color\.(white|black|red|green|blue|gray|orange|yellow|purple|pink)\b"
        r"|\.(foregroundStyle|foregroundColor|tint|fill|background)\(\.(white|black|red|green|blue|gray|orange|yellow|purple|pink)\b")),
    ("taille de texte en dur", re.compile(r"\.font\(\.system|\.custom\(|size:\s*" + NUM)),
    ("style de texte d'Apple (hors échelle)", re.compile(r"\.font\(\.(largeTitle|title|title2|title3|headline|subheadline|body|callout|footnote|caption|caption2)\b")),
    ("rayon en dur", re.compile(r"cornerRadius:\s*" + NUM)),
]


def main():
    problems = []
    for path in sorted(FOLDER.rglob("*.swift")):
        rel = path.relative_to(FOLDER).as_posix()
        if rel in SKIP:
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if "design-ok:" in line or line.strip().startswith("//"):
                continue
            for label, pattern in RULES:
                if pattern.search(line):
                    problems.append(f"Anticipe/{rel}:{number}: {label} : {line.strip()}")
    if problems:
        print(f"{len(problems)} écart(s) au design système :")
        print("\n".join(problems))
        return 1
    print("Design système : aucun écart.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
