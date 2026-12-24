"""떠돌이 상인의 임시 말. 생존자 말을 좌우로 뒤집어 옷 색을 바꾸고 큰 짐을 얹는다. 실행: python merchant.py

사용자가 만든 그림을 받으면 pieces_import.py로 같은 파일을 덮어쓰고 이 파일은 지운다.
"""
import os

import numpy as np
from PIL import Image, ImageDraw

OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/art")
INK = (62, 40, 28, 255)


def recolor(image: Image.Image) -> Image.Image:
    """베이지 옷과 모자는 청록으로, 초록 바지는 자주색으로, 빨간 목도리는 노란색으로 바꾼다. 살색, 가죽, 선은 그대로 둔다."""
    pixels = np.asarray(image).astype(float)
    hsv = np.asarray(image.convert("RGB").convert("HSV")).astype(float)
    hue, saturation, value = hsv[..., 0] * 360 / 255, hsv[..., 1], hsv[..., 2]
    is_leg = np.arange(1024)[:, None] > 712
    cloth = (hue > 31) & (hue < 110) & (saturation > 60) & (value > 85)
    roll = (hue >= 60) & ~is_leg
    for mask, color in [
        (cloth & ~is_leg & ~roll, (92, 146, 148)),
        (cloth & (is_leg | roll), (150, 104, 122)),
        (((hue < 12) | (hue > 345)) & (saturation > 130) & (value > 140), (232, 186, 84)),
    ]:
        shade = value / np.median(value[mask])
        pixels[mask, :3] = np.clip(shade[mask][:, None] * np.array(color), 0, 255)
    return Image.fromarray(pixels.round().astype(np.uint8), "RGBA")


def draw_pack() -> Image.Image:
    """등 뒤의 높은 짐: 상자, 두루마리 천, 냄비"""
    scale = 2
    image = Image.new("RGBA", (1024 * scale, 1024 * scale))
    draw = ImageDraw.Draw(image)
    for shape, box, radius, color in [
        ("box", (640, 300, 880, 680), 36, "#a8713f"), ("box", (660, 170, 860, 320), 26, "#d9b978"),
        ("box", (620, 90, 900, 180), 44, "#c4594a"), ("box", (660, 420, 860, 440), 8, "#6d452b"),
        ("box", (660, 560, 860, 580), 8, "#6d452b"), ("oval", (820, 480, 950, 610), 0, "#8d979c"), ("oval", (850, 510, 920, 580), 0, "#b9c2c5"),
    ]:
        area = tuple(v * scale for v in box)
        if shape == "box":
            draw.rounded_rectangle(area, radius * scale, fill=color, outline=INK, width=13 * scale)
        else:
            draw.ellipse(area, fill=color, outline=INK, width=13 * scale)
    return image.resize((1024, 1024), Image.LANCZOS)


if __name__ == "__main__":
    player = Image.open(os.path.join(OUT, "enemies/piece_player.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    merchant = draw_pack()
    merchant.alpha_composite(recolor(player))
    merchant.save(os.path.join(OUT, "enemies/piece_merchant.png"))
