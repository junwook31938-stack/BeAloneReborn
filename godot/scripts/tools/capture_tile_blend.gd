extends SceneTree
## 타일 경계 섞기 전/후 스크린샷과 렌더링 성능을 측정하는 창 모드 스크립트.
## 실행: godot --path godot --script res://scripts/tools/capture_tile_blend.gd -- <출력 폴더 절대경로>

const WINDOW_SIZE: Vector2i = Vector2i(720, 720)
const HEX_SIZE: float = 72.0
const CAPTURE_WAIT_FRAMES: int = 4
const WARMUP_FRAMES: int = 5
const BENCH_FRAMES: int = 60


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_dir: String = _resolve_output_dir()
	var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(out_dir)
	if mkdir_err != OK and mkdir_err != ERR_ALREADY_EXISTS:
		push_error("출력 폴더를 만들 수 없습니다: %s (err=%d)" % [out_dir, mkdir_err])
		quit(1)
		return

	# 창 크기와 뷰포트 크기를 720x720으로 고정한다.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = WINDOW_SIZE
	root.size = WINDOW_SIZE
	DisplayServer.window_set_size(WINDOW_SIZE)
	await process_frame
	await RenderingServer.frame_post_draw

	var vp_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var grid: HexGrid = _build_test_grid()
	var view: HexMapView = HexMapView.new()
	view.auto_generate_demo_map = false
	view.hex_size = HEX_SIZE
	view.center_on_viewport = true
	view.follow_player = false
	view.motion_enabled = false
	view.blend_edges = false
	root.add_child(view)
	view.set_grid(grid)

	# 1) 경계 섞기 끔(before) 캡처 및 성능 측정
	await _capture_and_bench("before", false, view, vp_rid, out_dir.path_join("before.png"))

	# 2) 경계 섞기 켬(after) 캡처 및 성능 측정
	await _capture_and_bench("after", true, view, vp_rid, out_dir.path_join("after.png"))

	# 3) 번짐 폭을 넓힌 비교안
	view.TileBlend.width_ratio_base = 0.38
	await _capture_and_bench("wide", true, view, vp_rid, out_dir.path_join("wide.png"))

	quit(0)


func _resolve_output_dir() -> String:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if user_args.size() >= 1 and not user_args[0].strip_edges().is_empty():
		return user_args[0].strip_edges()
	push_warning("출력 폴더 인자가 없어 user://tile_blend_capture를 사용합니다.")
	return ProjectSettings.globalize_path("user://tile_blend_capture")


