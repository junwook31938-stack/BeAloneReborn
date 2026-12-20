class_name HexMapView
extends Node2D
## HexGrid 상태를 2D CanvasItem(Compatibility 렌더러 호환)으로 렌더링하고 클릭 이동을 연결한다.
##
## 설계 원칙:
## - 게임 규칙은 HexGrid와 GameState에 위임하고, 이 스크립트는 렌더링과 포인터 입력만 처리한다.
## - Autoload GameState가 없어도 파싱/씬 실행/테스트에서 크래시 나지 않도록 방어적으로 연결한다.

signal tile_clicked(coord: Vector2i)
signal tile_hovered(summary: Dictionary)
signal tile_selected(summary: Dictionary)
signal player_moved(coord: Vector2i)
signal move_rejected(coord: Vector2i, reason: StringName)

const TERRAIN_COLORS: Dictionary = {
	&"plain": Color(0.56, 0.67, 0.43, 1.0),
	&"forest": Color(0.24, 0.44, 0.27, 1.0),
	&"hill": Color(0.67, 0.56, 0.37, 1.0),
	&"mountain": Color(0.45, 0.46, 0.50, 1.0),
	&"water": Color(0.24, 0.45, 0.64, 1.0),
	&"river": Color(0.18, 0.50, 0.74, 1.0),
}

const TERRAIN_SHORT_LABELS: Dictionary = {
	&"plain": "P",
	&"forest": "F",
	&"hill": "H",
	&"mountain": "M",
	&"water": "W",
	&"river": "R",
}

const COLOR_UNEXPLORED: Color = Color(0.11, 0.12, 0.15, 1.0)
const COLOR_FOG_OVERLAY: Color = Color(0.08, 0.10, 0.14, 0.28)
const COLOR_BORDER_DEFAULT: Color = Color(0.18, 0.20, 0.24, 0.9)
const COLOR_BORDER_IMPASSABLE: Color = Color(0.12, 0.13, 0.16, 0.95)
const COLOR_IMPASSABLE_HATCH: Color = Color(0.08, 0.09, 0.12, 0.46)
const COLOR_BORDER_MOVABLE: Color = Color(0.95, 0.86, 0.42, 0.95)
const COLOR_BORDER_BLOCKED: Color = Color(0.92, 0.44, 0.30, 0.80)
const COLOR_BORDER_SELECTED: Color = Color(0.38, 0.84, 0.98, 0.95)
const COLOR_BORDER_HOVER: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_TEXT_SHADOW: Color = Color(0.04, 0.05, 0.07, 0.88)
const COLOR_PLAYER_HALO: Color = Color(0.07, 0.08, 0.10, 0.92)
const COLOR_PLAYER_OUTER: Color = Color(0.96, 0.36, 0.28, 1.0)
const COLOR_PLAYER_INNER: Color = Color(1.0, 0.95, 0.90, 1.0)

const COLOR_RISK_SAFE: Color = Color(0.45, 0.88, 0.55, 0.95)
const COLOR_RISK_MEDIUM: Color = Color(0.96, 0.76, 0.32, 0.95)
const COLOR_RISK_HIGH: Color = Color(0.96, 0.38, 0.34, 0.95)
const COLOR_FORAGE_MARK: Color = Color(0.68, 0.95, 0.62, 0.95)
const COLOR_EVENT_HINT: Color = Color(1.0, 0.82, 0.32, 0.98)
const COLOR_RIVER_BANK: Color = Color(0.11, 0.34, 0.54, 0.86)
const COLOR_RIVER_FLOW: Color = Color(0.32, 0.72, 0.94, 0.94)
const COLOR_RIVER_HIGHLIGHT: Color = Color(0.72, 0.92, 1.0, 0.55)
const COLOR_ROAD_EDGE: Color = Color(0.36, 0.30, 0.22, 0.88)
const COLOR_ROAD_SURFACE: Color = Color(0.72, 0.65, 0.52, 0.92)
const DEFAULT_DRAG_THRESHOLD_PX: float = 12.0
const TILE_TEXTURE_DIR: String = "res://assets/tiles/"
const TERRAIN_TEXTURE_FALLBACKS: Dictionary = {
	&"water": [&"water", &"lake", &"river"],
}

@export var hex_size: float = 48.0:
	set(value):
		hex_size = maxf(8.0, value)
		queue_redraw()

@export var map_radius: int = 3
@export var map_seed: int = 2026
@export var auto_generate_demo_map: bool = true
@export var center_on_viewport: bool = true
@export var follow_player: bool = false
@export var drag_threshold_px: float = DEFAULT_DRAG_THRESHOLD_PX
@export var two_step_tap_move: bool = true
@export var show_tile_labels: bool = true
@export var show_legend: bool = true

var grid: HexGrid = null
var _game_state: Node = null
var _has_hovered_coord: bool = false
var _hovered_coord: Vector2i = Vector2i.ZERO
var _has_selected_coord: bool = false
var _selected_coord: Vector2i = Vector2i.ZERO
# GDD [UI-01]: 플레이어가 한 번 이상 밟았던 타일 기록 (현재 위치 제외 시 "이미 지나간 타일")
var _visited_coords: Dictionary = {}
var _interaction_locked: bool = false

