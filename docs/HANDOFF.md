# 인수인계 문서 (다른 계정·새 세션에서 이어서 작업할 때 먼저 읽기)

> 새 세션은 이 파일부터 읽는다. 작업이 끝날 때마다 맨 아래 **변경 기록**에 한두 줄만 더하고,
> 바뀐 사실이 있으면 해당 칸만 고친다(전체를 다시 쓰지 않는다).

## 1. 사용자 규칙 (꼭 지킬 것)

- 사용자와는 **한국어**로 대화한다.
- 새로 만드는 게임은 사용자 PC의 `D:\Game-Dev` 안에 게임별 새 폴더를 만들어 작업한다.
- 다른 게임을 베끼지 않는다(이름·캐릭터·그림·레벨).
- 사용자 PC의 파일 덮어쓰기는 사용자가 글로 명시적으로 허락할 때만 한다.
- `D:\Game-Dev\gunparts_defense\lab\SANDSIM_GODOT-main`은 건드리지 않는다.
- PR #1(`claude/project-thread-aprpnx` → 기본 브랜치)은 사용자가 요청하기 전에는 **머지하지 않는다**.
- 사용자는 그림(스크린샷·GIF)으로 확인하는 것을 좋아한다. 결과는 이미지와 함께 짧게 보고한다.

## 2. 저장소와 브랜치

