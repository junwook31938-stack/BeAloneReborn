---
name: notion-gdd-sync
description: >-
  BeAloneReborn 프로젝트에서 사용자가 노션 URL(app.notion.com 또는 notion.so)만 전달하면
  노션 본문·첨부 이미지를 읽고, 구글 드라이브 정본 GDD 문서와 로컬 docs/GDD.md를 동기화한 뒤
  Godot 4.8 소스에 반영하고 헤드리스 스모크 테스트 4종으로 자동 검증하는 워크플로 스킬.
  사용자가 노션 링크를 공유하며 기획 반영/동기화를 요청하거나 노션 URL만 단독으로 보냈을 때 즉시 활성화한다.
---

# BeAloneReborn 노션 → GDD → 소스 자동 동기화 워크플로

사용자가 `https://app.notion.com/...` 또는 `https://www.notion.so/...` 형태의 노션 URL을 전달하면(다른 부가 지시가 없어도) 아래 5단계 파이프라인을 순서대로 자동 실행한다.

## 고정 대상 및 제약 사항

- **워크스페이스 루트**: `E:\BeAlone_Project\BeAloneReborn`
- **로컬 GDD 정본**: `docs/GDD.md`
- **구글 드라이브 정본 GDD 문서 ID**: `1FvF03tlScgc2ClSI7I5BkrMRO1DGllOG_NllFSklzQo` (문서명: `GDD`)
- **Godot 4.8 콘솔 실행 파일**: `E:\BeAlone_Project\Install Files\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`
- **절대 금지 사항**:
  - `godot/scenes/main.tscn` 등 `.tscn` 씬 파일 수정 금지
  - `godot/.godot/` 및 레거시 폴더(`BeAlone2170318`, `생존게임 컨셉2017`) 수정 금지
  - 사용자가 명시적으로 요청하지 않는 한 `git commit` / `git push` 실행 금지

---

## 실행 절차 (5단계)

### 1단계: 노션 본문 및 첨부 이미지 전체 수집
1. 전달받은 URL에서 노션 페이지 ID를 추출하고 `notion_notion` MCP 서버의 `notion-fetch` 도구로 페이지 전체 마크다운을 읽는다.
2. 페이지 안에 이미지·첨부 파일(`attachment` / `image` / 파일 URL)이 있으면 `notion-get-file-content`로 모두 내려받은 뒤 `read_file`로 직접 시각 확인하여 UI 배치·도식·레퍼런스 의도를 정확히 해석한다.
3. 기존 `docs/GDD.md`와 대조해 신규/변경 요구사항을 정리하고, 버전을 한 단계 올린다(예: `v0.3.3` → `v0.3.4`).

### 2단계: 로컬 `docs/GDD.md` 및 구글 드라이브 `GDD` 동기화
1. 로컬 `docs/GDD.md`에 신규/수정 기획 내용을 체계적으로 반영한다(기존 확정 규칙을 덮어쓰지 않고 섹션·테이블 구조를 유지).
2. `gdocs` CLI를 사용해 로컬 `docs/GDD.md`를 구글 드라이브 정본 문서로 통째 동기화한다:
   ```powershell
   gdocs mutate import-md "E:\BeAlone_Project\BeAloneReborn\docs\GDD.md" --update 1FvF03tlScgc2ClSI7I5BkrMRO1DGllOG_NllFSklzQo
   ```
3. 동기화 후 목차와 구조를 확인한다:
   ```powershell
   gdocs readonly toc 1FvF03tlScgc2ClSI7I5BkrMRO1DGllOG_NllFSklzQo
   ```
   - `gdocs` 인증이 만료된 경우 `list_plugin_accounts`로 상태를 확인하고 사용자에게 재연결 안내 후 중단한다.

### 3단계: Godot 4.8 소스 코드 최소 단위 반영
- GDD 변경 사항을 관련 스크립트·데이터(`godot/data/items.json`, `godot/scripts/core/*.gd`, `godot/scripts/ui/*.gd`)에만 최소 단위로 구현한다.
- `.tscn` 수정 없이 코드 기반 UI/로직으로 반영하고, 기존 세이브 파일(`user://save_mvp.json` 및 `.bak.json`) 하위 호환성과 `GameState` Autoload 부재 방어를 반드시 유지한다.

### 4단계: 헤드리스 스모크 테스트 보강 및 전체 검증
1. 신규 요구사항에 대한 회귀 단언을 `godot/scripts/tests/smoke_*.gd`에 최소 추가한다.
   - `SceneTree._initialize()`에서 생성한 모든 `Node`는 종료 전 `.free()`로 정리해 메모리 누수를 방지한다.
2. 아래 명령으로 파싱 및 스모크 4종 전체 통과(모든 종료 코드 `0`)를 검증한다:
   ```powershell
   Set-Location "E:\BeAlone_Project\BeAloneReborn\godot"
   $GODOT_CON = "E:\BeAlone_Project\Install Files\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
   & $GODOT_CON --headless --path . --quit-after 1
   & $GODOT_CON --headless --path . --script res://scripts/tests/smoke_hex_grid.gd
   & $GODOT_CON --headless --path . --script res://scripts/tests/smoke_foraging.gd
   & $GODOT_CON --headless --path . --script res://scripts/tests/smoke_dice_combat.gd
   & $GODOT_CON --headless --path . --script res://scripts/tests/smoke_save_load.gd
   ```

### 5단계: 최종 점검 및 한국어 결과 보고
1. `git status -s`로 `.tscn`, `godot/.godot/`, 레거시 폴더가 수정되지 않았음을 확인한다.
2. 사용자에게 아래 내용을 한국어로 간결하게 보고한다(모든 파일은 클릭 가능한 `file:///` 링크로 표기):
   - 노션에서 읽은 핵심 요구사항(첨부 이미지 포함)
   - 구글 드라이브 `GDD` 및 `docs/GDD.md` 동기화 결과
   - Godot 소스 변경 파일 및 핵심 구현 요약
   - 헤드리스 스모크 4종 실행 결과 및 사용자 재현용 PowerShell 명령어