# 자유 시점 드래그 패닝 및 12px 드래그/탭 구분 상태
var _pan_offset: Vector2 = Vector2.ZERO
var _is_pointer_down: bool = false
var _is_dragging: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_last_pos: Vector2 = Vector2.ZERO
var _active_touch_index: int = -1
var _tile_texture_cache: Dictionary = {}
var _tile_texture_path_cache: Dictionary = {}


func _ready() -> void:
	_bind_game_state(_find_autoload_game_state())

	if grid == null:
		var created_grid: HexGrid = HexGrid.new(_game_state)
		set_grid(created_grid)
		if auto_generate_demo_map:
			grid.generate_demo_map(map_radius, map_seed)

	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(queue_redraw):
		viewport.size_changed.connect(queue_redraw)

	queue_redraw()


func _exit_tree() -> void:
	_unbind_game_state()
	_unbind_grid_signals()


func set_grid(new_grid: HexGrid) -> void:
	_unbind_grid_signals()
	grid = new_grid
	if grid == null:
		queue_redraw()
		return

	if _game_state != null and is_instance_valid(_game_state):
		grid.set_game_state(_game_state)

	if not grid.player_moved.is_connected(_on_grid_player_moved):
		grid.player_moved.connect(_on_grid_player_moved)
	if not grid.move_rejected.is_connected(_on_grid_move_rejected):
		grid.move_rejected.connect(_on_grid_move_rejected)
	if not grid.visibility_changed.is_connected(queue_redraw):
		grid.visibility_changed.connect(queue_redraw)
	if not grid.grid_changed.is_connected(queue_redraw):
		grid.grid_changed.connect(queue_redraw)

	_has_selected_coord = grid.has_tile(grid.player_coord)
	_selected_coord = grid.player_coord
	_visited_coords.clear()
	center_on_player()
	if _has_selected_coord:
		_visited_coords[grid.player_coord] = true
		tile_selected.emit(get_tile_summary(_selected_coord))

	queue_redraw()


func is_tile_visited(coord: Vector2i) -> bool:
	if grid != null and grid.has_method("has_visited") and bool(grid.call("has_visited", coord)):
		return true
	return _visited_coords.has(coord)


func is_tile_passed(coord: Vector2i) -> bool:
	if grid != null and grid.has_method("is_already_passed"):
		return bool(grid.call("is_already_passed", coord))
	return grid != null and _visited_coords.has(coord) and coord != grid.player_coord


func is_near_river(coord: Vector2i) -> bool:
	if grid == null:
		return false
	if grid.has_method("is_near_river"):
		return bool(grid.call("is_near_river", coord))
	return false


func set_interaction_locked(locked: bool) -> void:
	_interaction_locked = locked


func is_interaction_locked() -> bool:
	return _interaction_locked


func reset_visited_tiles() -> void:
	_visited_coords.clear()
	if grid != null:
		if grid.has_method("reset_visit_history"):
			grid.call("reset_visit_history", true)
		if grid.has_tile(grid.player_coord):
			_visited_coords[grid.player_coord] = true
	queue_redraw()


func get_tile_summary(coord: Vector2i) -> Dictionary:
	if grid == null:
		return {"valid": false, "coord": coord}
	var summary: Dictionary = grid.get_tile_summary(coord, _game_state)
	var visited: bool = is_tile_visited(coord)
	var passed: bool = is_tile_passed(coord)
	summary["visited"] = visited
	summary["already_passed"] = passed
	summary["passed_label"] = "이미 지나간 타일" if passed else ""
	summary["near_river"] = is_near_river(coord)
	return summary


