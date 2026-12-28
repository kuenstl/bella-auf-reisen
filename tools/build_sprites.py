#!/usr/bin/env python3
"""Turn picked raw images into game assets: cut out the green background, crop, resize."""
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/images"
ITEMS = json.loads((ROOT / "tools/art_prompts.json").read_text())["items"]
PICKS = json.loads((ROOT / "art_raw/picks.json").read_text())
MAX_SIDE = 1000


def cut_out(im, keep_green=False):
    """`keep_green` is for pictures with leaves: only the bright background green counts, and only its edges are cleaned."""
    rgb = np.asarray(im, float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = g - np.maximum(r, b)
    a = 1 - np.clip((green - (90 if keep_green else 25)) / (125 if keep_green else 190), 0, 1)
    # Remove the green share from half-transparent edge pixels.
    key = np.array([0, 255, 0])
    col = (rgb - (1 - a[..., None]) * key) / np.maximum(a[..., None], 0.05)
    col = np.clip(col, 0, 255)
    edge = green > 0
    if keep_green:
        background = Image.fromarray((green > 150).astype("uint8") * 255)
        edge &= np.asarray(background.filter(ImageFilter.MaxFilter(9))) > 0
    col[..., 1] = np.where(edge, np.minimum(col[..., 1], np.maximum(col[..., 0], col[..., 2])), col[..., 1])
    a[a < 0.04] = 0
    out = Image.fromarray(np.dstack([col, a * 255]).round().astype("uint8"), "RGBA")
    return out.crop(out.getchannel("A").point(lambda v: 255 * (v > 12)).getbbox())


def extend_sky(im):
    """Stretch the top rows of sky so the 16:9 scene fills the 16:10 tablet screen."""
    extra = im.width * 10 // 16 - im.height
    out = Image.new("RGB", (im.width, im.height + extra))
    out.paste(im, (0, extra))
    out.paste(im.crop((0, 0, im.width, 100)).resize((im.width, extra + 100), Image.BICUBIC), (0, 0))
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, n in PICKS.items():
        if ITEMS[name].get("reference_only"):
            continue
        im = Image.open(ROOT / f"art_raw/{name}_{n}.webp").convert("RGB")
        if ITEMS[name]["kind"] == "scene":
            extend_sky(im).resize((2304, 1440), Image.LANCZOS).save(OUT / f"{name}.webp", quality=90)
        elif ITEMS[name]["kind"] == "backdrop":
            extend_sky(im).resize((1920, 1200)).save(OUT / f"{name}.webp", quality=85)
        else:
            sprite = cut_out(im, ITEMS[name].get("keep_green", False))
            sprite.thumbnail((MAX_SIDE, MAX_SIDE), Image.LANCZOS)
            sprite.save(OUT / f"{name}.webp", quality=92)


if __name__ == "__main__":
    main()
