#!/usr/bin/env python3
# Copyright (C) 2026 drdpj
# This program is free software: you can redistribute it and/or modify it
# under the terms of the GNU General Public License as published by the Free
# Software Foundation, either version 3 of the License, or (at your option)
# any later version. See LICENSE.
"""Generate Notulous graphics as raw MODE 2 bytes.

Terrain tiles: 16 px (8 bytes) wide, 20 lines tall. Tile index = slope shape
(bit3=N, bit2=E, bit1=S, bit0=W corner raised one level above the cell's base);
index 16 is flat water. Sprite line 0 is 4 lines above the north corner at base
height, so a raised corner is at the sprite's top.

Logical colours: 0 = transparent (black), 8 = opaque black, others as usual.
"""
import sys

TW, TH = 16, 20      # tile size in MODE 2 pixels / lines
HALF_W, HALF_H = 8, 8
STEP = 4             # lines per height level

BLACK, RED, GREEN, YELLOW, BLUE, MAGENTA, CYAN, WHITE, OBLACK = 0, 1, 2, 3, 4, 5, 6, 7, 8


def mode2_byte(left, right):
    b = 0
    for bit in range(4):
        if left & (1 << bit):
            b |= 1 << (bit * 2 + 1)
        if right & (1 << bit):
            b |= 1 << (bit * 2)
    return b


