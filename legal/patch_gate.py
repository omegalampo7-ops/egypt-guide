# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

import pathlib
p = pathlib.Path('/tmp/eg/app/src/main/java/com/egyptguide/Consent.kt')
s = p.read_text(encoding='utf-8')


def rep(a, b):
    global s
    assert a in s, "MISSING: " + a[:60]
    s = s.replace(a, b, 1)


rep("import androidx.compose.foundation.layout.heightIn\n",
    "import androidx.compose.foundation.layout.heightIn\n"
    "import androidx.compose.foundation.layout.navigationBarsPadding\n"
    "import androidx.compose.foundation.layout.statusBarsPadding\n")

rep('const val GATE_TEXT_AR = "\u00ab\u0645\u0631\u0634\u062f \u0645\u0635\u0631\u00bb \u0628\u064a\u0648\u0635\u0651\u0644\u0643 \u0628\u0645\u0631\u0634\u062f\u064a\u0646 \u0633\u064a\u0627\u062d\u064a\u064a\u0646 \u0645\u0631\u062e\u0651\u0635\u064a\u0646. \u0639\u0634\u0627\u0646 \u0646\u0642\u062f\u0631 \u0646\u0648\u0635\u0651\u0644\u0643\u060c \u0628\u0646\u062c\u0645\u0639 \u0627\u0633\u0645\u0643 \u0648\u0631\u0642\u0645 \u062a\u0644\u064a\u0641\u0648\u0646\u0643 \u0648\u062a\u0641\u0627\u0635\u064a\u0644 \u0631\u062d\u0644\u062a\u0643\u060c \u0648\u0627\u0644\u0645\u0631\u0634\u062f \u0628\u064a\u0634\u0648\u0641\u0647\u0645 \u0628\u0639\u062f \u0645\u0627 \u064a\u0642\u0628\u0644 \u0637\u0644\u0628\u0643. \u0627\u0644\u0628\u064a\u0627\u0646\u0627\u062a \u0628\u062a\u062a\u062e\u0632\u0646 \u0639\u0646\u062f Supabase \u062e\u0627\u0631\u062c \u0645\u0635\u0631. \u0645\u0641\u064a\u0634 \u0635\u0648\u0631 \u0628\u0637\u0627\u0642\u0629 \u0648\u0644\u0627 \u0635\u0648\u0631 \u0631\u062e\u0635\u0629 \u0628\u062a\u062a\u062e\u0632\u0646 \u0639\u0646\u062f\u0646\u0627."',
    'const val GATE_TEXT_AR = "\u00ab\u0645\u0631\u0634\u062f \u0645\u0635\u0631\u00bb \u064a\u0648\u0635\u0644\u0643 \u0628\u0645\u0631\u0634\u062f\u064a\u0646 \u0633\u064a\u0627\u062d\u064a\u064a\u0646 \u0645\u0631\u062e\u0651\u0635\u064a\u0646. \u0648\u0644\u0643\u064a \u0646\u062a\u0645\u0643\u0646 \u0645\u0646 \u0630\u0644\u0643 \u0646\u062c\u0645\u0639 \u0627\u0633\u0645\u0643 \u0648\u0631\u0642\u0645 \u0647\u0627\u062a\u0641\u0643 \u0648\u062a\u0641\u0627\u0635\u064a\u0644 \u0631\u062d\u0644\u062a\u0643\u060c \u0648\u064a\u0631\u0627\u0647\u0627 \u0627\u0644\u0645\u0631\u0634\u062f \u0628\u0639\u062f \u0642\u0628\u0648\u0644 \u0637\u0644\u0628\u0643. \u0648\u062a\u064f\u062e\u0632\u064e\u0651\u0646 \u0627\u0644\u0628\u064a\u0627\u0646\u0627\u062a \u062e\u0627\u0631\u062c \u0645\u0635\u0631\u060c \u0639\u0644\u0649 \u062e\u062f\u0645\u0629 \u0627\u0633\u062a\u0636\u0627\u0641\u0629 Supabase. \u0648\u0644\u0627 \u0646\u062e\u0632\u0651\u0646 \u0635\u0648\u0631 \u0628\u0637\u0627\u0642\u0629 \u0627\u0644\u0631\u0642\u0645 \u0627\u0644\u0642\u0648\u0645\u064a \u0648\u0644\u0627 \u0635\u0648\u0631 \u0627\u0644\u0631\u062e\u0635\u0629."')

rep('const val GATE_VER = "gate-1.1"', 'const val GATE_VER = "gate-1.2"')

