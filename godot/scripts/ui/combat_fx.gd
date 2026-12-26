extends RefCounted
## 전투 창 연출 (V2-13). 판정이 끝나고 화면이 갱신된 뒤 결과만 보여 준다.
## 트윈은 움직이는 노드에 묶여 있어 창이 닫히거나 슬롯이 다시 만들어지면 함께 사라진다.

const LUNGE_READY_SEC: float = 0.08
const LUNGE_DASH_SEC: float = 0.09
const LUNGE_RETURN_SEC: float = 0.14
const LUNGE_PULL_PX: float = 6.0
const LUNGE_PX: float = 26.0
const NUDGE_SEC: float = 0.1 # 돕는 동료가 앞으로 나갔다 돌아오는 시간의 절반
const NUDGE_PX: float = 9.0
const HIT_SEC: float = 0.26
const HIT_KNOCKBACK_MIN_PX: float = 12.0
const HIT_KNOCKBACK_MAX_PX: float = 18.0
const HIT_HEAVY_DAMAGE: float = 10.0 # 이 피해부터 넉백이 최대
const HIT_SHAKE_COUNT: int = 3
const HIT_SHAKE_PX: float = 4.0
const HIT_FLASH: Color = Color(1.9, 1.6, 1.5, 1.0)
const HIT_FLASH_SEC: float = 0.12
const HIT_STOP_SEC: float = 0.05 # 치명타·처치 때 닿은 순간을 잠깐 붙잡는다
const DAMAGE_RISE_PX: float = 24.0
const DAMAGE_SEC: float = 0.6
const DEFEAT_SEC: float = 0.42
const DEFEAT_TILT_DEG: float = 78.0
const COUNTER_STAGGER_SEC: float = 0.12
const SCREEN_HURT_SEC: float = 0.32
const PUNCH_SCALE: float = 1.2

var unit_scale: float = 1.0 # 말이 커진 만큼 움직이는 거리와 피해 숫자도 키운다

var _tweens: Array[Tween] = []


func has_running() -> bool:
	return _tweens.any(func(tween: Tween) -> bool: return tween.is_valid())


## 남은 연출을 끝 상태로 보낸다.
func finish_all() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.custom_step(60.0)
			tween.kill()
	_tweens.clear()


## 한 번의 공격. 돌려주는 값은 연출이 끝나는 시각이다. direction: 1 오른쪽, -1 왼쪽
func play_strike(attacker: Control, target: Control, direction: float, damage: int, is_heavy: bool, miss_text: String, start_sec: float) -> float:
	var hold_sec: float = HIT_STOP_SEC if is_heavy else 0.0
	play_attack_lunge(attacker, direction, start_sec, hold_sec)
	var contact_sec: float = start_sec + LUNGE_READY_SEC + LUNGE_DASH_SEC
	if damage > 0:
		play_hit_reaction(target, direction, damage, contact_sec + hold_sec)
	_float_text(target, ("-%d" % damage) if damage > 0 else miss_text, damage > 0, is_heavy, contact_sec + hold_sec)
	return contact_sec + hold_sec + maxf(LUNGE_RETURN_SEC, HIT_SEC)


