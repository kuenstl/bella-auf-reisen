#!/usr/bin/env python3
"""Let the Austrian computer voice Ingrid (Azure Speech) read every line of the game.

Usage:  az login
        AZURE_SPEECH_ID=<resource id> AZURE_SPEECH_REGION=swedencentral python3 tools/make_voices.py
        python3 tools/make_voices.py --list     # show ids and texts, send nothing
        python3 tools/make_voices.py --clean    # only delete recordings of old texts, send nothing
Only new or changed lines are made. Own recordings are never overwritten: a file that differs from the
checksum in assets/audio/voice/generated.json counts as one. Needs ffmpeg. Costs a little money.
"""
import hashlib, json, os, subprocess, sys, time, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/audio/voice"
LIST = OUT / "generated.json"
# Only speaks German. The newer multilingual Ingrid says some words the English way.
VOICE = "de-AT-IngridNeural"


def clock_words(hour, minute):
    """The same words as ClockFace.words in minigames/clock_face.gd."""
    after = hour % 12 + 1
    return {0: f"{hour} Uhr", 15: f"Viertel nach {hour}", 30: f"halb {after}", 45: f"Viertel vor {after}"}[minute]


def lines():
    """Every id and text that the game passes to Sound.say. Keep in step with scenes/ and minigames/."""
    common = json.loads((ROOT / "content/common.json").read_text())
    say = common["lines"]
    out = {}

    def add(name, text):
        if out.setdefault(name, text) != text:
            sys.exit(f"{name} has two different texts")

    for name in say.keys() - {"travel", "coming_soon", "found", "sticker", "clock_shows"}:  # those are only parts
        add(name, say[name])
    for page in common["story"]:
        add(f"story_{page['id']}", page["text"])
    for land_id, land_name in common["laender"].items():
        if land_id not in common["playable"]:
            add(f"soon_{land_id}", f"{land_name}! {say['coming_soon']}")
            continue
        land = json.loads((ROOT / f"content/{land_id}.json").read_text())
        facts = {f["id"]: f["text"] for f in land["facts"]}
        add(f"travel_{land_id}", say["travel"] % land.get("travel", "nach " + land_name))
        for name, text in land["lines"].items():
            add(f"{name}_{land_id}", text)
        tasks = [(x["id"], x["prompt"]) for x in land.get("objects", []) + land.get("small_objects", [])]
        tasks += [(x["id"], land["odd_prompt"]) for x in land.get("odd_objects", [])]
        for name, prompt in land.get("puzzles", {}).items():
            add(f"task_{name}", prompt)
        for x in land.get("things", []):
            if land["game"] == "clock":
                for kind in ("full", "half", "quarter", "riddle"):
                    add(f"task_{x['id']}_{kind}", x[kind]["prompt"])
            else:
                add(f"name_{x['id']}", x["name"])
            add(f"fact_{x['fact']}", f"{say['found']} {facts[x['fact']]}")
        if land["game"] == "clock":
            for hour in range(1, 13):
                for minute in (0, 15, 30, 45):
                    add(f"clock_{hour}_{minute}", say["clock_shows"] % clock_words(hour, minute))
        for i, tune in enumerate(land.get("tunes", []), 1):
            add(f"task_tune_{i}", tune["prompt"])
            add(f"found_tune_{i}", f"{say['found']} {tune['text']}")
        for melody in land.get("melodies", []):
            add(f"concert_{melody['id']}", melody["text"])
        for name, prompt in tasks + [(q["id"], q["prompt"]) for q in land["questions"]]:
            add(f"task_{name}", prompt)
        for place in land.get("places", []):
            for name, prompt in tasks:
                add(f"place_{place['id']}_{name}", f"{place['line']} {prompt}")
        for x in land.get("objects", []) + land.get("small_objects", []) + land.get("odd_objects", []):
            add(f"is_{x['id']}", f"{x['name']}: {say['try_again']}")
            if "fact" in x:
                add(f"fact_{x['fact']}", f"{say['found']} {facts[x['fact']]}")
            else:
                add(f"found_{x['id']}", f"{say['found']} {x['text']}")
        for q in land["questions"]:
            add(f"fact_{q['fact']}", f"{say['found']} {facts[q['fact']]}")
        for s in land["stickers"]:
            add(f"card_{s['fact']}", facts[s["fact"]])
            add(f"new_{s['fact']}", f"{say['sticker']} {facts[s['fact']]}")
    return out


