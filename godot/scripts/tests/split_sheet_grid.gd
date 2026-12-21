extends SceneTree

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    var sheet_abs := ""
    var out_abs := ""
    for a in args:
        if a.begins_with("--sheet="):
            sheet_abs = a.trim_prefix("--sheet=")
        elif a.begins_with("--out="):
            out_abs = a.trim_prefix("--out=")

    var img := Image.load_from_file(sheet_abs)
    if img == null:
        push_error("시트 로드 실패: " + sheet_abs)
        quit(1)
        return
    img.convert(Image.FORMAT_RGBA8)

    var names := [
        ["card_wild_berries.png", "card_purification_tablets.png", "card_wild_herbs.png", "card_radio_clue.png"],
        ["card_stone.png", "card_wood_log.png", "card_flint.png", "card_campfire.png"],
        ["card_lockpick.png", "card_torch.png", "card_spear.png", "card_winter_coat.png"]
    ]

    var cols := 4
    var rows := 3
    var cell_w := float(img.get_width()) / float(cols)
    var cell_h := float(img.get_height()) / float(rows)

    DirAccess.make_dir_recursive_absolute(out_abs)
    for r in range(rows):
        for c in range(cols):
            var x := int(round(c * cell_w + cell_w * 0.03))
            var y := int(round(r * cell_h + cell_h * 0.02))
            var cw := int(round(cell_w * 0.94))
            var ch := int(round(cell_h * 0.96))
            var part := img.get_region(Rect2i(x, y, cw, ch))
            part.resize(504, 710, Image.INTERPOLATE_LANCZOS)
            var out_path := out_abs.path_join(names[r][c])
            if part.save_png(out_path) != OK:
                push_error("저장 실패: " + out_path)
                quit(1)
                return
            print("Saved: ", out_path)
    quit(0)
