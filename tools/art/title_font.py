"""메뉴 제목 글씨체: Noto Serif KR/JP를 굵기 800으로 고정하고 쓰는 글자만 남긴다.

사용법: python tools/art/title_font.py <NotoSerifKR[wght].ttf> <NotoSerifJP[wght].ttf> <저장할 폴더>
원본은 github.com/google/fonts 의 ofl/notoserifkr, ofl/notoserifjp. 라이선스는 SIL OFL 1.1(상업 게임에 넣을 수 있다).
fonttools가 필요하다. 한글은 KS X 1001의 2350자, 한자는 JIS 제1·제2수준을 남긴다.
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

LATIN = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | {0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2026, 0x2192, 0x25B6, 0x25BC, 0x25B2, 0xD7}


def charset(encoding: str, leads: range) -> set[int]:
    found = set()
    for lead in leads:
        for trail in range(0xA1, 0xFF):
            try:
                found.update(map(ord, bytes([lead, trail]).decode(encoding)))
            except UnicodeDecodeError:
                pass
    return found


def build(source: str, target: Path, characters: set[int]) -> None:
    font = instancer.instantiateVariableFont(TTFont(source), {"wght": 800})
    options = subset.Options()
    options.layout_features = ["kern", "liga", "palt", "locl"]
    options.hinting = False
    options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
    cutter = subset.Subsetter(options)
    cutter.populate(unicodes=characters)
    cutter.subset(font)
    # 원본은 줄 높이가 글자의 1.44배라 창의 글이 아래로 밀린다. 기본 글씨체와 비슷하게 줄인다
    em = font["head"].unitsPerEm
    ascent, descent = round(em * 0.98), round(em * 0.24)
    font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap = ascent, -descent, 0
    font["OS/2"].sTypoAscender, font["OS/2"].sTypoDescender, font["OS/2"].sTypoLineGap = ascent, -descent, 0
    font["OS/2"].usWinAscent, font["OS/2"].usWinDescent = ascent, descent
    font.save(target)
    print(target.name, len(font.getBestCmap()), target.stat().st_size)


def main() -> None:
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    build(sys.argv[1], out / "menu_title_ko.ttf", LATIN | charset("euc_kr", range(0xB0, 0xC9)))
    build(sys.argv[2], out / "menu_title_ja.ttf", charset("euc_jp", range(0xA1, 0xF5)))


if __name__ == "__main__":
    main()
