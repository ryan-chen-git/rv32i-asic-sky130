#!/usr/bin/env python3
"""Fold SAIF glitch counts into toggle counts. Usage: saif-fold-ig.py in.saif out.saif"""
import re, sys
pat = re.compile(r'\(TC (\d+)\) \(IG (\d+)\)')
fold = lambda m: f'(TC {int(m.group(1)) + int(m.group(2))}) (IG 0)'
with open(sys.argv[1]) as fi, open(sys.argv[2], 'w') as fo:
    for line in fi:
        fo.write(pat.sub(fold, line) if 'IG' in line else line)
