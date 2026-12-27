#!/usr/bin/env python3
"""Generate game art with the Gemini API, within a hard budget.

  gen_images.py --items bella_idle --tries 6 --cap 3.50
  gen_images.py --pick bella_idle=3
  gen_images.py --status

Each image is saved as soon as it arrives and logged in art_raw/ledger.jsonl.
Existing images are skipped, so an interrupted run can simply be repeated.
Failed calls are never retried automatically.
"""
import argparse, base64, io, json, os, sys, threading, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art_raw"
LEDGER = RAW / "ledger.jsonl"
PICKS = RAW / "picks.json"
CFG = json.loads((ROOT / "tools/art_prompts.json").read_text())
# Photos are private and never stored in the repo.
PHOTOS = Path(os.environ.get("BELLA_PHOTOS", ROOT / "private_photos"))

# USD per million tokens (third-party figures, higher variant) and USD per EUR.
USD_IN, USD_TEXT, USD_IMAGE, USD_PER_EUR = 1.50, 7.50, 30.00, 1.0695
RESERVE_EUR = 0.08  # assumed cost of a call still in flight

lock = threading.Lock()
in_flight = 0
stop = threading.Event()


def ledger():
    return [json.loads(l) for l in LEDGER.read_text().splitlines()] if LEDGER.exists() else []


def spent():
    return sum(e["eur"] for e in ledger())


def picks():
    return json.loads(PICKS.read_text()) if PICKS.exists() else {}


def cost(usage):
    image = sum(d.get("tokenCount", 0) for d in usage.get("candidatesTokensDetails", []) if d.get("modality") == "IMAGE")
    text = usage.get("candidatesTokenCount", 0) - image + usage.get("thoughtsTokenCount", 0)
    usd = (usage.get("promptTokenCount", 0) * USD_IN + text * USD_TEXT + image * USD_IMAGE) / 1e6
    return round(usd / USD_PER_EUR, 5)


def ref_part(ref):
    kind, name = ref.split(":")
    path = PHOTOS / f"{name}.jpg" if kind == "photo" else RAW / f"{name}_{picks()[name]}.webp"
    im = Image.open(path).convert("RGB")
    im.thumbnail((1024, 1024))
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=92)  # re-encoding drops all metadata
    return {"inlineData": {"mimeType": "image/jpeg", "data": base64.b64encode(buf.getvalue()).decode()}}


def generate(name, n, cap):
    global in_flight
    out = RAW / f"{name}_{n}.webp"
    if out.exists() or stop.is_set():
        return
    with lock:
        if spent() + (in_flight + 1) * RESERVE_EUR > cap:
            print(f"budget: skipping {name}_{n}")
            return
        in_flight += 1
    entry = {"image": out.name, "model": CFG["model"], "eur": 0.0}
    try:
        item = CFG["items"][name]
        text = [CFG["style"]]
        if item["kind"] in ("sprite", "bella"):
            text.append(CFG["sprite"])
        if item["kind"] == "bella":
            text.append(CFG["bella"])
        body = {
            "contents": [{"role": "user", "parts": [ref_part(r) for r in item["refs"]] + [{"text": "\n\n".join(text + [item["prompt"]])}]}],
            "generationConfig": {"responseModalities": ["IMAGE"], "imageConfig": {"aspectRatio": item["aspect"], "imageSize": "2K"}},
        }
        req = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{CFG['model']}:generateContent",
            json.dumps(body).encode(),
            {"Content-Type": "application/json", "x-goog-api-key": os.environ.get("GEMINI_API_KEY", "injected-by-proxy")},
        )
        reply = json.load(urllib.request.urlopen(req, timeout=300))
        entry.update(eur=cost(reply.get("usageMetadata", {})), usage=reply.get("usageMetadata"))
        parts = [p for c in reply.get("candidates", []) for p in c.get("content", {}).get("parts", [])]
        data = [p["inlineData"]["data"] for p in parts if "inlineData" in p and not p.get("thought")]
        if data:
            im = Image.open(io.BytesIO(base64.b64decode(data[-1]))).convert("RGB")
            im.save(out, quality=92)
            entry["size"] = im.size
        else:
            entry["error"] = "no image: " + str([c.get("finishReason") for c in reply.get("candidates", [])])
    except urllib.error.HTTPError as e:
        entry["error"] = f"HTTP {e.code}: {e.read().decode(errors='replace')[:600]}"
        stop.set()
    except Exception as e:
        entry["error"] = repr(e)
        stop.set()
    finally:
        with lock:
            in_flight -= 1
            with LEDGER.open("a") as f:
                f.write(json.dumps(entry) + "\n")
    print(entry["image"], f"EUR {entry['eur']:.4f}", entry.get("size", ""), entry.get("error", ""), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--items", nargs="+", choices=CFG["items"], default=[])
    ap.add_argument("--tries", type=int, default=1)
    ap.add_argument("--cap", type=float, default=12.00, help="total EUR across all runs")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--pick", nargs="+", default=[], metavar="ITEM=N")
    ap.add_argument("--status", action="store_true")
    a = ap.parse_args()
    if a.pick:
        PICKS.write_text(json.dumps({**picks(), **{k: int(v) for k, v in (p.split("=") for p in a.pick)}}, indent=2, sort_keys=True) + "\n")
    with ThreadPoolExecutor(a.jobs) as pool:
        list(pool.map(lambda t: generate(*t, a.cap), [(i, n) for i in a.items for n in range(1, a.tries + 1)]))
    entries = ledger()
    print(f"{sum('size' in e for e in entries)} images, estimated EUR {spent():.2f} of {a.cap:.2f}")
    sys.exit(1 if stop.is_set() else 0)


if __name__ == "__main__":
    main()
