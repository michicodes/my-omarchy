# A still of the screensaver: the michi.codes particle network spread over a
# whole screen on black, teal with a third Rosa, at different depths.
#   python3 tools/field.py out.svg [width] [height] [seed]
import math, random, sys
out = sys.argv[1]
W = int(sys.argv[2]) if len(sys.argv) > 2 else 5120
H = int(sys.argv[3]) if len(sys.argv) > 3 else 2160
random.seed(int(sys.argv[4]) if len(sys.argv) > 4 else 1)
TEAL, ROSA = "#29B7B3", "#F74F9E"
k = W / 2560                                  # sizes are in logical px of a 2560-wide screen
n = int(W / k * H / k / 1000 * 140 / 800)
link = 150 * k
pts = []
for _ in range(n):
    z = random.random() ** 1.4
    pts.append((random.uniform(0, W), random.uniform(0, H), z,
                (1 + random.random() * 2) * (.6 + .9 * z) * k, random.random() < 1 / 3,
                random.random() ** .6))      # brightness: some are burning off
o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">',
     f'<defs><filter id="glow" x="-300%" y="-300%" width="700%" height="700%"><feGaussianBlur stdDeviation="{4 * k:.1f}"/></filter></defs>',
     f'<rect width="{W}" height="{H}" fill="#000"/>']
cell = {}
for i, p in enumerate(pts):
    cell.setdefault((int(p[0] // link), int(p[1] // link)), []).append(i)
for i, a in enumerate(pts):
    cx, cy = int(a[0] // link), int(a[1] // link)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for j in cell.get((cx + dx, cy + dy), []):
                if j <= i: continue
                b = pts[j]; d = math.dist(a[:2], b[:2])
                if d > link: continue
                al = (.4 - .4 * d / link) * (.55 + .7 * (a[2] + b[2]) / 2) * min(a[5], b[5])
                if al < .01: continue
                col = ROSA if a[4] and b[4] else TEAL
                o.append(f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{col}" stroke-opacity="{al:.2f}" stroke-width="{k:.1f}"/>')
for x, y, z, r, rosa, v in pts:
    col = ROSA if rosa else TEAL
    if z > .6:
        o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r * 3:.1f}" fill="{col}" fill-opacity="{(.25 + .4 * (z - .6)) * v:.2f}" filter="url(#glow)"/>')
    o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{col}" fill-opacity="{min(1, (.35 + .6 * z) * v):.2f}"/>')
o.append('</svg>')
open(out, "w").write("\n".join(o))