func get_tile_visual_spec(coord: Vector2i) -> Dictionary:
	if grid == null or not grid.has_tile(coord):
		return {"valid": false, "coord": coord}

	var visibility: HexGrid.VisibilityState = grid.get_visibility(coord)
	var is_unexplored: bool = visibility == HexGrid.VisibilityState.UNEXPLORED
	var is_visible: bool = visibility == HexGrid.VisibilityState.VISIBLE
	var passable: bool = grid.is_passable(coord)
	var block_reason: StringName = grid.get_move_block_reason(coord, _game_state)
	var can_move: bool = block_reason == &""
	var is_adjacent_blocked: bool = (
		not is_unexplored
		and passable
		and not can_move
		and (block_reason == &"insufficient_ap" or block_reason == &"inventory_over_limit")
	)

	var border_role: StringName = &"default"
	var border_color: Color = COLOR_BORDER_DEFAULT
	var border_width: float = 1.5
	if not is_unexplored and not passable:
		border_role = &"impassable"
		border_color = COLOR_BORDER_IMPASSABLE
	elif can_move:
		border_role = &"movable"
		border_color = COLOR_BORDER_MOVABLE
		border_width = 2.8
	elif is_adjacent_blocked:
		border_role = &"blocked"
		border_color = COLOR_BORDER_BLOCKED
		border_width = 2.1

	var risk_level: StringName = &"" if is_unexplored else grid.get_risk_level(coord)
	var risk_color: Color = _get_risk_color(risk_level)
	var label_text: String = "?"
	var tex_path: String = ""
	var has_tex: bool = false
	if not is_unexplored:
		var terrain: StringName = grid.get_terrain(coord)
		var short_code: String = str(TERRAIN_SHORT_LABELS.get(terrain, "?"))
		var cost: int = grid.get_move_cost(coord)
		label_text = "%s %d" % [short_code, cost] if cost >= 0 else "%s X" % short_code
		tex_path = get_tile_texture_path(terrain)
		has_tex = get_tile_texture(terrain) != null

	return {
		"valid": true,
		"coord": coord,
		"visibility": visibility,
		"visibility_name": grid.get_visibility_name(coord),
		"fill_color": _get_tile_fill_color(coord, visibility),
		"has_texture": has_tex,
		"texture_path": tex_path,
		"border_role": border_role,
		"border_color": border_color,
		"border_width": border_width,
		"risk_level": risk_level,
		"risk_color": risk_color,
		"show_impassable_hatch": (not is_unexplored) and (not passable),
		"show_forage_marker": (not is_unexplored) and grid.is_forageable(coord),
		"show_event_marker": is_visible and grid.has_event_hint(coord),
		"label_text": label_text,
		"is_player_tile": coord == grid.player_coord,
		"already_passed": is_tile_passed(coord),
		"is_selected": _has_selected_coord and coord == _selected_coord,
		"is_hovered": _has_hovered_coord and coord == _hovered_coord,
		"visit_count": 0 if is_unexplored else grid.get_visit_count(coord),
		"poi_type": HexGrid.POI_NONE if is_unexplored else grid.get_poi_type(coord),
		"poi_label": "" if is_unexplored else grid.get_poi_label(coord),
		"drop_count": -1 if is_unexplored else grid.get_remaining_drop_count(coord),
		"depleted": false if is_unexplored else grid.is_tile_depleted(coord),
		"has_road": false if is_unexplored else grid.is_road_tile(coord),
		"river_mask": 0 if is_unexplored else grid.get_river_connection_mask(coord),
		"road_mask": 0 if is_unexplored else grid.get_road_connection_mask(coord),
	}


func get_focused_tile_summary() -> Dictionary:
	if grid == null:
		return {"valid": false}
	if _has_hovered_coord and grid.has_tile(_hovered_coord):
		return get_tile_summary(_hovered_coord)
	if _has_selected_coord and grid.has_tile(_selected_coord):
		return get_tile_summary(_selected_coord)
	if grid.has_tile(grid.player_coord):
		return get_tile_summary(grid.player_coord)
	return {"valid": false}


func set_game_state(game_state: Node) -> void:
	_bind_game_state(game_state)
	if grid != null:
		grid.set_game_state(_game_state)
	queue_redraw()


func get_pan_offset() -> Vector2:
	return _pan_offset


func set_pan_offset(offset: Vector2) -> void:
	_pan_offset = offset
	queue_redraw()


func pan_by(delta: Vector2) -> Vector2:
	_pan_offset += delta
	queue_redraw()
	return _pan_offset


## 플레이어 현재 위치가 뷰포트 중앙에 오도록 패닝 오프셋을 재정렬한다.
func center_on_player() -> Vector2:
	if grid == null:
		_pan_offset = Vector2.ZERO
	elif follow_player:
		_pan_offset = Vector2.ZERO
	else:
		_pan_offset = -HexGrid.axial_to_pixel(grid.player_coord, hex_size)
	queue_redraw()
	return _pan_offset


func has_selected_coord() -> bool:
	return _has_selected_coord and grid != null and grid.has_tile(_selected_coord)


func get_selected_coord() -> Vector2i:
	if has_selected_coord():
		return _selected_coord
	return grid.player_coord if grid != null else Vector2i.ZERO


## 현재 선택된 타일로 이동을 시도한다 (HUD [이동] 버튼 및 2단계 탭 공용).
func try_move_to_selected() -> bool:
	if grid == null:
		return false
	if _interaction_locked:
		move_rejected.emit(grid.player_coord, &"modal_locked")
		return false
	if not has_selected_coord() or _selected_coord == grid.player_coord:
		return false
	var moved: bool = grid.try_move_to(_selected_coord, _game_state)
	tile_selected.emit(get_tile_summary(_selected_coord))
	queue_redraw()
	return moved


func get_map_origin() -> Vector2:
	var base_origin: Vector2 = Vector2.ZERO
	if center_on_viewport and is_inside_tree():
		base_origin = get_viewport_rect().size * 0.5
	if follow_player and grid != null:
		return base_origin - HexGrid.axial_to_pixel(grid.player_coord, hex_size) + _pan_offset
	return base_origin + _pan_offset


func pixel_to_coord(local_position: Vector2) -> Vector2i:
	return HexGrid.pixel_to_axial(local_position - get_map_origin(), hex_size)


