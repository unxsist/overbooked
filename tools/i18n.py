#!/usr/bin/env python3
"""Translation table maintenance for Overbooked.

assets/i18n/strings.csv: keys,en,nl,de,fr,es,_where  (keys = English source text;
"_where" is ignored by Godot and lists where a string is used).

  tools/i18n.py extract            scan scripts/ and update strings.csv (keeps translations,
                                   drops keys no longer used; they are listed)
  tools/i18n.py scan FILE..        list the keys found in some scripts (read-only)
  tools/i18n.py stats              missing translations per language
  tools/i18n.py check              placeholder / token mismatches (%s %d, GRAB/USE, newlines)
  tools/i18n.py todo LANG [FILE]   dump untranslated keys for LANG as JSON {key: {"where":..}}
  tools/i18n.py merge LANG FILE..  merge JSON {key: translation} files into the LANG column
  tools/i18n.py validate INPUT FILE..  check translation JSON parts against a todo JSON (missing keys,
                                   placeholders, tokens, line breaks, length warnings for short labels)

Keys are found in:
  tr("..."), tr_n("...", "..."), I18n.t("..."), I18n.tn("...", "...", n)
  # i18n-keys: title, blurb      values of "title": "..." / "blurb": ["...", ...] entries in that file
  # i18n-const: NAME, OTHER      every string literal inside const/var NAME's initializer
                                 (dictionary keys and plain ids like "coffee" are skipped)
  # i18n: "Literal", "Other"     explicit keys
A key may carry a context after "||" ("Off||toggle") when one English word needs different
translations; the en column holds the text without it.
"""
import csv
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CSV_PATH = os.path.join(ROOT, "assets", "i18n", "strings.csv")
LANGS = ["nl", "de", "fr", "es"]
HEADER = ["keys", "en"] + LANGS + ["_where"]

STR = r'"((?:[^"\\\n]|\\.)*)"'
SSTR = r"'((?:[^'\\\n]|\\.)*)'"
ANY = "(?:%s|%s)" % (STR, SSTR)
RE_TR = re.compile(r"(?<![\w.])tr\(\s*" + ANY + r"\s*[,)]")
RE_T = re.compile(r"\bI18n\.t\(\s*" + ANY + r"\s*[,)]")
RE_TN = re.compile(r"\b(?:I18n\.tn|tr_n)\(\s*" + ANY + r"\s*,\s*" + ANY)
RE_LIT = re.compile(ANY)
ID_LIKE = re.compile(r"^[a-z0-9_]*$")


def unescape(s):
    out = []
    i = 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            mp = {"n": "\n", "t": "\t", '"': '"', "'": "'", "\\": "\\"}
            if n in mp:
                out.append(mp[n])
                i += 2
                continue
            if n == "u":
                out.append(chr(int(s[i + 2:i + 6], 16)))
                i += 6
                continue
        out.append(c)
        i += 1
    return "".join(out)


def lit(m, a=1, b=2):
    v = m.group(a)
    if v is None:
        v = m.group(b)
    return unescape(v)


def strip_comment(line):
    """Code part of a line (drops a trailing # comment outside strings)."""
    q = None
    i = 0
    while i < len(line):
        c = line[i]
        if q:
            if c == "\\":
                i += 2
                continue
            if c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "#":
            return line[:i]
        i += 1
    return line


def const_block(lines, name):
    """Line indices of `const NAME ... = <initializer>` until brackets balance."""
    start = None
    pat = re.compile(r"^\s*(?:static\s+)?(?:const|var)\s+" + re.escape(name) + r"\b")
    for i, l in enumerate(lines):
        if pat.match(l):
            start = i
            break
    if start is None:
        return []
    depth = 0
    out = []
    for i in range(start, len(lines)):
        code = strip_comment(lines[i])
        out.append(i)
        stripped = re.sub(STR + "|" + SSTR, "", code)
        depth += stripped.count("[") + stripped.count("{") + stripped.count("(")
        depth -= stripped.count("]") + stripped.count("}") + stripped.count(")")
        if depth <= 0:
            break
    return out


