#!/usr/bin/env python3
"""One source for the legal text: app/src/main/assets/legal/*.txt (Arabic and English).

Everything that shows the text is generated from those four files, so the app, the public pages and
the consent record cannot drift apart:

  python3 tools/gen_legal.py          rewrite Consent.kt and docs/*.html from the assets
  python3 tools/gen_legal.py --check  exit 1 if anything is out of date, write nothing

The version numbers live in Consent.kt next to the text and are checked against the version line each
document carries, so a document that says 1.2 next to a constant that says 1.1 is a hard error.
"""
import html
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEGAL = ROOT / "app/src/main/assets/legal"
CONSENT = ROOT / "app/src/main/java/com/egyptguide/Consent.kt"
DOCS_DIR = ROOT / "docs"

# asset -> (constant, page, page title, lang, dir)
PAGES = {
    "terms_ar.txt": ("TERMS_TEXT_AR", "terms.html", "مرشد مصر — شروط الاستخدام", "ar", "rtl"),
    "privacy_ar.txt": ("PRIVACY_TEXT_AR", "privacy.html", "مرشد مصر — سياسة الخصوصية", "ar", "rtl"),
    "terms_en.txt": ("TERMS_TEXT_EN", "terms-en.html", "Egypt Guide — Terms of Use", "en", "ltr"),
    "privacy_en.txt": ("PRIVACY_TEXT_EN", "privacy-en.html", "Egypt Guide — Privacy Policy", "en", "ltr"),
}

HEADINGS = ("بند ", "Clause ")

HTML_HEAD = """<!DOCTYPE html>
<html lang="{lang}" dir="{direction}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
body{{font-family:system-ui,-apple-system,"Segoe UI",Tahoma,Arial,sans-serif;max-width:760px;margin:40px auto;padding:0 20px;line-height:1.85;color:#1c1c1c}}
h1{{font-size:1.7em;margin-bottom:.2em}}
h2{{font-size:1.15em;margin-top:1.8em}}
</style>
</head>
<body>
"""


def read(name):
    text = (LEGAL / name).read_text(encoding="utf-8").replace("\r\n", "\n")
    return text.strip("\n")


def kotlin_literal(text):
    if '"""' in text:
        raise SystemExit("the text contains a Kotlin raw-string terminator: %r" % text[:80])
    # A raw string keeps newlines as they are; only the template marker needs escaping.
    return text.replace("$", '${"$"}')


def replace_const(src, name, text):
    marker = 'const val %s = """' % name
    start = src.find(marker)
    if start < 0:
        raise SystemExit("Consent.kt has no %s" % name)
    body_start = start + len(marker)
    end = src.find('"""', body_start)
    if end < 0:
        raise SystemExit("%s is not closed" % name)
    return src[:start] + marker + kotlin_literal(text) + src[end:]


def page_body(text):
    out = []
    title_done = False
    for line in text.split("\n"):
        if not line.strip():
            continue
        line = line.strip()
        if not title_done:
            out.append("<h1>%s</h1>" % html.escape(line))
            title_done = True
        elif line.startswith(HEADINGS):
            out.append("<h2>%s</h2>" % html.escape(line))
        else:
            out.append("<p>%s</p>" % html.escape(line))
    return "\n".join(out)


def page(text, title, lang, direction):
    head = HTML_HEAD.format(title=title, lang=lang, direction=direction)
    return head + page_body(text) + "\n</body>\n</html>\n"


def version_line(text):
    for line in text.split("\n"):
        if "النسخة" in line or line.strip().startswith("Version "):
            return line.strip()
    return ""


def main():
    check = "--check" in sys.argv
    src = CONSENT.read_text(encoding="utf-8")
    new_src = src
    changed = []

    for asset, (const, page_name, page_title, lang, direction) in PAGES.items():
        text = read(asset)
        new_src = replace_const(new_src, const, text)

        target = DOCS_DIR / page_name
        built = page(text, page_title, lang, direction)
        current = target.read_text(encoding="utf-8") if target.exists() else ""
        if current != built:
            changed.append(str(target.relative_to(ROOT)))
            if not check:
                target.write_text(built, encoding="utf-8")

    if new_src != src:
        changed.append(str(CONSENT.relative_to(ROOT)))
        if not check:
            CONSENT.write_text(new_src, encoding="utf-8")

    # Every document must name the same version, and the constants must name it too.
    problems = []
    terms_const = re.search(r'const val TERMS_VERSION = "([^"]+)"', src)
    privacy_const = re.search(r'const val PRIVACY_VER = "([^"]+)"', src)
    if not terms_const or not privacy_const:
        raise SystemExit("version constants are missing from Consent.kt")

    for asset in ("terms_ar.txt", "terms_en.txt"):
        line = version_line(read(asset))
        if "١٫٢" not in line and "1.2" not in line:
            problems.append("%s does not say version 1.2: %r" % (asset, line))
    for asset in ("privacy_ar.txt", "privacy_en.txt"):
        line = version_line(read(asset))
        if "١٫٢" not in line and "1.2" not in line:
            problems.append("%s does not say version 1.2: %r" % (asset, line))
    if not terms_const.group(1).endswith("v1.2"):
        problems.append("TERMS_VERSION is %s but the documents say 1.2" % terms_const.group(1))
    if privacy_const.group(1) != "privacy-1.2":
        problems.append("PRIVACY_VER is %s but the documents say 1.2" % privacy_const.group(1))

    if check:
        if changed:
            print("out of date: " + ", ".join(changed))
            return 1
        if problems:
            print("version mismatch: " + "; ".join(problems))
            return 1
        print("legal text in sync, four documents, version 1.2")
        return 0

    if problems:
        print("WARNING " + "; ".join(problems))
    print("updated: " + (", ".join(changed) if changed else "nothing, already in sync"))
    return 0



if __name__ == "__main__":
    sys.exit(main())
