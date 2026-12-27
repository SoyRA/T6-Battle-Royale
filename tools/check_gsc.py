"""Basic static check of GSC (without the game).

 - balance of (), [], {} ignoring strings and comments
 - called functions that are not defined in the file, nor in its
   #include (BO2 dumps or the mod's own files), nor ever used in the
   original BO2 scripts (builtins)
 - qualified calls path::func that do not exist

Usage: python -I check_gsc.py <t6-scripts>/MP/Core <file.gsc> [...]
(BO2's scripts: https://github.com/plutoniummod/t6-scripts)
"""
import os
import re
import sys

BS = chr(92)
KEYWORDS = {"if", "while", "for", "foreach", "switch", "return", "isdefined", "wait",
            "thread", "waittill", "notify", "endon", "else", "case", "in", "waittillframeend"}
# Functions the mod uses that exist (checked on a server) but that no BO2 script
# calls: Plutonium's own, and some of the engine
EXTRA = {"replacefunc", "getclientdvar", "setclientdvar", "setclientdvars", "isdedicated",
         "setgametypesetting", "getcentroid", "magicgrenade", "beginlocationselection",
         "actionslotonebuttonpressed", "actionslottwobuttonpressed"}

RE_BLOCK = re.compile(r"/\*.*?\*/", re.S)
RE_LINE = re.compile(r"//[^\n]*")
RE_DEV = re.compile(r"/#.*?#/", re.S)
RE_STR = re.compile(r'"(?:\\.|[^"\\])*"')
RE_DEF = re.compile(r"^([a-z_0-9]+)\s*\([^;{]*\)\s*\{", re.M | re.I)
RE_CALL = re.compile(r"(?<![\w\\:])([a-z_][a-z_0-9]*)\s*\(", re.I)
RE_QUAL = re.compile(r"([\w\\]+)::([a-z_0-9]+)", re.I)
RE_INC = re.compile(r"#include\s+([\w\\/]+)\s*;")


def strip(src):
    src = RE_BLOCK.sub(" ", src)
    src = RE_DEV.sub(" ", src)
    src = RE_STR.sub('""', src)
    src = RE_LINE.sub(" ", src)
    return src


def defs(src):
    return {m.group(1).lower() for m in RE_DEF.finditer(src)}


def calls(src):
    return {m.group(1).lower() for m in RE_CALL.finditer(src)}


def main():
    dumps = sys.argv[1]
    known_calls, all_defs = set(), {}
    for root, _, files in os.walk(dumps):
        for f in files:
            if f.endswith((".gsc", ".csc")):
                full = os.path.join(root, f)
                s = strip(open(full, encoding="utf-8", errors="ignore").read())
                known_calls |= calls(s)
                rel = os.path.relpath(full, dumps)[:-4].replace("/", BS).lower()
                all_defs[rel] = defs(s)
    builtins = known_calls - set().union(*all_defs.values()) | EXTRA
    # The mod's own files: an #include scripts\mp\... is resolved against the folder
    # that contains "scripts" for each checked file
    for path in sys.argv[2:]:
        full = os.path.abspath(path)
        parts = full.replace(BS, "/").split("/")
        if "scripts" in parts:
            base = "/".join(parts[:len(parts) - 1 - parts[::-1].index("scripts")])
            for root, _, files in os.walk(os.path.join(base, "scripts")):
                for f in files:
                    if f.endswith(".gsc"):
                        p = os.path.join(root, f)
                        rel = os.path.relpath(p, base)[:-4].replace("/", BS).lower()
                        all_defs[rel] = defs(strip(open(p, encoding="utf-8").read()))
    rc = 0
    for path in sys.argv[2:]:
        src = open(path, encoding="utf-8").read()
        s = strip(src)
        bad = False
        for o, c in ("()", "[]", "{}"):
            if s.count(o) != s.count(c):
                print(f"{path}: unbalanced {o}{c}: {s.count(o)} vs {s.count(c)}")
                bad = True
        avail = defs(s) | KEYWORDS | builtins
        for m in RE_INC.finditer(src):
            key = m.group(1).replace("/", BS).lower()
            if key in all_defs:
                avail |= all_defs[key]
            else:
                print(f"{path}: include not found: {key}")
        for m in RE_QUAL.finditer(s):
            p, fn = m.group(1).lower(), m.group(2).lower()
            if p in all_defs and fn not in all_defs[p]:
                print(f"{path}: {p}::{fn} does not exist")
                bad = True
        unknown = sorted(calls(s) - avail)
        if unknown:
            print(f"{path}: unknown functions: {', '.join(unknown)}")
            bad = True
        if not bad:
            print(f"{path}: OK")
        rc |= bad
    sys.exit(1 if rc else 0)


main()
