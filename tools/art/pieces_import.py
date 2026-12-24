"""받은 말 그림(회색 배경)을 게임용 투명 PNG로 바꾼다. 실행: python pieces_import.py 원본폴더 [말 이름]

배경은 가장자리에서 이어진 회색만 지우므로 갑옷이나 바지의 회색은 남는다.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art")
SIZE = 1024
FOOT_Y = 912  # 발바닥이 놓이는 높이. 게임의 말 받침 가운데와 맞는다
INK = np.array([58.0, 42.0, 32.0])
BACKGROUND_TOLERANCE = 20.0
# 팔 안쪽처럼 선으로 막힌 배경. 바지나 갑옷과 색이 비슷해 자동으로 고르지 않고 원본 위치를 적는다
POCKETS = {"horde": [(730, 600), (720, 722)]}
# 말마다 (최대 높이, 최대 폭)
FIT = {
    "player": (850, 900), "zombie": (840, 900), "raider": (850, 900), "seeker": (885, 900),
    "horde": (830, 930), "hound": (720, 920), "deer": (850, 900), "merchant": (880, 920), "rabbit": (780, 900),
}


def cut_out(image: Image.Image, name: str) -> np.ndarray:
    rgb = np.asarray(image.convert("RGB")).astype(float)
    border = np.concatenate([rgb[:8].reshape(-1, 3), rgb[-8:].reshape(-1, 3)])
    background = np.median(border, 0)
    distance = np.sqrt(((rgb - background) ** 2).sum(2))
    labels, _ = ndi.label(distance < BACKGROUND_TOLERANCE)
    edge_labels = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    outside = np.isin(labels, edge_labels[edge_labels > 0])
    for x, y in POCKETS.get(name, []):
        if labels[y, x] == 0:
            raise ValueError(f"{name}: ({x}, {y})는 배경색이 아니다")
        outside |= labels == labels[y, x]
    # 가장 큰 덩어리만 남기면 오른쪽 아래 표시와 잡티가 사라진다
    solid, _ = ndi.label(~outside)
    figure = solid == np.bincount(solid.ravel())[1:].argmax() + 1
    # 경계 3픽셀은 잉크 선과 배경이 섞인 색이다. 섞인 비율을 투명도로 바꾸고 색은 잉크로 되돌린다
    axis = INK - background
    ratio = np.clip(((rgb - background) @ axis) / (axis @ axis), 0, 1)
    rim = figure & ndi.binary_dilation(~figure, iterations=3)
    alpha = figure.astype(float)
    mixed = rim & (np.sqrt(((rgb - (background + ratio[..., None] * axis)) ** 2).sum(2)) < 26)
    alpha[mixed] = np.clip((ratio[mixed] - 0.08) / 0.82, 0, 1)
    color = rgb.copy()
    color[mixed] = INK
    # 투명한 곳도 잉크색으로 채워 축소할 때 회색 테두리가 생기지 않게 한다
    color[~figure] = INK
    return np.dstack([color, alpha * 255]).round().astype(np.uint8)


def place(cut: np.ndarray, name: str) -> Image.Image:
    alpha = cut[..., 3] > 40
    rows, columns = np.where(alpha.any(1))[0], np.where(alpha.any(0))[0]
    top, bottom, left, right = rows[0], rows[-1] + 1, columns[0], columns[-1] + 1
    height, width = FIT[name]
    scale = min(height / (bottom - top), width / (right - left))
    feet = np.where(alpha[bottom - int((bottom - top) * 0.10):bottom].any(0))[0]
    foot_x = (feet[0] + feet[-1]) / 2
    figure = Image.fromarray(cut).crop((left, top, right, bottom))
    figure = figure.resize((round((right - left) * scale), round((bottom - top) * scale)), Image.Resampling.LANCZOS)
    x = round(SIZE / 2 - (foot_x - left) * scale)
    x = max(16, min(x, SIZE - 16 - figure.width))
    canvas = Image.new("RGBA", (SIZE, SIZE), (*INK.astype(int), 0))
    canvas.paste(figure, (x, FOOT_Y - figure.height))
    return canvas


if __name__ == "__main__":
    for piece in sys.argv[2:] or FIT:
        cut = cut_out(Image.open(os.path.join(sys.argv[1], f"piece_{piece}.png")), piece)
        placed = place(cut, piece)
        placed.save(os.path.join(OUT, "enemies", f"piece_{piece}.png"))
        print(piece, placed.getchannel("A").getbbox())
