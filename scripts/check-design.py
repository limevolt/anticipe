#!/usr/bin/env python3
"""Design system guard.

Looks in the views for values typed by hand instead of tokens (colors, text sizes, radii).
Tokens live in Anticipe/Design/Tokens.swift and Anticipe/Design/Typography.swift:
a component is written once, then reused.

One-off exception: add `// design-ok: reason` at the end of the line.

Usage: python3 scripts/check-design.py   (exits with 1 if anything is left)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FOLDER = ROOT / "Anticipe"
SKIP = {"Design/Tokens.swift", "Design/Typography.swift"}

NUM = r"[0-9]+(?:\.[0-9]+)?"
RULES = [
    ("hard-coded color", re.compile(
        r"Color\((red|hex|white):|Color\.(white|black|red|green|blue|gray|orange|yellow|purple|pink)\b"
        r"|\.(foregroundStyle|foregroundColor|tint|fill|background)\(\.(white|black|red|green|blue|gray|orange|yellow|purple|pink)\b")),
    ("hard-coded text size", re.compile(r"\.font\(\.system|\.custom\(|size:\s*" + NUM)),
    ("Apple text style (outside the scale)", re.compile(r"\.font\(\.(largeTitle|title|title2|title3|headline|subheadline|body|callout|footnote|caption|caption2)\b")),
    ("hard-coded radius", re.compile(r"cornerRadius:\s*" + NUM)),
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
                    problems.append(f"Anticipe/{rel}:{number}: {label}: {line.strip()}")
    if problems:
        print(f"{len(problems)} design system issue(s):")
        print("\n".join(problems))
        return 1
    print("Design system: no issues.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
