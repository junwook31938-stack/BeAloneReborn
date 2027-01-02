"""버튼 시안(버튼 10종, 회색 배경)을 게임용 버튼 조각으로 바꾼다. 실행: python button_sheet.py 시안파일

조각은 화면 크기의 2배로 저장하고, 게임이 절반 크기로 알려 선명하게 그린다(UiV8Kit.sheet_button_style).
크림색은 시안에 없어 첫 번째(황금) 버튼의 안쪽을 양피지색으로 밝혀 만든다.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art/ui/buttons")
SIZE = (300, 112)
# 시안에서의 (열, 행)
PICKS = {"gold": (0, 0), "red": (0, 1), "green": (0, 3), "orange": (0, 2)}
PARCHMENT = np.array([249.0, 240.0, 216.0])


def main(path: str) -> None:
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(float)
    solid = ndi.binary_opening(rgb.max(2) - rgb.min(2) > 24, iterations=2)
    solid = ndi.binary_fill_holes(solid)
    labels, _ = ndi.label(solid)
    boxes = [b for b in ndi.find_objects(labels) if b[1].stop - b[1].start > rgb.shape[1] // 4]
    boxes.sort(key=lambda b: (b[1].start > rgb.shape[1] // 2, b[0].start))
    os.makedirs(OUT, exist_ok=True)
    rows = len(boxes) // 2
    for name, (column, row) in PICKS.items():
        box = boxes[column * rows + row]
        alpha = ndi.binary_erosion(labels[box] > 0, iterations=3) * 255
        tile = Image.fromarray(np.dstack([rgb[box], alpha]).astype(np.uint8))
        tile = tile.resize(SIZE, Image.Resampling.LANCZOS)
        tile.save(os.path.join(OUT, f"button_{name}.png"))
        print(name, box[1].stop - box[1].start, box[0].stop - box[0].start)
        if name == "gold":
            cream = np.asarray(tile).astype(float)
            inner = np.zeros(cream.shape[:2], bool)
            inner[18:-18, 22:-22] = True
            weight = ndi.gaussian_filter(inner.astype(float), 2.0)[..., None] * 0.72
            cream[..., :3] = cream[..., :3] * (1 - weight) + PARCHMENT * weight
            Image.fromarray(cream.round().astype(np.uint8)).save(os.path.join(OUT, "button_cream.png"))


if __name__ == "__main__":
    main(sys.argv[1])
