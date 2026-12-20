import re
import sys

pat = sys.argv[1].lower()
try:
    s = open(sys.argv[2], encoding='utf-8', errors='ignore').read()
except Exception:
    sys.exit(0)

for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
    if pat in m.group(1).lower():
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = (int(m.group(3)) + int(m.group(5))) // 2
        print(x, y)
        break
