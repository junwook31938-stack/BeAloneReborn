"""받은 단색 기호 한 장을 가방 탭 아이콘 네 개로 나눈다. 실행: python tab_icons_import.py bag_tab_icons.png

어두운 잉크만 남기고 흰색 투명 PNG로 저장한다. 색은 게임(UiGlyph)이 입힌다.
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art")
NAMES = ["use", "craft", "dismantle", "relic"]  # 왼쪽부터
SIZE = 256
MARGIN = 6

gray = np.asarray(Image.open(sys.argv[1]).convert("L")).astype(float)
paper, ink = np.median(gray), np.percentile(gray, 1)
cover = np.clip((paper - 12 - gray) / (paper - 12 - ink - 6), 0, 1)  # 종이 얼룩은 0, 잉크는 1
columns = np.where((cover > 0.5).any(0))[0]
gaps = np.where(np.diff(columns) > 60)[0]
starts, ends = [columns[0], *columns[gaps + 1]], [*(columns[gaps] + 1), columns[-1] + 1]
assert len(starts) == len(NAMES), f"기호가 {len(starts)}개로 나뉘었다"
for name, left, right in zip(NAMES, starts, ends):
    rows = np.where((cover[:, left:right] > 0.5).any(1))[0]
    alpha = Image.fromarray((cover[rows[0] - 2:rows[-1] + 3, left - 2:right + 2] * 255).round().astype(np.uint8))
    alpha.thumbnail((SIZE - MARGIN * 2, SIZE - MARGIN * 2), Image.Resampling.LANCZOS)
    mask = Image.new("L", (SIZE, SIZE), 0)
    mask.paste(alpha, ((SIZE - alpha.width) // 2, (SIZE - alpha.height) // 2))
    icon = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    icon.putalpha(mask)
    icon.save(os.path.join(OUT, "ui/icons", f"tab_{name}.png"))
    print(name, mask.getbbox())
