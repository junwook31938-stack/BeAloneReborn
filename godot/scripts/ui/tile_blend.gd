extends RefCounted
## 헥스 타일 경계를 수채화처럼 번지게 섞는 정적 그리기 도우미.
## Pass 1 직후 호출되어 각 칸 가장자리에 이웃 타일 텍스처를 거울 반사 UV로 옅게 덮는다.

const EDGE_SUBDIV: int = 8 # 변 하나를 나누는 조각 수 (6~8, 짝수)
const HALF_SUBDIV: int = 4 # 변 절반(날개 포함) 조각 수
const TOTAL_STATIONS: int = HALF_SUBDIV + EDGE_SUBDIV + HALF_SUBDIV + 1 # 날개+본변+날개 정점 수
const NOISE_AMP: float = 0.35 # 폭 노이즈 진폭 (±35%)
const MAX_WIDTH_RATIO: float = 0.45 # 칸 중앙 45% 이상을 침범하지 않도록 상한
const MID_POS_RATIO: float = 0.50 # 부드러운 감쇠용 중간 링 위치
const MID_ALPHA_RATIO: float = 0.38 # 중간 링 알파 비율
const NOISE_FREQ_LOW: float = 5.0 # 저주파 월드 노이즈 빈도
const NOISE_FREQ_HIGH: float = 10.5 # 고주파 월드 노이즈 빈도
const EXPLORED_TINT: Color = Color(0.84, 0.80, 0.73, 1.0) # 안개(EXPLORED) 이웃 색조


static var width_ratio_base: float = 0.24 # 반지름 대비 번짐 폭 (평균 약 22%)
# 지도를 끄는 동안 다시 만들지 않도록, 지도 원점 기준으로 만든 메쉬를 담아 둔다
static var _mesh_key: Array = []
static var _mesh_layers: Array[Dictionary] = [{}, {}]


