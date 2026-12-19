class_name HexMapView
extends Node2D
## HexGrid 상태를 2D CanvasItem(Compatibility 렌더러 호환)으로 렌더링하고 클릭 이동을 연결한다.
##
## 설계 원칙:
## - 게임 규칙은 HexGrid와 GameState에 위임하고, 이 스크립트는 렌더링과 포인터 입력만 처리한다.
## - Autoload GameState가 없어도 파싱/씬 실행/테스트에서 크래시 나지 않도록 방어적으로 연결한다.

signal tile_clicked(coord: Vector2i)
signal player_moved(coord: Vector2i)
signal move_rejected(coord: Vector2i, reason: StringName)

const TERRAIN_COLORS: Dictionary = {
	&"plain": Color(0.56, 0.67, 0.43, 1.0),
	&"forest": Color(0.24, 0.44, 0.27, 1.0),
	&"hill": Color(0.67, 0.56, 0.37, 1.0),
	&"mountain": Color(0.45, 0.46, 0.50, 1.0),
	&"water": Color(0.24, 0.45, 0.64, 1.0),
}

const TERRAIN_SHORT_LABELS: Dictionary = {
	&"plain": "P",
	&"forest": "F",
	&"hill": "H",
	&"mountain": "M",
	&"water": "W",
}

const COLOR_UNEXPLORED: Color = Color(0.11, 0.12, 0.15, 1.0)
const COLOR_BORDER_DEFAULT: Color = Color(0.18, 0.20, 0.24, 0.9)
const COLOR_BORDER_MOVABLE: Color = Color(0.95, 0.86, 0.42, 0.95)
const COLOR_BORDER_HOVER: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_PLAYER_OUTER: Color = Color(0.96, 0.36, 0.28, 1.0)
const COLOR_PLAYER_INNER: Color = Color(1.0, 0.95, 0.90, 1.0)

@export var hex_size: float = 48.0:
	set(value):
		hex_size = maxf(8.0, value)
		queue_redraw()

@export var map_radius: int = 3
@export var map_seed: int = 2026
@export var auto_generate_demo_map: bool = true
@export var center_on_viewport: bool = true
@export var show_tile_labels: bool = true

var grid: HexGrid = null
var _game_state: Node = null
var _has_hovered_coord: bool = false
var _hovered_coord: Vector2i = Vector2i.ZERO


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

	queue_redraw()


func set_game_state(game_state: Node) -> void:
	_bind_game_state(game_state)
	if grid != null:
		grid.set_game_state(_game_state)
	queue_redraw()


func get_map_origin() -> Vector2:
	if center_on_viewport and is_inside_tree():
		return get_viewport_rect().size * 0.5
	return Vector2.ZERO


func pixel_to_coord(local_position: Vector2) -> Vector2i:
	return HexGrid.pixel_to_axial(local_position - get_map_origin(), hex_size)


func coord_to_pixel(coord: Vector2i) -> Vector2:
	return get_map_origin() + HexGrid.axial_to_pixel(coord, hex_size)


func _unhandled_input(event: InputEvent) -> void:
	if grid == null or not is_inside_tree():
		return

	if event is InputEventMouseMotion:
		var coord: Vector2i = pixel_to_coord(get_local_mouse_position())
		var next_has_hover: bool = grid.has_tile(coord)
		if next_has_hover != _has_hovered_coord or (next_has_hover and coord != _hovered_coord):
			_has_hovered_coord = next_has_hover
			_hovered_coord = coord
			queue_redraw()
		return

	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			var clicked_coord: Vector2i = pixel_to_coord(get_local_mouse_position())
			if not grid.has_tile(clicked_coord):
				return
			tile_clicked.emit(clicked_coord)
			grid.try_move_to(clicked_coord, _game_state)
			queue_redraw()


func _draw() -> void:
	if grid == null:
		return

	var origin: Vector2 = get_map_origin()
	var coords: Array[Vector2i] = grid.get_all_coords()
	var movable_set: Dictionary = {}
	for movable: Vector2i in grid.get_movable_neighbors(_game_state):
		movable_set[movable] = true

	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(10, int(roundf(hex_size * 0.28)))

	for coord: Vector2i in coords:
		var center: Vector2 = origin + HexGrid.axial_to_pixel(coord, hex_size)
		var corners: PackedVector2Array = HexGrid.get_hex_corners(center, hex_size - 1.5)
		var visibility: HexGrid.VisibilityState = grid.get_visibility(coord)
		var fill_color: Color = _get_tile_fill_color(coord, visibility)

		draw_colored_polygon(corners, fill_color)

		var outline: PackedVector2Array = _close_polygon(corners)
		var border_color: Color = COLOR_BORDER_DEFAULT
		var border_width: float = 1.5
		if movable_set.has(coord):
			border_color = COLOR_BORDER_MOVABLE
			border_width = 2.5
		draw_polyline(outline, border_color, border_width, true)

		if show_tile_labels and font != null and visibility != HexGrid.VisibilityState.UNEXPLORED:
			var terrain: StringName = grid.get_terrain(coord)
			var short_code: String = str(TERRAIN_SHORT_LABELS.get(terrain, "?"))
			var cost: int = grid.get_move_cost(coord)
			var label: String = "%s %d" % [short_code, cost] if cost >= 0 else "%s X" % short_code
			var text_color: Color = (
				Color(0.96, 0.97, 0.98, 0.95)
				if visibility == HexGrid.VisibilityState.VISIBLE
				else Color(0.75, 0.78, 0.82, 0.65)
			)
			draw_string(
				font,
				center + Vector2(-hex_size * 0.45, font_size * 0.35),
				label,
				HORIZONTAL_ALIGNMENT_CENTER,
				hex_size * 0.9,
				font_size,
				text_color
			)

	# 호버 타일 강조 테두리
	if _has_hovered_coord and grid.has_tile(_hovered_coord):
		var hover_center: Vector2 = origin + HexGrid.axial_to_pixel(_hovered_coord, hex_size)
		var hover_corners: PackedVector2Array = HexGrid.get_hex_corners(hover_center, hex_size - 1.5)
		draw_polyline(_close_polygon(hover_corners), COLOR_BORDER_HOVER, 3.0, true)

	# 플레이어 위치 마커
	if grid.has_tile(grid.player_coord):
		var player_pos: Vector2 = origin + HexGrid.axial_to_pixel(grid.player_coord, hex_size)
		draw_circle(player_pos, hex_size * 0.28, COLOR_PLAYER_OUTER)
		draw_circle(player_pos, hex_size * 0.13, COLOR_PLAYER_INNER)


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
	player_moved.emit(coord)
	queue_redraw()


func _on_grid_move_rejected(coord: Vector2i, reason: StringName) -> void:
	move_rejected.emit(coord, reason)
	queue_redraw()


func _on_game_state_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	queue_redraw()
