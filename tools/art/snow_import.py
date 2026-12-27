"""눈이 얹힌 타일 시트에서 눈만 떼어 한파용 눈 그림 한 장(godot/art/weather/snow_tiles.png)을 만든다.

실행: python snow_import.py 받은시트폴더 보낸시트폴더
받은 시트는 snow_1_plain.png~snow_8_dry.png, 보낸 시트는 그 바탕이 된 tiles_1_plain.png~tiles_8_dry.png이다.
눈 그림은 가로 10칸, 세로 8칸이고 칸 순서는 godot/scripts/ui/cold_look.gd의 SNOW_CELLS와 같아야 한다.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art")
# 시트 한 장이 눈 그림의 한 줄이다. 산과 습지는 여덟 칸이라 네 칸씩 두 줄로 놓여 있다
SHEETS = [("1_plain", 10), ("2_forest", 10), ("3_mountain", 8), ("4_marsh", 8), ("5_hill", 10), ("6_ruins", 10), ("7_city", 10), ("8_dry", 10)]
CELL = 256
# 시트 좌표는 폭 2688 기준이다. sheets_import.py와 같은 자리에 같은 크기로 그려져 있다
SHEET_WIDTH = 2688
COLUMN_STEP = 498.0
ROWS_Y = [475.5, 1038.5]
HEX_RADIUS = 247.0
TILE_HALF = 256.0 / 230.0 * HEX_RADIUS # 타일 그림 한 장(512)이 시트에서 차지하는 폭의 절반
VISIBLE_RADIUS = 222.0 / 512.0 # 게임은 213까지 보여 준다. 시트의 갈색 테두리는 뺀다
LAKE_FROM = [0, 6] # 호수의 뭍에 쓰는 평지 칸
LAKE_BANK = 0.85 # 가운데 0, 변 1. 이보다 안쪽은 물이라 눈을 얹지 않는다


def ramp(values: np.ndarray, low: float, high: float) -> np.ndarray:
    return np.clip((values - low) / (high - low), 0, 1)


def pieces(mask: np.ndarray, areas_ok) -> np.ndarray:
    labels, _ = ndi.label(mask)
    return mask & areas_ok(np.bincount(labels.ravel()))[labels]


def cut_snow(snowy: Image.Image, plain: Image.Image) -> Image.Image:
    """보낸 시트와 달라진 밝고 푸른 곳만 남긴다."""
    new = np.asarray(snowy.convert("RGB")).astype(np.float32)
    old = np.asarray(plain.convert("RGB").resize(snowy.size, Image.Resampling.LANCZOS)).astype(np.float32)
    changed = ramp(np.abs(new - old).max(2), 14, 34)
    blue = new[..., 2] - new[..., 0]
    snow = ramp(new.mean(2), 150, 180) * ramp(blue, -26, -8) * changed
    core = pieces(snow > 0.5, lambda areas: areas >= 14)
    near = ndi.binary_dilation(core, iterations=3)
    pen = ramp(blue, 4, 20) * changed * near # 눈 둘레의 푸른 펜선과 그늘
    alpha = np.maximum(snow * ndi.binary_dilation(core), pen)
    # 눈으로 둘러싸인 작은 빈틈은 눈 위로 나온 풀이다. 새 그림 그대로 남긴다
    alpha[pieces(alpha <= 0.4, lambda areas: areas < 90)] = 1.0
    alpha = np.maximum(ndi.gaussian_filter(alpha, 0.45), alpha * 0.85)
    return Image.fromarray(np.dstack([new, alpha * 255]).round().astype(np.uint8))


def away_from_center() -> np.ndarray:
    """칸 가운데에서 변 쪽으로 잰 거리. 게임에 보이는 육각형의 변이 1이다."""
    y, x = (np.mgrid[:CELL, :CELL] + 0.5) / CELL - 0.5
    apothem = 213.0 / 512.0 * np.sqrt(3) / 2
    return np.max([np.cos(a) * x + np.sin(a) * y for a in np.arange(6) * np.pi / 3], axis=0) / apothem


def main(received: str, sent: str) -> None:
    corners = [(CELL * 4 * (0.5 + VISIBLE_RADIUS * np.sin(a)), CELL * 4 * (0.5 - VISIBLE_RADIUS * np.cos(a))) for a in np.arange(6) * np.pi / 3]
    mask = Image.new("L", (CELL * 4, CELL * 4), 0)
    ImageDraw.Draw(mask).polygon(corners, fill=255)
    inside = np.asarray(mask.resize((CELL, CELL), Image.Resampling.LANCZOS)) / 255.0
    atlas = np.zeros((CELL * len(SHEETS), CELL * 10, 4), np.uint8)

    def put(row: int, column: int, cell: np.ndarray, share: np.ndarray) -> None:
        cell = cell.copy()
        cell[..., 3] = (cell[..., 3] * share).round()
        cell[cell[..., 3] < 6] = 0
        atlas[row * CELL:(row + 1) * CELL, column * CELL:(column + 1) * CELL] = cell

    for row, (name, count) in enumerate(SHEETS):
        snowy = Image.open(os.path.join(received, f"snow_{name}.png"))
        snow = cut_snow(snowy, Image.open(os.path.join(sent, f"tiles_{name}.png"))).convert("RGBa")
        unit = snow.width / SHEET_WIDTH
        columns = count // 2
        for index in range(count):
            x = (SHEET_WIDTH / 2 + COLUMN_STEP * (index % columns - (columns - 1) / 2)) * unit
            y, half = ROWS_Y[index // columns] * unit, TILE_HALF * unit
            cell = np.asarray(snow.resize((CELL, CELL), Image.Resampling.LANCZOS, box=(x - half, y - half, x + half, y + half)).convert("RGBA"))
            put(row, index, cell, inside)
            if name == "1_plain" and index in LAKE_FROM: # 산 줄의 남는 두 칸
                put(2, 8 + LAKE_FROM.index(index), cell, inside * ramp(away_from_center(), LAKE_BANK - 0.02, LAKE_BANK + 0.02))
    path = os.path.join(OUT, "weather", "snow_tiles.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(atlas).save(path, optimize=True)
    print(path, atlas.shape[1], atlas.shape[0], os.path.getsize(path))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
