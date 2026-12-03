# 모래 시뮬 C++ 엔진 (Godot 4.5 GDExtension)

동굴 서바이벌 **v39**의 칸 시뮬레이션(모래·물·기름·산·용암·점액·기체·불·폭발·전기·반응)을 C++로 옮긴 Godot 확장입니다.

> 이어서 작업하는 사람(또는 새 Claude 세션)은 먼저 [docs/HANDOFF.md](docs/HANDOFF.md)를 읽으세요.

원본 JS와 **같은 난수 씨앗이면 칸 하나까지 똑같은 결과**가 나오고, 3~5배 빠릅니다.

## 폴더

| 경로 | 내용 |
| --- | --- |
| `project/` | **Godot에서 여는 폴더.** 실험 장면(`main.tscn`)과 빌드된 확장(`bin/`) |
| `project/sandsim/data/materials.json` | 물질 표 (원본 MATDEF와 같은 칸 이름). 여기서 물질을 고치거나 더함 |
| `project/sandsim/data/reactions.json` | 반응 표 (원본 REACTIONS와 같은 형식) |
| `src/core/` | 엔진 코어 (Godot와 무관한 C++17). `sandsim.cpp`가 원본 `createSim`을 같은 순서로 옮긴 것 |
| `src/gdext/` | Godot 노드 `SandWorld` |
| `tests/` | 원본 JS와 비교하는 시나리오 14개와 실행기 |

## 게임

- `games/cave_riot/` — **동굴 난장**: PC 횡스크롤 액션(뛰고 쏘며 무너지는 동굴을 지나감). 그 폴더의 `project.godot`를 열어 F5. 자세한 건 그 폴더의 README.

## 실행

1. Godot 4.5 이상으로 `project/project.godot`를 연다 (일반판, .NET판 필요 없음)
2. F5. 마우스 왼쪽 = 도구, 오른쪽 = 지우기, 휠 = 붓 크기, 숫자 1~9 = 장면(8 = 무너지는 다리와 흔들다리, 9 = 튕김 벽). 위쪽 도구: 붓·지우개·불·폭발·전기·바위·기름통·가스통·폭탄상자·쏘기, 스페이스 = 멈춤, `.` = 한 단계, C = 비우기

Windows용 DLL(`project/bin/libsandsim.windows.*.dll`)은 미리 빌드되어 있어 따로 컴파일할 필요가 없습니다.

## GDScript에서 쓰기

```gdscript
var sim := SandWorld.new()
sim.cell_size = 2.0            # 화면에 칸 하나를 2픽셀로
add_child(sim)                 # _ready에서 JSON을 읽고 시뮬을 만듦 (setup()으로 직접 해도 됨)
var water := sim.material_id("water")
sim.paint(100, 50, 10, water)  # (x, y, 반지름, 물질)
sim.fill_rect(0, 320, 599, 339, sim.material_id("rock"))
sim.explode(300, 200, 8, 4.0)  # 반지름, 위력
sim.ignite(200, 300, 4)
sim.zap(250, 310)
sim.exploded.connect(func(x, y, r, p): print("쾅", x, y))
```

| 속성 | 뜻 |
| --- | --- |
| `grid_width`, `grid_height`, `res` | 칸 수 (기본 600×340, `res`배로 촘촘하게). setup 전에 정함 |
| `running` | 켜 두면 매 프레임 `res`번 진행 |
| `auto_draw`, `cell_size` | 노드가 스스로 그릴지, 칸 크기 |
| `seed` | 난수 씨앗 (같은 씨앗 = 같은 결과) |

- `view_rect`(Rect2i): 그릴 칸 범위. 비우면(크기 0) 전체. 큰 맵에서 화면에 보이는 곳만 그리면 그리기 비용이 크게 줄어듭니다.

그 밖에 `get_cell`, `set_cell`, `counts()`, `material_info(id)`, `get_texture()`, `get_material_bytes()`(셰이더용 물질 번호), `set_tune("soot"|"smoke"|"fgas"|"tox"|"mode", 키, 값)`.

