#!/usr/bin/env python3
"""Find the real railway routes between the nine capitals and write them in map coordinates.

  build_rails.py ne_10m_railroads.geojson
Source: Natural Earth, 10m railroads (public domain), github.com/nvkelso/natural-earth-vector
The Koralmbahn (opened in December 2025) is newer than that data, so it is added by hand from its stations.
"""
import ast, heapq, json, math, re, sys
from collections import defaultdict
from itertools import combinations
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAP = json.loads((ROOT / "content/map.json").read_text())["laender"]
CAPITALS = ast.literal_eval(re.search(r"CAPITALS = (\{.*?\n\})", (ROOT / "tools/build_map.py").read_text().replace("  # longitude, latitude", ""), re.S).group(1))
KORALMBAHN = [(15.4170, 47.0725), (15.4290, 46.9930), (15.4400, 46.9330), (15.3130, 46.8290), (15.1900, 46.7900),
              (14.9050, 46.7130), (14.8300, 46.6700), (14.6400, 46.6250), (14.4300, 46.6200), (14.3130, 46.6160)]
SNAP = 1.2       # Line ends closer than this (map units, about 0.7 km) belong together.
OUTSIDE = 3.0    # Lines may leave Austria by this much, because the borders are simplified.
TOLERANCE = 0.45
FAST = 0.5         # The Koralmbahn is twice as fast as the old lines, so Wien-Klagenfurt runs over Graz today.


def projection():
    """The same flat projection as build_map.py, taken back from its result."""
    w, v = "wien", "vorarlberg"
    n, s = "niederoesterreich", "kaernten"
    kx = (MAP[w]["capital"][0] - MAP[v]["capital"][0]) / (CAPITALS[w][0] - CAPITALS[v][0])
    ky = (MAP[n]["capital"][1] - MAP[s]["capital"][1]) / (CAPITALS[n][1] - CAPITALS[s][1])
    return lambda p: ((p[0] - CAPITALS[w][0]) * kx + MAP[w]["capital"][0], (p[1] - CAPITALS[s][1]) * ky + MAP[s]["capital"][1])


def to_segment(p, a, b):
    d = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2
    t = max(0, min(1, ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / d)) if d else 0
    return math.hypot(p[0] - a[0] - t * (b[0] - a[0]), p[1] - a[1] - t * (b[1] - a[1]))


RINGS = [ring for land in MAP.values() for ring in land["rings"]]


def in_austria(p):
    for ring in RINGS:
        inside = False
        for a, b in zip(ring, ring[1:] + ring[:1]):
            if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
                inside = not inside
        if inside:
            return True
    return any(to_segment(p, a, b) < OUTSIDE for ring in RINGS for a, b in zip(ring, ring[1:]))


def simplify(line):
    if len(line) < 3:
        return line
    far, i = max((to_segment(p, line[0], line[-1]), i) for i, p in enumerate(line[1:-1], 1))
    return simplify(line[:i + 1])[:-1] + simplify(line[i:]) if far > TOLERANCE else [line[0], line[-1]]


project = projection()
lines = [KORALMBAHN]
for f in json.load(open(sys.argv[1]))["features"]:
    g = f["geometry"]
    for part in g["coordinates"] if g["type"] == "MultiLineString" else [g["coordinates"]]:
        if any(9.3 < p[0] < 17.3 and 46.2 < p[1] < 49.1 for p in part):
            lines.append(part)

graph = defaultdict(dict)


def join(a, b, factor=1.0):
    if a != b:
        graph[a][b] = graph[b][a] = math.dist(a, b) * factor


ends = []
for line in lines:
    pts = [tuple(round(v, 2) for v in project(p)) for p in line]
    keep = [in_austria(p) for p in pts]
    for a, b, ka, kb in zip(pts, pts[1:], keep, keep[1:]):
        if ka and kb:
            join(a, b, FAST if line is KORALMBAHN else 1.0)
    ends += [p for p, k in ((pts[0], keep[0]), (pts[-1], keep[-1])) if k and p in graph]
nodes = list(graph)
for e in ends:
    near = min((n for n in nodes if n != e and n not in graph[e]), key=lambda n: math.dist(n, e))
    if math.dist(near, e) < SNAP:
        join(near, e)
capital = {}
for land, info in MAP.items():
    c = tuple(info["capital"])
    near = min(nodes, key=lambda n: math.dist(n, c))
    print(f"{land}: station {math.dist(near, c):.1f} units from the pin")
    join(c, near)
    capital[land] = c


def shortest(a, b):
    best, before, heap = {a: 0}, {}, [(0, a)]
    while heap:
        d, n = heapq.heappop(heap)
        if n == b:
            path = [b]
            while path[-1] != a:
                path.append(before[path[-1]])
            return path[::-1]
        for m, w in graph[n].items():
            if d + w < best.get(m, math.inf):
                best[m], before[m] = d + w, n
                heapq.heappush(heap, (d + w, m))
    sys.exit(f"no railway between {a} and {b}")


paths = {f"{a}-{b}": shortest(capital[a], capital[b]) for a, b in combinations(sorted(MAP), 2)}
# Cut the used network into pieces between junctions. A route is a list of pieces, negative means backwards.
used = defaultdict(set)
for path in paths.values():
    for a, b in zip(path, path[1:]):
        used[a].add(b)
        used[b].add(a)
stops = {n for n in used if len(used[n]) != 2} | set(capital.values())
pieces, routes = {}, {}
for name, path in paths.items():
    route, piece = [], [path[0]]
    for n in path[1:]:
        piece.append(n)
        if n in stops:
            key, back = tuple(piece), tuple(reversed(piece))
            if back in pieces:
                route.append(-pieces[back])
            else:
                route.append(pieces.setdefault(key, len(pieces) + 1))
            piece = [n]
    routes[name] = route
out = {"lines": [[[round(v, 1) for v in p] for p in simplify(list(piece))] for piece in pieces], "routes": routes}
path = ROOT / "content/rails.json"
path.write_text(json.dumps(out, separators=(",", ":")) + "\n")
print(path, f"{len(out['lines'])} pieces, {sum(map(len, out['lines']))} points, {len(routes)} routes")
