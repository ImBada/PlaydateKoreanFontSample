# 정밀 다이얼 (Precision Dial)

![image](images/playdate-20260306-145932.png)
![image](images/playdate-20260306-145948.png)

Playdate용 크랭크 조작 금고 해제 아케이드/퍼즐 게임 프로토타입.
**한글 비트맵 폰트 파이프라인 테스트**를 겸한 프로젝트입니다.

## 프로젝트 목적

- Playdate SDK의 크랭크 입력(`getCrankPosition`) 기반 게임플레이 프로토타이핑
- TTF → Playdate FNT 한글 비트맵 폰트 자동 생성 파이프라인 구축 및 검증
- 절차적 벡터 그래픽만으로 구성된 UI 렌더링 실험 (이미지 에셋 없음)

---

## 게임 개요

크랭크를 돌려 목표 각도에 맞추고 1초간 유지하면 핀이 해제됩니다.
모든 핀을 해제하면 스테이지 클리어. 15스테이지 완주가 목표입니다.

### 난이도

| 스테이지 | 핀 수 | 허용 오차 | 제한 시간 |
|---------|-------|----------|--------|
| 1 ~ 5   | 3     | ±15°    | 30초   |
| 6 ~ 10  | 4     | ±8°     | 25초   |
| 11 ~ 15 | 5     | ±3°     | 20초   |

---

## 파일 구조

```
Playdate_Dial/
├── pdxinfo                  # 앱 메타데이터 (이름, bundleID, 버전 등)
├── source/
│   ├── main.lua             # 게임 전체 로직 (단일 파일 프로토타입)
│   └── fonts/
│       ├── Galmuri11.fnt              # FNT 메타데이터
│       └── Galmuri11-table-14-16.png  # 글리프 시트
├── tools/
│   └── font-gen/            # 한글 폰트 생성 도구 (→ 아래 참고)
└── PrecisionDial.pdx/       # 컴파일 결과물 (pdc 생성)
```

---

## 빌드 & 실행

### 사전 요구사항

- [Playdate SDK](https://play.date/dev/) 설치 (`pdc` 명령어 사용 가능해야 함)
- SDK 경로: `~/Developer/PlaydateSDK/`

### 컴파일

```bash
pdc source/ PrecisionDial.pdx
```

### 시뮬레이터 실행

```bash
open "/Users/bada/Developer/PlaydateSDK/bin/Playdate Simulator.app" \
     --args /Users/bada/Projects/Playdate_Dial/PrecisionDial.pdx
```

---

## 한글 폰트 파이프라인

한글 비트맵 폰트는 `tools/font-gen/` 의 Python 스크립트로 자동 생성합니다.

### 빠른 실행

```bash
cd tools/font-gen
python3 extract_chars.py && python3 gen_ko_font.py
```

1. **`extract_chars.py`** — `source/*.lua` 에서 사용된 문자를 스캔해 `chars.txt` 생성
2. **`gen_ko_font.py`** — `chars.txt` 기반으로 `.fnt` + 글리프 시트 PNG 생성

자세한 내용은 [`tools/font-gen/README.md`](tools/font-gen/README.md) 참고.

### 사용 폰트

**Galmuri11** — [https://github.com/quiple/galmuri](https://github.com/quiple/galmuri)
픽셀 아트 스타일 한글 비트맵 폰트. `~/Library/Fonts/Galmuri11.ttf` 에 설치 필요.

---

## 기술 스택

| 항목 | 내용 |
|------|------|
| 플랫폼 | Playdate (Panic Inc.) |
| 언어 | Lua (Playdate SDK) |
| 폰트 도구 | Python 3, Pillow |
| 그래픽 | 절차적 벡터 (`drawCircle`, `drawArc`, `fillPolygon`) |
| 에셋 | 없음 (폰트 제외) |

---

## 라이선스

누구나 자유롭게 사용할 수 있습니다.

---

*Built with [Claude](https://claude.ai) (Anthropic)*
