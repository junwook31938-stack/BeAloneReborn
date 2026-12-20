from pathlib import Path
from PIL import Image

SHEET_PATH = Path(r"E:\BeAlone_Project\BeAloneReborn\godot\assets\overlays\sheet.png")
OUT_DIR = Path(r"E:\BeAlone_Project\BeAloneReborn\godot\assets\overlays")
OUT_DIR.mkdir(parents=True, exist_ok=True)

names = [
    ["river_cap.png", "river_straight.png", "river_curve_wide.png", "river_curve_sharp.png", "river_hub.png"],
    ["road_cap.png",  "road_straight.png",  "road_curve_wide.png",  "road_curve_sharp.png",  "road_hub.png"],
]

img = Image.open(SHEET_PATH).convert("RGBA")
w, h = img.size
cell_w, cell_h = w // 5, h // 2

for row in range(2):
    for col in range(5):
        # 점선/라벨이 잘리지 않도록 좌우/상하 여백을 살짝 안쪽으로 잡음
        left = int(col * cell_w + cell_w * 0.04)
        right = int((col + 1) * cell_w - cell_w * 0.04)
        top = int(row * cell_h + cell_h * 0.06)
        bottom = int((row + 1) * cell_h - cell_h * 0.14)  # 하단 라벨(cap, straight 등) 제외

        crop = img.crop((left, top, right, bottom))

        # 흰색 배경(R,G,B >= 242)을 투명하게 변환
        px = crop.getdata()
        new_px = [
            (r, g, b, 0) if (r >= 242 and g >= 242 and b >= 242) else (r, g, b, a)
            for r, g, b, a in px
        ]
        crop.putdata(new_px)

        out_path = OUT_DIR / names[row][col]
        crop.save(out_path)
        print(f"Saved: {out_path} ({crop.size})")
