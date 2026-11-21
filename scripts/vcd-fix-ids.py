#!/usr/bin/env python3
"""Rewrite VCD identifier codes containing a backslash, which the Voltus/Innovus 23.1 reader rejects. Usage: vcd-fix-ids.py in.vcd out.vcd"""

import itertools
import sys

CHARS = [chr(c) for c in range(33, 127) if chr(c) != "\\"]

def new_ids(used):
    for n in itertools.count(1):
        for t in itertools.product(CHARS, repeat=n):
            s = "".join(t)
            if s not in used:
                yield s

def main(src, dst):
    ids = set()
    with open(src) as f:
        for line in f:
            if line.startswith("$var"):
                ids.add(line.split()[3])
            elif line.startswith("$enddefinitions"):
                break
    gen = new_ids(ids)
    remap = {i: next(gen) for i in sorted(ids) if "\\" in i}

    with open(src) as f, open(dst, "w") as out:
        in_header = True
        for line in f:
            if in_header:
                if line.startswith("$var"):
                    parts = line.split(" ")
                    if parts[3] in remap:
                        parts[3] = remap[parts[3]]
                        line = " ".join(parts)
                elif line.startswith("$enddefinitions"):
                    in_header = False
                out.write(line)
                continue
            if remap:
                c = line[:1]
                if c in "01xzXZ":
                    ident = line[1:].rstrip("\n")
                    if ident in remap:
                        line = c + remap[ident] + "\n"
                elif c in "bBrR":
                    val, _, ident = line.rstrip("\n").partition(" ")
                    if ident in remap:
                        line = val + " " + remap[ident] + "\n"
            out.write(line)
    print(f"vcd-fix-ids: remapped {len(remap)} of {len(ids)} identifiers")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
