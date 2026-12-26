"""메인 메뉴 그림: 사용자의 배경과 로고를 게임 크기로 맞추고, 버튼 틀·기록판·아이콘·앱 아이콘을 만든다.

사용법: python tools/art/menu_kit.py <원본 폴더> <✦ 견본(star_alpha_80.png)> <godot 폴더>
원본 폴더에는 main_menu_bg.png(2720x1530)와 logo.png(2048x2048, 투명 배경)가 있어야 한다.
버튼과 기록판은 9-slice라서 크기와 모서리 폭을 바꾸면 survival_hud.gd의 _create_menu_slice_style 호출도 맞춘다.
아이콘은 흰 모양만 그리고 색은 게임이 입힌다.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4  # 크게 그린 뒤 줄여 가장자리를 매끄럽게 한다
INK = (59, 36, 20)
WOOD_DARK, WOOD, WOOD_LIGHT = (84, 54, 30), (134, 96, 58), (176, 136, 90)
PAPERS = {  # 상태: (가운데, 가장자리)
    "normal": ((249, 238, 213), (226, 200, 156)),
    "hover": ((250, 218, 142), (214, 162, 78)),
    "pressed": ((150, 106, 64), (112, 74, 42)),
}


def remove_mark(image: Image.Image, star: np.ndarray, at: tuple[int, int]) -> Image.Image:
    """Gemini의 ✦ 표시는 흰색을 반투명하게 덮은 것이라 거꾸로 계산해 지운다."""
    pixels = np.array(image.convert("RGB")).astype(np.float32)
    x, y = at
    h, w = star.shape
    a = star[..., None]
    patch = pixels[y:y + h, x:x + w]
    pixels[y:y + h, x:x + w] = (patch - 255.0 * a) / np.maximum(1.0 - a, 0.05)
    return Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8))


def paper(size: tuple[int, int], center: tuple, edge: tuple, reach: float, seed: int) -> Image.Image:
    """가장자리로 갈수록 바랜 양피지. 얼룩은 작은 잡음을 키워 만든다."""
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / reach
    t = np.clip(dist, 0, 1) ** 0.6
    noise = np.random.default_rng(seed)
    blot = Image.fromarray((noise.random((max(2, h // 26), max(2, w // 26))) * 255).astype(np.uint8)).resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(9))
    grain = noise.normal(0, 1.6, (h, w))
    shade = (np.array(blot).astype(np.float32) / 255 - 0.5) * 16 + grain
    rgb = np.array(edge) + (np.array(center) - np.array(edge)) * t[..., None] + shade[..., None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert("RGBA")


def framed(size: tuple[int, int], colors: tuple, frame: int, corner: int, seed: int) -> Image.Image:
    """시안의 틀: 얇은 나무 테두리, 안쪽 가는 선, 네 모서리의 꺾인 덧판."""
    w, h = size[0] * SS, size[1] * SS
    f, c = frame * SS, corner * SS
    pad = 0
    body = paper(size, colors[0], colors[1], min(size) * 0.34, seed).resize((w, h), Image.BICUBIC)
    d = ImageDraw.Draw(body)
    box = (pad, pad, w - 1 - pad, h - 1 - pad)
    # 나무 테두리: 어두운 바깥선 → 나무색 → 밝은 결 → 어두운 안쪽 선
    d.rectangle(box, outline=WOOD_DARK, width=f)
    d.rectangle([box[0] + 2 * SS, box[1] + 2 * SS, box[2] - 2 * SS, box[3] - 2 * SS], outline=WOOD, width=f - 4 * SS)
    d.rectangle([box[0] + 4 * SS, box[1] + 4 * SS, box[2] - 4 * SS, box[3] - 4 * SS], outline=WOOD_LIGHT, width=2 * SS)
    gap = pad + f + 6 * SS
    line = tuple(int(v * 0.80) for v in colors[1])
    d.rectangle([gap, gap, w - 1 - gap, h - 1 - gap], outline=line, width=int(1.5 * SS))
    # 모서리 덧판은 왼쪽 위 하나를 그려 네 귀퉁이에 뒤집어 붙인다
    plate = Image.new("RGBA", (c, c), (0, 0, 0, 0))
    p = ImageDraw.Draw(plate)
    arm = f + 5 * SS
    shape = [(0, 0), (c - 1, 0), (c - 1 - 6 * SS, arm), (arm + 14 * SS, arm), (arm, arm + 14 * SS), (arm, c - 1 - 6 * SS), (0, c - 1)]
    p.polygon(shape, fill=WOOD_DARK)
    inner = [(3 * SS, 3 * SS), (c - 8 * SS, 3 * SS), (c - 11 * SS, arm - 3 * SS), (arm + 12 * SS, arm - 3 * SS), (arm - 3 * SS, arm + 12 * SS), (arm - 3 * SS, c - 11 * SS), (3 * SS, c - 8 * SS)]
    p.polygon(inner, fill=WOOD)
    p.line([(5 * SS, c - 12 * SS), (5 * SS, 5 * SS), (c - 12 * SS, 5 * SS)], fill=WOOD_LIGHT, width=2 * SS)
    for flip_x in (False, True):
        for flip_y in (False, True):
            part = plate
            if flip_x:
                part = part.transpose(Image.FLIP_LEFT_RIGHT)
            if flip_y:
                part = part.transpose(Image.FLIP_TOP_BOTTOM)
            body.alpha_composite(part, (w - c if flip_x else 0, h - c if flip_y else 0))
    # 바깥 모서리를 살짝 둥글게
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=6 * SS, fill=255)
    body.putalpha(ImageChops.multiply(body.getchannel("A"), mask))
    return body.resize(size, Image.LANCZOS)


class Glyph:
    """160x160 흰 모양. 좌표는 0~160."""

    def __init__(self) -> None:
        self.mask = Image.new("L", (160 * SS, 160 * SS), 0)
        self.d = ImageDraw.Draw(self.mask)

    @staticmethod
    def pts(points: list) -> list:
        return [(x * SS, y * SS) for x, y in points]

    def poly(self, points: list, on: int = 255) -> None:
        self.d.polygon(self.pts(points), fill=on)

    def line(self, points: list, width: float, on: int = 255) -> None:
        self.d.line(self.pts(points), fill=on, width=int(width * SS), joint="curve")
        for x, y in points:
            self.dot(x, y, width / 2, on)

    def dot(self, x: float, y: float, r: float, on: int = 255) -> None:
        self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=on)

    def rect(self, x0: float, y0: float, x1: float, y1: float, radius: float = 0, on: int = 255) -> None:
        self.d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS, y1 * SS], radius=radius * SS, fill=on)

    def image(self) -> Image.Image:
        alpha = self.mask.resize((160, 160), Image.LANCZOS)
        out = Image.new("RGBA", (160, 160), (255, 255, 255, 0))
        out.putalpha(alpha)
        return out


def cube(g: Glyph, cx: float, cy: float, r: float, pips: tuple, solid: bool) -> None:
    """위에서 비스듬히 본 주사위. solid면 면을 채우고 눈을 파낸다."""
    corner = [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in range(-90, 270, 60)]
    top, right, front_r, bottom, front_l, left = corner
    if solid:
        g.poly(corner)
        g.line(corner + [top], 5)
        gap = 4.5
        for end in (left, right, bottom):
            g.line([(cx, cy), end], gap, 0)
    else:
        g.poly(corner, 0)
        g.line(corner + [top], 7)
        for end in (left, right, bottom):
            g.line([(cx, cy), end], 6)
    faces = [(left, right, top), (left, bottom, front_l), (right, bottom, front_r)]
    for (a, b, far), count in zip(faces, pips):
        u, v = (a[0] - cx, a[1] - cy), (b[0] - cx, b[1] - cy)
        spots = {1: [(0.5, 0.5)], 2: [(0.27, 0.27), (0.73, 0.73)], 3: [(0.24, 0.24), (0.5, 0.5), (0.76, 0.76)]}[count]
        for s, t in spots:
            g.dot(cx + u[0] * s + v[0] * t, cy + u[1] * s + v[1] * t, r * 0.115, 0 if solid else 255)


def icons() -> dict:
    out = {}
    g = Glyph()
    cube(g, 107, 54, 40, (1, 2, 1), False)
    halo = [(60 + 57 * math.cos(math.radians(a)), 100 + 57 * math.sin(math.radians(a))) for a in range(-90, 270, 60)]
    g.poly(halo, 0)
    cube(g, 60, 100, 47, (1, 3, 2), True)
    out["icon_new_game"] = g.image()

    g = Glyph()
    tri = [(44, 26), (132, 80), (44, 134)]
    g.poly(tri)
    g.line(tri + [tri[0]], 9)
    out["icon_continue"] = g.image()

    g = Glyph()  # 우승컵
    for side in (-1, 1):
        g.d.ellipse([(80 + side * 38 - 24) * SS, 30 * SS, (80 + side * 38 + 24) * SS, 84 * SS], outline=255, width=9 * SS)
    g.poly([(42, 20), (118, 20), (113, 66), (98, 90), (62, 90), (47, 66)])
    g.rect(38, 14, 122, 28, 4)
    g.poly([(72, 88), (88, 88), (92, 118), (68, 118)])
    g.rect(52, 114, 108, 126, 3)
    g.rect(42, 130, 118, 146, 4)
    star = [(80 + r * math.sin(math.radians(i * 36)), 54 - r * math.cos(math.radians(i * 36))) for i, r in enumerate([17, 7.5] * 5)]
    g.poly(star, 0)
    out["icon_records"] = g.image()

    g = Glyph()  # 톱니
    for i in range(8):
        a = math.radians(i * 45)
        ux, uy, vx, vy = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        g.poly([(80 + ux * r + vx * s, 80 + uy * r + vy * s) for r, s in [(42, -16), (68, -11), (68, 11), (42, 16)]])
    g.dot(80, 80, 51)
    g.dot(80, 80, 23, 0)
    out["icon_settings"] = g.image()

    g = Glyph()  # 열린 문과 나가는 화살표
    g.rect(28, 18, 104, 142, 3)
    g.rect(76, 30, 94, 130, 0, 0)
    g.rect(94, 58, 106, 102, 0, 0)
    g.poly([(28, 18), (76, 34), (76, 152), (28, 142)])
    g.dot(66, 90, 5, 0)
    g.rect(84, 74, 124, 86)
    g.poly([(116, 56), (148, 80), (116, 104)])
    out["icon_quit"] = g.image()

    g = Glyph()  # 구름과 확인 표시
    for x, y, r in [(46, 96, 28), (76, 66, 34), (110, 78, 26), (122, 98, 24)]:
        g.dot(x, y, r)
    g.rect(44, 90, 124, 124, 6)
    g.line([(58, 90), (76, 108), (106, 72)], 11, 0)
    out["icon_autosave"] = g.image()
    return out


def clean_logo(image: Image.Image) -> Image.Image:
    """✦ 자리를 비우고, 로고 둘레만 남겨 자른다."""
    pixels = np.array(image.convert("RGBA"))
    pixels[1850:2010, 1850:2010, 3] = 0
    alpha = pixels[..., 3]
    alpha[alpha < 24] = 0
    out = Image.fromarray(pixels)
    return out.crop(out.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())


def fit(image: Image.Image, width: int, height: int) -> Image.Image:
    scale = min(width / image.width, height / image.height)
    # 투명한 곳의 색이 번지지 않게 알파를 곱한 채로 줄인다
    return image.convert("RGBa").resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS).convert("RGBA")


def on_canvas(image: Image.Image, size: int, base: Image.Image | None = None) -> Image.Image:
    canvas = base.copy() if base is not None else Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size - image.width) // 2, (size - image.height) // 2))
    return canvas


def main() -> None:
    source, star_path, godot = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    ui, slices, app = godot / "art/ui", godot / "art/ui/slices", godot / "assets/ui/icons"
    star = np.array(Image.open(star_path).convert("L")).astype(np.float32) / 255
    background = remove_mark(Image.open(source / "main_menu_bg.png"), star, (2560, 1370))
    background.resize((1920, 1080), Image.LANCZOS).save(ui / "main_menu_bg.png")

    logo = clean_logo(Image.open(source / "logo.png"))
    fit(logo, 1024, 1100).save(slices / "logo_badge.png")
    for i, state in enumerate(PAPERS):
        framed((740, 196), PAPERS[state], 15, 58, 11).save(slices / f"button_{state}.png")
    framed((675, 857), PAPERS["normal"], 15, 74, 23).save(slices / "panel_record.png")
    for name, image in icons().items():
        image.save(slices / f"{name}.png")

    # 앱 아이콘. 둥글게 잘려도 남는 가운데 66/108 안에 로고를 넣는다
    ground = paper((432, 432), (250, 240, 216), (224, 200, 160), 170, 5)
    ground.save(app / "app_icon_background_432.png")
    on_canvas(fit(logo, 272, 272), 432).save(app / "app_icon_432.png")
    # 테마 아이콘(안드로이드 13+)은 알파만 쓰므로 어두운 선과 글자만 남긴다
    small = fit(logo, 272, 272)
    ink = Image.new("RGBA", small.size, (0, 0, 0, 0))
    ink.putalpha(ImageChops.multiply(small.convert("RGB").convert("L").point(lambda v: int(max(0, min(255, (190 - v) * 2.4)))), small.getchannel("A")))
    on_canvas(ink, 432).save(app / "app_icon_monochrome_432.png")
    whole = on_canvas(fit(logo, 400, 400), 432, ground)
    mask = Image.new("L", (432, 432), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 431, 431], radius=80, fill=255)
    whole.putalpha(mask)
    whole.convert("RGBa").resize((192, 192), Image.LANCZOS).convert("RGBA").save(app / "app_icon_192.png")


if __name__ == "__main__":
    main()