## 강체 (Godot 물리)

받침을 잃은 덩어리, 통, 바위, 흔들다리는 Godot 2D 물리(PhysicsServer2D)로 움직입니다. 원본 Box2D 코드(createRigid)와 게임의 무너짐 검사를 옮긴 것입니다.

- `rigid_bodies = true`(기본)면 켜짐. 물리는 전용 공간에서 칸 1개 = `physics_scale`(기본 8)픽셀로 계산합니다 (Godot 물리는 너무 작은 몸체에서 불안정).
- 몸체는 매 단계 칸 격자에 찍혔다가(물·모래를 밀어냄) 물리 계산 동안 빠집니다. 그래서 `get_cell`/`body_id_at`은 몸체 모양을 따로 봅니다.
- 만들기: `add_barrel(x, y, 내용물)`, `add_crate(x, y, 내용물)`, `add_boulder(x, y, 반지름)`, `add_bridge(x0, x1, y)` (양 끝이 벽(단단한 칸)에 붙어야 함)
- 건드리기: `hit(x, y, vx, vy, 피해)`(총알·칼 맞음), `press(x, y, 무게)`(밟기). 틱 사이(GDScript `_physics_process`)에 불러도 몸체 모양으로 찾아 맞습니다, 폭발은 자동으로 몸체를 밀고 기름통·가스통을 터뜨림
- 보기: `get_body_count()`, `get_bodies()`(위치·각도·종류), `rigid_stats()`, `cell_to_global()`, `global_to_cell()`

원본과 다른 점: Godot 핀 이음은 Box2D보다 물러서, 흔들다리는 (1) 물리 한 걸음마다 이음 위치를 다시 맞추고 (2) 이음이 붙어 있는 동안 판자를 6배 무겁게 계산합니다(받는 힘도 6배라 물에 뜨는 정도는 같음). 이음은 크게 벌어지거나, 조금 벌어진 채 0.5초 넘게 버티면 끊어집니다.
강체는 Godot 물리라 원본과 칸 단위로 같지는 않습니다. 시험: `godot --headless --path project -s res://tests/rigid_test.gd` (7개).

## 시간 기록 (되감기·빨리감기·갈래·복원 붓)

매 틱 끝에 세계 상태를 기록해 두고 앞뒤로 오갈 수 있습니다. 폭발로 부서지고 불탄 지형, 날아간 상자·통·바위가 되감으면 그대로 돌아옵니다.

- 켜기: `history_enabled = true`, 용량 `history_max_mb`(기본 256, 넘으면 오래된 프레임부터 버림)
- 칸 배열(물질·수명·불·명암·속도 등)은 앞 프레임과의 XOR 차분을 0 구간 압축해 저장 (600×340 장면에서 프레임당 약 40KB). 입자·탄·폭발 대기열·몸체는 프레임마다 통째로 저장
- 이동: `history_seek(i)`, `history_step(±n)` → 시간이 멈추고(물리 공간도 멈춤) 그 프레임 모습이 됩니다
- 다시 흐르기: `history_resume()` 또는 아무 조작(`paint`, `explode`, `add_crate` 등)을 하면 그 시점부터 새로 흐르고 뒤 기록은 버려집니다(갈래)
- 멈춤: `set_time_frozen(true/false)`, `is_time_frozen()`
- 보기: `get_history_length()`, `get_history_index()`, `get_history_bytes()`, `get_history_dropped()`
- 복원 붓: `history_mark_origin()`(지금 지형을 기준으로) 또는 `history_origin_from(i)`, 그다음 `restore_area(x, y, 반지름, 확률)`로 원 안 칸만 기준 지형으로 되돌림
- 셰이더용 칸 정보: `get_view_texture()` (R 물질, G 명암, B 불, A 몸체=255·날아가는 알갱이=128). `auto_draw = false`면 이 텍스처만 매 틱 갱신
- 흔들다리 이음은 기록하지 않습니다(되감으면 판자가 낱개 몸체가 됨). 몸체는 되감을 때 다시 만들어지므로 번호(id)가 바뀝니다.

