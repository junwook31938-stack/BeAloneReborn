"""받은 시트(회색 배경)를 특수 타일, 숲 타일, 폐가(오두막) 그림으로 자른다.

실행: python sheets_import.py 원본폴더 [special|forest|house]
원본은 docs/ui_refs의 Gemini_Generated_Image (3)~(6).png이다. 바꾸지 않고 읽기만 한다.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi

OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art")
SOURCE = "Gemini_Generated_Image (%d).png"
SIZE = 512
INK = np.array([58.0, 42.0, 32.0])
BACKGROUND_TOLERANCE = 20.0

# 그림 이름: (원본 번호, 자를 영역, 안쪽으로 비쳐야 하는 배경을 찾을 영역들)
SPECIAL = {
    "cliff_lookout": (3, (100, 180, 565, 690), [(270, 265, 425, 350)]),
    "pure_waterfall": (3, (595, 235, 1080, 685), []),
    "hot_spring": (3, (1115, 250, 1590, 680), []),
    "ancient_grove": (3, (1635, 180, 2070, 685), []),
    "radio_tower": (3, (170, 800, 520, 1360), [(170, 800, 440, 1190), (170, 1190, 366, 1360)]),
    "hospital": (3, (640, 840, 1040, 1355), []),
    "military_base": (3, (1105, 900, 1610, 1350), []),
    "contaminated_zone": (3, (1660, 925, 2075, 1345), []),
    "junkyard": (3, (2105, 950, 2600, 1325), []),
    "raider_village": (4, (200, 180, 1840, 1910), [(200, 1100, 1840, 1910)]),
}
SPECIAL_FIT = (341, 354) # 예전 특수 타일 그림이 차지하던 최대 폭과 높이
STEAM = (1300, 255, 1450, 420) # 온천 김. 외곽선이 없어 흰색 투명도로 바꾼다
HOUSE_COLUMNS = [324, 841, 1361, 1877, 2395]
HOUSE_ROWS = [(190, 700), (860, 1325)]
HOUSE_SCALE = 0.65 # 열 채의 크기 비율을 유지하려고 같은 배율을 쓴다
HOUSE_POCKETS = {5: [(2520, 455, 2610, 600)]}
FEET_Y = 408
# 시트에서 쓰지 않는 칸(왼쪽 위부터 1번). 사용자 결정 2026-12-25
FOREST_SKIP = {4, 5, 8} # 연못, 오솔길, 시냇물: 옆 칸에서 끊기고 진짜 강과 길로 보인다
HOUSE_SKIP = {2, 3} # 창문에 불이 켜져 있어 폐가와 맞지 않는다

HEX_CENTERS_X = [348.0, 845.9, 1343.8, 1841.7, 2339.6]
HEX_CENTERS_Y = [475.5, 1038.5]
HEX_RADIUS = 247.0
TILE_RADIUS = 230.0 # 게임은 반지름 213까지만 보여 주므로 시트의 갈색 테두리는 화면에 나오지 않는다


def read(folder: str, number: int) -> np.ndarray:
    return np.asarray(Image.open(os.path.join(folder, SOURCE % number)).convert("RGB")).astype(float)


def cut_out(rgb: np.ndarray, box: tuple, pockets: list, steam: tuple | None = None) -> Image.Image:
    """box 안의 그림 하나를 떼어 낸다. 좌표는 모두 원본 기준이다."""
    border = np.concatenate([rgb[:8].reshape(-1, 3), rgb[-8:].reshape(-1, 3)])
    background = np.median(border, 0)
    left, top, right, bottom = box
    rgb = rgb[top:bottom, left:right]
    distance = np.sqrt(((rgb - background) ** 2).sum(2))
    labels, _ = ndi.label(distance < BACKGROUND_TOLERANCE)
    edge = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    outside = np.isin(labels, edge[edge > 0])
    for x0, y0, x1, y1 in pockets:
        inside = labels[max(0, y0 - top):y1 - top, max(0, x0 - left):x1 - left]
        areas = np.bincount(inside.ravel())
        outside |= np.isin(labels, [k for k in range(1, len(areas)) if areas[k] >= 12])
    vapor = np.zeros(outside.shape, bool)
    if steam:
        light = (rgb.min(2) > background.mean() + 3) & (np.ptp(rgb, axis=2) < 14)
        window = np.zeros_like(vapor)
        window[steam[1] - top:steam[3] - top, steam[0] - left:steam[2] - left] = True
        # 바위는 잉크 선으로 막혀 있으므로 배경과 이어진 밝은 곳만 김이다
        ink_free, _ = ndi.label((light & window) | outside)
        vapor = (ink_free == ink_free[0, 0]) & window & ~outside
    solid, count = ndi.label(~outside & ~vapor)
    areas = np.bincount(solid.ravel())
    figure = np.isin(solid, [k for k in range(1, count + 1) if areas[k] > 60])
    # 경계 3픽셀은 잉크 선과 배경이 섞인 색이다. 섞인 비율을 투명도로 바꾸고 색은 잉크로 되돌린다
    axis = INK - background
    ratio = np.clip(((rgb - background) @ axis) / (axis @ axis), 0, 1)
    rim = figure & ndi.binary_dilation(~figure, iterations=3)
    mixed = rim & (np.sqrt(((rgb - (background + ratio[..., None] * axis)) ** 2).sum(2)) < 26)
    alpha = figure.astype(float)
    alpha[mixed] = np.clip((ratio[mixed] - 0.08) / 0.82, 0, 1)
    color = rgb.copy()
    color[mixed | ~figure] = INK
    alpha[vapor] = np.clip((rgb[vapor].mean(1) - background.mean()) / (255 - background.mean()) * 1.25, 0, 1)
    color[vapor] = 255
    return Image.fromarray(np.dstack([color, alpha * 255]).round().astype(np.uint8))


def scaled(image: Image.Image, scale: float) -> Image.Image:
    # 투명도를 곱한 채로 줄여야 가장자리에 다른 색이 번지지 않는다
    size = (round(image.width * scale), round(image.height * scale))
    return image.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")


def place(figure: Image.Image) -> Image.Image:
    """바닥 가운데에 세우고 옅은 그림자를 깐다. 받침이 없는 그림이 떠 보이지 않게 한다."""
    solid = np.asarray(figure)[..., 3] > 60
    feet = np.where(solid[-max(8, figure.height // 4):].any(0))[0]
    x = round((SIZE - figure.width) / 2)
    y = FEET_Y - figure.height
    shadow = Image.new("L", (SIZE, SIZE), 0)
    depth = max(14.0, (feet[-1] - feet[0]) * 0.15)
    ImageDraw.Draw(shadow).ellipse((x + feet[0] - 12, FEET_Y - depth * 1.5, x + feet[-1] + 16, FEET_Y + depth * 0.5), fill=95)
    canvas = Image.new("RGBA", (SIZE, SIZE), (40, 28, 18, 0))
    canvas.putalpha(shadow.filter(ImageFilter.GaussianBlur(7)))
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    layer.paste(figure, (x, y))
    return Image.alpha_composite(canvas, layer)


def trimmed(image: Image.Image) -> Image.Image:
    return image.crop(image.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())


def save(image: Image.Image, *parts: str) -> None:
    path = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, optimize=True)
    print(parts[-1], image.getchannel("A").getbbox())


def kept(skip: set) -> list:
    return [index for index in range(10) if index + 1 not in skip]


def special(folder: str) -> None:
    sheets = {number: read(folder, number) for number in (3, 4)}
    for name, (number, box, pockets) in SPECIAL.items():
        figure = trimmed(cut_out(sheets[number], box, pockets, STEAM if name == "hot_spring" else None))
        scale = min(SPECIAL_FIT[0] / figure.width, SPECIAL_FIT[1] / figure.height)
        save(place(scaled(figure, scale)), "miniatures", f"poi_{name}.png")


def house(folder: str) -> None:
    sheet = read(folder, 6)
    for number, index in enumerate(kept(HOUSE_SKIP), 1):
        top, bottom = HOUSE_ROWS[index // 5]
        center = HOUSE_COLUMNS[index % 5]
        box = (max(0, center - 250), top, center + 250, bottom)
        figure = trimmed(cut_out(sheet, box, HOUSE_POCKETS.get(index + 1, [])))
        save(place(scaled(figure, HOUSE_SCALE)), "miniatures", f"poi_house_v4_{number:02d}.png")


def forest(folder: str) -> None:
    sheet = Image.open(os.path.join(folder, SOURCE % 5)).convert("RGB")
    ratio = HEX_RADIUS / TILE_RADIUS
    corners = [(SIZE / 2 + TILE_RADIUS * np.sin(a), SIZE / 2 - TILE_RADIUS * np.cos(a)) for a in np.arange(6) * np.pi / 3]
    mask = Image.new("L", (SIZE * 4, SIZE * 4), 0)
    ImageDraw.Draw(mask).polygon([(x * 4, y * 4) for x, y in corners], fill=255)
    mask = mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    for number, index in enumerate(kept(FOREST_SKIP), 1):
        x, y = HEX_CENTERS_X[index % 5], HEX_CENTERS_Y[index // 5]
        half = SIZE / 2 * ratio
        tile = sheet.resize((SIZE, SIZE), Image.Resampling.LANCZOS, box=(x - half, y - half, x + half, y + half))
        tile.putalpha(mask)
        save(tile, "tiles", f"tile_forest_v4_{number:02d}.png")
        if number == 1:
            save(tile, "tiles", "tile_forest.png") # 번호 없는 그림은 01번의 복사본이다


if __name__ == "__main__":
    jobs = {"special": special, "forest": forest, "house": house}
    for job in sys.argv[2:] or jobs:
        jobs[job](sys.argv[1])
