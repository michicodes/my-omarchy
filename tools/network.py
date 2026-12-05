# The particle network from the michi.codes background, in the theme's colours:
# ordered beauty at the centre, a sunflower (golden-angle phyllotaxis) whose
# Fibonacci spirals are drawn as links, growing outward in a round shape and
# dissolving into entropy toward the rim, where particles drift, loosely clump and
# web up with everything near, like the site's particles.js. Rosa marks one spiral arm and
# sparks in the chaos. Each particle sits at a random depth: close ones are
# bigger, brighter and glow, far ones are small, dim and slightly out of focus.
#   python3 tools/network.py assets/logo.svg 3
#   python3 tools/network.py assets/icon.svg 3 icon
import math, random, sys
out, seed = sys.argv[1], int(sys.argv[2])
icon = "icon" in sys.argv[3:]
random.seed(seed)

W = 600; C = W / 2
TEAL, ROSA = "#29B7B3", "#F74F9E"
n, dot, line, R = 115, 5, 1.7, 275

golden = math.pi * (3 - math.sqrt(5))
step = R / math.sqrt(n) * 0.92
pts, chaos = [], []
clumps = [(C + R * .8 * math.cos(t), C + R * .8 * math.sin(t))
          for t in (k * 2 * math.pi / 7 + random.uniform(-.3, .3) for k in range(7))]
for i in range(n):
    r = step * math.sqrt(i + .5)
    c = (r / R) ** 1.8                   # 0 = order at the centre, 1 = entropy at the rim
    a = i * golden + random.gauss(0, 0.35 * c)
    r += random.gauss(0, step * 1.6 * c)
    x, y = C + r * math.cos(a), C + r * math.sin(a)
    ax, ay = min(clumps, key=lambda q: math.dist(q, (x, y)))
    pull = .18 * c                       # chaos also clumps particles together
    pts.append((x + (ax - x) * pull, y + (ay - y) * pull)); chaos.append(c)

edges = {}
for i in range(n):                       # order: each particle to its spiral neighbours
    for f in (5, 8, 13, 21, 34):
        j = i + f
        if j < n:
            d = math.dist(pts[i], pts[j])
            if d < step * 2.15 and random.random() > chaos[j] * .75:
                edges[(i, j)] = 1 - .7 * chaos[j]
for i in range(n):                       # entropy: particles.js-style web, every near pair
    for j in range(i + 1, n):
        d = math.dist(pts[i], pts[j]); L = step * 3.4
        if d < L and random.random() < .3 + .7 * max(chaos[i], chaos[j]):
            edges.setdefault((i, j), .8 * (1 - d / L))

arm = random.choice((13, 21))
start = random.randrange(arm)
rosa = {i for i in range(start, n, arm) if chaos[i] < .5}
rosa |= set(random.sample([i for i in range(n) if chaos[i] > .3], 11))
depth = [random.random() ** 1.4 for _ in range(n)]   # 0 = far away, 1 = close up; most sit back

o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {W}" width="{W}" height="{W}">',
     '<defs><filter id="glow" x="-200%" y="-200%" width="500%" height="500%">'
     f'<feGaussianBlur stdDeviation="{dot * 1.3:.1f}"/></filter>'
     '<filter id="haze"><feGaussianBlur stdDeviation="0.9"/></filter></defs>']
if icon:                                 # the same logo on a navy rounded square
    o.append(f'<rect width="{W}" height="{W}" rx="130" fill="#1a222c"/>'
             f'<g transform="translate({C} {C}) scale(.9) translate({-C} {-C})">')
for (i, j), s in edges.items():
    a, b = pts[i], pts[j]
    col = ROSA if (i in rosa) + (j in rosa) + (random.random() < .35) >= 2 else TEAL
    z = (depth[i] + depth[j]) / 2
    o.append(f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" '
             f'stroke="{col}" stroke-opacity="{(0.12 + 0.5 * s) * (.55 + .6 * z):.2f}" '
             f'stroke-width="{line * (.8 + .5 * z):.1f}" stroke-linecap="round"/>')
for k in sorted(range(n), key=lambda k: depth[k]):   # far ones first, close ones on top
    x, y = pts[k]; z = depth[k]
    col = ROSA if k in rosa else TEAL
    r = dot * (.65 + .9 * z) * (1.2 - .35 * chaos[k])
    if z > .55:                                       # close up: a soft glow around it
        o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r * 1.6:.1f}" fill="{col}" '
                 f'fill-opacity="{.25 + .5 * (z - .55):.2f}" filter="url(#glow)"/>')
    haze = ' filter="url(#haze)"' if z < .25 else ''  # far away: slightly out of focus
    o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{col}" '
             f'fill-opacity="{.35 + .65 * z:.2f}"{haze}/>')
o.append("</g></svg>" if icon else "</svg>")
open(out, "w").write("\n".join(o))