def scan_file(path, found):
    rel = os.path.relpath(path, ROOT)
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")

    def add(key, ln):
        if key.strip() == "":
            return
        found.setdefault(key, [])
        loc = "%s:%d" % (rel, ln + 1)
        if loc not in found[key]:
            found[key].append(loc)

    dict_keys = []
    consts = []
    for i, l in enumerate(lines):
        s = l.strip()
        if s.startswith("# i18n-keys:"):
            dict_keys += [k.strip() for k in s.split(":", 1)[1].split(",") if k.strip()]
        elif s.startswith("# i18n-const:"):
            consts += [k.strip() for k in s.split(":", 1)[1].split(",") if k.strip()]
        elif s.startswith("# i18n:"):
            for m in RE_LIT.finditer(s.split(":", 1)[1]):
                add(lit(m), i)
    for i, l in enumerate(lines):
        code = strip_comment(l)
        for m in RE_TR.finditer(code):
            add(lit(m), i)
        for m in RE_T.finditer(code):
            add(lit(m), i)
        for m in RE_TN.finditer(code):
            add(lit(m, 1, 2), i)
            add(lit(m, 3, 4), i)
        for k in dict_keys:
            for m in re.finditer(r'"' + re.escape(k) + r'"\s*:\s*' + ANY, code):
                add(lit(m), i)
            m = re.search(r'"' + re.escape(k) + r'"\s*:\s*\[([^\]]*)\]', code)
            if m:
                for m2 in RE_LIT.finditer(m.group(1)):
                    add(lit(m2), i)
    for name in consts:
        for i in const_block(lines, name):
            code = strip_comment(lines[i])
            for m in RE_LIT.finditer(code):
                after = code[m.end():].lstrip()
                if after.startswith(":"):
                    continue  # dictionary key
                v = lit(m)
                if ID_LIKE.match(v) or re.match(r"^#?[0-9a-fA-F]{6,8}$", v):
                    continue
                add(v, i)


def scan():
    found = {}
    for d, _, files in os.walk(os.path.join(ROOT, "scripts")):
        for fn in sorted(files):
            if fn.endswith(".gd"):
                scan_file(os.path.join(d, fn), found)
    return found


def load_csv():
    rows = {}
    order = []
    if not os.path.exists(CSV_PATH):
        return rows, order
    with open(CSV_PATH, encoding="utf-8", newline="") as f:
        r = csv.reader(f)
        head = next(r)
        for row in r:
            if not row:
                continue
            d = dict(zip(head, row))
            rows[d["keys"]] = d
            order.append(d["keys"])
    return rows, order


def save_csv(rows, order):
    os.makedirs(os.path.dirname(CSV_PATH), exist_ok=True)
    with open(CSV_PATH, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, quoting=csv.QUOTE_ALL, lineterminator="\n")
        w.writerow(HEADER)
        for k in order:
            d = rows[k]
            w.writerow([k, en_text(k)] + [d.get(l, "") for l in LANGS] + [d.get("_where", "")])


def en_text(k):
    """English text of a key; "Off||toggle" style keys carry a disambiguating context."""
    return k.split("||")[0]


def sort_key(where):
    f, _, ln = where[0].rpartition(":")
    return (f, int(ln))


def cmd_extract():
    found = scan()
    rows, _ = load_csv()
    gone = [k for k in rows if k not in found]
    order = sorted(found, key=lambda k: sort_key(found[k]))
    out = {}
    for k in order:
        d = dict(rows.get(k, {}))
        d["_where"] = " ".join(found[k][:4]) + (" +%d" % (len(found[k]) - 4) if len(found[k]) > 4 else "")
        out[k] = d
    save_csv(out, order)
    print("%d keys (%d new, %d removed)" % (len(order), len([k for k in order if k not in rows]), len(gone)))
    for k in gone:
        print("  removed:", repr(k)[:100])


PH = re.compile(r"%(?:[-+0#]*\d*(?:\.\d+)?[sdifxXc%])")
TOK = re.compile(r"\b(?:GRAB|USE)\b")
NAMED = re.compile(r"\{[a-z_0-9]+\}")


