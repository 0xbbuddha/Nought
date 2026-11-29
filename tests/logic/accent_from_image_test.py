#!/usr/bin/env python3
"""Logic tests for scripts/accent-from-image.py: picks a vibrant,
frequent colour over a merely common one, and never crashes on a bad
path or a flat image.

    tests/logic/accent_from_image_test.py
"""
import importlib.util
import sys
import tempfile
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
SCRIPT = HERE.parent.parent / "scripts" / "accent-from-image.py"
spec = importlib.util.spec_from_file_location("accent_from_image", SCRIPT)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

fails = []


def check(what: str, cond: bool) -> None:
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)


def hex_to_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def close(a, b, tol=12):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


with tempfile.TemporaryDirectory() as d:
    # A flat, saturated colour: nothing to weigh against it.
    solid = Path(d, "solid.png")
    Image.new("RGB", (64, 64), (217, 25, 33)).save(solid)
    check("a solid colour comes back close to itself",
          close(hex_to_rgb(mod.pick(str(solid))), (217, 25, 33)))

    # Mostly near-black, a small vibrant patch - the patch should win
    # even though it is a small minority of the pixels.
    mostly_dark = Path(d, "dark.png")
    img = Image.new("RGB", (64, 64), (8, 8, 10))
    for x in range(48, 64):
        for y in range(48, 64):
            img.putpixel((x, y), (30, 140, 230))
    img.save(mostly_dark)
    check("a vibrant minority patch beats the dark majority",
          close(hex_to_rgb(mod.pick(str(mostly_dark))), (30, 140, 230), tol=20))

    # Pure grey: no saturated colour exists anywhere, so the function
    # must fall through to something rather than raise.
    grey = Path(d, "grey.png")
    Image.new("RGB", (64, 64), (128, 128, 128)).save(grey)
    got = mod.pick(str(grey))
    check("a flat grey image still returns a hex colour, not a crash",
          isinstance(got, str) and len(got) == 7 and got.startswith("#"))

    # A path that is not an image at all.
    missing = Path(d, "nope.png")
    check("a missing file falls back instead of raising",
          mod.pick(str(missing)) == mod.FALLBACK)

for f in fails:
    print("  - " + f)
print("PASS" if not fails else "FAIL")
sys.exit(1 if fails else 0)