func coord_to_pixel(coord: Vector2i) -> Vector2:
	return get_map_origin() + HexGrid.axial_to_pixel(coord, hex_size)


func handle_pointer_press(local_pos: Vector2) -> void:
	_is_pointer_down = true
	_is_dragging = false
	_drag_start_pos = local_pos
	_drag_last_pos = local_pos


func handle_pointer_move(local_pos: Vector2) -> bool:
	if _is_pointer_down:
		var threshold: float = maxf(1.0, drag_threshold_px)
		if not _is_dragging and local_pos.distance_to(_drag_start_pos) >= threshold:
			_is_dragging = true
		if _is_dragging:
			var delta: Vector2 = local_pos - _drag_last_pos
			_drag_last_pos = local_pos
			if delta != Vector2.ZERO:
				_pan_offset += delta
				queue_redraw()
			return true
		_drag_last_pos = local_pos
		return false

	if grid != null:
		var coord: Vector2i = pixel_to_coord(local_pos)
		var next_has_hover: bool = grid.has_tile(coord)
		if next_has_hover != _has_hovered_coord or (next_has_hover and coord != _hovered_coord):
			_has_hovered_coord = next_has_hover
			_hovered_coord = coord
			tile_hovered.emit(get_tile_summary(_hovered_coord) if _has_hovered_coord else get_focused_tile_summary())
			queue_redraw()
	return false


func handle_pointer_release(local_pos: Vector2) -> Dictionary:
	if not _is_pointer_down:
		return {"action": &"none", "dragged": false, "moved": false}
	var was_dragging: bool = _is_dragging
	if not was_dragging and local_pos.distance_to(_drag_start_pos) >= maxf(1.0, drag_threshold_px):
		was_dragging = true
	_is_pointer_down = false
	_is_dragging = false
	_active_touch_index = -1
	if was_dragging:
		return {"action": &"drag", "dragged": true, "moved": false, "pan_offset": _pan_offset}
	if grid == null:
		return {"action": &"none", "dragged": false, "moved": false}
	return handle_tile_tap(pixel_to_coord(local_pos))


## 2단계 탭(two_step_tap_move=true) 처리: 1회 탭=선택+프리뷰, 이미 선택된 인접 타일 재탭=이동 실행.
func handle_tile_tap(clicked_coord: Vector2i) -> Dictionary:
	if grid == null:
		return {"action": &"none", "dragged": false, "moved": false}
	if _interaction_locked:
		move_rejected.emit(grid.player_coord, &"modal_locked")
		return {"action": &"locked", "dragged": false, "moved": false, "coord": clicked_coord}
	if not grid.has_tile(clicked_coord):
		return {"action": &"none", "dragged": false, "moved": false, "coord": clicked_coord}

	var was_already_selected: bool = _has_selected_coord and _selected_coord == clicked_coord
	_has_selected_coord = true
	_selected_coord = clicked_coord
	tile_clicked.emit(clicked_coord)

	if two_step_tap_move:
		if was_already_selected and clicked_coord != grid.player_coord:
			var moved: bool = grid.try_move_to(clicked_coord, _game_state)
			tile_selected.emit(get_tile_summary(_selected_coord))
			queue_redraw()
			return {"action": &"move", "dragged": false, "moved": moved, "coord": clicked_coord}
		tile_selected.emit(get_tile_summary(_selected_coord))
		queue_redraw()
		return {"action": &"select", "dragged": false, "moved": false, "coord": clicked_coord}

	var moved_direct: bool = grid.try_move_to(clicked_coord, _game_state)
	tile_selected.emit(get_tile_summary(_selected_coord))
	queue_redraw()
	return {"action": &"move", "dragged": false, "moved": moved_direct, "coord": clicked_coord}


func _unhandled_input(event: InputEvent) -> void:
	if grid == null or not is_inside_tree():
		return

	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		var local_touch_pos: Vector2 = to_local(touch_event.position)
		if touch_event.pressed:
			if _active_touch_index == -1:
				_active_touch_index = touch_event.index
				handle_pointer_press(local_touch_pos)
		elif touch_event.index == _active_touch_index:
			handle_pointer_release(local_touch_pos)
		return

	if event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag
		if drag_event.index == _active_touch_index:
			handle_pointer_move(to_local(drag_event.position))
		return

	if event is InputEventMouseMotion:
		handle_pointer_move(get_local_mouse_position())
		return

	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				handle_pointer_press(get_local_mouse_position())
			else:
				handle_pointer_release(get_local_mouse_position())