## 숲·평지·언덕·호수가 골고루 섞인 반지름 3 지도를 만든다 (적·시설·강·길 없음, 전체 가시).
func _build_test_grid() -> HexGrid:
	var grid: HexGrid = HexGrid.new(null)
	grid.map_seed = 2026
	grid.dynamic_expansion_enabled = false

	# 반지름 3(37칸): 2-way/3-way 지형 경계와 연결 호수(호수-호수 제외 확인용)가 모두 드러나게 배치한다.
	var layout: Dictionary = {
		# 중심 (반지름 0)
		Vector2i(0, 0): HexGrid.TERRAIN_PLAIN,
		# 1링 (6칸)
		Vector2i(1, 0): HexGrid.TERRAIN_LAKE,
		Vector2i(1, -1): HexGrid.TERRAIN_HILL,
		Vector2i(0, -1): HexGrid.TERRAIN_FOREST,
		Vector2i(-1, 0): HexGrid.TERRAIN_FOREST,
		Vector2i(-1, 1): HexGrid.TERRAIN_PLAIN,
		Vector2i(0, 1): HexGrid.TERRAIN_HILL,
		# 2링 (12칸)
		Vector2i(2, 0): HexGrid.TERRAIN_LAKE,
		Vector2i(1, 1): HexGrid.TERRAIN_LAKE,
		Vector2i(2, -1): HexGrid.TERRAIN_HILL,
		Vector2i(2, -2): HexGrid.TERRAIN_PLAIN,
		Vector2i(1, -2): HexGrid.TERRAIN_FOREST,
		Vector2i(0, -2): HexGrid.TERRAIN_FOREST,
		Vector2i(-1, -1): HexGrid.TERRAIN_FOREST,
		Vector2i(-2, 0): HexGrid.TERRAIN_PLAIN,
		Vector2i(-2, 1): HexGrid.TERRAIN_HILL,
		Vector2i(-2, 2): HexGrid.TERRAIN_HILL,
		Vector2i(-1, 2): HexGrid.TERRAIN_PLAIN,
		Vector2i(0, 2): HexGrid.TERRAIN_PLAIN,
		# 3링 (18칸)
		Vector2i(3, 0): HexGrid.TERRAIN_PLAIN,
		Vector2i(3, -1): HexGrid.TERRAIN_HILL,
		Vector2i(3, -2): HexGrid.TERRAIN_HILL,
		Vector2i(3, -3): HexGrid.TERRAIN_FOREST,
		Vector2i(2, -3): HexGrid.TERRAIN_FOREST,
		Vector2i(1, -3): HexGrid.TERRAIN_PLAIN,
		Vector2i(0, -3): HexGrid.TERRAIN_PLAIN,
		Vector2i(-1, -2): HexGrid.TERRAIN_HILL,
		Vector2i(-2, -1): HexGrid.TERRAIN_FOREST,
		Vector2i(-3, 0): HexGrid.TERRAIN_FOREST,
		Vector2i(-3, 1): HexGrid.TERRAIN_PLAIN,
		Vector2i(-3, 2): HexGrid.TERRAIN_HILL,
		Vector2i(-3, 3): HexGrid.TERRAIN_PLAIN,
		Vector2i(-2, 3): HexGrid.TERRAIN_LAKE,
		Vector2i(-1, 3): HexGrid.TERRAIN_LAKE,
		Vector2i(0, 3): HexGrid.TERRAIN_FOREST,
		Vector2i(1, 2): HexGrid.TERRAIN_FOREST,
		Vector2i(2, 1): HexGrid.TERRAIN_PLAIN,
	}

	for coord: Vector2i in layout:
		var terrain: StringName = layout[coord] as StringName
		grid.set_tile(coord, terrain, HexGrid.VisibilityState.VISIBLE)
	grid.player_coord = Vector2i.ZERO
	return grid


func _capture_and_bench(
	label: String,
	enabled: bool,
	view: HexMapView,
	vp_rid: RID,
	png_path: String
) -> void:
	view.blend_edges = enabled
	view.queue_redraw()
	await RenderingServer.frame_post_draw
	print("[%s] first_draw=%.3f ms" % [label, view.last_draw_usec / 1000.0])
	for _i: int in range(CAPTURE_WAIT_FRAMES):
		await RenderingServer.frame_post_draw

	var img: Image = root.get_texture().get_image()
	var save_err: Error = img.save_png(png_path)
	if save_err != OK:
		push_error("[%s] PNG 저장 실패: %s (err=%d)" % [label, png_path, save_err])
	else:
		print("[%s] saved: %s (%dx%d)" % [label, png_path, img.get_width(), img.get_height()])

	# 파이프라인·타이머 워밍업
	for _w: int in range(WARMUP_FRAMES):
		view.queue_redraw()
		await RenderingServer.frame_post_draw

	var draw_usec_sum: int = 0
	var cpu_ms_sum: float = 0.0
	var gpu_ms_sum: float = 0.0
	var draw_calls_sum: int = 0
	for _f: int in range(BENCH_FRAMES):
		view.queue_redraw()
		await RenderingServer.frame_post_draw
		draw_usec_sum += view.last_draw_usec
		cpu_ms_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		gpu_ms_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		draw_calls_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

	var n: float = float(BENCH_FRAMES)
	var avg_draw_ms: float = float(draw_usec_sum) / n / 1000.0
	var avg_cpu_ms: float = cpu_ms_sum / n
	var avg_gpu_ms: float = gpu_ms_sum / n
	var avg_draw_calls: float = float(draw_calls_sum) / n
	print(
		"[%s] frames=%d | _draw_cpu=%.3f ms | render_cpu=%.3f ms | render_gpu=%.3f ms | draw_calls=%.2f"
		% [label, BENCH_FRAMES, avg_draw_ms, avg_cpu_ms, avg_gpu_ms, avg_draw_calls]
	)