def known_lines():
    return json.loads(LIST.read_text()) if LIST.exists() else {}


def outdated():
    """Made recordings that say something else than the game shows now. Own recordings are not included."""
    wanted = lines()
    return [name for name, info in known_lines().items()
            if (OUT / f"{name}.ogg").exists() and digest(OUT / f"{name}.ogg") == info["sha256"] and wanted.get(name) != info["text"]]


def clean():
    """Without a file the tablet's own voice reads the line, which is better than a wrong text."""
    known, old = known_lines(), outdated()
    for name in old:
        del known[name]
        (OUT / f"{name}.ogg").unlink()
        (OUT / f"{name}.ogg.import").unlink(missing_ok=True)
    LIST.write_text(json.dumps(known, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(old)} old recordings deleted: {', '.join(old)}")


def speak(text, token):
    ssml = (f'<speak version="1.0" xmlns="http://www.w3.org/2001/10/synthesis" xml:lang="de-AT">'
            f'<voice name="{VOICE}">{escape(text)}</voice></speak>')
    request = urllib.request.Request(
        f"https://{os.environ['AZURE_SPEECH_REGION']}.tts.speech.microsoft.com/cognitiveservices/v1", ssml.encode(),
        {"Authorization": f"Bearer aad#{os.environ['AZURE_SPEECH_ID']}#{token}", "Content-Type": "application/ssml+xml",
         "X-Microsoft-OutputFormat": "riff-48khz-16bit-mono-pcm", "User-Agent": "make-voices"})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=60) as answer:
                return answer.read()
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 502, 503) or attempt == 4:
                raise
            time.sleep(2 ** attempt)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def make(text, names, token):
    sound = speak(text, token)
    if len(sound) < 20000:
        raise RuntimeError("the answer is too short")
    first = OUT / f"{names[0]}.ogg"
    # Same loudness everywhere, and no long silence at the start.
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "-", "-af",
                    "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,loudnorm=I=-18:TP=-2",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(first)], input=sound, check=True)
    for name in names[1:]:
        (OUT / f"{name}.ogg").write_bytes(first.read_bytes())
    return {name: {"text": text, "sha256": digest(first)} for name in names}


def main():
    wanted = lines()
    if "--list" in sys.argv:
        for name, text in sorted(wanted.items()):
            print(f"{name}\t{text}")
        return
    OUT.mkdir(parents=True, exist_ok=True)
    if "--clean" in sys.argv:
        return clean()
    known = known_lines()
    todo = {}
    for name, text in wanted.items():
        path = OUT / f"{name}.ogg"
        if path.exists():
            if name not in known or digest(path) != known[name]["sha256"]:
                continue  # an own recording
            if known[name]["text"] == text:
                continue
        todo.setdefault(text, []).append(name)
    if not todo:
        return print("Every line has a file.")
    token = subprocess.run(["az", "account", "get-access-token", "--resource", "https://cognitiveservices.azure.com",
                            "--query", "accessToken", "-o", "tsv"], capture_output=True, text=True, check=True).stdout.strip()
    failed = 0
    with ThreadPoolExecutor(6) as pool:
        jobs = {text: pool.submit(make, text, names, token) for text, names in todo.items()}
        for text, job in jobs.items():
            try:
                known.update(job.result())
            except Exception as error:  # one bad line must not lose the others
                failed += 1
                print(f"FAILED: {text}: {error}", file=sys.stderr)
    LIST.write_text(json.dumps(dict(sorted(known.items())), ensure_ascii=False, indent=1) + "\n")
    print(f"{len(todo) - failed} lines, {sum(map(len, todo))} characters sent, {failed} failed")
    sys.exit(bool(failed))


if __name__ == "__main__":
    main()