## tile_cache의 각 칸 가장자리에 이웃 타일 텍스처를 2층(짝수 변 -> 홀수 변)으로 묶어 그린다.
static func draw(
	view: Node2D,
	tile_cache: Array[Dictionary],
	origin: Vector2,
	fill_radius: float,
	view_y_scale: float = 0.78,
	uv_scale: float = 0.416
) -> void:
	if tile_cache.is_empty():
		return
	var grid: HexGrid = view.get("grid") as HexGrid
	if grid == null:
		return

	var hex_size: float = maxf(1.0, float(view.get("hex_size")))
	var key: Array = [view.get_instance_id(), grid.get_instance_id(), hex_size, width_ratio_base]
	for item: Dictionary in tile_cache:
		key.append_array([item["coord"], item["texture_key"], item["visibility"]])
		# 화면 밖 이웃도 가장자리에 번지므로 그 상태까지 본다
		for dir: Vector2i in HexGrid.AXIAL_DIRECTIONS:
			var nb: Vector2i = (item["coord"] as Vector2i) + dir
			key.append(grid.get_visibility(nb))
			key.append(grid.get_terrain(nb) if grid.has_tile(nb) else &"")
	if key == _mesh_key:
		_submit(view, origin)
		return
	_mesh_key = key
	var local_cache: Array[Dictionary] = []
	for item: Dictionary in tile_cache:
		var moved: Dictionary = item.duplicate()
		moved["center"] = (item["center"] as Vector2) - origin
		moved["grid_corners"] = Transform2D(0.0, -origin) * (item["grid_corners"] as PackedVector2Array)
		local_cache.append(moved)
	var map_origin: Vector2 = origin
	tile_cache = local_cache
	origin = Vector2.ZERO
	var inv_hex_size: float = 1.0 / hex_size
	var inv_y_scale: float = 1.0 / view_y_scale
	var inv_fill_radius: float = 1.0 / maxf(1.0, fill_radius)

	# 변 인덱스 -> AXIAL_DIRECTIONS 방향 매핑을 한 번만 계산한다.
	var ref_tile: Dictionary = tile_cache[0]
	var ref_corners: PackedVector2Array = ref_tile["grid_corners"] as PackedVector2Array
	var ref_center: Vector2 = ref_tile["center"] as Vector2
	var edge_dirs: Array[int] = []
	edge_dirs.resize(6)
	for i: int in range(6):
		edge_dirs[i] = int(view.call("_get_edge_direction", ref_corners, ref_center, i))

	# 빠른 이웃 조회용 테이블과 텍스처 캐시.
	var tile_by_coord: Dictionary = {}
	for item: Dictionary in tile_cache:
		tile_by_coord[item["coord"] as Vector2i] = item
	var tex_cache: Dictionary = {}

	# 층별(0층: 짝수 변, 1층: 홀수 변) 텍스처 배치 저장소.
	# 꼭짓점에서 항상 0층(0.5) -> 1층(1/3) 순서가 보장된다.
	var layer_batches: Array[Dictionary] = [{}, {}]

	for item: Dictionary in tile_cache:
		var my_vis: HexGrid.VisibilityState = int(item["visibility"]) as HexGrid.VisibilityState
		if my_vis == HexGrid.VisibilityState.UNEXPLORED:
			continue
		var my_key: StringName = item["texture_key"] as StringName
		if my_key.is_empty():
			continue

		var coord: Vector2i = item["coord"] as Vector2i
		var my_terrain: StringName = grid.get_terrain(coord)
		var center: Vector2 = item["center"] as Vector2
		var corners: PackedVector2Array = item["grid_corners"] as PackedVector2Array

		# 6개 변의 이웃 유효성·블렌드 대상을 먼저 파악한다 (꼭짓점 3-way 비율 결정용).
		var nb_valid: Array[bool] = [false, false, false, false, false, false]
		var nb_blends: Array[bool] = [false, false, false, false, false, false]
		var nb_entries: Array[Dictionary] = [{}, {}, {}, {}, {}, {}]
		var nb_textures: Array[Texture2D] = [null, null, null, null, null, null]

		for i: int in range(6):
			var nb_coord: Vector2i = coord + HexGrid.AXIAL_DIRECTIONS[edge_dirs[i]]
			var nb_entry: Dictionary = _get_tile_entry(view, grid, origin, hex_size, tile_by_coord, nb_coord)
			if nb_entry.is_empty():
				continue
			var nb_vis: HexGrid.VisibilityState = int(nb_entry["visibility"]) as HexGrid.VisibilityState
			if nb_vis == HexGrid.VisibilityState.UNEXPLORED:
				continue
			var nb_key: StringName = nb_entry["texture_key"] as StringName
			if nb_key.is_empty():
				continue
			var nb_tex: Texture2D = _get_cached_texture(view, tex_cache, nb_key)
			if nb_tex == null:
				continue

			nb_valid[i] = true
			nb_entries[i] = nb_entry
			nb_textures[i] = nb_tex
			if nb_key == my_key:
				continue
			if my_terrain == HexGrid.TERRAIN_LAKE and grid.get_terrain(nb_coord) == HexGrid.TERRAIN_LAKE:
				continue
			nb_blends[i] = true

		# 블렌드 대상 변마다 날개 포함 리본 메쉬를 해당 층 배치에 추가한다.
		for i: int in range(6):
			if not nb_blends[i]:
				continue
			var layer: int = i & 1
			var prev_i: int = (i + 5) % 6
			var next_i: int = (i + 1) % 6
			var is_layer1: bool = layer == 1

			# 시작·끝 꼭짓점의 3-way 혼합 역할 판정.
			var start_third: bool = nb_valid[prev_i] and (not nb_blends[prev_i] or is_layer1)
			var start_first_of_two: bool = nb_valid[prev_i] and nb_blends[prev_i] and not is_layer1
			var end_third: bool = nb_valid[next_i] and (not nb_blends[next_i] or is_layer1)
			var end_first_of_two: bool = nb_valid[next_i] and nb_blends[next_i] and not is_layer1

			var nb_entry: Dictionary = nb_entries[i]
			var nb_center: Vector2 = nb_entry["center"] as Vector2
			var nb_vis: HexGrid.VisibilityState = int(nb_entry["visibility"]) as HexGrid.VisibilityState
			var tint: Color = EXPLORED_TINT if nb_vis == HexGrid.VisibilityState.EXPLORED else Color.WHITE

			var nb_tex_ref: Texture2D = nb_textures[i]
			var batch: Dictionary = _get_or_create_batch(layer_batches[layer], nb_tex_ref)
			_append_edge_ribbon(
				batch,
				corners,
				center,
				nb_center,
				origin,
				i,
				tint,
				start_third,
				start_first_of_two,
				end_third,
				end_first_of_two,
				inv_hex_size,
				inv_y_scale,
				inv_fill_radius,
				uv_scale
			)

	# 그리기 배열로 바꿔 둔다
	for layer: int in range(2):
		for batch: Dictionary in layer_batches[layer].values():
			batch["indices"] = PackedInt32Array(batch["indices"] as Array)
			batch["points"] = PackedVector2Array(batch["points"] as Array)
			batch["colors"] = PackedColorArray(batch["colors"] as Array)
			batch["uvs"] = PackedVector2Array(batch["uvs"] as Array)
	_mesh_layers = layer_batches
	_submit(view, map_origin)


