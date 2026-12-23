"""Checks that the match rules are the same in the two places that set them:
  mod/scripts/mp/br/br_rules.gsc   private match     br_rule( "name", value );
  server/gamesettings/br.cfg       dedicated server  gts name value
Exit code 1 and a list of differences if not. build_mod.ps1 runs it first.
Usage: python -I check_rules.py [br_rules.gsc br.cfg]
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GSC = os.path.join(ROOT, "mod", "scripts", "mp", "br", "br_rules.gsc")
CFG = os.path.join(ROOT, "server", "gamesettings", "br.cfg")


def rules(path, pattern):
    """{lower case name: (name, value)}; the game does not mind the case."""
    found = {}
    with open(path, encoding="utf-8") as f:
        for number, line in enumerate(f, 1):
            m = re.match(pattern, line.split("//")[0])
            if not m:
                continue
            key = m.group(1).lower()
            if key in found:
                sys.exit("%s:%d: '%s' is there twice" % (path, number, m.group(1)))
            found[key] = (m.group(1), float(m.group(2)))
    if not found:
        sys.exit("%s: no rules found" % path)
    return found


def main():
    gsc_path, cfg_path = sys.argv[1:3] if len(sys.argv) > 2 else (GSC, CFG)
    gsc = rules(gsc_path, r'\s*br_rule\(\s*"(\w+)"\s*,\s*(-?[\d.]+)\s*\)\s*;')
    cfg = rules(cfg_path, r"\s*gts\s+(\w+)\s+(-?[\d.]+)\s*$")
    bad = 0
    for key in sorted(set(gsc) | set(cfg)):
        if key not in cfg:
            print("%s: in br_rules.gsc but not in br.cfg" % gsc[key][0])
        elif key not in gsc:
            print("%s: in br.cfg but not in br_rules.gsc" % cfg[key][0])
        elif gsc[key][1] != cfg[key][1]:
            print("%s: %g in br_rules.gsc, %g in br.cfg" % (gsc[key][0], gsc[key][1], cfg[key][1]))
        else:
            continue
        bad += 1
    if bad:
        sys.exit("%d rule(s) differ" % bad)
    print("rules: %d, the same in br_rules.gsc and br.cfg" % len(gsc))


main()