def problems(k, v):
    k = en_text(k)
    out = []
    if sorted(NAMED.findall(k)) != sorted(NAMED.findall(v)):
        out.append("named placeholders %s vs %s" % (NAMED.findall(k), NAMED.findall(v)))
    if sorted(PH.findall(k)) != sorted(PH.findall(v)):
        out.append("placeholders %s vs %s" % (PH.findall(k), PH.findall(v)))
    if sorted(TOK.findall(k)) != sorted(TOK.findall(v)):
        out.append("GRAB/USE tokens %s vs %s" % (TOK.findall(k), TOK.findall(v)))
    if k.count("\n") != v.count("\n"):
        out.append("newlines %d vs %d" % (k.count("\n"), v.count("\n")))
    return out


def cmd_check():
    rows, order = load_csv()
    bad = 0
    for k in order:
        for l in LANGS:
            v = rows[k].get(l, "")
            if v:
                for p in problems(k, v):
                    bad += 1
                    print("[%s] %r: %s" % (l, k[:70], p))
    print("%d problems" % bad)


def cmd_stats():
    rows, order = load_csv()
    print("%d keys" % len(order))
    for l in LANGS:
        miss = [k for k in order if not rows[k].get(l)]
        print("  %s: %d missing" % (l, len(miss)))


def cmd_todo(lang, out=None):
    rows, order = load_csv()
    todo = {k: rows[k].get("_where", "") for k in order if not rows[k].get(lang)}
    s = json.dumps(todo, ensure_ascii=False, indent=1)
    if out:
        open(out, "w", encoding="utf-8").write(s)
        print("%d keys -> %s" % (len(todo), out))
    else:
        print(s)


def cmd_merge(lang, files):
    rows, order = load_csv()
    n = 0
    unknown = 0
    for fn in files:
        data = json.load(open(fn, encoding="utf-8"))
        for k, v in data.items():
            if isinstance(v, dict):
                v = v.get("t", "")
            if k in rows and isinstance(v, str) and v.strip():
                rows[k][lang] = v
                n += 1
            elif k not in rows:
                unknown += 1
    save_csv(rows, order)
    print("merged %d (%d unknown keys)" % (n, unknown))


def cmd_validate(inp, files):
    want = json.load(open(inp, encoding="utf-8"))
    got = {}
    for fn in files:
        try:
            got.update(json.load(open(fn, encoding="utf-8")))
        except Exception as e:
            print("ERROR %s: %s" % (fn, e))
    err = 0
    for k in want:
        if k not in got or not str(got[k]).strip():
            print("MISSING %r" % k[:80])
            err += 1
    for k, v in got.items():
        if k not in want:
            print("UNKNOWN KEY (typo in key?) %r" % k[:80])
            err += 1
            continue
        for p in problems(k, v):
            print("ERROR %r: %s" % (k[:70], p))
            err += 1
    warn = 0
    for k, v in got.items():
        e = en_text(k)
        if k in want and len(e) <= 24 and len(v) > max(len(e) * 1.3, len(e) + 4):
            print("LENGTH %r (%d) -> %r (%d)" % (e, len(e), v, len(v)))
            warn += 1
    print("%d/%d translated, %d errors, %d length warnings" % (len([k for k in want if k in got]), len(want), err, warn))


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a:
        print(__doc__)
    elif a[0] == "extract":
        cmd_extract()
    elif a[0] == "scan":
        found = {}
        for fn in a[1:]:
            scan_file(os.path.abspath(fn), found)
        for k, w in found.items():
            print("%-60s %s" % (json.dumps(k, ensure_ascii=False), w[0]))
        print("%d keys" % len(found))
    elif a[0] == "stats":
        cmd_stats()
    elif a[0] == "check":
        cmd_check()
    elif a[0] == "todo":
        cmd_todo(a[1], a[2] if len(a) > 2 else None)
    elif a[0] == "validate":
        cmd_validate(a[1], a[2:])
    elif a[0] == "merge":
        cmd_merge(a[1], a[2:])
    else:
        print(__doc__)
