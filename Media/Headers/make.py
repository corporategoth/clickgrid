#!/usr/bin/env python3
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

"""Draws ClickGrid's header icons: original artwork, written as uncompressed 32-bit TGA files."""
import math
import pathlib
import struct
import sys

HERE = pathlib.Path(__file__).resolve().parent
# Another folder may be named, which is how tools/check proves the committed images are what this draws.
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE
SAMPLES = 4
# The shapes say which part each point belongs to. Each part is its own white mask, tinted in game.
LINE = "line"
BODY = "fill"
HOT = "hot"
CLEAR = None


def rounded(x, y, left, top, right, bottom, radius):
    if not (left <= x <= right and top <= y <= bottom):
        return False
    cx = min(max(x, left + radius), right - radius)
    cy = min(max(y, top + radius), bottom - radius)
    return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2


def write(name, width, height, shade, part):
    pixels = bytearray()
    for py in range(height):
        for px in range(width):
            covered = sum(shade(px + (sx + 0.5) / SAMPLES, py + (sy + 0.5) / SAMPLES) == part
                          for sy in range(SAMPLES) for sx in range(SAMPLES))
            pixels += bytes((255, 255, 255, round(covered * 255 / SAMPLES ** 2)))
    # type 2 (true color), 32 bits, top-left origin with 8 alpha bits
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    (OUT / name).write_bytes(header + pixels)


def mouse(highlight):
    def shade(x, y):
        if not rounded(x, y, 6, 2, 26, 30, 10):
            if highlight == "side" and rounded(x, y, 2, 13, 7, 21, 2):
                return HOT
            return CLEAR
        wheel = rounded(x, y, 13.5, 5, 18.5, 13, 2.5)
        if wheel:
            if highlight in ("middle", "wheelup", "wheeldown"):
                if highlight == "wheelup" and y > 5 + abs(x - 16) * 1.6 + 3:
                    return BODY
                if highlight == "wheeldown" and y < 13 - abs(x - 16) * 1.6 - 3:
                    return BODY
                return HOT
            return LINE
        if not rounded(x, y, 7.5, 3.5, 24.5, 28.5, 8.5):
            return LINE
        if y < 15:
            if highlight == "left" and x < 15:
                return HOT
            if highlight == "right" and x > 17:
                return HOT
            if abs(x - 16) < 0.7:
                return LINE
        if abs(y - 15.5) < 0.7:
            return LINE
        return BODY
    return shade


def keycap(x, y):
    if not rounded(x, y, 1, 2, 63, 30, 6):
        return CLEAR
    if not rounded(x, y, 2.5, 3.5, 61.5, 28.5, 5):
        return LINE
    return BODY


def gear(x, y):
    dx, dy = x - 16, y - 16
    radius = math.hypot(dx, dy)
    outer = 14.5 if math.cos(8 * math.atan2(dy, dx)) > 0.15 else 11
    return "gear" if 4.5 <= radius <= outer else CLEAR


if __name__ == "__main__":
    write("gear.tga", 32, 32, gear, "gear")
    for kind in ("left", "right", "middle", "side", "wheelup", "wheeldown"):
        for part in (BODY, LINE, HOT):
            write(f"mouse-{kind}-{part}.tga", 32, 32, mouse(kind), part)
    for part in (BODY, LINE):
        write(f"keycap-{part}.tga", 64, 32, keycap, part)
