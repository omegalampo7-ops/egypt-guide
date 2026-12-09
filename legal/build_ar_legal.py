#!/usr/bin/env python3
"""One source of truth for the Arabic legal text: legal/ar/*.txt feeds both the app strings
(Consent.kt) and the two public pages (docs/*.html), so the two can never drift apart."""
import re, pathlib, sys

root = pathlib.Path("/tmp/eg")
terms = (root / "legal/ar/terms-ar.txt").read_text(encoding="utf-8").strip("\n")
privacy = (root / "legal/ar/privacy-ar.txt").read_text(encoding="utf-8").strip("\n")

def replace_const(src: str, name: str, body: str) -> str:
    pat = re.compile(r'(const val ' + name + r' = """)(.*?)(""")', re.S)
    if not pat.search(src):
        sys.exit("const not found: " + name)
    return pat.sub(lambda m: m.group(1) + body + m.group(3), src, count=1)

consent_path = root / "app/src/main/java/com/egyptguide/Consent.kt"
src = consent_path.read_text(encoding="utf-8")
src = replace_const(src, "TERMS_TEXT_AR", terms)
src = replace_const(src, "PRIVACY_TEXT_AR", privacy)
src = src.replace('const val TERMS_VERSION = "2026-12-07-legal-v1"',
                  'const val TERMS_VERSION = "2026-12-09-legal-v1.1"')
src = src.replace('const val PRIVACY_VER = "privacy-1.0"', 'const val PRIVACY_VER = "privacy-1.1"')
src = src.replace('const val GATE_VER = "gate-1.0"', 'const val GATE_VER = "gate-1.1"')
src = src.replace('"أوافق على شروط الاستخدام (نسخة 1.0)."', '"أوافق على شروط الاستخدام (نسخة ١٫١)."')
src = src.replace('"أوافق على سياسة الخصوصية (نسخة 1.0)."', '"أوافق على سياسة الخصوصية (نسخة ١٫١)."')
src = src.replace("Version 1.0 - in force from 7 December 2026", "Version 1.1 - in force from 9 December 2026")
consent_path.write_text(src, encoding="utf-8")

def to_html(text: str, title: str, head_src: pathlib.Path) -> str:
    head = head_src.read_text(encoding="utf-8")
    head = head[: head.index("<body>") + len("<body>")]
    head = re.sub(r"<title>.*?</title>", "<title>" + title + "</title>", head, count=1)
    out = [head]
    for line in text.split("\n"):
        line = line.strip()
        if not line:
            continue
        if line == text.split("\n")[0].strip():
            out.append("<h1>" + line + "</h1>")
        elif line.startswith("بند "):
            out.append("<h2>" + line + "</h2>")
        else:
            out.append("<p>" + line + "</p>")
    out.append("</body>")
    out.append("</html>")
    return "\n".join(out) + "\n"

for name, text, title in (("terms.html", terms, "مرشد مصر — شروط الاستخدام"),
                          ("privacy.html", privacy, "مرشد مصر — سياسة الخصوصية")):
    p = root / "docs" / name
    p.write_text(to_html(text, title, p), encoding="utf-8")

(root / "VERSION").write_text("0.3.3 203\n", encoding="utf-8")
print("ok")
