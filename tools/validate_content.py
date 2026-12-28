#!/usr/bin/env python3
"""Check all content: sources, capitals, references and assets. Exits with 1 on errors."""
import json, re, subprocess, sys
import make_voices
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CAPITALS = {"burgenland": "Eisenstadt", "kaernten": "Klagenfurt am Wörthersee", "niederoesterreich": "St. Pölten",
            "oberoesterreich": "Linz", "salzburg": "Salzburg", "steiermark": "Graz", "tirol": "Innsbruck",
            "vorarlberg": "Bregenz", "wien": "Wien"}
errors, placeholders = [], []
common = json.loads((ROOT / "content/common.json").read_text())


def check(ok, message):
    if not ok:
        errors.append(message)


def image(name):
    if not (ROOT / f"assets/images/{name}.webp").exists():
        placeholders.append(name)
        drawn = f'"{name}": _' in (ROOT / "core/art_view.gd").read_text()
        check(drawn, f"image {name}: neither a file nor a placeholder drawing")


check(set(common["laender"]) == set(CAPITALS), "common.json must list all nine Bundesländer")
used = {}  # ids name saved progress and recordings, so they must differ between the Bundesländer
for land_id in common["playable"]:
    land = json.loads((ROOT / f"content/{land_id}.json").read_text())
    facts = {f["id"] for f in land["facts"]}
    get = lambda key: land.get(key, [])
    check(land["capital"] == CAPITALS[land_id], f"{land_id}: wrong capital {land['capital']}")
    for f in land["facts"]:
        check(f.get("source", "").startswith("https://") and f.get("verified"), f"{land_id}/{f['id']}: no source or date")
    for x in get("objects") + get("small_objects") + get("things") + land["questions"] + land["stickers"]:
        check(x["fact"] in facts if "fact" in x else x.get("text"), f"{land_id}/{x['id']}: unknown fact {x.get('fact')} and no text")
    for q in land["questions"]:
        check(0 <= q["answer"] < len(q["options"]) and len(set(q["options"])) == len(q["options"]), f"{q['id']}: bad options")
    ids = [x["id"] for k in ("objects", "small_objects", "odd_objects", "things", "questions", "stickers") for x in get(k)]
    check(len(ids) == len(set(ids)), f"{land_id}: duplicate ids")
    for kind, items in {"fact": facts, "task": ids[:len(ids) - len(land["stickers"])], "sticker": [s["id"] for s in land["stickers"]]}.items():
        for i in items:
            check(used.setdefault((kind, i), land_id) == land_id, f"{land_id}: {kind} {i} is also used in {used.get((kind, i))}")
    check(land["game"] in ("safari", "concert", "gates", "clock"), f"{land_id}: unknown game")
    image(land["map_icon"])
    image(land["friend"])
    for melody in get("melodies"):
        check(len(melody["parts"]) == len(land["tunes"]) == 3 and all(len(p) >= 5 for p in melody["parts"]), f"{melody['id']}: needs three parts of five notes")
        check({n for p in melody["parts"] for n in p} <= {n for n, _ in melody["notes"]}, f"{melody['id']}: a part has notes that the melody does not have")
    for x in get("small_objects") + get("odd_objects") + get("things") + land["stickers"]:
        image(x.get("art", x["id"]))
    for line in ["arrival", "friend", "goal", "intro", "friend_again", "stamp", "stamp_again"]:
        check(land["lines"].get(line), f"{land_id}: line {line} is missing")
    if land["game"] == "gates":
        check(len(land["gates"]) == 14, f"{land_id}: needs 14 gates")
        check(len(get("things")) >= 8, f"{land_id}: needs at least 8 things for the puzzles")
        check(set(land["puzzles"]) == {"pairs", "shadow", "row"}, f"{land_id}: a puzzle has no prompt")
        check((ROOT / f"assets/images/{land['scene']}.webp").exists(), f"scene {land['scene']} is missing")
        for line in ["friend_restart", "treasure"]:
            check(land["lines"].get(line), f"{land_id}: line {line} is missing")
        continue
    if land["game"] == "clock":
        check(len(get("things")) >= 8, f"{land_id}: needs at least 8 things")
        check(len(get("spots")) >= 4, f"{land_id}: needs a spot for every time of a round")
        check((ROOT / f"assets/images/{land['scene']}.webp").exists(), f"scene {land['scene']} is missing")
        check(land["lines"].get("surprise"), f"{land_id}: line surprise is missing")
        for t in get("things"):
            for kind, minutes in {"full": (0,), "half": (0, 30), "quarter": (15, 45), "riddle": (0, 15, 30, 45)}.items():
                hour, minute = t[kind]["time"]
                check(1 <= hour <= 12 and minute in minutes, f"{t['id']}/{kind}: impossible time")
                if kind == "riddle":
                    check(t[kind].get("board"), f"{t['id']}: the riddle needs a board")
                else:
                    check(make_voices.clock_words(hour, minute) in t[kind]["prompt"], f"{t['id']}/{kind}: the prompt names another time")
        continue
    places = {p["id"] for p in land["places"]}
    check(land["start_place"] in places, f"{land_id}: unknown start place")
    for o in land["objects"]:
        check(o["place"] in places, f"{land_id}/{o['id']}: unknown place {o['place']}")
    for p in land["places"]:
        check((ROOT / f"assets/images/{p['scene']}.webp").exists(), f"scene {p['scene']} is missing")
        check(len(p["spots"]) >= 3, f"{land_id}/{p['id']}: needs at least 3 hiding spots")
for name in ["bella_idle", "bella_wave", "bella_walk", "bella_cheer", "bella_think", "bella_sleep", "oma", "reisepass", "riesenrad", "taube", "zug", "glocke", "map_background"]:
    check((ROOT / f"assets/images/{name}.webp").exists(), f"image {name} is missing")
for name in ["tap", "shutter", "success", "try_again", "stamp", "fanfare", "bell"]:
    check((ROOT / f"assets/audio/sfx/{name}.ogg").exists(), f"sound {name} is missing")

for name in make_voices.outdated():
    check(False, f"recording {name}.ogg says an old text: run tools/make_voices.py, or with --clean to delete it")
silent = [name for name in make_voices.lines() if not (make_voices.OUT / f"{name}.ogg").exists()]

# Full-screen pictures are packed with high-quality compression, otherwise the APK grows by 6 MB each.
for path in sorted((ROOT / "assets/images").glob("*scene*.webp.import")) + [ROOT / "assets/images/map_background.webp.import"]:
    check("compress/mode=1" in path.read_text(), f"{path.name}: set compress/mode=1 and compress/lossy_quality=0.92")

# Private things must never be committed.
tracked = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True).stdout.splitlines()
for path in tracked:
    check(not re.search(r"\.(keystore|jks|apk)$|password\.txt$|^private_photos/", path), f"{path} must not be in the repository")
# Both files carry the version; the tablet refuses updates without a matching, rising number.
name = re.search(r'version/name="(.+)"', (ROOT / "export_presets.cfg").read_text()).group(1)
check(f'config/version="{name}"' in (ROOT / "project.godot").read_text(), "version differs between export_presets.cfg and project.godot")

print("\n".join(errors) or "content ok", f"\nstill placeholders: {', '.join(placeholders) or 'none'}")
print(f"lines without a recording, read by the tablet's own voice: {len(silent)}")
sys.exit(bool(errors))