시험: `godot --headless --path project -s res://tests/history_test.gd` (13개).

## 튕김(반동)

원본에 없는 기능입니다. 날아가는 물질 알갱이(폭발 파편, `shoot()`으로 쏜 것)가 벽에 맞으면 **쏜 물질과 벽의 재질, 벽의 상태**에 따라 튕깁니다.

- 표: `project/sandsim/data/bounce.json`. 물질마다 `e`(탄성 0~1)와 `f`(마찰). 튕기는 세기 = 쏜 물질 e × 벽 e, 마찰은 둘의 평균. 표에 없는 물질은 e=0이라 원래처럼 그 자리에 쌓입니다(물·모래 등).
- 벽 상태: 불타는 벽은 덜 튀고(`burning`), 벽에 묻은 것(`stains`)에 따라 달라집니다. 점액이 묻으면 거의 안 튀고 달라붙고, 기름이 묻으면 미끄러지고, 물·피는 조금 덜 튑니다.
- 물수제비: 액체 면에 얕고 빠르게 닿으면 튑니다(`liquidSkip`).
- 벽 면의 방향은 맞은 칸 둘레 5×5를 보고 어림하므로, 모서리나 울퉁불퉁한 벽에서는 그 모양대로 튑니다.
- GDScript: `shoot(x, y, vx, vy, 물질, 최대튕김=-1, 불=0)`, `set_bounce(물질, e, f)`, `set_stain_bounce(물질, e, f)`, `get_bounce(물질)`, `stain(x, y, 반지름, 물질)`(벽에 묻히기), `set_bounce_enabled(false)`(끄기). `take_events()`에 "튕김", "물수제비" 횟수가 나옵니다.
- 실험장 9번 장면: 강철·유리·바위·나무·흙벽·얼음·점액 묻은 강철·기름 묻은 강철 벽. "쏘기" 도구로 누른 곳에서 끌어 놓으면 고른 물질 한 줌을 그 방향으로 던집니다.
- `bounce_path`를 비우면 꺼지고, 원본과 칸 하나까지 같은 결과로 돌아갑니다(비교 시험은 꺼진 상태로 돌림).
- 시험: `godot --headless --path project -s res://tests/bounce_test.gd` (6개)

아직 안 한 것: 강체(통·바위)와 지형 사이 튕김은 Godot 물리의 몸체 재질값만 쓰고, 벽 재질별로는 아직 다르지 않습니다. 알갱이가 강체에 맞을 때 강체를 미는 것도 아직 없습니다.

## 자연물 생성기 (NatureGen)

원본에 없는 기능입니다. 바닥·절벽·바위·나무·물을 칸 세상에 **게임 중 실시간으로** 그립니다(C++ `src/core/naturegen.cpp`, Godot 클래스 `NatureGen`).

```gdscript
sim.materials_path = preload("res://naturegen/nature_mats.gd").merged_path("res://sandsim/data/materials_lab.json")  # 풀·잎·이끼·사암·짙은 바위를 덧붙인 표
var ng := NatureGen.new()
ng.attach(sim)                                   # sim.setup() 뒤에
ng.generate("ground", {"seed": 3, "caves": 0.3})  # 그린 범위(Rect2i)를 돌려줌
ng.generate("tree", {"x": 120, "kind": 1, "height": 40})
ng.generate("water", {"fill": 0.8})               # 오목한 곳을 찾아 채움
print(ng.last_ms())                               # 방금 걸린 시간
```