func _draw() -> void:
	if grid == null:
		return

	var origin: Vector2 = get_map_origin()
	var coords: Array[Vector2i] = grid.get_all_coords()

	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(10, int(roundf(hex_size * 0.28)))

	for coord: Vector2i in coords:
		var spec: Dictionary = get_tile_visual_spec(coord)
		var center: Vector2 = origin + HexGrid.axial_to_pixel(coord, hex_size)
		var corners: PackedVector2Array = HexGrid.get_hex_corners(center, hex_size - 1.5)
		var visibility: HexGrid.VisibilityState = int(spec.get("visibility", HexGrid.VisibilityState.UNEXPLORED)) as HexGrid.VisibilityState
		var fill_color: Color = Color(spec.get("fill_color", COLOR_UNEXPLORED))

		draw_colored_polygon(corners, fill_color)
		if visibility != HexGrid.VisibilityState.UNEXPLORED:
			var tile_tex: Texture2D = get_tile_texture(grid.get_terrain(coord))
			if tile_tex != null:
				var tex_tint: Color = Color.WHITE if visibility == HexGrid.VisibilityState.VISIBLE else Color(0.55, 0.58, 0.65, 1.0)
				draw_polygon(corners, PackedColorArray([tex_tint]), _build_hex_uvs(corners, center, hex_size - 1.5), tile_tex)

		if visibility == HexGrid.VisibilityState.EXPLORED:
			draw_colored_polygon(corners, COLOR_FOG_OVERLAY)
		elif visibility == HexGrid.VisibilityState.UNEXPLORED:
			if show_tile_labels and font != null:
				_draw_shadowed_string(
					font,
					center + Vector2(-hex_size * 0.35, font_size * 0.35),
					"?",
					HORIZONTAL_ALIGNMENT_CENTER,
					hex_size * 0.7,
					font_size,
					Color(0.42, 0.46, 0.54, 0.62)
				)

		# GDD v0.3.3: 강물(연속 물줄기) 및 평지 도로 자동 타일링 연결 스트로크 렌더링
		if visibility != HexGrid.VisibilityState.UNEXPLORED:
			var is_vis_tile: bool = (visibility == HexGrid.VisibilityState.VISIBLE)
			var river_mask: int = int(spec.get("river_mask", 0))
			if river_mask != 0:
				_draw_connected_river(coord, center, origin, river_mask, is_vis_tile)
			var road_mask: int = int(spec.get("road_mask", 0))
			if bool(spec.get("has_road", false)) and road_mask != 0:
				_draw_connected_road(coord, center, origin, road_mask, is_vis_tile)

		# 통행 불가 지형 사선 해치 표시 (탐사/가시 상태에서만)
		if bool(spec.get("show_impassable_hatch", false)):
			_draw_impassable_hatch(center, visibility == HexGrid.VisibilityState.VISIBLE)

		var outline: PackedVector2Array = _close_polygon(corners)
		var border_color: Color = Color(spec.get("border_color", COLOR_BORDER_DEFAULT))
		var border_width: float = float(spec.get("border_width", 1.5))
		draw_polyline(outline, border_color, border_width, true)

		# 위험도·채집 가능·이벤트 징후 마커 (가시/탐사 구분, Fog 시 은은하게 감쇠)
		if visibility != HexGrid.VisibilityState.UNEXPLORED:
			var marker_alpha: float = 1.0 if visibility == HexGrid.VisibilityState.VISIBLE else 0.48
			_draw_tile_markers(coord, center, visibility, marker_alpha, font, font_size)

		if show_tile_labels and font != null and visibility != HexGrid.VisibilityState.UNEXPLORED:
			var label: String = str(spec.get("label_text", "?"))
			var text_color: Color = (
				Color(0.97, 0.98, 0.99, 0.96)
				if visibility == HexGrid.VisibilityState.VISIBLE
				else Color(0.80, 0.83, 0.88, 0.68)
			)
			# 플레이어 타일에서는 중앙 마커와 겹치지 않게 라벨을 하단 중앙으로 배치
			var is_player_tile: bool = bool(spec.get("is_player_tile", false))
			var label_y_offset: float = hex_size * 0.58 if is_player_tile else font_size * 0.35
			_draw_shadowed_string(
				font,
				center + Vector2(-hex_size * 0.45, label_y_offset),
				label,
				HORIZONTAL_ALIGNMENT_CENTER,
				hex_size * 0.9,
				maxi(9, font_size - (1 if is_player_tile else 0)),
				text_color
			)

	# 선택 타일 내부 링 강조 (이동 가능 노란 테두리·호버 흰 테두리와 분리)
	if _has_selected_coord and grid.has_tile(_selected_coord):
		var sel_center: Vector2 = origin + HexGrid.axial_to_pixel(_selected_coord, hex_size)
		var sel_corners: PackedVector2Array = HexGrid.get_hex_corners(sel_center, hex_size - 5.2)
		draw_polyline(_close_polygon(sel_corners), COLOR_BORDER_SELECTED, 2.4, true)

	# 호버 타일 외곽 강조 테두리
	if _has_hovered_coord and grid.has_tile(_hovered_coord):
		var hover_center: Vector2 = origin + HexGrid.axial_to_pixel(_hovered_coord, hex_size)
		var hover_corners: PackedVector2Array = HexGrid.get_hex_corners(hover_center, hex_size - 1.5)
		draw_polyline(_close_polygon(hover_corners), COLOR_BORDER_HOVER, 3.0, true)

	# 플레이어 위치 마커 (배경 대비용 어두운 후광 링 포함)
	if grid.has_tile(grid.player_coord):
		var player_pos: Vector2 = origin + HexGrid.axial_to_pixel(grid.player_coord, hex_size)
		draw_circle(player_pos, hex_size * 0.30, COLOR_PLAYER_HALO)
		draw_circle(player_pos, hex_size * 0.24, COLOR_PLAYER_OUTER)
		draw_circle(player_pos, hex_size * 0.10, COLOR_PLAYER_INNER)

	if show_legend and font != null and is_inside_tree():
		_draw_compact_legend(font)


