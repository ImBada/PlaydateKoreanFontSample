# Korean Font Generator for Playdate

게임 소스(.lua)에서 사용된 문자를 자동 추출하여 Playdate FNT 비트맵 폰트를 생성하는 스크립트 모음.

## 스크립트 구성

| 스크립트 | 역할 |
|----------|------|
| `extract_chars.py` | `source/` 아래 `.lua` 파일을 스캔해 사용된 문자를 `chars.txt`에 저장 |
| `gen_ko_font.py` | `chars.txt`를 읽어 Playdate FNT 폰트(`.fnt` + 테이블 PNG)를 생성 |

## 출력 파일

`source/fonts/` 에 두 파일이 생성됩니다:

| 파일 | 설명 |
|------|------|
| `Galmuri11.fnt` | Playdate FNT 메타데이터 (tracking + 글자별 advance width) |
| `Galmuri11-table-14-16.png` | RGBA 글리프 시트 (cell 14×16px, 16열) |

> **셀 크기**는 폰트의 실제 글리프 크기에 따라 자동 계산됩니다. 파일명의 숫자가 최신 크기입니다.

## 사전 준비

1. **Galmuri11 폰트 설치** — [https://github.com/quiple/galmuri](https://github.com/quiple/galmuri)
   `Galmuri11.ttf` 를 `~/Library/Fonts/` 에 복사

2. **Python 의존성 설치**
   ```bash
   python3 -m venv .venv
   source .venv/bin/activate
   pip install -r requirements.txt
   ```

## 실행 순서

### 1단계 — 문자 추출 (소스 변경 시마다)

```bash
python3 extract_chars.py
```

`source/` 디렉터리 아래 모든 `.lua` 파일의 문자열 리터럴을 스캔하여
한글 음절·자모 + 출력 가능한 ASCII 문자를 수집하고 `chars.txt`에 저장합니다.

### 2단계 — 폰트 생성

```bash
python3 gen_ko_font.py
```

`chars.txt`를 읽어 `source/fonts/` 에 `.fnt`와 테이블 PNG를 생성합니다.

---

두 단계를 한 번에 실행:

```bash
python3 extract_chars.py && python3 gen_ko_font.py
```

## chars.txt 형식

`extract_chars.py`가 자동 생성하지만, 수동으로 편집할 수도 있습니다.

```
# 주석 줄 (# 로 시작)
# 빈 줄은 무시됩니다

# ── ASCII ──────────────────────────
   # SPACE  ← 공백 문자 (줄 첫 글자가 공백)
!
.
1
5

# ── 한글 음절 ──────────────────────
가
각
...
```

- **한 줄에 한 문자** — 줄의 첫 번째 문자만 사용됩니다
- `# 인라인 주석` 형식도 허용 (`# SPACE` 처럼)
- `#`로 시작하는 줄과 빈 줄은 무시
- `space` 문자는 `gen_ko_font.py`가 자동으로 추가하므로 없어도 무방

## 글자 목록 수동 편집

`chars.txt`를 직접 편집하여 게임 소스에 없는 문자를 추가할 수 있습니다:

```
# 수동으로 추가한 글자
★
♪
```

다음 번에 `extract_chars.py`를 실행하면 소스 기반으로 **덮어쓰여집니다**.
영구적으로 유지할 문자는 소스 `.lua` 파일에 해당 문자열을 포함시키는 것을 권장합니다.

## Playdate FNT 포맷 참고

- `.fnt` 파일: `tracking=N` 헤더 + 한 줄에 `{문자}\t{advance}` 형식
- 테이블 PNG: `{이름}-table-{W}-{H}.png` (구분자는 `-`, `x` 아님)
- 배경 투명, 글리프는 검정(0,0,0,255)으로 렌더링
- `gfx.font.new("fonts/Galmuri11")` 으로 로드 (확장자 생략)
- 모든 글리프는 동일한 베이스라인에 정렬 (온점 등 소문자가 올바른 위치에 표시됨)

## 참고

- **PDFontConvert** — FNT 포맷 구조 파악에 참고한 오픈소스 프로젝트
  [https://github.com/hunterbridges/PDFontConvert](https://github.com/hunterbridges/PDFontConvert)
- **Galmuri** — 한글 비트맵 폰트
  [https://github.com/quiple/galmuri](https://github.com/quiple/galmuri)
