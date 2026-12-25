"""받은 시트(회색 배경)를 특수 타일, 지형 타일, 시설과 이벤트 미니어처로 자른다.

실행: python sheets_import.py 원본폴더 [special|tiles|house|sites|tokens] (tiles와 sites 뒤에 이름을 적으면 그것만)
원본은 docs/ui_refs의 Gemini_Generated_Image (3)~(30).png이고, 이벤트 미니어처는 event_tokens_1.png, event_tokens_2.png,
mini_rest_sheet.png, 도시 타일은 tile_city_sheet.png이다. 뒤의 두 장은 ✦ 표시가 그림에 걸쳐 있어 미리 지운 것을 쓴다. 바꾸지 않고 읽기만 한다.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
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
HOUSE_SKIP = {2, 3} # 창문에 불이 켜져 있어 폐가와 맞지 않는다

# 시설: (원본 번호, 쓰는 칸들). 5열 2행이고 칸은 왼쪽 위부터 1번이다
SITES = {
    "lab": (22, (1, 4, 6, 7, 10)), # 2는 집, 3은 온실, 5는 텐트, 8은 자동차, 9는 무전탑으로 보인다
    "tent": (23, range(1, 11)),
    "supply_post": (24, (1, 2, 3, 5, 6, 7, 9)), # 4는 구호물자, 10은 초소 이벤트에 쓰고, 8은 텐트로 보인다
    "cave": (25, (1, 2, 3, 4, 6, 8, 10)), # 5는 모닥불을 피운 칸, 9는 둥지로 보이고, 7은 얼음이라 풀밭과 맞지 않는다
    "windmill": (26, range(1, 11)),
    "survivor_camp": (27, range(1, 11)),
    "nest": (28, range(1, 11)),
    "campfire": (29, range(1, 11)),
}
SITE_FIT = (341, 330)
# 이벤트 미니어처: 원본 이름과 칸 순서대로의 이벤트 이름(4열). evac_point는 대피 지점이다
TOKENS = {
    "event_tokens_1.png": ["vending_machine", "ruined_pharmacy", "wounded_stranger", "hunter_stand", "sunken_boat", "greenhouse", "lost_backpack", "locked_safe"],
    "event_tokens_2.png": ["raider_stash", "old_chapel", "crashed_helicopter", "stray_dog", "minefield", "rain_barrel", "old_mine", "cry_for_help"],
    "mini_rest_sheet.png": ["supply_cache", "golden_chest", "abandoned_bike", "noise_trap", "radio_clue", "abandoned_car", "checkpoint", "hunting_trail", "shrine_camp", "well_spring", "signal_flare", "evac_point"],
}
TOKENS_FROM_SITES = {"guard_post": (24, 10), "quarantine_crate": (24, 4)}
TOKEN_FIT = 380 # 게임이 1024 기준 (112, 112, 800, 800)을 잘라 쓴다. 512로 줄이면 400이다

# 타일 시트는 모두 5열 2행이고 육각형 위치가 같다(다른 시트는 LAYOUTS). 좌표는 폭 2688 기준이다
SHEET_WIDTH = 2688
HEX_CENTERS_X = [348.0, 845.9, 1343.8, 1841.7, 2339.6]
HEX_CENTERS_Y = [475.5, 1038.5]
HEX_RADIUS = 247.0
TILE_RADIUS = 230.0 # 게임은 반지름 213까지만 보여 주므로 시트의 갈색 테두리는 화면에 나오지 않는다
# 지형: [(원본 번호나 파일 이름, 쓰는 칸들)]. 칸은 왼쪽 위부터 1번이고, 적은 순서대로 _v4_01부터 번호가 붙는다
TILES = {
    # 연못, 오솔길, 시냇물 칸은 옆 칸에서 끊기고 진짜 강과 길로 보여 뺀다(사용자 결정 2026-12-25)
    "forest": [(5, (1, 2, 3, 6, 7, 9, 10)), (21, (5, 9, 10))],
    "plain": [(7, range(1, 11))],
    "hill": [(8, range(1, 11))], # (9)도 언덕이지만 가운데가 평평해 평지와 구별되지 않는다
    "hill_dry": [(17, (2, 5, 9))],
    # 가운데가 빈 2, 7번은 지나갈 수 있어 보여 뺀다. 눈은 바위색으로, 땅은 옆 지형의 색으로 바꾼다
    "mountain": [(10, (1, 3, 4, 5, 6, 8, 9, 10))],
    "mountain_dry": [(10, (1, 3, 4, 5, 6, 8, 9, 10))],
    "marsh": [(12, (1, 2, 3, 4, 5, 8, 9, 10))], # 6번은 다리, 7번은 시냇물
    "farmland": [(30, range(1, 11))], # 작물 하나에 한 장. 이어진 농지는 같은 작물로 그린다(hex_map_view의 _get_field_index)
    "ruins": [(14, range(1, 11))],
    "city": [("tile_city_sheet.png", range(1, 11))],
    "wasteland": [(17, (1, 3, 4, 6, 7, 8, 10))],
}
LAYOUTS = {"tile_city_sheet.png": ([282.0, 813.0, 1344.0, 1875.0, 2406.0], [433.5, 1081.0], 264.0)} # 육각형 자리가 다른 시트: (가로 가운데, 세로 가운데, 반지름)
SLAB = {17: (18.0, 241.0)} # 아래 옆면이 그려진 시트: (위로 옮길 거리, 육각형 반지름). 옆면이 화면에 나오지 않게 한다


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


# 폐가의 색 힌트: 지붕 색과 옆에 놓인 소품이 그 집에서 더 잘 나오는 물건을 알려 준다(loot_hint.gd). 힌트가 없는 집은 원래 색이다
ROOF_COLORS = {"medicine": (176, 78, 64), "food": (100, 140, 74), "tools": (78, 116, 160)}
STRAW = (186, 152, 92) # 초록 이엉은 식량 힌트로 보이므로 힌트가 없는 집에서는 짚 색으로 바꾼다
ROOFS = [ # 완성된 512 그림에서 지붕이 있는 자리
    [(215, 187), (333, 150), (398, 252), (258, 305), (201, 233), (215, 215)],
    [(125, 220), (175, 150), (178, 173), (202, 185), (225, 160), (225, 133), (327, 165), (253, 270)],
    [(171, 188), (307, 145), (359, 227), (401, 251), (272, 305), (225, 270)],
    [(180, 195), (327, 139), (398, 243), (253, 305)],
    [(200, 208), (310, 160), (350, 175), (380, 215), (389, 265), (265, 318), (255, 265), (235, 225)],
    [(192, 200), (220, 190), (220, 215), (245, 228), (265, 215), (263, 165), (330, 143), (397, 250), (258, 310), (192, 215)],
    [(117, 265), (185, 198), (230, 172), (320, 140), (340, 165), (399, 258), (262, 314), (225, 275), (187, 215), (125, 275)],
    [(187, 198), (215, 178), (320, 142), (395, 245), (260, 308)],
]
THATCHED = 7


def paint_roof(picture: Image.Image, polygon: list, color: tuple) -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon(polygon, fill=255)
    amount = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.5))).astype(float)[..., None] / 255
    p = np.asarray(picture).astype(float)
    weights = np.array([0.299, 0.587, 0.114])
    paint = np.array(color, float)
    light = (p[..., :3] @ weights)[..., None]
    roof_light = np.median(light[(amount[..., 0] > 0.9) & (light[..., 0] > 70)])
    painted = np.clip(light / roof_light, 0, 1.35) * paint # 판자와 기와의 선과 명암은 그대로 둔다
    p[..., :3] = p[..., :3] * (1 - amount) + painted * amount
    return Image.fromarray(np.clip(p, 0, 255).round().astype(np.uint8))


def hint_prop(kind: str) -> Image.Image:
    """집 앞에 놓는 소품: 구급 상자, 채소 상자, 공구함. 네 배로 그려 줄인다."""
    ink = (*INK.astype(int), 255)
    image = Image.new("RGBA", (400, 360), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    front, side, top = {"medicine": ((240, 234, 220), (204, 196, 180), (252, 249, 240)), "food": ((190, 138, 84), (156, 108, 62), (120, 82, 48)), "tools": ((74, 122, 178), (52, 92, 142), (112, 156, 204))}[kind]
    if kind != "food":
        draw.line([(120, 120), (120, 60), (290, 60), (290, 120)], fill=ink, width=26, joint="curve")
    else:
        for x, y, size, color in ((80, 70, 50, (208, 74, 54)), (150, 48, 54, (232, 168, 62)), (225, 58, 52, (112, 162, 70)), (290, 84, 44, (208, 74, 54))):
            draw.ellipse((x - size, y - size + 40, x + size, y + size + 40), fill=(*color, 255), outline=ink, width=13)
    draw.polygon([(25, 130), (75, 95), (380, 95), (330, 130)], fill=(*top, 255) if kind != "food" else None)
    draw.polygon([(330, 130), (380, 95), (380, 285), (330, 335)], fill=(*side, 255), outline=ink, width=13)
    if kind != "food":
        draw.polygon([(25, 130), (75, 95), (380, 95), (330, 130)], fill=(*top, 255), outline=ink, width=13)
    draw.rectangle((20, 130, 334, 340), fill=(*front, 255), outline=ink, width=14)
    if kind == "medicine":
        draw.rectangle((150, 160, 204, 312), fill=(70, 146, 82, 255))
        draw.rectangle((101, 209, 253, 263), fill=(70, 146, 82, 255))
    elif kind == "food":
        for y in (198, 268):
            draw.line([(24, y), (330, y)], fill=ink, width=11)
    else:
        draw.line([(24, 200), (330, 200)], fill=ink, width=11)
        draw.rectangle((150, 178, 204, 232), fill=(226, 186, 84, 255), outline=ink, width=11)
    return image.convert("RGBa").resize((92, 83), Image.Resampling.LANCZOS).convert("RGBA")


def house(folder: str) -> None:
    sheet = read(folder, 6)
    for number, index in enumerate(kept(HOUSE_SKIP), 1):
        top, bottom = HOUSE_ROWS[index // 5]
        center = HOUSE_COLUMNS[index % 5]
        box = (max(0, center - 250), top, center + 250, bottom)
        figure = trimmed(cut_out(sheet, box, HOUSE_POCKETS.get(index + 1, [])))
        picture = place(scaled(figure, HOUSE_SCALE))
        for kind, color in ROOF_COLORS.items():
            hinted = paint_roof(picture, ROOFS[number - 1], color)
            hinted.alpha_composite(hint_prop(kind), (330, 338))
            save(hinted, "miniatures", f"poi_house_{kind}_v4_{number:02d}.png")
        if number == THATCHED:
            picture = paint_roof(picture, ROOFS[number - 1], STRAW)
        save(picture, "miniatures", f"poi_house_v4_{number:02d}.png")



def grid_cells(rgb: np.ndarray, columns: int, rows: int = 2, marked: bool = True) -> list:
    """회색 바탕에 떨어져 놓인 그림들을 칸 순서대로 잘라 돌려준다."""
    background = np.median(rgb[:8].reshape(-1, 3), 0)
    unit = rgb.shape[1] / 2720
    if marked:
        rgb[round(1315 * unit):round(1425 * unit), round(2505 * unit):round(2615 * unit)] = background # 오른쪽 아래 표시
    near = ndi.binary_dilation((np.sqrt(((rgb - background) ** 2).sum(2)) > 40)[::4, ::4], iterations=4)
    labels, count = ndi.label(near)
    areas = np.bincount(labels.ravel())
    boxes = [box for k, box in enumerate(ndi.find_objects(labels), 1) if areas[k] > 1500]
    assert len(boxes) == columns * rows, f"그림이 {len(boxes)}개로 나뉘었다"
    boxes.sort(key=lambda b: b[0].start + b[0].stop)
    cells = []
    for row in (boxes[k:k + columns] for k in range(0, len(boxes), columns)):
        for box in sorted(row, key=lambda b: b[1].start):
            y, x = (slice(max(0, s.start * 4 - 8), s.stop * 4 + 8) for s in box)
            cells.append(rgb[y, x])
    return cells


GLOW = {"fire": np.array([255.0, 158.0, 70.0]), "slime": np.array([190.0, 235.0, 90.0])}


def cut_glowing(rgb: np.ndarray, glow: str | None) -> Image.Image:
    """그림 하나를 떼어 낸다. 불과 점액 둘레의 번진 빛은 그 빛깔의 투명도로 바꾼다."""
    background = np.median(np.concatenate([rgb[:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3)]), 0)
    distance = np.sqrt(((rgb - background) ** 2).sum(2))
    # 그림 안쪽으로 비치는 배경. 회색으로 칠한 돌과 쇠는 배경색에서 조금 더 벗어나 있다
    pockets, _ = ndi.label(distance < 9)
    areas = np.bincount(pockets.ravel())
    means = np.bincount(pockets.ravel(), distance.ravel()) / np.maximum(areas, 1)
    holes = np.isin(pockets, [k for k in range(1, len(areas)) if areas[k] > 120 and means[k] < 5.2])
    clear = holes | (distance < BACKGROUND_TOLERANCE)
    halo = np.zeros_like(clear)
    if glow:
        axis = GLOW[glow] - background
        amount = np.clip(((rgb - background) @ axis) / (axis @ axis), 0, 1)
        off = np.sqrt(((rgb - (background + amount[..., None] * axis)) ** 2).sum(2))
        halo = (off < 26) & (amount < 0.5)
    labels, _ = ndi.label(clear | halo)
    seeds = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1], labels[holes]]))
    outside = np.isin(labels, seeds[seeds > 0])
    solid, count = ndi.label(~outside)
    areas = np.bincount(solid.ravel())
    figure = np.isin(solid, [k for k in range(1, count + 1) if areas[k] > 60])
    ink = INK - background
    ratio = np.clip(((rgb - background) @ ink) / (ink @ ink), 0, 1)
    rim = figure & ndi.binary_dilation(~figure, iterations=3)
    mixed = rim & (np.sqrt(((rgb - (background + ratio[..., None] * ink)) ** 2).sum(2)) < 26)
    alpha = figure.astype(float)
    alpha[mixed] = np.clip((ratio[mixed] - 0.08) / 0.82, 0, 1)
    color = rgb.copy()
    color[mixed | ~figure] = INK
    if glow:
        lit = outside & halo & (amount > 0.03)
        alpha[lit] = amount[lit]
        color[lit | (outside & ~lit & ~mixed)] = GLOW[glow]
    return Image.fromarray(np.dstack([color, alpha * 255]).round().astype(np.uint8))


def site_cells(folder: str, number: int) -> list:
    rgb = read(folder, number)
    if number == 24: # 7번 매점의 붉은 십자는 쓸 수 없는 표장이라 흰 벽으로 지운다
        region = rgb[1190:1300, 880:976]
        red = ndi.binary_dilation(region[..., 0] - region[..., 1] > 40, iterations=3)
        region[red] = np.median(region[~red], 0)
    return grid_cells(rgb, 5)


def sites(folder: str, names: list) -> None:
    for name in names or SITES:
        number, cells = SITES[name]
        glow = {"campfire": "fire", "survivor_camp": "fire", "nest": "slime"}.get(name)
        pictures = site_cells(folder, number)
        for order, one in enumerate(cells, 1):
            figure = trimmed(cut_glowing(pictures[one - 1], glow))
            scale = min(SITE_FIT[0] / figure.width, SITE_FIT[1] / figure.height)
            picture = place(scaled(figure, scale))
            save(picture, "miniatures", f"poi_{name}_v4_{order:02d}.png")
            if order == 1:
                save(picture, "miniatures", f"poi_{name}.png") # 칸이 없는 화면에서 쓰는 01번의 복사본


def tokens(folder: str) -> None:
    figures = {}
    for sheet, events in TOKENS.items():
        rgb = np.asarray(Image.open(os.path.join(folder, sheet)).convert("RGB")).astype(float)
        figures.update(zip(events, grid_cells(rgb, 4, len(events) // 4, sheet != "mini_rest_sheet.png")))
    for event, (number, one) in TOKENS_FROM_SITES.items():
        figures[event] = site_cells(folder, number)[one - 1]
    for event, picture in figures.items():
        figure = trimmed(cut_glowing(picture, "fire" if event == "evac_point" else None))
        figure = scaled(figure, TOKEN_FIT / max(figure.size))
        canvas = Image.new("RGBA", (SIZE, SIZE), (*INK.astype(int), 0))
        canvas.paste(figure, ((SIZE - figure.width) // 2, (SIZE - figure.height) // 2))
        save(canvas, "tokens", f"token_{event}.png")


SMEARED = {7, 8, 21} # 9번 칸 아래에 흰 얼룩이 남은 시트


def open_sheet(folder: str, number: int | str) -> Image.Image:
    sheet = Image.open(os.path.join(folder, number if isinstance(number, str) else SOURCE % number)).convert("RGB")
    if number in SMEARED: # 왼쪽 위의 풀밭을 옮겨 덮는다
        x, y, w, h = [round(v * sheet.width / 2720) for v in (1836, 1222, 54, 62)]
        patch = sheet.crop((x - 30, y - 34, x - 30 + w, y - 34 + h))
        soft = Image.new("L", (w, h), 0)
        ImageDraw.Draw(soft).ellipse((5, 4, w - 5, h - 4), fill=255)
        sheet.paste(patch, (x, y), soft.filter(ImageFilter.GaussianBlur(3)))
    return sheet


def hexagon_mask() -> Image.Image:
    corners = [(SIZE / 2 + TILE_RADIUS * np.sin(a), SIZE / 2 - TILE_RADIUS * np.cos(a)) for a in np.arange(6) * np.pi / 3]
    mask = Image.new("L", (SIZE * 4, SIZE * 4), 0)
    ImageDraw.Draw(mask).polygon([(x * 4, y * 4) for x, y in corners], fill=255)
    return mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def cell(sheet: Image.Image, number: int | str, index: int) -> Image.Image:
    unit = sheet.width / SHEET_WIDTH
    columns, rows, plain_radius = LAYOUTS.get(number, (HEX_CENTERS_X, HEX_CENTERS_Y, HEX_RADIUS))
    lift, radius = SLAB.get(number, (0.0, plain_radius))
    x, y = columns[index % 5] * unit, (rows[index // 5] - lift) * unit
    half = SIZE / 2 * radius / TILE_RADIUS * unit
    if x < half or x + half > sheet.width: # 자를 네모가 시트 밖으로 나가면 여백을 붙인다. 육각형 밖이라 보이지 않는다
        margin = int(half) + 1
        sheet = ImageOps.expand(sheet, margin)
        x, y = x + margin, y + margin
    return sheet.resize((SIZE, SIZE), Image.Resampling.LANCZOS, box=(x - half, y - half, x + half, y + half))


def blur(values: np.ndarray, sigma: float) -> np.ndarray:
    return ndi.gaussian_filter(values, (sigma, sigma) + (0,) * (values.ndim - 2), mode="reflect")


def recolor_mountain(tile: Image.Image, dry: bool) -> Image.Image:
    p = np.asarray(tile).astype(np.float32)
    light = p.mean(2, keepdims=True)
    # 눈: 밝고 푸른 곳. 산에 눈을 그리지 않는 규칙에 맞춰 밝은 바위색으로 눌러 준다
    snow = np.clip((p[..., 2:] - p[..., :1] + 9) / 12, 0, 1) * np.clip((light - 118) / 30, 0, 1)
    rock = np.array([1.05, 1.0, 0.95], np.float32) * (132 + (light - 140) * 0.3)
    p = p * (1 - blur(snow, 1.0)) + rock * blur(snow, 1.0)
    light = p.mean(2, keepdims=True)
    if dry: # 황무지 옆: 전체를 붉은 흙빛으로
        p = p * 0.45 + light * np.array([1.22, 0.98, 0.76], np.float32) * 0.55
    else: # 풀밭 옆: 누런 땅만 풀빛으로
        ground = blur(np.clip((p[..., :1] - p[..., 2:] - 34) / 16, 0, 1) * np.clip((light - 80) / 30, 0, 1), 1.2)
        p = p * (1 - ground) + light * np.array([1.06, 1.12, 0.62], np.float32) * ground
    return Image.fromarray(np.clip(p, 0, 255).astype(np.uint8))


# 호수: 시트(11)는 칸마다 물색과 물가 모양이 달라 이어 붙일 수 없다. 물 부분만 오려 한 색으로 맞춘 뒤 섞고,
# 물가는 여섯 변에 고르게 두른다(hex_map_view의 _draw_connected_lake가 뭍 쪽 변의 물가만 골라 쓴다)
WATER_PATCHES = [(0, -95, -65, 190, 100), (3, -110, -75, 170, 100), (5, -190, 10, 380, 110), (6, -190, -115, 380, 120), (8, -120, -55, 240, 110)]
WATER_COLOR = np.array([94.0, 157.0, 187.0], np.float32)
SHORE = 0.80 # 물가선의 자리(가운데 0, 변 1)


def water(sheet: Image.Image, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    total, weight = np.zeros((SIZE, SIZE, 3), np.float32), np.full((SIZE, SIZE, 1), 1e-4, np.float32)
    grid = [(x, y) for y in range(20, SIZE + 60, 84) for x in range(0, SIZE + 120, 130)]
    for x, y in grid:
        index, left, top, width, height = WATER_PATCHES[rng.integers(len(WATER_PATCHES))]
        x0, y0 = HEX_CENTERS_X[index % 5] + left, HEX_CENTERS_Y[index // 5] + top
        part = np.asarray(sheet.crop([round(v) for v in (x0, y0, x0 + width, y0 + height)])).astype(np.float32)
        if rng.random() < 0.5:
            part = part[:, ::-1]
        part = part - blur(part, 26) # 물결 선과 붓 자국만 남긴다
        yy, xx = np.mgrid[:part.shape[0], :part.shape[1]]
        soft = np.minimum(np.minimum(xx, part.shape[1] - 1 - xx) / 40, np.minimum(yy, part.shape[0] - 1 - yy) / 24).clip(0, 1)[..., None] ** 2 + 1e-5
        x, y = int(x + rng.integers(-25, 26) - part.shape[1] / 2), int(y + rng.integers(-12, 13) - part.shape[0] / 2)
        a, b, c, d = max(x, 0), max(y, 0), min(x + part.shape[1], SIZE), min(y + part.shape[0], SIZE)
        if a < c and b < d:
            own = (slice(b - y, d - y), slice(a - x, c - x))
            total[b:d, a:c] += (part * soft)[own]
            weight[b:d, a:c] += soft[own]
    return WATER_COLOR + total / weight


def shore(sheet_water: np.ndarray, grass: np.ndarray, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[:SIZE, :SIZE].astype(np.float32) - SIZE / 2
    apothem = 213.0 * np.sqrt(3) / 2
    # 변 쪽으로 잰 거리. 최댓값 대신 부드러운 최댓값을 써서 모서리가 둥글다
    away = 20 * np.log(sum(np.exp((np.cos(a) * xx + np.sin(a) * yy) / 20) for a in np.arange(6) * np.pi / 3))
    wave = blur(rng.standard_normal((SIZE, SIZE)).astype(np.float32), 22)
    away = away + wave / wave.std() * 5 - SHORE * apothem # 0이 물가선, 밖이 +
    out = sheet_water * (1 - 0.16 * np.clip(1 + away / 26, 0, 1)[..., None]) # 물가 아래 그늘
    line = lambda at, half: np.clip(half + 0.7 - np.abs(away - at), 0, 1)[..., None]
    broken = np.clip(blur(rng.standard_normal((SIZE, SIZE)).astype(np.float32), 14) * 60 + 0.4, 0, 1)[..., None]
    for at, strength in ((-11, 0.75), (-21, 0.45)): # 잔물결
        out = out * (1 - line(at, 1.0) * broken * strength) + np.array([214, 236, 238], np.float32) * line(at, 1.0) * broken * strength
    speck = blur(rng.standard_normal((SIZE, SIZE)).astype(np.float32), 2)[..., None] * 60
    for start, color in ((0, (150, 118, 84)), (7, (208, 180, 130))): # 흙 둑, 모래
        inside = np.clip(away - start + 0.5, 0, 1)[..., None]
        out = out * (1 - inside) + (np.array(color, np.float32) + speck) * inside
    edge = away - 19 - blur(rng.standard_normal((SIZE, SIZE)).astype(np.float32), 5) * 45
    inside = np.clip(edge + 0.5, 0, 1)[..., None]
    out = out * (1 - inside) + grass * inside
    for value, half, strength in ((away, 1.3, 0.9), (edge, 0.7, 0.75)): # 갈색 펜선
        pen = np.clip(half + 0.7 - np.abs(value), 0, 1)[..., None] * strength
        out = out * (1 - pen) + np.array([74, 52, 36], np.float32) * pen
    return out


def lakes(folder: str) -> None:
    sheet, plain = (open_sheet(folder, n) for n in (11, 7))
    mask = hexagon_mask()
    for order in range(10):
        surface = water(sheet, 100 + order)
        grass = np.asarray(cell(plain, 7, (2, 4, 9)[order % 3])).astype(np.float32)
        for terrain, picture in (("lake_open", surface), ("lake", shore(surface, grass, 200 + order))):
            tile = Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8))
            tile.putalpha(mask)
            save(tile, "tiles", f"tile_{terrain}_v4_{order + 1:02d}.png")
            if terrain == "lake" and order == 0:
                save(tile, "tiles", "tile_lake.png")


def river(folder: str) -> None:
    """이웃한 강이 없는 강 칸 하나짜리 그림: 새 평지 위에 지금 쓰는 곧은 강 조각을 얹는다."""
    tile = cell(open_sheet(folder, 7), 7, 4).convert("RGBA")
    piece = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art/overlays/river_straight_v4_01.png")
    tile.alpha_composite(Image.open(piece).convert("RGBA"))
    tile.putalpha(hexagon_mask())
    save(tile, "tiles", "tile_river.png")


def tiles(folder: str, names: list) -> None:
    mask = hexagon_mask()
    if not names or "lake" in names:
        lakes(folder)
    if not names or "river" in names:
        river(folder)
    for terrain in [t for t in names or TILES if t in TILES]:
        order = 0
        for number, cells in TILES[terrain]:
            sheet = open_sheet(folder, number)
            for one in cells:
                order += 1
                tile = cell(sheet, number, one - 1)
                if number == 10:
                    tile = recolor_mountain(tile, terrain.endswith("_dry"))
                tile.putalpha(mask)
                save(tile, "tiles", f"tile_{terrain}_v4_{order:02d}.png")
                if terrain == "forest" and order == 1:
                    save(tile, "tiles", "tile_forest.png") # 번호 없는 그림은 01번의 복사본이다


if __name__ == "__main__":
    job = sys.argv[2] if len(sys.argv) > 2 else ""
    if job in ("", "special"):
        special(sys.argv[1])
    if job in ("", "house"):
        house(sys.argv[1])
    if job in ("", "tiles"):
        tiles(sys.argv[1], sys.argv[3:])
    if job in ("", "sites"):
        sites(sys.argv[1], sys.argv[3:])
    if job in ("", "tokens"):
        tokens(sys.argv[1])
