#!/usr/bin/env python3
"""Generates the texture of the "reset layout" button of the mod:

    gamedata/textures/ui/ui_manual_inv_layout.dds

Tetris pieces drawn in the style of the sorting tab buttons of the game
(ui_actor_menu.dds): a 72x58 cell per state, a black silhouette when idle and
a white one with a glow when pressed. Three cells in a row:

    x =   0  ui_mil_btn_reset_e   idle
    x =  72  ui_mil_btn_reset_t   pressed
    x = 144  ui_mil_btn_reset_h   under the cursor

The cells are described in gamedata/configs/ui/textures_descr/ui_manual_inv_layout.xml.
The file is an uncompressed 32-bit BGRA DDS without mipmaps, the same format as
the game's own UI atlas. Standard library only:  python3 tools/gen_reset_icon.py
"""
import os
import struct

W, H = 256, 128          # texture
CW, CH = 72, 58          # one cell
SS = 4                   # supersampling per axis
CX, CY = CW / 2, CH / 2
# Two tetris pieces made of separate blocks: a T on top of an L
SHAPE = (
    "XXX",
    ".X.",
    "X..",
    "XXX",
)
BLOCK, PITCH = 7.6, 9.0  # block size and distance between blocks, px
X0 = CX - (len(SHAPE[0]) * PITCH - (PITCH - BLOCK)) / 2
Y0 = CY - (len(SHAPE) * PITCH - (PITCH - BLOCK)) / 2


def inside(x, y):
    col, row = int((x - X0) // PITCH), int((y - Y0) // PITCH)
    if x < X0 or y < Y0 or row >= len(SHAPE) or col >= len(SHAPE[0]) or SHAPE[row][col] != "X":
        return False
    return (x - X0) - col * PITCH <= BLOCK and (y - Y0) - row * PITCH <= BLOCK


def coverage():
    cov = [[0.0] * CW for _ in range(CH)]
    for y in range(CH):
        for x in range(CW):
            n = 0
            for sy in range(SS):
                for sx in range(SS):
                    if inside(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS):
                        n += 1
            cov[y][x] = n / (SS * SS)
    return cov


def blur(m, radius):
    def one_pass(src, horizontal):
        out = [[0.0] * CW for _ in range(CH)]
        for y in range(CH):
            for x in range(CW):
                s, n = 0.0, 0
                for k in range(-radius, radius + 1):
                    xx, yy = (x + k, y) if horizontal else (x, y + k)
                    if 0 <= xx < CW and 0 <= yy < CH:
                        s += src[yy][xx]
                        n += 1
                out[y][x] = s / n
        return out
    return one_pass(one_pass(m, True), False)


def main():
    cov = coverage()
    glow = blur(blur(cov, 3), 2)
    px = bytearray(W * H * 4)  # BGRA, transparent

    def put(cell, x, y, rgb, alpha):
        i = ((y * W) + cell * CW + x) * 4
        a = max(0, min(255, int(alpha * 255 + 0.5)))
        px[i], px[i + 1], px[i + 2], px[i + 3] = rgb[2], rgb[1], rgb[0], a

    for y in range(CH):
        for x in range(CW):
            c = cov[y][x]
            put(0, x, y, (0, 0, 0), c)                                  # idle
            put(1, x, y, (255, 255, 255), max(c, min(1.0, glow[y][x] * 1.5)))  # pressed
            put(2, x, y, (255, 255, 255), max(c * 0.8, glow[y][x] * 0.5))      # hover

    pixel_format = struct.pack("<II4sIIIII", 32, 0x41, b"\0\0\0\0", 32,
                               0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    header = (b"DDS " + struct.pack("<IIIIIII", 124, 0x0000100F, H, W, W * 4, 0, 1) + b"\0" * 44
              + pixel_format + struct.pack("<IIIII", 0x1000, 0, 0, 0, 0))
    assert len(header) == 128

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "gamedata", "textures", "ui", "ui_manual_inv_layout.dds")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "wb") as f:
        f.write(header)
        f.write(px)
    print(os.path.relpath(out, root), len(header) + len(px), "bytes")


if __name__ == "__main__":
    main()
