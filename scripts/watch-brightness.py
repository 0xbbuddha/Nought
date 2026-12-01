#!/usr/bin/env python3
"""Emit `kind,device,current,max` whenever a sysfs light changes.

Two families:
  backlight  laptop panel (/sys/class/backlight)
  kbd        keyboard backlight (*kbd_backlight* under /sys/class/leds)

inotify does not work on /sys, and this used to re-read every file 20
times a second: 15 % of a core on its own, all day. Not for the reading
loop itself but for what one read costs - a Dell keyboard backlight
answers through the firmware, about 5 ms a read.

Now it waits instead. The kernel notifies a panel's `actual_brightness`
on every change, keys and sysfs writes alike (backlight_generate_event
-> sysfs_notify), and a keyboard backlight's `brightness_hw_changed` on
every key press; poll() sleeps on both. The expensive keyboard read only
happens when told to, or once every few seconds for a change the shell
itself wrote. Devices are re-scanned at that pace too.
"""
from __future__ import annotations

import os
import select
import sys
import time
from pathlib import Path

BL = Path("/sys/class/backlight")
LEDS = Path("/sys/class/leds")
TICK_MS = 1000       # the panel, re-read now and then regardless (it is cheap)
RESCAN_S = 5.0       # devices, and the keyboard's own read


def scan() -> list[tuple[str, Path]]:
    out: list[tuple[str, Path]] = []
    try:
        out.extend(("backlight", p) for p in sorted(BL.iterdir()) if p.is_dir())
    except OSError:
        pass
    try:
        out.extend(("kbd", p) for p in sorted(LEDS.iterdir())
                   if p.is_dir() and "kbd_backlight" in p.name)
    except OSError:
        pass
    return out


def read_at(fd: int) -> str:
    # pread from 0: also what re-arms a sysfs attribute for the next poll().
    return os.pread(fd, 64, 0).decode().strip()


class Dev:
    def __init__(self, kind: str, path: Path):
        self.kind, self.name = kind, path.name
        self.fd = os.open(path / "brightness", os.O_RDONLY)
        self.max = (path / "max_brightness").read_text().strip()
        # The attribute the kernel notifies.
        self.watch = None
        attr = "actual_brightness" if kind == "backlight" else "brightness_hw_changed"
        try:
            self.watch = os.open(path / attr, os.O_RDONLY)
            read_at(self.watch)
        except OSError:
            self.watch = None
        # A panel is cheap to read every time; a keyboard only when due.
        self.cheap = kind == "backlight"
        self.due = True
        self.last = None

    def close(self) -> None:
        for fd in (self.fd, self.watch):
            if fd is not None:
                os.close(fd)


def main() -> None:
    devs: dict[tuple[str, str], Dev] = {}
    by_fd: dict[int, Dev] = {}
    poller = select.poll()
    rescan_at = 0.0
    while True:
        now = time.monotonic()
        if now >= rescan_at:
            rescan_at = now + RESCAN_S
            for d in devs.values():
                d.due = True
            seen = scan()
            keys = {(k, p.name) for k, p in seen}
            for key in list(devs):
                if key not in keys:
                    d = devs.pop(key)
                    if d.watch is not None:
                        poller.unregister(d.watch)
                        by_fd.pop(d.watch, None)
                    d.close()
            for kind, path in seen:
                if (kind, path.name) in devs:
                    continue
                try:
                    d = Dev(kind, path)
                except OSError:
                    continue
                devs[(kind, path.name)] = d
                if d.watch is not None:
                    poller.register(d.watch, select.POLLPRI | select.POLLERR)
                    by_fd[d.watch] = d

        for d in devs.values():
            if not (d.cheap or d.due):
                continue
            d.due = False
            try:
                cur = read_at(d.fd)
            except OSError:
                continue
            if cur != d.last:
                d.last = cur
                sys.stdout.write(f"{d.kind},{d.name},{cur},{d.max}\n")
                sys.stdout.flush()

        for fd, _ in poller.poll(TICK_MS):
            try:
                read_at(fd)           # re-arm
            except OSError:
                pass
            if fd in by_fd:
                by_fd[fd].due = True


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
