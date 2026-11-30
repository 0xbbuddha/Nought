#!/usr/bin/env python3
"""Print a PipeWire parametric-equalizer filter file from band gains.

    scripts/eq-file.py 0 0 0 3 2 0 -2 -1 0 0

Ten gains in dB, one per ISO band (31..16000 Hz), printed in the
AutoEQ/Squiglink text format libpipewire-module-parametric-equalizer
reads - see its own man page, "equalizer.filepath". Prints rather than
writes the file itself, the same split Hub.py's fanconf command and
Fans.qml use: this only ever builds text, so only this can refuse
(wrong argument count, not a number) - the file write that follows is
a plain shell redirect that cannot fail that way.

The preamp line takes back whatever the loudest boosted band adds, so
turning every band up together cannot clip the output the way summing
N boosted bands otherwise would.
"""
import sys

BANDS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
Q = 1.41


def build(gains: list[float]) -> str:
    if len(gains) != len(BANDS):
        raise ValueError(f"need {len(BANDS)} gains, got {len(gains)}")
    preamp = -max(0.0, max(gains))
    if preamp == 0:
        preamp = 0.0  # -0.0 prints as "-0.0", not what a flat EQ should show
    lines = [f"Preamp: {preamp:.1f} dB"]
    for i, (freq, gain) in enumerate(zip(BANDS, gains), start=1):
        lines.append(f"Filter {i}: ON PK Fc {freq} Hz Gain {gain:.1f} dB Q {Q:.2f}")
    return "\n".join(lines) + "\n"


def main():
    if len(sys.argv) != 1 + len(BANDS):
        sys.exit(f"usage: eq-file.py <{len(BANDS)} gains in dB>")
    try:
        gains = [float(g) for g in sys.argv[1:]]
    except ValueError:
        sys.exit("gains must be numbers")
    sys.stdout.write(build(gains))


if __name__ == "__main__":
    main()