## 0층 전체를 먼저 그린 뒤 1층 전체를 그려 꼭짓점 0.5 -> 1/3 순서를 보장한다.
static func _submit(view: Node2D, origin: Vector2) -> void:
	var canvas_item: RID = view.get_canvas_item()
	RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D(0.0, origin))
	for layer: int in range(2):
		for batch: Dictionary in _mesh_layers[layer].values():
			if (batch["indices"] as PackedInt32Array).is_empty():
				continue
			RenderingServer.canvas_item_add_triangle_array(
				canvas_item, batch["indices"], batch["points"], batch["colors"], batch["uvs"],
				PackedInt32Array(), PackedFloat32Array(), batch["rid"]
			)
	RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D.IDENTITY)


## 변 하나(왼쪽 날개 + 본변 + 오른쪽 날개)의 2링 트라이앵글 띠를 배치에 추가한다.
static func _append_edge_ribbon(
	batch: Dictionary,
	corners: PackedVector2Array,
	center: Vector2,
	nb_center: Vector2,
	origin: Vector2,
	edge_idx: int,
	tint: Color,
	start_third: bool,
	start_first_of_two: bool,
	end_third: bool,
	end_first_of_two: bool,
	inv_hex_size: float,
	inv_y_scale: float,
	inv_fill_radius: float,
	uv_scale: float
) -> void:
	var prev_i: int = (edge_idx + 5) % 6
	var next_i: int = (edge_idx + 1) % 6
	var next2_i: int = (edge_idx + 2) % 6

	var v_start: Vector2 = corners[edge_idx]
	var v_end: Vector2 = corners[next_i]
	var v_prev_mid: Vector2 = (corners[prev_i] + v_start) * 0.5
	var v_curr_mid: Vector2 = (v_start + v_end) * 0.5
	var v_next_mid: Vector2 = (v_end + corners[next2_i]) * 0.5

	# 눌리기 전(un-squashed) 좌표계에서 공유 변 직선과 이웃 중심을 준비한다.
	var center_unsq: Vector2 = Vector2(center.x, center.y * inv_y_scale)
	var nb_center_unsq: Vector2 = Vector2(nb_center.x, nb_center.y * inv_y_scale)
	var edge_mid_unsq: Vector2 = (center_unsq + nb_center_unsq) * 0.5
	var edge_normal: Vector2 = (nb_center_unsq - center_unsq).normalized()

	var pts: Array[Vector2] = batch["points"]
	var uvs: Array[Vector2] = batch["uvs"]
	var cols: Array[Color] = batch["colors"]
	var idxs: Array[int] = batch["indices"]

	var base_vertex: int = pts.size()
	var inv_half: float = 1.0 / float(HALF_SUBDIV)
	var tint_r: float = tint.r
	var tint_g: float = tint.g
	var tint_b: float = tint.b

	for k: int in range(TOTAL_STATIONS):
		var p_out: Vector2
		var alpha_out: float
		if k <= HALF_SUBDIV:
			# 왼쪽 날개: 옆 변 중점(u=0) -> 시작 꼭짓점(u=1)
			var u: float = float(k) * inv_half
			p_out = v_prev_mid.lerp(v_start, u)
			alpha_out = _wing_alpha(u, start_third, start_first_of_two)
		elif k <= HALF_SUBDIV * 2:
			# 본변 전반: 시작 꼭짓점(u=1) -> 본변 중점(u=0)
			var t: float = float(k - HALF_SUBDIV) * inv_half
			p_out = v_start.lerp(v_curr_mid, t)
			alpha_out = _edge_alpha(1.0 - t, start_third)
		elif k <= HALF_SUBDIV * 3:
			# 본변 후반: 본변 중점(u=0) -> 끝 꼭짓점(u=1)
			var u: float = float(k - HALF_SUBDIV * 2) * inv_half
			p_out = v_curr_mid.lerp(v_end, u)
			alpha_out = _edge_alpha(u, end_third)
		else:
			# 오른쪽 날개: 끝 꼭짓점(u=1) -> 다음 변 중점(u=0)
			var t: float = float(k - HALF_SUBDIV * 3) * inv_half
			p_out = v_end.lerp(v_next_mid, t)
			alpha_out = _wing_alpha(1.0 - t, end_third, end_first_of_two)

		# 눌리기 전 지도 원점 기준 월드 좌표로 결정론적 폭 노이즈를 계산한다.
		var world_norm: Vector2 = Vector2(p_out.x - origin.x, (p_out.y - origin.y) * inv_y_scale) * inv_hex_size
		var width_ratio: float = clampf(width_ratio_base * (1.0 + NOISE_AMP * _edge_noise(world_norm)), 0.08, MAX_WIDTH_RATIO)

		var p_mid: Vector2 = p_out.lerp(center, width_ratio * MID_POS_RATIO)
		var p_in: Vector2 = p_out.lerp(center, width_ratio)

		pts.append(p_out)
		pts.append(p_mid)
		pts.append(p_in)

		uvs.append(_reflected_uv(p_out, edge_mid_unsq, edge_normal, nb_center_unsq, inv_y_scale, inv_fill_radius, uv_scale))
		uvs.append(_reflected_uv(p_mid, edge_mid_unsq, edge_normal, nb_center_unsq, inv_y_scale, inv_fill_radius, uv_scale))
		uvs.append(_reflected_uv(p_in, edge_mid_unsq, edge_normal, nb_center_unsq, inv_y_scale, inv_fill_radius, uv_scale))

		cols.append(Color(tint_r, tint_g, tint_b, alpha_out))
		cols.append(Color(tint_r, tint_g, tint_b, alpha_out * MID_ALPHA_RATIO))
		cols.append(Color(tint_r, tint_g, tint_b, 0.0))

	for k: int in range(TOTAL_STATIONS - 1):
		var b0: int = base_vertex + k * 3
		var b1: int = b0 + 3
		# 바깥 링 사각형 (out -> mid)
		idxs.append(b0)
		idxs.append(b1)
		idxs.append(b1 + 1)
		idxs.append(b0)
		idxs.append(b1 + 1)
		idxs.append(b0 + 1)
		# 안쪽 링 사각형 (mid -> in)
		idxs.append(b0 + 1)
		idxs.append(b1 + 1)
		idxs.append(b1 + 2)
		idxs.append(b0 + 1)
		idxs.append(b1 + 2)
		idxs.append(b0 + 2)


