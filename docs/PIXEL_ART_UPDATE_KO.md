# 반죽 v0.6 — 픽셀 아트 그래픽 업데이트

기준 엔진: Godot 4.7.2

## 변경 내용
- `scripts/systems/ui_util.gd`
  - 공용 타원 렌더러를 2px 수평 블록 방식으로 변경
  - 공용 둥근 사각형을 각진 픽셀 패널로 변경
  - 패널/버튼의 모서리를 각지게 하고 테두리를 강화
  - 이 파일을 사용하는 빵, 캐릭터, 미니게임, 대화창, HUD, 보상 그림, 엔딩 등 전반에 적용
- `scripts/characters/bread_character.gd`
  - 캐릭터 움직임의 좌표를 2px 단위로 스냅
- `scripts/systems/art.gd`
  - 빵/손님 그림의 기준 위치를 2px 단위로 스냅
- `scripts/main/day_end.gd`
  - 퇴근 후 집 배경을 밤하늘 창문, 커튼, 침대, 책장, 스탠드, 화분, 러그가 있는 아늑한 픽셀 침실로 재구성
- `project.godot`
  - 2D 위치와 정점을 픽셀에 스냅
  - 2D MSAA 비활성화
  - 기존 640x360 논리 해상도와 1280x720 창 크기는 유지

## 그래픽이 적용되는 범위
공용 도형 함수가 바뀌므로 `kitchen_view.gd`, `bakery_view.gd`, `reward_art.gd`, `ending.gd`, `hud.gd`, 각 미니게임 패널 등에서 사용하는 공용 도형도 함께 픽셀 스타일로 표시됩니다. 직접 호출하는 `draw_rect`, `draw_circle`, `draw_line` 등은 프로젝트의 2D 픽셀 스냅 설정을 따릅니다.

## 유지한 부분
- 게임 진행/밸런스/대사/이벤트/저장 데이터 로직
- 씬 구조와 입력 방식
- 640x360 기준 좌표계

## 확인
이 작업 환경에는 Godot 실행기가 없어 에디터 및 실제 실행 검증은 수행하지 못했습니다. Godot 4.7.2에서 프로젝트를 열어 `Project > Tools > C#` 등 추가 설정 없이 일반 GDScript 프로젝트로 실행해 확인해 주세요.
한국어 UI 글꼴은 가독성을 위해 기존 Noto Sans KR 폰트를 유지했습니다.