func play_attack_lunge(piece: Control, direction: float, delay_sec: float = 0.0, hold_sec: float = 0.0) -> void:
	var tween: Tween = _create_tween(piece, delay_sec)
	if tween == null:
		return
	var move: Callable = _offset_mover(piece)
	tween.tween_method(move, Vector2.ZERO, Vector2(-direction * LUNGE_PULL_PX, 0.0), LUNGE_READY_SEC).set_ease(Tween.EASE_OUT)
	tween.tween_method(move, Vector2(-direction * LUNGE_PULL_PX, 0.0), Vector2(direction * LUNGE_PX, 0.0), LUNGE_DASH_SEC).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if hold_sec > 0.0:
		tween.tween_interval(hold_sec)
	tween.tween_method(move, Vector2(direction * LUNGE_PX, 0.0), Vector2.ZERO, LUNGE_RETURN_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## 동료가 도울 때의 작은 움직임. 주인공의 공격보다 작게, 오른쪽으로 살짝 나갔다 돌아온다.
func play_nudge(piece: Control, delay_sec: float) -> void:
	var tween: Tween = _create_tween(piece, delay_sec)
	if tween == null:
		return
	var move: Callable = _offset_mover(piece)
	tween.tween_method(move, Vector2.ZERO, Vector2(NUDGE_PX, 0.0), NUDGE_SEC).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(move, Vector2(NUDGE_PX, 0.0), Vector2.ZERO, NUDGE_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func play_hit_reaction(piece: Control, direction: float, damage: int, delay_sec: float = 0.0) -> void:
	var tween: Tween = _create_tween(piece, delay_sec)
	if tween == null:
		return
	var move: Callable = _offset_mover(piece)
	var knockback: float = lerpf(HIT_KNOCKBACK_MIN_PX, HIT_KNOCKBACK_MAX_PX, clampf(float(damage) / HIT_HEAVY_DAMAGE, 0.0, 1.0))
	tween.tween_method(func(t: float) -> void:
		var fade: float = 1.0 - t
		move.call(Vector2(direction * knockback * fade * minf(1.0, t * 6.0), sin(t * TAU * float(HIT_SHAKE_COUNT)) * HIT_SHAKE_PX * fade)), 0.0, 1.0, HIT_SEC)
	var flash: Tween = _create_tween(piece, delay_sec)
	var base_color: Color = piece.modulate
	flash.tween_property(piece, "modulate", base_color * HIT_FLASH, HIT_FLASH_SEC * 0.3)
	flash.tween_property(piece, "modulate", base_color, HIT_FLASH_SEC * 0.7)


## 쓰러지는 모습. 맞은 방향으로 넘어지며 흐려진다. 돌려주는 값은 끝나는 시각이다.
func play_defeat(piece: Control, direction: float, start_sec: float) -> float:
	var tween: Tween = _create_tween(piece, start_sec)
	if tween == null:
		return start_sec
	piece.pivot_offset = Vector2(piece.size.x * 0.5, piece.size.y * 0.88)
	tween.tween_property(piece, "rotation_degrees", DEFEAT_TILT_DEG * direction, DEFEAT_SEC).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(piece, "modulate", Color(0.65, 0.62, 0.58, 0.55), DEFEAT_SEC)
	return start_sec + DEFEAT_SEC


## 생존자가 맞은 순간 화면 가장자리를 붉게 번쩍인다. strength는 0~1.
func play_screen_hurt(overlay: Control, strength: float, delay_sec: float) -> void:
	var tween: Tween = _create_tween(overlay, delay_sec)
	if tween == null:
		return
	tween.tween_property(overlay, "modulate:a", strength, 0.05)
	tween.tween_property(overlay, "modulate:a", 0.0, SCREEN_HURT_SEC).set_ease(Tween.EASE_IN)


## 숫자를 잠깐 키웠다 되돌린다.
func play_punch(node: Control, delay_sec: float) -> void:
	var tween: Tween = _create_tween(node, delay_sec)
	if tween == null:
		return
	tween.tween_callback(func() -> void: node.pivot_offset = node.size * 0.5)
	tween.tween_property(node, "scale", Vector2.ONE * PUNCH_SCALE, 0.06)
	tween.tween_property(node, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT)


func call_after(node: Control, delay_sec: float, callback: Callable) -> void:
	var tween: Tween = _create_tween(node, delay_sec)
	if tween != null:
		tween.tween_callback(callback)


func _float_text(target: Control, text: String, is_hit: bool, is_heavy: bool, delay_sec: float) -> void:
	if target == null or not target.is_inside_tree():
		return
	var label: Label = Label.new()
	label.name = "DamageFloat"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.add_theme_font_size_override("font_size", roundi(((48 if is_heavy else 40) if is_hit else 22) * unit_scale))
	label.add_theme_color_override("font_color", Color(0.78, 0.16, 0.10) if is_hit else Color(0.36, 0.29, 0.20))
	label.add_theme_color_override("font_outline_color", Color(1.0, 0.97, 0.88))
	label.add_theme_constant_override("outline_size", 6)
	label.modulate.a = 0.0
	target.get_parent().add_child(label) # 말과 함께 흔들리지 않도록 말이 놓인 칸에 붙인다
	var tween: Tween = _create_tween(label, delay_sec)
	tween.tween_method(func(t: float) -> void:
		label.position.y = -DAMAGE_RISE_PX * unit_scale * t
		label.modulate.a = 1.0 - maxf(0.0, t - 0.5) * 2.0, 0.0, 1.0, DAMAGE_SEC)
	tween.tween_callback(label.queue_free)


## 컨테이너 배치가 끝난 뒤의 자리를 기준으로 움직이도록 첫 호출 때 원래 자리를 기억한다.
func _offset_mover(piece: Control) -> Callable:
	var state: Dictionary = {}
	return func(offset: Vector2) -> void:
		if not state.has("base"):
			state["base"] = piece.position
		piece.position = (state["base"] as Vector2) + offset * unit_scale


func _create_tween(node: Control, delay_sec: float) -> Tween:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return null
	var tween: Tween = node.create_tween()
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	_tweens.append(tween)
	return tween
