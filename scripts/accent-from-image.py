#!/usr/bin/env python3
"""Pick an accent colour out of a wallpaper.

    scripts/accent-from-image.py path/to/wallpaper.png

Prints one hex colour ("#rrggbb") to stdout: the most vibrant colour
that actually shows up a meaningful number of times, not just the most
common one - a night photo is mostly near-black, and the average of a
busy picture is usually a muddy grey. Neither makes a good accent.

Quantizes down to a small palette first, so "vibrant and frequent" is
judged over a few dozen real buckets instead of thousands of
near-duplicate pixels.
"""
import argparse
import colorsys
import sys

from PIL import Image

FALLBACK = "#d71921"  # Nothing's own red - same fallback HyprAccent.qml uses.


def pick(path: str, thumb: int = 150, palette: int = 32) -> str:
    try:
        img = Image.open(path).convert("RGB")
    except Exception:
        return FALLBACK

    img.thumbnail((thumb, thumb))
    quantized = img.quantize(colors=palette, method=Image.MEDIANCUT).convert("RGB")
    buckets = quantized.getcolors(maxcolors=palette)
    if not buckets:
        return FALLBACK

    def score(count, rgb, min_sat):
        h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255)
        if s < min_sat or v < 0.15 or v > 0.95:
            return None
        return count * s * v

    for min_sat in (0.25, 0.05):
        scored = ((score(c, rgb, min_sat), rgb) for c, rgb in buckets)
        scored = [(s, rgb) for s, rgb in scored if s is not None]
        if scored:
            _, best = max(scored, key=lambda x: x[0])
            return "#%02x%02x%02x" % best

    # Nothing passed either pass (a pure black/white/grey image): just
    # the most common bucket, washed out or not.
    best = max(buckets, key=lambda c: c[0])[1]
    return "#%02x%02x%02x" % best


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("source")
    a = p.parse_args()
    print(pick(a.source))


if __name__ == "__main__":
    main()
