#!/usr/bin/env python3
"""Turn picked raw images into game assets: cut out the green background, crop, resize.

Scenes are split into sky and foreground so that landmarks can stand behind the roofs.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/images"
ITEMS = json.loads((ROOT / "tools/art_prompts.json").read_text())["items"]
PICKS = json.loads((ROOT / "art_raw/picks.json").read_text())
MAX_SIDE = 1000


def cut_out(im):
    rgb = np.asarray(im, float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = g - np.maximum(r, b)
    a = 1 - np.clip((green - 25) / 190, 0, 1)
    # Remove the green share from half-transparent edge pixels.
    key = np.array([0, 255, 0])
    col = (rgb - (1 - a[..., None]) * key) / np.maximum(a[..., None], 0.05)
    col = np.clip(col, 0, 255)
    edge = green > 0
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


def split_scene(im):
    """Make sky and clouds transparent so landmarks can stand behind the roofs."""
    small = im.resize((im.width // 2, im.height // 2)).filter(ImageFilter.MedianFilter(5))
    rgb = np.asarray(small, int)
    r, b = rgb[..., 0], rgb[..., 2]
    sky = (b > r + 8) & (rgb.min(-1) > 110) | (rgb.min(-1) > 205) & (r - b < 16)
    sky[int(small.height * 0.46):] = False
    region = Image.fromarray(sky.astype("uint8") * 128).copy()  # fromarray is read-only
    ImageDraw.floodfill(region, (small.width // 2, 20), 255)
    assert region.getpixel((small.width // 2, 20)) == 255 and (np.asarray(region) == 255).mean() > 0.1, "no sky found"
    mask = region.point(lambda v: 255 * (v == 255))
    mask = mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(3)).resize(im.size).filter(ImageFilter.GaussianBlur(1))
    front = im.copy()
    front.putalpha(mask.point(lambda v: 255 - v))
    return front


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, n in PICKS.items():
        im = Image.open(ROOT / f"art_raw/{name}_{n}.webp").convert("RGB")
        if ITEMS[name]["kind"] == "scene":
            im = extend_sky(im)
            im.save(OUT / f"{name}.webp", quality=90)
            split_scene(im).save(OUT / f"{name}_front.webp", quality=90)
        elif ITEMS[name]["kind"] == "backdrop":
            extend_sky(im).resize((1920, 1200)).save(OUT / f"{name}.webp", quality=85)
        else:
            sprite = cut_out(im)
            sprite.thumbnail((MAX_SIDE, MAX_SIDE), Image.LANCZOS)
            sprite.save(OUT / f"{name}.webp", quality=92)


if __name__ == "__main__":
    main()
