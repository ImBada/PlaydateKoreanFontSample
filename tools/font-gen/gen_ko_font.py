#!/usr/bin/env python3
"""
gen_ko_font.py — Playdate FNT font generator (Korean subset)

Generates a Playdate-compatible bitmap font (.fnt + table-WxH.png)
containing only the characters actually used in the game,
using a TTF font via Pillow.

Output format:
  {FONT_NAME}.fnt
  {FONT_NAME}-table-{W}-{H}.png

Usage:
  python3 gen_ko_font.py

Requirements:
  pip install pillow
"""

import os
import math
import sys
from pathlib import Path
from PIL import Image, ImageFont, ImageDraw

# ── Config ────────────────────────────────────────────────
FONT_PATH   = "/Users/bada/Library/Fonts/Galmuri11.ttf"
FONT_SIZE   = 12          # px (EM-box height)
FONT_NAME   = "Galmuri11"
OUT_DIR     = "/Users/bada/Projects/Playdate_Dial/source/fonts"
COLS        = 16          # glyphs per row in the table PNG
TRACKING    = 0           # FNT tracking value

# ── Load character list from chars.txt ───────────────────
# chars.txt는 extract_chars.py 로 자동 생성됩니다.
# 형식: 한 줄에 한 문자. '#' 로 시작하는 줄은 주석. 빈 줄 무시.
CHARS_FILE = Path(__file__).parent / "chars.txt"

if not CHARS_FILE.exists():
    print(f"ERROR: chars.txt not found ({CHARS_FILE})", file=sys.stderr)
    print("       먼저 extract_chars.py 를 실행하세요.", file=sys.stderr)
    sys.exit(1)

char_set: set[str] = set()
with CHARS_FILE.open(encoding="utf-8") as f:
    for line in f:
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            continue
        char_set.add(line[0])   # 첫 번째 문자만 (인라인 주석 허용)

# space가 없으면 추가 (FNT 필수)
char_set.add(" ")
all_chars = sorted(char_set, key=ord)

print(f"chars.txt 로드: {len(all_chars)}자 ('{CHARS_FILE.name}')")
print(f"  ASCII : {[c for c in all_chars if ord(c) <= 0x7E]}")
print(f"  한글  : {len([c for c in all_chars if ord(c) > 0x7E])}자")

# ── Load font ─────────────────────────────────────────────
font = ImageFont.truetype(FONT_PATH, size=FONT_SIZE)

# ── Measure all glyphs ────────────────────────────────────
# getbbox(char) → (left, top, right, bottom) relative to origin
# getlength(char) → advance width

glyph_data = {}

for ch in all_chars:
    if ch == ' ':
        adv = int(font.getlength(' '))
        glyph_data[ch] = {'advance': adv, 'bbox': None}
        continue

    bbox = font.getbbox(ch)   # (left, top, right, bottom) — relative to draw origin
    adv  = int(font.getlength(ch))
    glyph_data[ch] = {'advance': adv, 'bbox': bbox}

# ── Baseline-aligned cell metrics ────────────────────────
# getbbox() top/bottom are relative to the draw origin (ascender/baseline).
# Different chars have different bbox[1]: Korean ≈ 0, period ≈ 10 (near bottom).
# Using `draw_y = 1 - bbox[1]` pins every char's TOP PIXEL to y=1, which
# wrongly places small chars (period, etc.) at the cell top instead of baseline.
#
# Fix: use a single constant DRAW_Y for all glyphs so they share the same
# baseline, and size CELL_H from the actual max bottom extent.

visible = [(ch, d) for ch, d in glyph_data.items() if ch != ' ' and d['bbox']]
global_min_top    = min(d['bbox'][1] for _, d in visible)  # highest point (most negative)
global_max_bottom = max(d['bbox'][3] for _, d in visible)  # lowest  point (most positive)
global_max_width  = max(d['bbox'][2] - d['bbox'][0] for _, d in visible)

# Draw origin row inside each cell:
# - if any glyph reaches above the draw origin (min_top < 0), push down by that amount
# - always leave 1px of top padding
DRAW_Y = 1 + max(0, -global_min_top)

CELL_W = global_max_width + 2          # left + glyph + right padding
CELL_H = DRAW_Y + global_max_bottom + 1  # top pad + ascent + descent + bottom pad

print(f"Font extents: top={global_min_top} bottom={global_max_bottom}  "
      f"DRAW_Y={DRAW_Y}  cell: {CELL_W}×{CELL_H}px")

# ── Build glyph table PNG ──────────────────────────────────
num_chars = len(all_chars)
rows      = math.ceil(num_chars / COLS)
img_w     = COLS * CELL_W
img_h     = rows * CELL_H

table = Image.new("RGBA", (img_w, img_h), (0, 0, 0, 0))
draw  = ImageDraw.Draw(table)

for idx, ch in enumerate(all_chars):
    if ch == ' ':
        continue  # space cell stays blank

    data = glyph_data[ch]
    if data['bbox'] is None:
        continue

    col   = idx % COLS
    row   = idx // COLS
    cell_x = col * CELL_W
    cell_y = row * CELL_H

    # Render glyph into a temporary image to get exact pixels
    # We draw in black on transparent background
    tmp = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    tmp_draw = ImageDraw.Draw(tmp)

    bbox = data['bbox']
    # All glyphs share the same draw origin (DRAW_Y) so they sit on a
    # common baseline — period stays at the bottom, Korean stays full-height.
    draw_x = 1 - bbox[0]   # 1px left padding, neutralise horizontal offset
    draw_y = DRAW_Y         # constant baseline: no per-glyph vertical shift
    tmp_draw.text((draw_x, draw_y), ch, font=font, fill=(0, 0, 0, 255))

    # Paste into table
    table.paste(tmp, (cell_x, cell_y), tmp)

table_filename = f"{FONT_NAME}-table-{CELL_W}-{CELL_H}.png"
table_path     = os.path.join(OUT_DIR, table_filename)
table.save(table_path)
print(f"Saved table: {table_filename}  ({img_w}×{img_h}px, {rows} rows)")

# ── Write FNT metadata file ────────────────────────────────
fnt_path = os.path.join(OUT_DIR, f"{FONT_NAME}.fnt")

with open(fnt_path, "w", encoding="utf-8") as f:
    f.write(f"tracking={TRACKING}\n")
    for ch in all_chars:
        data  = glyph_data[ch]
        adv   = data['advance']
        if ch == ' ':
            f.write(f"space\t{adv}\n")
        else:
            f.write(f"{ch}\t{adv}\n")

print(f"Saved FNT:   {FONT_NAME}.fnt  ({num_chars} glyphs)")
print("Done.")
