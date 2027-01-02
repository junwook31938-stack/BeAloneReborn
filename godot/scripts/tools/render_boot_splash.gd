extends SceneTree
## 휴대폰 대기화면 그림을 만든다. 메인 메뉴의 배경과 나무 테두리만 2340x1080으로 그려서,
## 대기화면에서 메뉴로 넘어갈 때 버튼만 생기게 한다. 메뉴 배경이나 테두리를 바꾸면 다시 돌린다.
## 창이 필요하다(--headless 안 됨): godot --path godot -s res://scripts/tools/render_boot_splash.gd

const OUT_PATH: String = "res://art/ui/splash_menu_phone.png"
const PHONE_PIXELS: Vector2i = Vector2i(2340, 1080)
const PHONE_CANVAS: Vector2i = Vector2i(1404, 648)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var hud: Node = main.get_node("SurvivalHUD")
	hud.auto_open_main_menu_on_ready = false
	root.add_child(main)
	current_scene = main
	for i in 10:
		await process_frame
	hud.open_main_menu()
	await process_frame

	var viewport: SubViewport = SubViewport.new()
	viewport.size = PHONE_PIXELS
	viewport.size_2d_override = PHONE_CANVAS
	viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for node_name: String in ["MainMenuBgArt", "MainMenuV8FrameOverlay"]:
		var node: Control = hud._main_menu_layer.get_node(node_name)
		hud._main_menu_layer.remove_child(node)
		viewport.add_child(node)
		node.set_anchors_preset(Control.PRESET_TOP_LEFT)
		node.position = Vector2.ZERO
		node.size = Vector2(PHONE_CANVAS)
		node.queue_redraw()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var error: Error = image.save_png(OUT_PATH)
	print("boot splash ", image.get_size(), " ", error_string(error))
	quit(0 if error == OK else 1)