- 값 목록: `ng.params_info("tree")`(이름·범위·기본값), `ng.defaults(kind)`. 빠진 값은 기본값. 같은 값·같은 씨앗이면 같은 모양.
- **바닥 이어 붙이기**: 잡음이 세상 가로 좌표(`ox` + 열) 기준이라 `x0`~`x1` 열 범위로 나눠 여러 프레임에 그려도 한 번에 그린 것과 같습니다.
- **나무 모양**: 활엽수·덤불은 씨앗마다 수관 모양(둥근 돔·우산·길쭉한 달걀·여러 덩이)과 키·폭이 달라집니다. `vary`(0~1)로 차이의 크기를 정하고, 0이면 매번 같은 모양입니다.
- **나무 자라기**: `grow`를 0→1로 올려 가며 부르면 떡잎 → 가는 묘목 → 나무 전체가 커지며 굵어지고 잎 덩어리가 하나씩 부풀어 자랍니다. 모양이 매번 바뀌므로 부르기 전에 `ng.erase_cells(지난 last_cells(), 밑동 y)`로 지웁니다.
- **색**: 잎·줄기·풀·바위는 밝기 단계 물질(잎 5단계 등)을 빛 방향(왼쪽 위)과 그늘에 맞춰 골라 칠합니다. 이때 `y`(밑동 높이)는 처음 `surface_y(x)` 값으로 고정합니다.
- **바위**: `y`를 주면 공중에 만들어지고, 받침이 없으면 무너짐(강체)으로 떨어집니다.
- 걸린 시간(320×180, 릴리스): 바닥 전체 약 0.5ms, 나무·바위 하나 약 0.3ms.
- 물질 표에 풀·잎 등이 없으면 비슷한 물질(흙벽·바위)로 대신 그리고 잎은 건너뜁니다.
- 실험장: `project/nature_lab.tscn` (F6). 시험: `godot --headless --path project -s res://tools/nature_test.gd`

## 무기 (쏘기 도구)

원본에 없는 기능입니다. 표: `project/sandsim/data/weapons.json` (12종). 숫자만 고쳐도 바로 바뀝니다.

| 무기 | 특징 |
|---|---|
| 알갱이 던지기 | 고른 물질 한 줌을 던짐 (튕김 표를 따름) |
| 기관총 | 빠른 연사, 얕은 각도로 맞으면 도탄, 수직이면 박힘 |
| 레이저총 | 즉시 닿는 광선, 강철·유리·얼음에서 반사, 나무는 태움 |
| 표창 | 나무·흙 같은 무른 벽에 박히고 강철에서는 튕김 |
| 탱탱볼 | 거의 줄지 않고 계속 튐 |
| 끈끈이탄 | 맞은 곳에 점액을 바름 (그 벽은 덜 튐) |
| 회전톱날 | 벽을 따라 여러 번 튐 |
| 에너지 구슬 | 튀다가 끝나면 전기를 터뜨림 |
| 굴착탄 | 흙·가루·무른 벽을 파고 지나감 |
| 산탄총 | 여러 알이 퍼짐 |
| 튕기는 폭탄 | 튀다가 시간이 되면 폭발 |
| 불꽃탄 | 불씨를 남기며 날아가 붙음 |

항목: `kind`(grain/proj/beam), `speed`, `spread`, `pellets`, `size`(반지름), `grav`, `drag`, `e`(탄성; 벽 탄성과 곱함), `f`(마찰), `ricochet`(이 각도보다 수직이면 안 튐), `bounces`, `life`, `fuse`, `stickDur`(이 단단함 이하 벽에 박힘), `dig`/`digR`/`digLoss`(파기), `mat`/`splatR`(바르기), `trail`, `explodeR`/`explodeP`/`explodeOnHit`, `zapOnEnd`, 광선은 `beamLen`/`reflect`/`mirrors`/`heat`, 보기는 `shape`(circle/star/saw/streak)·`color`, 연사 `rate`(초당).

- 휴대폰 조작: 왼쪽 "쏘기" → 오른쪽에 무기 고르기와 크기·연사·세기 ± 가 나옴. 시뮬 위를 누른 곳이 총구, 끌면 방향(화살표), 누르고 있으면 연사, 짧게 톡 치면 한 발.
- GDScript: `fire(무기id, x, y, dx, dy, 세기=1, 크기=1)`, `weapon_list()`, `get_projectile_count()`. 이벤트: "도탄", "박힘", "광선 반사", "끈끈이 붙음", "파고 지나감".
- 실험장 10번 장면(놀이터): 바위·나무·유리·강철·얼음·흙벽·용암석·물·모래·기름·점액 묻은 벽 등을 한데 모은 곳.
- 시험: `godot --headless --path project -s res://tests/weapon_test.gd` (9개)

