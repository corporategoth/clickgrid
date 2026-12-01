#!/usr/bin/env python3
"""Draws ClickGrid's header icons: original artwork, written as uncompressed 32-bit TGA files."""
import pathlib
import struct

HERE = pathlib.Path(__file__).resolve().parent
SAMPLES = 4
LINE = (235, 235, 235, 255)
BODY = (40, 40, 40, 230)
HOT = (255, 200, 40, 255)
CLEAR = (0, 0, 0, 0)


def rounded(x, y, left, top, right, bottom, radius):
    if not (left <= x <= right and top <= y <= bottom):
        return False
    cx = min(max(x, left + radius), right - radius)
    cy = min(max(y, top + radius), bottom - radius)
    return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2


def write(name, width, height, shade):
    pixels = bytearray()
    for py in range(height):
        for px in range(width):
            total = [0, 0, 0, 0]
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    r, g, b, a = shade(px + (sx + 0.5) / SAMPLES, py + (sy + 0.5) / SAMPLES)
                    for i, v in enumerate((r * a, g * a, b * a, a)):
                        total[i] += v
            alpha = total[3]
            r, g, b = (round(total[i] / alpha) if alpha else 0 for i in range(3))
            pixels += bytes((b, g, r, round(alpha / SAMPLES ** 2)))
    # type 2 (true color), 32 bits, top-left origin with 8 alpha bits
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    (HERE / name).write_bytes(header + pixels)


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


if __name__ == "__main__":
    for kind in ("left", "right", "middle", "side", "wheelup", "wheeldown"):
        write(f"mouse-{kind}.tga", 32, 32, mouse(kind))
    write("keycap.tga", 64, 32, keycap)