- 저장소: `johnyuapril/SANDSIM_GODOT`, 작업 브랜치 `claude/project-thread-aprpnx` (PR #1)
- Godot 4.5 + C++ GDExtension 모래 시뮬 엔진. 폴더 구성은 `README.md` 참고.
  - `src/core/` 엔진 코어(C++17), `src/gdext/` Godot 노드 `SandWorld`·강체(`sand_bodies.cpp`)
  - `project/` 엔진 실험 프로젝트. **렌더 실험장** = `project/render_lab.tscn` / `render_lab.gd`
  - `project/shaders/` 공용 도트 렌더 셰이더: `pixel_fire_v2`(불, 현재 사용), `pixel_fire`(옛 불, V로 비교),
    `pixel_light`(불빛), `pixel_liquid`(액체), `pixel_smoke`(연기)
  - **반동 실험장** = 같은 render_lab의 "반동" 탭(`project/bounce_lab.gd`). 반동 엔진 코드는 `src/core/bounce.cpp`(알갱이)·`weapons.cpp`(탄)
  - `project/sandsim/data/materials_lab.json` 물질 표 (실험장용, `materials.json`은 원본 비교 시험용이라 그대로 둔다)
  - `games/cave_riot/` 게임 **동굴 난장** (PC 횡스크롤 액션). 자체 `bin/`, `data/materials.json`을 가진다.

## 3. 사용자 PC로 옮기기

사용자 PC의 실험장 폴더는 `D:\Game-Dev\render_lab`이다. 사용자가 **Godot을 닫고** PowerShell에서 직접 실행한다:

```
$z="$env:TEMP\rl.zip"; $d="$env:TEMP\rl_x"; Invoke-WebRequest https://github.com/johnyuapril/SANDSIM_GODOT/archive/refs/heads/claude/project-thread-aprpnx.zip -OutFile $z; Expand-Archive $z $d -Force; robocopy "$d\SANDSIM_GODOT-claude-project-thread-aprpnx\project" "D:\Game-Dev\render_lab" /E /XD .godot /XF project.godot; Remove-Item $z,$d,"$env:TEMP\rl_dl_*" -Recurse -Force
```

엔진(C++)을 고쳤으면 **푸시 전에 4개 라이브러리를 모두 다시 빌드해서 함께 커밋**한다(사용자는 컴파일하지 않음):

```
scons platform=linux target=template_debug -j8
scons platform=linux target=template_release -j8
scons platform=windows use_mingw=yes target=template_debug -j8
scons platform=windows use_mingw=yes target=template_release -j8
```

결과는 `project/bin/`에 들어간다. 동굴 난장에 연결할 때는 `games/cave_riot/bin/`에도 복사한다.

## 4. 머리 없이(화면 없이) 찍어서 확인하기

```
cd project
xvfb-run -a -s "-screen 0 1700x900x24" <godot 4.5.1 linux> --path . --rendering-driver opengl3 --fixed-fps 60 \
  -s res://tools/render_lab_shot.gd -- out=DIR from=1 to=11 [옵션]
```

- 기본: 장면마다 40·120·240 프레임을 찍는다 → `DIR/s{장면}_{순번}.png`
- `seq=2` 60~359 연속, `rng=A-B[-걸음]` 범위 지정, `at=N` 한 장
- `frozen=1` 시간 멈춤, `raw=1` 새 렌더 끄기, `dots=N`, `sil=1|2` 실루엣·바탕 보기, `p:이름=값` 셰이더 값 덮어쓰기
- `tex=1` 물질·불 바탕·기체 바탕 텍스처도 PNG로 저장(깜빡임 원인 추적용)
- `tools/wb_test.gd -- sc=N end=F` 100프레임마다 `rigid_stats()` 출력 + 사진(무너짐 시험용)

실험장 키: 1~9, 0, `-`, `=`, `]` = 장면(11 = 동굴: 횃불·화로·모닥불, 12 = 시간 복원, 16 = 나만 시간 밖), V 옛/새 불 비교, B 실루엣, G 새 렌더 켜고 끔, 스페이스 멈춤(과거를 보는 중이면 거기서 다시 흐름), E 폭발, 마우스 왼쪽 불, 오른쪽 물, Q/W 누르기 되감기·빨리감기(떼면 그 시점부터 다시 흐름, 지금에서 W = 세상이 최대 8배 빨리 흐름), F 복원 붓, T 복원 기준. 16번에서 ←→ 이동, ↑ 점프, L 가까운 몬스터 묶기/풀기.

## 5. 지금 상태 (렌더·물리)

### 불 (pixel_fire_v2 + 엔진 불 바탕)
- 엔진이 불 바탕 텍스처를 만든다: R = 바탕 세기, G = 아래·옆 가장 센 바탕, B = 그 줄 불 덩어리 폭, A = 덩어리 왼쪽 끝부터 거리.
  - 덩어리는 **실제 타는 연료 칸**에서만 잡는다(연료 기억 fuelmem, 2칸 이하 틈은 메움). 덩어리 폭·위치는 앞 프레임과 섞는다(`ff_run_keep` 0.8).
- 셰이더: 칸당 1점(세상과 같은 도트 크기). 아래가 두꺼운 물방울 몸통 + 위에서만 갈라지는 혀. 6색, 흰 심은 밑동.
  - 혀 뿌리는 **자기 덩어리 위에서만** 찾는다(`pf_root`의 `wmin`). 덩어리 밖으로는 높이에 비례해서만 퍼진다(`dclip`).
  - 타는 연료 칸 자체는 숯빛(틈 무늬)으로 그리고, 불꽃은 빈 칸에만 그린다. `pf_flame_into`는 불꽃을 연료 윗면 속으로 들쭉날쭉 끌어내린다.
- 한 프레임 깜빡임 점검(300프레임, 60px 칸 비교 `spike.py` 방식): 숲 19곳(작은 출렁임 수준), 모닥불 4곳, 횃불 0곳.

### 액체 (pixel_liquid)
- 사선 무늬와 올챙이 모양을 없앰. 크고 느린 반짝임 덩어리만 남김.

### 무게로 부러짐 (sand_bodies.cpp `weightBreak`)
- 물질 표의 `span`(칸) = 받침에서 옆으로 혼자 버티는 거리. **span이 없는 물질(바위·흙벽 등)은 받침**이라 무너지지 않는다. 지금은 나무만 `span: 28`.
- 아래에서 받친 쪽은 버팀이 줄지 않고, 옆·매달림 쪽은 깎인다(두꺼우면 덜, 타는 칸은 많이).
- 이음새마다 매달린 무게를 모아 `두께² × 단단함`보다 크면 끊는다. 타는 칸은 버팀 30%.
- 고정 칸이 사라질 때(`broken` 씨앗) 둘레만 검사하고, 12000칸 넘는 덩어리(지형급)는 보지 않는다. 배율은 `SandBodies::breakStrength`(30)이다.
- **동굴 난장의 materials.json에는 아직 span이 없다** → 연결할 때 넣는다.

## 6. 남은 일 (우선순위 순)

1. 사용자 확인 대기: 불 깜빡임, 부러짐 느낌(span 값 조절 요청이 올 수 있음)
2. 불꽃 꼭대기의 긴 바늘 한 줄을 짧게
3. 장작을 불 앞에 그리기
4. 연기와 부서짐 다듬기
5. 실험장 작업이 끝나면 **동굴 난장에 한번에 연결**한다(사용자 요청: "실험장에서 끝나면 한번에 연결하자").
   - 셰이더, 엔진 bin, `span`, `fire_field_keep` 0.88 같은 설정을 옮긴다.

## 7. 변경 기록 (최신이 위, 한 줄씩)

- 2026-12-03 (브랜치 `claude/project-thread-9rx0qm`, xntvoo 위에, PR #3) 시간 기록: 매 틱 세계 상태를 XOR 차분으로 기록(`src/core/history.hpp`, `state.cpp`), 몸체도 기록. `history_seek/step/resume`, `set_time_frozen`, `restore_area`(복원 붓), `get_view_texture`. 렌더 실험장에 `time_lab.gd`: Q/W 누르기 되감기·빨리감기(떼면 그 시점부터 다시 흐름, 지금에서 W = 세상이 최대 8배 빨리 흐름), F 복원 붓, T 복원 기준. 시뮬 아래 타임라인 막대, 12번 장면(=키) "부수고 태운 뒤 되감기". 되감는 중에도 불·액체·연기 셰이더 그대로. 시험 `tests/history_test.gd`(13), `tools/time_lab_test.gd`(6). 4개 bin 재빌드.
- 2026-12-03 (같은 브랜치, PR #4) "나만 시간 밖": `project/out_of_time.gd`(엔진 변경 없음). 주인공은 시간 밖이라 되감는 동안에도 움직이고 빨리 흐를 때도 보통 속도. 몬스터는 자기 상태를 절대 프레임 번호로 기록해 세상과 같이 되감김. L로 묶은 몬스터는 되감기·빨리 흐름에 안 따라감. 몬스터는 용암에 바로, 불 속 70틱이면 쓰러짐. 렌더 실험장 16번(`]` 키): 용암 구덩이 위 나무 다리. 시험 `tools/tether_test.gd`(12).
- 2026-12-01 (xntvoo) 활엽수·덤불을 수관 덩어리 나무(`genCrownTree`)로 새로 그림: 수관 모양 4가지(둥근 돔·우산·길쭉한 달걀·여러 덩이) 중 씨앗으로 고르고 키·폭·줄기 높이도 씨앗마다 달라짐(새 값 `vary` 0~1, 0이면 매번 같은 모양). 둥근 잎 덩어리를 아래→위로 쌓고 왼쪽 위 빛·가장자리 그늘·잎결 점. 자라기: 떡잎 → 큰 잎 몇 장 → 덩어리가 하나씩 부풀며 수관 완성. 침엽수·죽은 나무는 예전 방식. 4개 bin 재빌드.
- 2026-11-30 (xntvoo) 나무 자라기를 사용자 참고 영상처럼: 떡잎·새순(0~0.08) → 나무 전체 크기 S가 커지며(0.14→1) 가지가 차례로 돋고 굵어짐, 줄기 색 초록 새순→밝은 껍질→짙은 껍질, 어릴 땐 큰 잎 드문드문→빽빽한 수관. 모양이 매번 바뀌므로 `last_cells()`로 그린 칸을 받아 다음 번 전에 `erase_cells(칸, 밑동 y)`로 지우고 다시 그림. 4개 bin 재빌드.
- 2026-11-30 (xntvoo) 자연물 그림 다듬기: 잎·줄기·풀·바위에 밝기 단계 물질(leaf_hi/lt/leaf/dk/sh, bark_lt/dk, grass_lt/dk, rock_lt — `naturegen/nature_materials.json`). 나무는 잎 한 장(작은 잎 모양) 단위로 가지를 따라 돋고, 뭉치 구·수관 전체의 빛(왼쪽 위)과 주름 그늘로 5단계 색. 자라기: 새싹(떡잎) → 줄기 → 가지가 차례로 돋고 굵어짐 → 잎이 한 장씩, 막 돋은 잎은 연두. 생성 칸은 무작위 얼룩 없이 shade 128. 4개 bin 재빌드.
- 2026-11-30 (브랜치 `claude/project-thread-xntvoo`, 반동 브랜치 위에) 자연물 생성기 추가: C++ `src/core/naturegen.cpp` + Godot 클래스 `NatureGen`(`src/gdext/nature_gen.cpp`, register_types에 등록). 바닥·절벽·바위·나무(활엽·침엽·죽은·덤불, grow로 자라기)·물(웅덩이 자동 채움). 새 물질 5개는 `project/naturegen/nature_materials.json`에 두고 `nature_mats.gd`가 user://에 합친 표를 만든다(materials_lab.json은 안 고침). 실험장 `project/nature_lab.tscn`(사용자 PC `D:\Game-Dev\nature_lab`), 시험 `tools/nature_test.gd`, 찍기 `tools/nature_shot.gd`. 4개 bin 재빌드.
- 2026-11-30 탄이 벽 픽셀에 끼어 위아래로 떨다 사라지던 문제 고침(weapons.cpp): 몸 전체로 겹침·면 방향 계산(`projOverlap`), 겹쳐 있으면 밖으로 밀어냄, 멀어지는 중일 때 벽 쪽으로 밀던 부호 실수 수정, 벽 쪽 속도 0.35 이하는 튕김으로 안 셈(굴러가거나 놓임), 멈춘 탄이 바로 풀리던 것 수정. `tools/bounce_stuck_test.gd`: 탱탱볼 24개 떨림 46 → 0, 사라짐 3 → 0. 4개 bin 재빌드, 비교 시험 14개 같음.
- 2026-11-30 실험장 오른쪽 창을 탭(물질 / 반동)으로 나눔. 반동 탭: 벽 템플릿 배치, 무기별 반동 값 슬라이더, 클릭 쏘기·자동 쏘기·궤적, 벽 물질 e/f, 실험장 전용 파일로 저장. 엔진: 반동 코드를 `bounce.cpp`로 분리, `set_weapons_json`·`set_bounce_json`·`get_projectiles`·`clear_projectiles`·`collapse_enabled` 추가. 4개 bin 재빌드, 비교 시험 14개 같음.
- 2026-11-29 기포가 수면에서 터지면 산 가스(acidgas, 초록·불붙음)로. 빈 칸(공기)은 기포로 안 그림(액체 움직일 때 한 프레임 깜빡임 제거). 엔진: 기포 칸에 고정 번호(life 1~255, 물질 그림 B로 나감) → 셰이더가 크기·보일지(수 < 1)를 깜빡임 없이 정함. 기본값 크기 0.8, 수 0.56(사용자 지정). 4개 bin 재빌드, 비교 시험 통과.
- 2026-11-29 실험장 오른쪽 설정창을 스크롤 창(ScrollContainer, 창 크기에 맞춤)에 넣음: 아래쪽 슬라이더도 휠로 내려서 조절. 사용자 PC에서 혀 뒤 네모는 pf_body 0으로 사라짐 확인.
- 2026-11-29 사용자 요청: 혀 뒤 큰 몸통 끔(`pf_body` 기본 0.4→0). 다만 화로·나무 장면에서는 원래도 혀에 가려 차이가 없었음 — 사용자가 말한 '혀 뒤 네모'는 아직 원인 확인 중.
- 2026-11-29 `coolcrust`(식은 뜬 용암석) 추가: 뜬 용암석이 물을 끓이다 식음(물 두세 칸), 용암에 닿으면 다시 달아오름(p 0.003), 다시 녹음 p 0.0005로 낮춤 → 물이 용암석 위에 남음. 증기→물 expireP 0.3→0.1(materials_lab). 물의 지어낸 수포 제거(점액만 남김). 떨어지는 물방울: 세로 줄마다 크기 다른 방울(한 점·세로 두 점·한 칸+꼬리), + 모양 제거. 기포 칸 판정 `pl_bubble_cell`(위와 옆이 액체여야).
- 2026-11-29 사용자 지정: 산 기포 크기 0.78, 수 1, fizz rise 0.12(20% 빠르게).
- 2026-11-29 엔진: 물질 값 `rise`(>0이면 기포) 추가 — 액체 속에서 프레임당 rise 확률로만 한 칸 떠오르고(막히면 옆 위·옆으로 비켜 감, 가끔 옆으로 흔들림), 다른 액체가 그 칸으로 떨어져 들어오지 않음(`bubbleStep`, `canFallInto`). `fizz` rise 0.1(초당 약 6칸). 기포는 녹이는 양의 1/4~1/5만 생김(reactions_lab). 기포 크기 기본 2칸. 4개 bin 재빌드, 원본 비교 시험 통과.
- 2026-11-29 산 기포를 엔진 물질로: `fizz`(기포, 가벼운 액체 dens 0.5라 어떤 액체도 뚫고 천천히 떠오름) — 산이 녹일 때 생기고(reactions_lab: 녹임 반응의 결과 + 녹이는 물체마다 산→기포 p 0.015/바위류 0.004), 공기에 닿으면 연기. 셰이더는 액체 속 기체·기포 칸마다 둥근 기포를 그림(`pl_gas_bubble`, 슬라이더 `pl_fizz_size` 크기·`pl_fizz_count` 칸당 수). 앞의 지어낸 기포 `pl_fizz`는 없앰. 기체 id 배열 8→12. 연기(smoke)는 엔진이 기체 바탕으로 바로 옮겨서 액체 속 칸으로 남지 않음(주의).
- 2026-11-29 실험장은 이제 `materials_lab.json`(물질표 사본 + `lavacrust` 뜬 용암석: 가루, dens 7이라 용암 위에 뜸)을 읽는다. 물질 값 바꿀 때 이쪽을 고친다. 용암+물 → 뜬 용암석, 그 위 물은 끓어 증기, 용암에 닿은 쪽은 천천히 다시 녹음(reactions_lab). 용암 셰이더의 검은 판 무늬 제거. 산성: 녹는 물체 위에서 굵은 기포가 계속 생겨 떠오름(`pl_fizz`), 액체 속 기체 칸은 그 액체의 밝은 방울로. 넓은 불(혀 `pf_world_n`=4개 이상)은 혀 자리를 세상 격자에 고정해 기름 불이 정신없이 흔들리던 것 수정(프레임 사이 변화 4.5→1.8).
- 2026-11-29 산성·점액 얼룩 무늬 제거(산성은 그냥 맑게 비침, 비침 0.38→0.46). 액체 무늬는 같은 액체가 5×5에 충분할 때만(`pl_purity`) 그려 다른 액체와 만나는 곳에서 뚝 잘리지 않게.
- 2026-11-29 **주의**: `project/sandsim/data/reactions.json`은 원본 JS 비교 시험(CI `test`)에 쓰이므로 바꾸지 않는다. 실험장 전용 반응 변경은 `reactions_lab.json`에(render_lab이 `reactions_path`로 읽음). 용암+물 blob [4,6]을 그쪽으로 옮김.
- 2026-11-29 불 옆면: `pf_side_flame`(타는 옆면에 2~3칸 두께로 붙고 위로 꼬리, `pf_side_reach`·`pf_side_tail`), 기존 pf_flame → pf_flame_top. 액체: 얼룩 무늬 제거·물결 기본 0, 액체별 그리기 `pl_style`(0 물 깊이 띠·수포, 1 산성 빛 테두리·꼬리 기포, 2 독 소용돌이, 3 피 윤기, 4 점액 큰 방울, 5 용암 굳은 판·빛 틈·덩이, 6 기름), 투명도 물 0.5 > 산성 0.38 > 점액 0.26 > 독 0.16 > 기름 0.12 > 피 0.05 > 용암 0. 희석: 엔진 물질 그림 B = 녹는 액체의 진하기(conc), 셰이더가 5×5 평균으로 옅어지는 색. 용암+물 반응 blob [4,6](두꺼운 용암석·많은 증기). 장면 14 = 피·산에 물, 15 = 액체 모양 비교.
- 2026-11-29 액체 무늬를 물 모양에 붙임: 물결은 수면 폭(pl_surf_run)에 맞춘 출렁임(좁은 웅덩이·물줄기는 잔잔, 끝은 약하게, 49칸 이상은 지나가는 잔물결), 속 얼룩은 수면에서의 깊이 기준·넓고 깊은 곳만(pl_row_width).
- 2026-11-29 불빛이 불 크기와 상관없이 비슷하던 것 수정: pixel_light 안쪽 포화(1-exp(-3l)) 제거, 쓰는 쪽 glow 낮추고 glow_max 높임(동굴 11·13번 2.0/1.9, 나머지 1.5/1.6). 13번 장면 = 불 크기 비교(폭 2·6·16·40칸). 동굴 난장 연결 때 이 값도 옮길 것.
- 2026-11-29 불씨를 `pf_embers`로 새로 만듦(세로 줄마다 드문드문 떠올라 흔들리며 노랑→붉은색으로 식고 깜빡이며 꺼짐, 엔진 날림 불 점은 안 그림, 슬라이더 `pf_sparks`·`pf_ember_rise`·`pf_ember_life`). 가루가 안 남는 물질(나무) 덩어리가 타다 70% 줄면 통째로 사라지던 것 → 멈춰 있으면 그 자리에 굳혀 계속 타며 줄어들게.
- 2026-11-29 무게로 부러짐(span·이음새 무게) 추가, 나무 span 28. 혀가 기둥을 뿌리로 잡아 한 프레임 솟던 큰 불 수정. 4개 bin 재빌드. (db5ec44)
- 2026-11-29 불 덩어리를 연료 칸에서만, 타는 연료는 숯빛, 액체 무늬 수정, 횃불 기둥 바닥까지, 찍기 도구 옵션. (6af920d, 20b58b5)
- 그 전: 불꽃 v2(물방울 모양·칸당 1점·6색·불빛 밉맵), 액체·연기 셰이더, 동굴 난장 첫 버전 — `git log` 참고.
