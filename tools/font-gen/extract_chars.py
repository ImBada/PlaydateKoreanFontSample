#!/usr/bin/env python3
"""
extract_chars.py — Lua 소스에서 폰트에 필요한 문자를 자동 추출

source/ 디렉터리 아래 모든 .lua 파일의 문자열 리터럴을 스캔하여
한글(한글 음절/호환 자모) + 출력 가능한 ASCII 문자를 수집하고
chars.txt에 저장합니다.

Usage:
    python3 extract_chars.py
"""

import re
import sys
from pathlib import Path

# ── Paths ──────────────────────────────────────────────────
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parents[1]          # tools/font-gen → project root
SOURCE_DIR   = PROJECT_ROOT / "source"
CHARS_FILE   = SCRIPT_DIR / "chars.txt"

# ── Lua 문자열 리터럴 패턴 ─────────────────────────────────
# 큰따옴표, 작은따옴표, 긴 대괄호 [[ ]] 형식 지원
LUA_STRING_PATTERNS = [
    r'"((?:[^"\\]|\\.)*)"',       # "..."
    r"'((?:[^'\\]|\\.)*)'",       # '...'
    r'\[\[([^\]]*(?:\][^\]][^\]]*)*)\]\]',  # [[ ... ]]
]


def extract_strings(lua_path: Path) -> list[str]:
    """Lua 파일에서 문자열 리터럴 내용만 뽑아 반환."""
    text = lua_path.read_text(encoding="utf-8", errors="replace")
    results = []
    for pat in LUA_STRING_PATTERNS:
        results.extend(re.findall(pat, text, re.DOTALL))
    return results


def is_wanted(ch: str) -> bool:
    """폰트에 포함할 문자인지 판단."""
    cp = ord(ch)
    is_hangul_syllable  = 0xAC00 <= cp <= 0xD7A3   # 가~힣
    is_hangul_jamo      = 0x3131 <= cp <= 0x318E   # ㄱ~ㅣ (호환 자모)
    is_printable_ascii  = 0x20  <= cp <= 0x7E      # space ~ ~
    return is_hangul_syllable or is_hangul_jamo or is_printable_ascii


# ── 추출 ───────────────────────────────────────────────────
lua_files = sorted(SOURCE_DIR.rglob("*.lua"))
if not lua_files:
    print(f"ERROR: .lua 파일을 찾을 수 없습니다 ({SOURCE_DIR})", file=sys.stderr)
    sys.exit(1)

print(f"스캔 대상: {len(lua_files)}개 파일 ({SOURCE_DIR})")

char_set: set[str] = set()
for lua_file in lua_files:
    strings = extract_strings(lua_file)
    for s in strings:
        for ch in s:
            if is_wanted(ch):
                char_set.add(ch)

sorted_chars = sorted(char_set, key=ord)

korean_chars = [c for c in sorted_chars if ord(c) > 0x7E]
ascii_chars  = [c for c in sorted_chars if ord(c) <= 0x7E]

print(f"추출 완료: 총 {len(sorted_chars)}자")
print(f"  한글: {len(korean_chars)}자")
print(f"  ASCII: {ascii_chars}")

# ── chars.txt 저장 ─────────────────────────────────────────
# 형식:
#   # 로 시작하는 줄은 주석
#   빈 줄 무시
#   나머지 줄: 첫 번째 문자가 포함 대상 (공백 문자도 그대로 인식)
lines = [
    "# chars.txt — Playdate 폰트 포함 문자 목록",
    "# extract_chars.py 로 자동 생성. 수동으로 문자를 추가/삭제할 수 있습니다.",
    "# 형식: 한 줄에 한 문자. # 로 시작하는 줄은 주석. 빈 줄 무시.",
    "#",
    f"# 소스: {', '.join(f.name for f in lua_files)}",
    "#",
    "# ── ASCII ─────────────────────────────────────",
]
for ch in ascii_chars:
    label = "SPACE" if ch == " " else ""
    lines.append(f"{ch}  # {label}" if label else ch)

lines.append("#")
lines.append("# ── 한글 음절 ──────────────────────────────────")
for ch in korean_chars:
    lines.append(ch)

CHARS_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"저장 완료 → {CHARS_FILE}")