def pack(pixels, w, h):
    out = bytearray()
    for y in range(h):
        for bx in range(w // 2):
            out.append(mode2_byte(pixels[y][bx * 2], pixels[y][bx * 2 + 1]))
    return out


def in_tri(p, a, b, c, eps=0.01):
    def s(p1, p2, p3):
        return (p1[0] - p3[0]) * (p2[1] - p3[1]) - (p2[0] - p3[0]) * (p1[1] - p3[1])
    d1, d2, d3 = s(p, a, b), s(p, b, c), s(p, c, a)
    neg = d1 < -eps or d2 < -eps or d3 < -eps
    pos = d1 > eps or d2 > eps or d3 > eps
    return not (neg and pos)


def shade_colour(level, px, y):
    """level: 2 bright, 1 lit, 0 flat, -1 shaded, -2 dark."""
    chk = (px + y) & 1
    quad = (px + 2 * y) % 4 == 0
    if level >= 2:
        return YELLOW if chk else GREEN
    if level == 1:
        return YELLOW if quad else GREEN
    if level == 0:
        return GREEN
    if level == -1:
        return OBLACK if quad else GREEN
    return OBLACK if chk else GREEN


def tri_level(w0, w1, w2):
    # world points (x, y, z); light from screen top-left = from -x, a bit -y, above
    ux, uy, uz = (w1[i] - w0[i] for i in range(3))
    vx, vy, vz = (w2[i] - w0[i] for i in range(3))
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    if nz < 0:
        nx, ny, nz = -nx, -ny, -nz
    if nx == 0 and ny == 0:
        return 0
    lx, ly, lz = -1.0, -0.3, 1.4
    mag = (nx * nx + ny * ny + nz * nz) ** 0.5
    d = (nx * lx + ny * ly + nz * lz) / mag
    flat = lz
    if d > flat + 0.3:
        return 2
    if d > flat:
        return 1
    if d > flat - 0.6:
        return -1
    return -2


def terrain_tile(shape):
    hn, he, hs, hw = (shape >> 3) & 1, (shape >> 2) & 1, (shape >> 1) & 1, shape & 1
    # screen corners (x px, y line) within sprite
    N = (HALF_W, STEP - STEP * hn)
    E = (TW, STEP + HALF_H - STEP * he)
    S = (HALF_W, STEP + 2 * HALF_H - STEP * hs)
    W = (0, STEP + HALF_H - STEP * hw)
    wN, wE, wS, wW = (0, 0, hn), (1, 0, he), (1, 1, hs), (0, 1, hw)
    # choose the diagonal: split N-S when N and S share a height, else E-W
    if hn == hs:
        tris = [((N, E, S), (wN, wE, wS)), ((N, S, W), (wN, wS, wW))]
    else:
        tris = [((N, E, W), (wN, wE, wW)), ((E, S, W), (wE, wS, wW))]
    levels = [tri_level(*w) for _, w in tris]
    pix = [[BLACK] * TW for _ in range(TH)]
    for y in range(TH):
        for x in range(TW):
            p = (x + 0.5, y + 0.5)
            for (scr, _), lev in zip(tris, levels):
                if in_tri(p, *scr):
                    pix[y][x] = shade_colour(lev, x, y)
                    break
    # flat tiles get a faint edge on their upper sides so flat land reads as a grid
    if shape == 0:
        for y in range(TH):
            for x in range(TW):
                if pix[y][x] != BLACK and (y == 0 or pix[y - 1][x] == BLACK) and (x + y) % 2 == 0:
                    pix[y][x] = YELLOW
    return pix


def water_tile():
    pix = [[BLACK] * TW for _ in range(TH)]
    N, E, S, W = (8, 4), (16, 12), (8, 20), (0, 12)
    for y in range(TH):
        for x in range(TW):
            p = (x + 0.5, y + 0.5)
            if in_tri(p, N, E, S) or in_tri(p, N, S, W):
                pix[y][x] = CYAN if (x * 3 + y * 5) % 11 == 0 else BLUE
    return pix


def cursor_sprite():
    # 4 px x 4 lines: small white ring marking the selected map point
    rows = [
        ".WW.",
        "WKKW",
        "WKKW",
        ".WW.",
    ]
    cmap = {".": BLACK, "W": WHITE, "K": OBLACK}
    return [[cmap[c] for c in r] for r in rows]


# (first line, count) of a run within a 4-line quarter column -> run code k
RUNS = [(0, 1), (0, 2), (0, 3), (0, 4), (1, 1), (1, 2), (1, 3), (2, 1), (2, 2), (3, 1)]


def screen_layout_and_runs(pix):
    """Lay a 16x20 tile out like the screen (64-byte character rows, column
    stride 8, line stride 1). For each 4-line quarter and byte column give
    the run of non-empty bytes as 2*k (k indexes RUNS from 1), 0 if empty."""
    # widen half-filled edge bytes to whole bytes: edges step by 2 pixels
    # but tiles can be copied without masking
    pix = [row[:] for row in pix]
    for row in pix:
        for bx in range(0, TW, 2):
            if row[bx] == BLACK and row[bx + 1] != BLACK:
                row[bx] = row[bx + 1]
            elif row[bx + 1] == BLACK and row[bx] != BLACK:
                row[bx + 1] = row[bx]
    rows = pack(pix, TW, TH)
    lay = bytearray(3 * 64)
    for t in range(TH):
        for c in range(8):
            lay[(t >> 3) * 64 + c * 8 + (t & 7)] = rows[t * 8 + c]
    runs = bytearray()
    for q in range(5):
        for c in range(8):
            used = [j for j in range(4) if rows[(4 * q + j) * 8 + c]]
            if not used:
                runs.append(0)
                continue
            j0, n = used[0], used[-1] - used[0] + 1
            assert len(used) == n, f"gap in quarter {q} column {c}"
            runs.append(2 * (RUNS.index((j0, n)) + 1))
    return lay, runs


CMAP = {".": BLACK, "R": RED, "G": GREEN, "Y": YELLOW, "B": BLUE,
        "M": MAGENTA, "C": CYAN, "W": WHITE, "K": OBLACK}


def art(rows):
    w = len(rows[0])
    assert all(len(r) == w for r in rows), rows
    return pack([[CMAP[c] for c in r] for r in rows], w, len(rows))


# "T" is the team colour: blue for the player, red for the rival
WALKER = [
    ".YY.",
    ".YY.",
    "TTTT",
    "TTTT",
    ".TT.",
    ".TT.",
    ".KK.",
    ".K.K",
]

HUT = [
    "...TT...",
    "..TTTT..",
    ".TTTTTT.",
    "TTTTTTTT",
    ".WWWWWW.",
    ".WWKKWW.",
    ".WWKKWW.",
]

HOUSE = [
    "....TT..",
    "...TTTT.",
    "..TTTTTT",
    ".TTTTTTT",
    "TTTTTTTT",
    "WWWWWWWW",
    "WKWWWWKW",
    "WWWWWWWW",
    "WWWKKWWW",
    "WWWKKWWW",
]

HALL = [
    "...WTT..",
    "...WTTT.",
    "...W....",
    "W.WWW.W.",
    "WWWWWWWW",
    "WKWWWWKW",
    "WWWWWWWW",
    "WKWWWWKW",
    "WWWWWWWW",
    "WWWKKWWW",
    "WWWKKWWW",
    "WWWKKWWW",
]

BANANA_TREE = [
    "KGK..KGK",
    "GKKGGKKG",
    "KGKKKKGK",
    ".KKYYKK.",
    ".YYYYYY.",
    "..YYYY..",
    "...RR...",
    "...RR...",
    "...RR...",
    "...RR...",
    "..RRRR..",
    ".TTTTTT.",
]

# in order of cost, as the game's pjump table
POWER_ICONS = [
    ["Y...", ".Y..", "YY..", ".YY.", "..Y.", ".YY.", "Y..."],   # quake: a crack
    ["..Y.", ".YY.", "YYY.", "Y.Y.", "Y..Y", "....", "...."],   # banana skin
    ["R.R.", ".R..", "RRR.", ".R..", "RRR.", "R.R.", "...."],   # termite
    ["..C.", ".CC.", ".CC.", "CCCC", "CCCC", ".CC.", "...."],   # monsoon drop
    [".MM.", "MWWM", ".MM.", "MMMM", "M..M", "M..M", "...."],   # gorilla
    ["Y.R.", ".R..", ".M..", "MMM.", "MMMM", "MMMM", "...."],   # volcano
    [".G..", "YYY.", "YYYY", "RRRR", ".RR.", "....", "...."],   # harvest
    [".KK.", "KWWK", "WKKW", "WKKW", "KWWK", ".KK.", "...."],   # eclipse
]

# a gorilla: black fur, team-coloured face and chest; 6 pixels wide
GORILLA = [
    "..KK..",
    ".KTTK.",
    "..KK..",
    "KKKKKK",
    "KKTTKK",
    "K.KK.K",
    "K.KK.K",
    ".KKKK.",
    ".K..K.",
]

PEELS = [
    "..Y.....",
    ".YYY.Y..",
    "Y.Y.YYY.",
]

NANA_ICON = [          # a banana
    "..K.",
    "..Y.",
    "..YY",
    "..YY",
    ".YYY",
    "YYY.",
    ".Y..",
]

POP_ICON = [
    ".Y..",
    "TTT.",
    ".T..",
    ".T..",
    "K.K.",
    "....",
    "....",
]

DIGITS = {
    "0": ["WWW", "W.W", "W.W", "W.W", "WWW"],
    "1": [".W.", "WW.", ".W.", ".W.", "WWW"],
    "2": ["WWW", "..W", "WWW", "W..", "WWW"],
    "3": ["WWW", "..W", "WWW", "..W", "WWW"],
    "4": ["W.W", "W.W", "WWW", "..W", "..W"],
    "5": ["WWW", "W..", "WWW", "..W", "WWW"],
    "6": ["WWW", "W..", "WWW", "W.W", "WWW"],
    "7": ["WWW", "..W", ".W.", ".W.", ".W."],
    "8": ["WWW", "W.W", "WWW", "W.W", "WWW"],
    "9": ["WWW", "W.W", "WWW", "..W", "WWW"],
}


LETTERS = {
    "A": [".W.", "W.W", "WWW", "W.W", "W.W"],
    "C": ["WWW", "W..", "W..", "W..", "WWW"],
    "D": ["WW.", "W.W", "W.W", "W.W", "WW."],
    "E": ["WWW", "W..", "WW.", "W..", "WWW"],
    "F": ["WWW", "W..", "WW.", "W..", "W.."],
    "I": ["WWW", ".W.", ".W.", ".W.", "WWW"],
    "O": ["WWW", "W.W", "W.W", "W.W", "WWW"],
    "P": ["WWW", "W.W", "WWW", "W..", "W.."],
    "R": ["WW.", "W.W", "WW.", "W.W", "W.W"],
    "S": ["WWW", "W..", "WWW", "..W", "WWW"],
    "T": ["WWW", ".W.", ".W.", ".W.", ".W."],
    "V": ["W.W", "W.W", "W.W", "W.W", ".W."],
    "Y": ["W.W", "W.W", ".W.", ".W.", ".W."],
    " ": ["...", "...", "...", "...", "..."],
}
FONT_CHARS = "0123456789" + "".join(LETTERS)    # glyph order


def font():
    """4 px x 7 line glyphs: digits, then LETTERS in FONT_CHARS order."""
    out = bytearray()
    for ch in FONT_CHARS:
        g = DIGITS.get(ch) or LETTERS[ch]
        rows = [g[i] + "." for i in (0, 1, 1, 2, 3, 3, 4)]
        out += art(rows)
    return out


def dim(rows):
    """A checkerboard of the icon's pixels: the 'can't afford it' look."""
    return ["".join(c if (x + y) % 2 == 0 else "." for x, c in enumerate(r))
            for y, r in enumerate(rows)]


def team(rows, colour):
    return [r.replace("T", colour) for r in rows]


def main():
    out_dir = sys.argv[1]
    tiles, runs = bytearray(), bytearray()
    for pix in [terrain_tile(shape) for shape in range(16)] + [water_tile()]:
        lay, r = screen_layout_and_runs(pix)
        tiles += lay
        runs += r
    files = {
        "tiles": tiles, "runs": runs,
        "cursor": pack(cursor_sprite(), 4, 4),
        "font": font(),
        "icon_nana": art(NANA_ICON),
        "powers": b"".join(art(i) for i in POWER_ICONS),
        "powers_dim": b"".join(art(dim(i)) for i in POWER_ICONS),
        "peels": art(PEELS),
    }
    for side, col in (("p", "B"), ("r", "R")):
        for name, rows in (("walker", WALKER), ("hut", HUT), ("house", HOUSE),
                           ("hall", HALL), ("icon_pop", POP_ICON),
                           ("tree", BANANA_TREE), ("gorilla", GORILLA)):
            files[f"{name}_{side}"] = art(team(rows, col))
    open(f"{out_dir}/font.inc", "w").write(
        "".join(f"MAPCHAR '{c}', {i}\n" for i, c in enumerate(FONT_CHARS)))
    open(f"{out_dir}/font_reset.inc", "w").write(
        "".join(f"MAPCHAR '{c}', {ord(c)}\n" for c in FONT_CHARS))
    for name, data in files.items():
        open(f"{out_dir}/{name}.bin", "wb").write(data)


if __name__ == "__main__":
    main()
