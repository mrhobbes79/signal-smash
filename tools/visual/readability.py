# Colour difference (CIE76 delta E) between a fighter's edge and what is right behind it. Higher = easier to see.
# stdin: BOX lines from stage.gd mode=read. argv[1]: folder with <tag>_a<arena>_on.png and _off.png
import sys, re
from PIL import Image, ImageFilter
D = sys.argv[1]; rows = {}
LIN = [(v/255/12.92 if v/255 <= .04045 else ((v/255+.055)/1.055)**2.4) for v in range(256)]
def f(x): return x**(1/3) if x > .008856 else 7.787*x+16/116
def lab(p):
    r, g, b = LIN[p[0]], LIN[p[1]], LIN[p[2]]
    x, y, z = f((.4124*r+.3576*g+.1805*b)/.9505), f(.2126*r+.7152*g+.0722*b), f((.0193*r+.1192*g+.9505*b)/1.089)
    return 116*y-16, 500*(x-y), 200*(y-z)
for l in sys.stdin:
    m = re.match(r'BOX (\w+)_(\d+) (\d) (-?\d+) (-?\d+) (\d+) (\d+)', l)
    if not m: continue
    t = m[1]; a, q, x, y, w, h = map(int, m.groups()[1:]); box = (x, y, x+w, y+h)
    on, off = (Image.open(f'{D}/{t}_a{a}_{s}.png').convert('RGB').crop(box) for s in ('on', 'off'))
    d = [sum((i-j)**2 for i, j in zip(lab(p), lab(r)))**.5 for p, r in zip(on.getdata(), off.getdata())]
    mk = Image.new('L', (w, h)); mk.putdata([255 if v > 9 else 0 for v in d]); mk = mk.filter(ImageFilter.MedianFilter(5))
    dm = Image.new('L', (w, h)); dm.putdata([min(255, int(v)) for v in d]); near = dm.filter(ImageFilter.MaxFilter(7)).getdata()   # best contrast within 3 px of the edge: a two-tone line counts as one edge
    e = [v for v, o, i in zip(near, mk.getdata(), mk.filter(ImageFilter.MinFilter(7)).getdata()) if o and not i]
    rows.setdefault(a, {}).setdefault(t, []).append((sum(e)/len(e), 100*sum(v < 20 for v in e)/len(e)) if e else (0, 100))
print('arena | before: P1, P2 as mean dE (share of edge under dE 20) | after')
for a in sorted(rows): print(a, '|', ' | '.join(', '.join(f'{v[0]:.0f} ({v[1]:.0f}%)' for v in rows[a].get(t, [])) for t in ('before', 'after')))
