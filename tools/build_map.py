#!/usr/bin/env python3
"""Project the Bundesland borders to flat map coordinates (map is 1000 units wide).

  build_map.py laender_995_geo.json
Source: github.com/ginseng666/GeoJSON-TopoJSON-Austria (CC BY 4.0, Flooh Perlot / Statistik Austria)
"""
import json, math, sys
from pathlib import Path

IDS = dict(zip("123456789", ["burgenland", "kaernten", "niederoesterreich", "oberoesterreich", "salzburg", "steiermark", "tirol", "vorarlberg", "wien"]))
CAPITALS = {  # longitude, latitude
    "burgenland": (16.5268, 47.8457), "kaernten": (14.3053, 46.6247), "niederoesterreich": (15.6249, 48.2047),
    "oberoesterreich": (14.2861, 48.3064), "salzburg": (13.0433, 47.7981), "steiermark": (15.4395, 47.0707),
    "tirol": (11.3933, 47.2682), "vorarlberg": (9.7471, 47.5031), "wien": (16.3725, 48.2085),
}

features = json.load(open(sys.argv[1]))["features"]
polys = {}
for f in features:
    g = f["geometry"]
    parts = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
    # Outer rings only: the hole in Niederösterreich is covered by Wien, which is drawn last.
    polys[IDS[f["properties"]["iso"]]] = [p[0] for p in parts if len(p[0]) > 10]
points = [pt for ps in polys.values() for ring in ps for pt in ring]
west, east = min(p[0] for p in points), max(p[0] for p in points)
south, north = min(p[1] for p in points), max(p[1] for p in points)
k = math.cos(math.radians((south + north) / 2))
scale = 1000 / ((east - west) * k)


def project(pt):
    return [round((pt[0] - west) * k * scale, 2), round((north - pt[1]) * scale, 2)]


out = {
    "height": round((north - south) * scale, 1),
    "laender": {i: {"rings": [[project(p) for p in ring[:-1]] for ring in polys[i]], "capital": project(CAPITALS[i])}
                for i in sorted(polys, key=lambda i: i == "wien")},
}
path = Path(__file__).resolve().parent.parent / "content/map.json"
path.parent.mkdir(exist_ok=True)
path.write_text(json.dumps(out, separators=(",", ":")) + "\n")
print(path, out["height"], {i: len(l["rings"]) for i, l in out["laender"].items()})