## 눌리기 전 좌표에서 점 p를 공유 변 직선에 거울 반사해 이웃 타일 UV를 계산한다.
static func _reflected_uv(
	p: Vector2,
	edge_mid_unsq: Vector2,
	edge_normal: Vector2,
	nb_center_unsq: Vector2,
	inv_y_scale: float,
	inv_fill_radius: float,
	uv_scale: float
) -> Vector2:
	var p_unsq: Vector2 = Vector2(p.x, p.y * inv_y_scale)
	var signed_d: float = (p_unsq - edge_mid_unsq).dot(edge_normal)
	var ref_unsq: Vector2 = p_unsq - edge_normal * (2.0 * signed_d)
	var local: Vector2 = (ref_unsq - nb_center_unsq) * inv_fill_radius
	return Vector2(
		clampf(0.5 + local.x * uv_scale, 0.0, 1.0),
		clampf(0.5 + local.y * uv_scale, 0.0, 1.0)
	)


## 본변 위 알파: 중점(u=0)에서는 0.5, 3-way 후순위 꼭짓점(u=1)에서는 1/3.
static func _edge_alpha(u: float, is_third: bool) -> float:
	return 0.5 - u / 6.0 if is_third else 0.5


## 날개 위 알파: 옆 변 중점(u=0)에서 0, 꼭짓점(u=1)에서 1/3 또는 0.5로 본변과 정확히 맞닿는다.
static func _wing_alpha(u: float, is_third: bool, is_first_of_two: bool) -> float:
	if is_third:
		return u / 3.0
	if is_first_of_two:
		return (2.0 * u) / (3.0 + u)
	return 0.5 * u