## 안드로이드

`.gdextension`에 안드로이드(arm64 = 실제 휴대폰, x86_64 = 에뮬레이터) 라이브러리 자리가 들어 있어서, 라이브러리 파일만 `project/bin/`에 있으면 Godot의 안드로이드 내보내기가 알아서 APK에 넣습니다. 일반 내보내기 템플릿으로 되고 Gradle 빌드는 필요 없습니다.

**라이브러리 만들기 (한 번만):** 이 작업 환경에서는 안드로이드 NDK를 내려받을 수 없어서 미리 빌드해 두지 못했습니다. 둘 중 하나로 만드세요.
1. PC에서: Android Studio의 SDK Manager > SDK Tools에서 "NDK (Side by side)" 28.1.13356709를 설치하고, 이 폴더에 godot-cpp를 받은 뒤(`git clone -b 4.5 https://github.com/godotengine/godot-cpp`) `build_android.bat`를 실행. `project/bin/libsandsim.android.*.so` 4개가 생깁니다.
2. GitHub에 올리면 `.github/workflows/build.yml`이 윈도우·리눅스·안드로이드를 모두 빌드해 Actions의 Artifacts로 줍니다.

**휴대폰의 Godot 에디터 앱에서 바로 열기:**
1. GitHub 저장소 첫 화면에서 Code > Download ZIP으로 받아 휴대폰 **내장 저장소**(예: 문서 폴더)에 풉니다. SD카드는 피하세요(에디터가 확장 파일을 못 옮기는 버그가 보고됨).
2. Godot 앱 > 가져오기(Import) > 푼 폴더의 `project/project.godot`을 고릅니다.
3. 오른쪽 위 ▶로 실행합니다. 처음 열 때 가져오기가 조금 걸립니다.
안드로이드 에디터의 C++ 확장 지원은 아직 덜 다듬어져 있어서, "SandWorld를 찾을 수 없다" 같은 오류가 나면 PC에서 APK로 내보내 설치하세요.

**휴대폰에서 조작:** 키보드·휠·오른쪽 클릭으로 하던 것은 모두 위쪽 버튼으로 됩니다(지우개, 붓 −/+, 멈춤, 한 단계, 비우기, 장면 ◀▶). 물질 줄은 옆으로 밀어서 봅니다. 화면은 가로로 고정되고 기기 크기에 맞게 늘어납니다.

**성능 권장값:** PC에서 600×340칸, `res = 1` 한 단계가 0.1~2ms라서 보통 휴대폰(3~5배 느림)에서도 60fps 안에 들어옵니다. `res = 2`는 칸이 4배라 휴대폰에서는 권하지 않습니다. 느리면 `grid_width/grid_height`를 줄이세요(예: 480×272). 그러면 실험 장면 좌표도 같이 줄여야 합니다. 렌더러는 GL Compatibility라 안드로이드에서 그대로 됩니다.

안드로이드와 같은 컴파일러(clang)로 14개 시나리오를 다시 돌려 원본과 같음을 확인했습니다(PC에서). 휴대폰의 수학 함수(sin·exp 등)가 미세하게 달라 칸 단위로 똑같지 않을 수는 있지만 게임에는 영향이 없습니다.

## 다시 빌드하기 (코드를 고쳤을 때만)

```
git clone -b 4.5 https://github.com/godotengine/godot-cpp
pip install scons
scons platform=windows target=template_debug      # Visual Studio 2022(C++ 데스크톱 개발) 필요
```

원본과 같은 결과를 확인하려면 `sh tests/run_compare.sh` (node, g++ 필요).

## 아직 안 옮긴 것

- 꾸민 그리기(빛·그림자·연기 농도): 지금은 원본 `render()`와 같은 단순 색. 셰이더로 옮길 예정
