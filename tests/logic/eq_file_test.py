#!/usr/bin/env python3
"""Logic tests for scripts/eq-file.py: the AutoEQ text format and the
preamp headroom.

    tests/logic/eq_file_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "scripts"))
import importlib.util
spec = importlib.util.spec_from_file_location("eq_file", HERE.parent.parent / "scripts" / "eq-file.py")
eq_file = importlib.util.module_from_spec(spec)
spec.loader.exec_module(eq_file)

fails = []


def check(what: str, cond: bool) -> None:
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)

flat = eq_file.build([0] * 10)
check("flat: no preamp cut needed", "Preamp: 0.0 dB" in flat)
check("flat: ten filters, one per band", flat.count("Filter ") == 10)
check("flat: the first band is 31 Hz", "Filter 1: ON PK Fc 31 Hz Gain 0.0 dB" in flat)
check("flat: the last band is 16000 Hz", "Filter 10: ON PK Fc 16000 Hz Gain 0.0 dB" in flat)

boosted = eq_file.build([0, 0, 0, 0, 0, 0, 0, 0, 6, 3])
check("boosted: preamp backs off by the loudest boost",
      "Preamp: -6.0 dB" in boosted)
check("boosted: the boosted band keeps its own gain",
      "Filter 9: ON PK Fc 8000 Hz Gain 6.0 dB" in boosted)

cut = eq_file.build([-3] * 10)
check("all cut: no preamp headroom needed either",
      "Preamp: 0.0 dB" in cut)

try:
    eq_file.build([0] * 9)
    check("wrong band count raises", False)
except ValueError:
    check("wrong band count raises", True)

for f in fails:
    print("  - " + f)
print("PASS" if not fails else "FAIL")
sys.exit(1 if fails else 0)