func _draw_connected_river(
	coord: Vector2i,
	center: Vector2,
	origin: Vector2,
	river_mask: int,
	is_visible_tile: bool
) -> void:
	var alpha: float = 1.0 if is_visible_tile else 0.52
	var bank_col: Color = COLOR_RIVER_BANK
	var flow_col: Color = COLOR_RIVER_FLOW
	var hi_col: Color = COLOR_RIVER_HIGHLIGHT
	bank_col.a *= alpha
	flow_col.a *= alpha
	hi_col.a *= alpha
	var bank_w: float = maxf(6.0, hex_size * 0.28)
	var flow_w: float = maxf(4.0, hex_size * 0.19)
	var hi_w: float = maxf(1.5, hex_size * 0.055)

	draw_circle(center, bank_w * 0.50, bank_col)
	draw_circle(center, flow_w * 0.50, flow_col)
	for i: int in range(HexGrid.AXIAL_DIRECTIONS.size()):
		if (river_mask & (1 << i)) == 0:
			continue
		var nb_center: Vector2 = origin + HexGrid.axial_to_pixel(coord + HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		var edge_mid: Vector2 = center.lerp(nb_center, 0.5)
		draw_line(center, edge_mid, bank_col, bank_w, true)
		draw_line(center, edge_mid, flow_col, flow_w, true)
		draw_line(center, edge_mid, hi_col, hi_w, true)


func _draw_connected_road(
	coord: Vector2i,
	center: Vector2,
	origin: Vector2,
	road_mask: int,
	is_visible_tile: bool
) -> void:
	var alpha: float = 1.0 if is_visible_tile else 0.48
	var edge_col: Color = COLOR_ROAD_EDGE
	var surf_col: Color = COLOR_ROAD_SURFACE
	edge_col.a *= alpha
	surf_col.a *= alpha
	var edge_w: float = maxf(4.5, hex_size * 0.16)
	var surf_w: float = maxf(2.5, hex_size * 0.095)

	draw_circle(center, edge_w * 0.48, edge_col)
	draw_circle(center, surf_w * 0.48, surf_col)
	for i: int in range(HexGrid.AXIAL_DIRECTIONS.size()):
		if (road_mask & (1 << i)) == 0:
			continue
		var nb_center: Vector2 = origin + HexGrid.axial_to_pixel(coord + HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		var edge_mid: Vector2 = center.lerp(nb_center, 0.5)
		draw_line(center, edge_mid, edge_col, edge_w, true)
		draw_line(center, edge_mid, surf_col, surf_w, true)


func _draw_impassable_hatch(center: Vector2, is_visible_tile: bool) -> void:
	var hatch_color: Color = COLOR_IMPASSABLE_HATCH if is_visible_tile else Color(0.06, 0.07, 0.10, 0.30)
	var span: float = hex_size * 0.36
	var offsets: Array[float] = [-hex_size * 0.18, 0.0, hex_size * 0.18]
	for off: float in offsets:
		draw_line(
			center + Vector2(-span + off * 0.5, span * 0.6 + off * 0.4),
			center + Vector2(span + off * 0.5, -span * 0.6 + off * 0.4),
			hatch_color,
			1.4,
			true
		)


func _draw_tile_markers(
	coord: Vector2i,
	center: Vector2,
	visibility: HexGrid.VisibilityState,
	alpha: float,
	font: Font,
	font_size: int
) -> void:
	# 우상단 위험도 배지 (안전 초록 / 보통 노랑 / 위험 빨강 + 고위험 경고 링)
	var risk: StringName = grid.get_risk_level(coord)
	var risk_color: Color = _get_risk_color(risk)
	risk_color.a *= alpha
	var risk_pos: Vector2 = center + Vector2(hex_size * 0.36, -hex_size * 0.34)
	var badge_r: float = maxf(3.6, hex_size * 0.11)
	draw_circle(risk_pos, badge_r, Color(0.05, 0.06, 0.08, 0.90 * alpha))
	draw_circle(risk_pos, maxf(2.4, hex_size * 0.078), risk_color)
	if risk == HexGrid.RISK_HIGH:
		draw_arc(risk_pos, badge_r + 1.4, 0.0, TAU, 16, risk_color, 1.3, true)

	# 좌하단 채집 가능 다이아몬드 마커 (배경 대비 외곽선 포함)
	if grid.is_forageable(coord):
		var f_pos: Vector2 = center + Vector2(-hex_size * 0.38, hex_size * 0.32)
		var r_bg: float = maxf(3.8, hex_size * 0.105)
		var bg_diamond: PackedVector2Array = PackedVector2Array([
			f_pos + Vector2(0.0, -r_bg),
			f_pos + Vector2(r_bg, 0.0),
			f_pos + Vector2(0.0, r_bg),
			f_pos + Vector2(-r_bg, 0.0),
		])
		draw_colored_polygon(bg_diamond, Color(0.05, 0.06, 0.08, 0.85 * alpha))
		var r: float = maxf(2.8, hex_size * 0.078)
		var diamond: PackedVector2Array = PackedVector2Array([
			f_pos + Vector2(0.0, -r),
			f_pos + Vector2(r, 0.0),
			f_pos + Vector2(0.0, r),
			f_pos + Vector2(-r, 0.0),
		])
		var forage_color: Color = COLOR_FORAGE_MARK
		forage_color.a *= alpha
		draw_colored_polygon(diamond, forage_color)

	# 좌상단 이벤트 징후 마커 (현재 가시 타일에서만 노출)
	if visibility == HexGrid.VisibilityState.VISIBLE and grid.has_event_hint(coord) and font != null:
		var ev_pos: Vector2 = center + Vector2(-hex_size * 0.42, -hex_size * 0.24)
		_draw_shadowed_string(
			font,
			ev_pos,
			"!",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			maxi(10, font_size - 1),
			COLOR_EVENT_HINT
		)

	# 상단 중앙 POI 시설 / 고갈 배지
	var poi_short: String = grid.get_poi_short_label(coord)
	var is_depleted: bool = grid.is_tile_depleted(coord)
	if (not poi_short.is_empty() or is_depleted) and font != null:
		var badge_text: String = "고갈" if is_depleted else poi_short
		var badge_color: Color = Color(0.68, 0.70, 0.74, 0.80 * alpha) if is_depleted else Color(0.56, 0.90, 0.98, 0.96 * alpha)
		_draw_shadowed_string(
			font,
			center + Vector2(-hex_size * 0.30, -hex_size * 0.38),
			badge_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			hex_size * 0.60,
			maxi(9, font_size - 2),
			badge_color
		)

	# 우하단 재방문 카운터 (2회 이상 방문 타일)
	var visits: int = grid.get_visit_count(coord)
	if visits >= 2 and font != null:
		var visit_color: Color = Color(0.84, 0.86, 0.90, 0.82 * alpha)
		_draw_shadowed_string(
			font,
			center + Vector2(hex_size * 0.14, hex_size * 0.44),
			"v%d" % visits,
			HORIZONTAL_ALIGNMENT_RIGHT,
			hex_size * 0.34,
			maxi(8, font_size - 3),
			visit_color
		)


func _get_risk_color(risk_level: StringName) -> Color:
	if risk_level == HexGrid.RISK_MEDIUM:
		return COLOR_RISK_MEDIUM
	if risk_level == HexGrid.RISK_HIGH:
		return COLOR_RISK_HIGH
	return COLOR_RISK_SAFE


func _draw_shadowed_string(
	font: Font,
	pos: Vector2,
	text: String,
	alignment: HorizontalAlignment,
	width: float,
	font_size: int,
	color: Color
) -> void:
	var shadow_color: Color = COLOR_TEXT_SHADOW
	shadow_color.a *= color.a
	draw_string(font, pos + Vector2(1.0, 1.0), text, alignment, width, font_size, shadow_color)
	draw_string(font, pos, text, alignment, width, font_size, color)


func _draw_compact_legend(font: Font) -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 640.0 or vp_size.y < 520.0:
		return
	# 하단 3분할 독(높이 약 165~190px)을 가리지 않도록 상단 좌측 아래/독 위 여백에 배치한다.
	var legend_y: float = maxf(250.0, vp_size.y - 224.0)
	var legend_rect: Rect2 = Rect2(14.0, legend_y, minf(480.0, vp_size.x - 28.0), 22.0)
	draw_rect(legend_rect, Color(0.07, 0.08, 0.11, 0.78), true)
	draw_rect(legend_rect, Color(0.28, 0.32, 0.40, 0.80), false, 1.0)
	_draw_shadowed_string(
		font,
		legend_rect.position + Vector2(8.0, 15.0),
		"범례: [노란테]이동가능 [주황테]차단 [사선]불가 [◆]채집 [●]위험 [!]이벤트 [파랑선]강 [황토선]도로",
		HORIZONTAL_ALIGNMENT_LEFT,
		legend_rect.size.x - 16.0,
		10,
		Color(0.86, 0.89, 0.94, 0.90)
	)


func get_tile_texture_path(terrain: StringName) -> String:
	if _tile_texture_path_cache.has(terrain):
		return str(_tile_texture_path_cache[terrain])
	var candidates: Array = TERRAIN_TEXTURE_FALLBACKS.get(terrain, [terrain]) as Array
	for item: Variant in candidates:
		var key_str: String = String(item).strip_edges().to_lower()
		if key_str.is_empty():
			continue
		var path: String = "%stile_%s.png" % [TILE_TEXTURE_DIR, key_str]
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			_tile_texture_path_cache[terrain] = path
			return path
	_tile_texture_path_cache[terrain] = ""
	return ""


func get_tile_texture(terrain: StringName) -> Texture2D:
	if _tile_texture_cache.has(terrain):
		return _tile_texture_cache[terrain] as Texture2D
	var path: String = get_tile_texture_path(terrain)
	var loaded: Texture2D = null
	if not path.is_empty():
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				loaded = res as Texture2D
		if loaded == null and FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_tile_texture_cache[terrain] = loaded
	return loaded


func _build_hex_uvs(corners: PackedVector2Array, center: Vector2, radius: float) -> PackedVector2Array:
	var uvs: PackedVector2Array = PackedVector2Array()
	var span: float = maxf(1.0, radius * 2.0)
	for pt: Vector2 in corners:
		var local: Vector2 = pt - center
		uvs.append(Vector2(
			clampf(0.5 + local.x / span, 0.0, 1.0),
			clampf(0.5 + local.y / span, 0.0, 1.0)
		))
	return uvs


func _get_tile_fill_color(coord: Vector2i, visibility: HexGrid.VisibilityState) -> Color:
	if visibility == HexGrid.VisibilityState.UNEXPLORED:
		return COLOR_UNEXPLORED

	var terrain: StringName = grid.get_terrain(coord)
	var base_color: Color = Color(TERRAIN_COLORS.get(terrain, Color(0.4, 0.4, 0.4, 1.0)))
	if visibility == HexGrid.VisibilityState.EXPLORED:
		return base_color.darkened(0.55)
	return base_color


func _close_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = points.duplicate()
	if not closed.is_empty():
		closed.append(closed[0])
	return closed


func _find_autoload_game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _bind_game_state(state: Node) -> void:
	_unbind_game_state()
	_game_state = state if (state != null and is_instance_valid(state)) else null
	if _game_state == null:
		return

	if _game_state.has_signal("ap_changed") and not _game_state.is_connected("ap_changed", _on_game_state_changed):
		_game_state.connect("ap_changed", _on_game_state_changed)
	if _game_state.has_signal("inventory_changed") and not _game_state.is_connected("inventory_changed", _on_game_state_changed):
		_game_state.connect("inventory_changed", _on_game_state_changed)
	if _game_state.has_signal("day_advanced") and not _game_state.is_connected("day_advanced", _on_game_state_changed):
		_game_state.connect("day_advanced", _on_game_state_changed)
	if _game_state.has_signal("vitals_changed") and not _game_state.is_connected("vitals_changed", _on_game_state_changed):
		_game_state.connect("vitals_changed", _on_game_state_changed)
	if _game_state.has_signal("victory_achieved") and not _game_state.is_connected("victory_achieved", _on_game_state_changed):
		_game_state.connect("victory_achieved", _on_game_state_changed)


func _unbind_game_state() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		_game_state = null
		return

	if _game_state.has_signal("ap_changed") and _game_state.is_connected("ap_changed", _on_game_state_changed):
		_game_state.disconnect("ap_changed", _on_game_state_changed)
	if _game_state.has_signal("inventory_changed") and _game_state.is_connected("inventory_changed", _on_game_state_changed):
		_game_state.disconnect("inventory_changed", _on_game_state_changed)
	if _game_state.has_signal("day_advanced") and _game_state.is_connected("day_advanced", _on_game_state_changed):
		_game_state.disconnect("day_advanced", _on_game_state_changed)
	if _game_state.has_signal("vitals_changed") and _game_state.is_connected("vitals_changed", _on_game_state_changed):
		_game_state.disconnect("vitals_changed", _on_game_state_changed)
	if _game_state.has_signal("victory_achieved") and _game_state.is_connected("victory_achieved", _on_game_state_changed):
		_game_state.disconnect("victory_achieved", _on_game_state_changed)
	_game_state = null


func _unbind_grid_signals() -> void:
	if grid == null:
		return
	if grid.player_moved.is_connected(_on_grid_player_moved):
		grid.player_moved.disconnect(_on_grid_player_moved)
	if grid.move_rejected.is_connected(_on_grid_move_rejected):
		grid.move_rejected.disconnect(_on_grid_move_rejected)
	if grid.visibility_changed.is_connected(queue_redraw):
		grid.visibility_changed.disconnect(queue_redraw)
	if grid.grid_changed.is_connected(queue_redraw):
		grid.grid_changed.disconnect(queue_redraw)


func _on_grid_player_moved(coord: Vector2i) -> void:
	_has_selected_coord = true
	_selected_coord = coord
	_visited_coords[coord] = true
	player_moved.emit(coord)
	tile_selected.emit(get_tile_summary(coord))
	queue_redraw()


func _on_grid_move_rejected(coord: Vector2i, reason: StringName) -> void:
	move_rejected.emit(coord, reason)
	queue_redraw()


func _on_game_state_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	queue_redraw()