rep("fun gateTextSha256(): String {",
    "/** A Latin word inside an Arabic sentence gets reordered at a line break by the bidi algorithm, and\n"
    " *  that can flip the meaning on screen. Each Latin run is wrapped in a first-strong isolate\n"
    " *  (U+2068 ... U+2069) so it stays one left-to-right unit. A trailing full stop stays outside the\n"
    " *  isolate, otherwise it is drawn on the wrong side of the word. */\n"
    "fun bidiSafe(s: String): String =\n"
    "  Regex(\"[A-Za-z][A-Za-z0-9@:/_+]*(?:\\\\.[A-Za-z0-9@:/_+]+)*\").replace(s) { m -> \"\\u2068\" + m.value + \"\\u2069\" }\n\n"
    "fun gateTextSha256(): String {")

rep("Column(Modifier.fillMaxSize().background(Sand).padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {",
    "Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {")

rep("      Text(GATE_TEXT_AR, fontSize = 15.sp, color = Color(0xFF2E2E2E))",
    "      Text(bidiSafe(GATE_TEXT_AR), fontSize = 15.sp, color = Color(0xFF2E2E2E))")

rep('"\u0645\u0648\u0627\u0641\u0642 \u0639\u0644\u0649 \u0646\u0642\u0644 \u0628\u064a\u0627\u0646\u0627\u062a\u064a \u0648\u062a\u062e\u0632\u064a\u0646\u0647\u0627 \u062e\u0627\u0631\u062c \u0645\u0635\u0631 (Supabase \u0648Google)."',
    '"\u0623\u0648\u0627\u0641\u0642 \u0639\u0644\u0649 \u0646\u0642\u0644 \u0628\u064a\u0627\u0646\u0627\u062a\u064a \u0648\u062a\u062e\u0632\u064a\u0646\u0647\u0627 \u062e\u0627\u0631\u062c \u0645\u0635\u0631\u060c \u0648\u0627\u0644\u0627\u0633\u062a\u0636\u0627\u0641\u0629 \u0639\u0644\u0649 \u062e\u062f\u0645\u0629 Supabase\u060c \u0648\u0627\u0644\u0625\u0639\u0644\u0627\u0646\u0627\u062a \u0639\u0628\u0631 \u062e\u062f\u0645\u0629 Google AdMob."')

rep('{ Text("\u0645\u0648\u0627\u0641\u0642\u060c \u064a\u0644\u0627 \u0646\u0628\u062f\u0623", fontSize = 16.sp',
    '{ Text("\u0623\u0648\u0627\u0641\u0642 \u0648\u0623\u0628\u062f\u0623", fontSize = 16.sp')

rep('Text("\u0645\u0634 \u0645\u0648\u0627\u0641\u0642", color = Color(0xFF8B0000), fontSize = 15.sp)',
    'Text("\u063a\u064a\u0631 \u0645\u0648\u0627\u0641\u0642", color = Color(0xFF8B0000), fontSize = 15.sp)')

rep("    Text(label, fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp))",
    "    Text(bidiSafe(label), fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp))")

rep("    Modifier.fillMaxSize().background(Sand).padding(24.dp),",
    "    Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(24.dp),")

rep('Text("\u0645\u0646 \u063a\u064a\u0631 \u0645\u0648\u0627\u0641\u0642\u0629 \u0645\u0628\u0646\u0642\u062f\u0631\u0634 \u0646\u0634\u063a\u0651\u0644 \u0627\u0644\u062a\u0637\u0628\u064a\u0642\u060c \u0648\u0645\u0634 \u0628\u0646\u062c\u0645\u0639 \u0623\u064a \u0628\u064a\u0627\u0646\u0627\u062a. \u062a\u0642\u062f\u0631 \u062a\u0642\u0631\u0627 \u0627\u0644\u0634\u0631\u0648\u0637 \u0648\u0633\u064a\u0627\u0633\u0629 \u0627\u0644\u062e\u0635\u0648\u0635\u064a\u0629 \u0641\u064a \u0623\u064a \u0648\u0642\u062a.",',
    'Text("\u0628\u062f\u0648\u0646 \u0645\u0648\u0627\u0641\u0642\u0629 \u0644\u0627 \u064a\u0645\u0643\u0646 \u062a\u0634\u063a\u064a\u0644 \u0627\u0644\u062a\u0637\u0628\u064a\u0642\u060c \u0648\u0644\u0627 \u0646\u062c\u0645\u0639 \u0623\u064a \u0628\u064a\u0627\u0646\u0627\u062a. \u0648\u064a\u0645\u0643\u0646\u0643 \u0642\u0631\u0627\u0621\u0629 \u0627\u0644\u0634\u0631\u0648\u0637 \u0648\u0633\u064a\u0627\u0633\u0629 \u0627\u0644\u062e\u0635\u0648\u0635\u064a\u0629 \u0641\u064a \u0623\u064a \u0648\u0642\u062a.",')

rep("  Column(Modifier.fillMaxSize().background(Sand).padding(18.dp)) {",
    "  Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(18.dp)) {")

rep("      Text(body, fontSize = 14.sp, lineHeight = 22.sp)",
    "      Text(bidiSafe(body), fontSize = 14.sp, lineHeight = 22.sp)")

p.write_text(s, encoding='utf-8')
print("edits ok")
