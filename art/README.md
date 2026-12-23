# 그림 만드는 곳

게임의 그림(`assets/sprites/*.png`)과 자리표(`assets/sprites.json`)를 만드는 Python 코드예요. **게임을 실행할 때는 필요 없어요.** 모형을 코드로 만들고, Blender의 Python 모듈(`bpy`)로 한 번 찍은 뒤, 연필 선과 부드러운 그림자를 얹어요. AI가 생성한 이미지는 쓰지 않아요.

## 실행

Python 3.13이 필요해요. 가상 환경은 저장소 밖에 만들어요.

```bash
pip install -r art/requirements.txt
python -X utf8 art/make.py                          # 전부(CPU 20스레드에서 4분쯤)
python -X utf8 art/make.py --only robot_090,tile_*  # 이름이나 무늬로 고른 것만
python -X utf8 art/make.py --new                    # 아직 없는 것만. 멈춘 뒤 이어서 할 때
```

`--samples 48`은 빛 계산의 정밀도, `--jobs 2`는 한꺼번에 찍는 장수예요. 그림을 바꾼 뒤에는 `godot --headless --path . --import`와 `tests/village/test_assets.gd`를 실행해요.

## 파일

| 파일 | 하는 일 |
|---|---|
| `make.py` | 그림 목록, 틀 잡기, 한 장을 만드는 차례 |
| `ink.py` | 사진 → 연필 선 → 절반 진하기로 겹치기 → 회색 그림자 |
| `brushes.py` | 잔디를 칠할 붓 자국과 발치의 풀 |
| `kit/toy.py` | 재질, 기본 모양, 빛, 카메라 |
| `kit/models.py` | 로봇, 마을 사람, 물건, 나무 판, 시작 단추 |
| `kit/buildings.py`, `kit/scenery.py` | 집과 챕터 건물, 나무와 작은 것들 |

## `sprites.json`

```json
"robot_090": {"w": 365, "h": 326, "foot": [182.5, 214.5], "box": [88, 131, 175, 128], "cell": 192}
```

- `foot`: 모형이 땅에 닿는 점. 게임은 이 점을 칸 가운데에 맞춰요. 나무 판 위에 놓는 것은 판의 높이(0.145칸)만큼 올려요. `button_run`은 윗면의 가운데, 얼굴은 아래쪽 가운데예요.
- `box`: 그림자를 뺀 그림의 네모 `[x, y, w, h]`.
- `cell`: 그림에서 한 칸이 몇 px인지.
- `rows`: 붓 그림에만 있어요. 획 24개가 세로로 같은 높이의 줄에 하나씩 들어 있고, `foot`은 첫 획의 가운데예요.

## 알아 둘 것

- 크기는 승인한 그림에 맞춰 두었어요. 로봇만 `size = 1.16`으로 키워서 그려요.
- 로봇은 몸통, 머리, 화살표를 같은 `foot`에 차례로 겹쳐요. `_m`은 색칠할 자리예요. `mix(바탕, 바탕 * 색, _m)`으로 칠하고, 빨강과 알파에 같은 값이 들어 있어요.
- 각도는 북쪽이 000이고 시계 방향이에요.
- `tile_*`는 뒤에서 앞으로, 왼쪽에서 오른쪽으로 놓아야 이음매가 보이지 않아요.
- 보라색은 목표 깃발에만 써요. 그림 안에 글자를 넣지 않아요.
