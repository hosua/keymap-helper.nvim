import sys, importlib.util
spec = importlib.util.spec_from_file_location("cells", __import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "cells.py")); c = importlib.util.module_from_spec(spec); spec.loader.exec_module(c)
default = tuple(int(x) for x in sys.argv[2].split(","))
res = {}
for r in c.parse(open(sys.argv[1]).read()):
    line = "".join(x[0] for x in r)
    if "\u2502" not in line and "\u2570" not in line and "\u256d" not in line: continue
    for ch, fg, bg, _b, rev in r:
        if ch.strip() == "" or ch in "\u2500\u2502\u256d\u256e\u2570\u256f": continue
        if fg is None: fg = default
        b = bg or default
        if rev: fg, b = b, fg
        res.setdefault((fg, b), [0, ""])
        res[(fg, b)][0] += 1; res[(fg, b)][1] += ch if len(res[(fg,b)][1]) < 12 else ""
bad = sorted(((c.cr(*k), k, v) for k, v in res.items()))
for v, k, (n, s) in bad[:4]: print(f"    {v:5.2f} fg={k[0]} bg={k[1]} n={n} '{s}'")
sys.exit(0 if bad[0][0] >= 4.5 else 1)