## 지도 원점 기준 정규화 월드 좌표에 대한 연속 결정론적 2D 노이즈 (-1..1).
static func _edge_noise(world_norm: Vector2) -> float:
	var n1: float = _value_noise_2d(world_norm * NOISE_FREQ_LOW)
	var n2: float = _value_noise_2d(world_norm * NOISE_FREQ_HIGH)
	return clampf((n1 * 0.68 + n2 * 0.32) * 1.35, -1.0, 1.0)


static func _value_noise_2d(p: Vector2) -> float:
	var fx: float = floorf(p.x)
	var fy: float = floorf(p.y)
	var ix: int = int(fx)
	var iy: int = int(fy)
	var tx: float = p.x - fx
	var ty: float = p.y - fy
	var ux: float = tx * tx * (3.0 - 2.0 * tx)
	var uy: float = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _hash_2d(ix, iy)
	var b: float = _hash_2d(ix + 1, iy)
	var c: float = _hash_2d(ix, iy + 1)
	var d: float = _hash_2d(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func _hash_2d(ix: int, iy: int) -> float:
	var h: int = (ix * 374761393 + iy * 668265263 + 1442695041) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 32767.5 - 1.0


## tile_cache에 없는 화면 밖 이웃 타일 정보도 필요 시 보충한다.
static func _get_tile_entry(
	view: Node2D,
	grid: HexGrid,
	origin: Vector2,
	hex_size: float,
	tile_by_coord: Dictionary,
	coord: Vector2i
) -> Dictionary:
	if tile_by_coord.has(coord):
		return tile_by_coord[coord] as Dictionary
	if not grid.has_tile(coord):
		return {}
	var vis: HexGrid.VisibilityState = grid.get_visibility(coord)
	if vis == HexGrid.VisibilityState.UNEXPLORED:
		var empty_entry: Dictionary = {"visibility": vis, "texture_key": &""}
		tile_by_coord[coord] = empty_entry
		return empty_entry
	var terrain: StringName = grid.get_terrain(coord)
	var base_terrain: StringName = HexGrid.TERRAIN_PLAIN if (terrain == HexGrid.TERRAIN_RIVER and grid.get_river_connection_mask(coord) != 0) else terrain
	var tex_key: StringName = view.call("get_tile_variant_key", base_terrain, coord) as StringName
	var center: Vector2 = origin + (view.call("axial_to_view_pixel", coord, hex_size) as Vector2)
	var entry: Dictionary = {
		"coord": coord,
		"center": center,
		"visibility": vis,
		"texture_key": tex_key,
	}
	tile_by_coord[coord] = entry
	return entry


static func _get_cached_texture(view: Node2D, tex_cache: Dictionary, key: StringName) -> Texture2D:
	if tex_cache.has(key):
		return tex_cache[key] as Texture2D
	var tex: Texture2D = view.call("get_tile_texture", key) as Texture2D
	tex_cache[key] = tex
	return tex


static func _get_or_create_batch(batches: Dictionary, tex: Texture2D) -> Dictionary:
	var tex_rid: RID = tex.get_rid()
	var key: int = tex_rid.get_id()
	if batches.has(key):
		return batches[key] as Dictionary
	var points: Array[Vector2] = []
	var uvs: Array[Vector2] = []
	var colors: Array[Color] = []
	var indices: Array[int] = []
	var batch: Dictionary = {
		"rid": tex_rid,
		"texture": tex, # 캐시 수명 동안 GPU RID가 해제되지 않도록 강한 참조를 유지한다
		"points": points,
		"uvs": uvs,
		"colors": colors,
		"indices": indices,
	}
	batches[key] = batch
	return batch
