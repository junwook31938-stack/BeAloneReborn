"""앱 실행 아이콘: 로고에서 글자와 나무틀을 빼고 텐트와 모닥불만 크게 쓴다.

사용법: python tools/art/app_icon.py <logo.png(2048x2048 원본)> <godot 폴더>
모닥불을 텐트 앞으로 옮겨 둥글게 잘려도 둘 다 온전히 남게 한다. numpy, Pillow, scipy, opencv가 필요하다.
"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

FIRE_BOX = (1120, 1130, 1475, 1615)  # 로고에서 모닥불이 있는 곳
FIRE_MOVE, FIRE_SCALE = (-222, 75), 1.12
LEFTOVERS = [(1230, 1100, 1390, 1330), (1405, 1350, 1650, 1500)]  # 옮긴 뒤 남는 불티와 통나무
CENTER, VIEW = (868, 1350), 890      # 둥근 아이콘에 보이는 원의 가운데와 지름


def soft(mask: np.ndarray, radius: float) -> np.ndarray:
    return ndimage.gaussian_filter(mask.astype(np.float32), radius)


def cut_fire(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    x0, y0, x1, y1 = FIRE_BOX
    part = rgb[y0:y1, x0:x1].astype(np.float32)
    high, low = part.max(2), part.min(2)
    solid = ((high - low) / np.maximum(high, 1) > 0.52) | (high < 165)
    solid[:1475 - y0, 1425 - x0:] = False  # 뒤에 겹친 통나무
    solid = ndimage.binary_closing(solid, iterations=5)
    labels, _ = ndimage.label(solid)
    sizes = np.bincount(labels.ravel())
    sizes[0] = 0
    solid = ndimage.binary_fill_holes(labels == sizes.argmax())
    return part, ndimage.binary_opening(solid, iterations=2)


def draw_scene(logo: Image.Image) -> Image.Image:
    """글자 없는 정사각형 풍경. 안드로이드 아이콘처럼 가운데 2/3만 보인다고 보고 넉넉히 그린다."""
    rgb = np.array(logo.convert("RGB"))
    fire, solid = cut_fire(rgb)
    x0, y0, x1, y1 = FIRE_BOX
    # 모닥불이 있던 자리를 둘레의 땅 색으로 메운다
    hole = np.zeros(rgb.shape[:2], np.uint8)
    hole[y0:y1, x0:x1] = ndimage.binary_dilation(solid, iterations=14) * 255
    for a, b, c, d in LEFTOVERS:
        hole[b:d, a:c] = 255
    known = 1.0 - ndimage.binary_dilation(hole > 0, iterations=4).astype(np.float32)
    known[rgb.min(2) < 120] = 0  # 검은 선의 색은 번지지 않게 뺀다
    near = soft(known, 42)[..., None] + 1e-4
    filled = np.dstack([soft(rgb[..., c] * known, 42) for c in range(3)]) / near
    cover = np.clip(soft(hole > 0, 5) * 1.15, 0, 1)[..., None]
    clean = rgb * (1 - cover) + filled * cover
    height, width = rgb.shape[:2]
    yy, xx = np.mgrid[0:height, 0:width]
    # 나무틀 바깥은 같은 색의 하늘과 땅으로 이어 그린다
    noise = np.random.default_rng(7)
    blot = np.array(Image.fromarray((noise.random((26, 26)) * 255).astype(np.uint8)).resize((width, height), Image.BICUBIC)).astype(np.float32) / 255 - 0.5
    ground = np.clip((yy - 1290 + blot * 70) / 90, 0, 1)[..., None]
    base = np.array([250, 243, 224.]) * (1 - ground) + (np.array([171, 184, 146.]) + blot[..., None] * 34) * ground
    inside = ((yy > 1045) | ((yy > 915) & (xx < 510))) & (xx > 345) & (xx < 1700) & (yy < 1425 + (xx - 345) * 0.575) & (yy < 1425 + (1700 - xx) * 0.575)
    keep = np.clip(soft(ndimage.binary_erosion(inside, iterations=30), 16), 0, 1)[..., None]
    scene = base * (1 - keep) + clean * keep
    # 모닥불을 조금 키워 텐트 앞에 놓는다
    size = (round(fire.shape[1] * FIRE_SCALE), round(fire.shape[0] * FIRE_SCALE))
    fire = cv2.resize(fire, size, interpolation=cv2.INTER_CUBIC)
    mask = soft(cv2.resize(solid.astype(np.float32), size) > 0.5, 1.3)[..., None]
    fx, fy = x0 + FIRE_MOVE[0], y0 + FIRE_MOVE[1] - (size[1] - (y1 - y0))
    spot = scene[fy:fy + size[1], fx:fx + size[0]]
    spot[:] = spot * (1 - mask) + fire * mask
    side = round(VIEW * 1.5)
    left, top = CENTER[0] - side // 2, CENTER[1] - side // 2
    padded = np.pad(scene, ((0, max(0, top + side - height)), (0, 0), (0, 0)), mode="reflect")
    return Image.fromarray(np.clip(padded[top:top + side, left:left + side], 0, 255).astype(np.uint8))


def main() -> None:
    out = Path(sys.argv[2]) / "assets/ui/icons"
    scene = draw_scene(Image.open(sys.argv[1]))
    full = scene.resize((432, 432), Image.LANCZOS).convert("RGBA")
    full.save(out / "app_icon_432.png")
    Image.new("RGBA", (432, 432), (250, 243, 224, 255)).save(out / "app_icon_background_432.png")
    # 테마 아이콘(안드로이드 13+)은 알파만 쓰므로 어두운 선과 불꽃만 남긴다
    pixels = np.array(full.convert("RGB")).astype(np.float32)
    ink = np.clip((176 - pixels @ np.array([0.30, 0.59, 0.11])) * 2.6, 0, 255)
    warm = np.clip((pixels[..., 0] - pixels[..., 2] - 105) * 3.2, 0, 255)
    yy, xx = np.mgrid[0:432, 0:432]
    fade = np.clip((140 - np.hypot(xx - 216, yy - 216)) / 14, 0, 1)
    mono = np.full((432, 432, 4), 255, np.uint8)
    mono[..., 3] = (np.maximum(ink, warm) * fade).astype(np.uint8)
    Image.fromarray(mono).save(out / "app_icon_monochrome_432.png")
    # 옛 안드로이드와 PC 창 아이콘: 보이는 부분만 둥근 네모로
    whole = full.crop((66, 66, 366, 366))
    corner = Image.new("L", (1200, 1200), 0)
    ImageDraw.Draw(corner).rounded_rectangle([0, 0, 1199, 1199], radius=230, fill=255)
    whole.putalpha(corner.resize((300, 300), Image.LANCZOS))
    whole.convert("RGBa").resize((192, 192), Image.LANCZOS).convert("RGBA").save(out / "app_icon_192.png")


if __name__ == "__main__":
    main()
