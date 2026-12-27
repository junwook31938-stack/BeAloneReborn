class_name DeviceKind
extends RefCounted
## PC와 휴대폰을 구분하는 유일한 곳. 화면 크기, 조작 문구, 단축키, 장식 효과의 양에만 쓴다.
## 게임 규칙, 밸런스, 저장 데이터는 기기에 따라 달라지면 안 된다.

enum Kind { AUTO, PC, PHONE }

const PHONE_FEATURES: Array[String] = ["mobile", "web_android", "web_ios"]
const PC_SUFFIX: String = ".pc" # 번역표에서 "<키>.pc"는 PC에서만 쓰는 문구다
## 번역 키가 없는 한국어 조작 문구: 휴대폰 문구 -> PC 문구. 두 문구 모두 phrase_table.gd에 번역이 있어야 한다
const PC_PHRASES: Dictionary = {
	"주황 테두리 안의 칸을 두 번 눌러 이동": "주황 테두리 안의 칸을 두 번 클릭해 이동",
	"맵 타일을 누르세요.": "맵 타일을 클릭하세요.",
}

const PC_WINDOW_SIZE: Vector2i = Vector2i(1600, 900) # PC에서 처음 켤 때의 창

static var _forced: Kind = Kind.AUTO


static func is_phone() -> bool:
	if _forced != Kind.AUTO:
		return _forced == Kind.PHONE
	return PHONE_FEATURES.any(func(feature: String) -> bool: return OS.has_feature(feature))


static func is_pc() -> bool:
	return not is_phone()


## 테스트와 화면 확인에서 기기를 정한다. AUTO면 실제 기기로 돌아간다.
static func force(kind: Kind) -> void:
	_forced = kind


static func phrase(phone_text: String) -> String:
	return str(PC_PHRASES.get(phone_text, phone_text)) if is_pc() else phone_text


## 화면의 쓸 수 있는 자리(작업 표시줄 제외)에 테두리까지 들어가는 첫 창의 자리와 크기. 모자라면 비율을 지키며 줄인다.
## frame: 창 테두리와 제목 줄이 더하는 크기. 돌려주는 자리는 테두리를 뺀 안쪽의 왼쪽 위다(좌우와 아래 테두리는 두께가 같다고 본다).
static func get_first_window_rect(usable: Rect2i, frame: Vector2i = Vector2i.ZERO) -> Rect2i:
	var room: Vector2 = Vector2(usable.size - frame)
	var ratio: float = minf(1.0, minf(room.x / PC_WINDOW_SIZE.x, room.y / PC_WINDOW_SIZE.y))
	var size: Vector2i = Vector2i(Vector2(PC_WINDOW_SIZE) * ratio)
	var border: int = frame.x / 2
	return Rect2i(usable.position + (usable.size - size - frame) / 2 + Vector2i(border, frame.y - border), size)


## 게임을 켤 때 한 번. 기본 크기 그대로 뜬 PC 창만 키운다. 크기가 다르거나 최대화된 창(--resolution, --maximized 등)은 건드리지 않는다.
## 엔진이 --resolution을 먼저 읽고 지우므로, 기본 크기와 똑같이 준 것만은 가려낼 수 없다.
static func fit_first_window(window: Window) -> void:
	var base: Vector2i = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	if is_phone() or OS.has_feature("web") or DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor() or window.is_embedded():
		return
	if window.mode != Window.MODE_WINDOWED or window.size != base:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	if not usable.has_area():
		return
	var rect: Rect2i = get_first_window_rect(usable, window.get_size_with_decorations() - window.size)
	window.size = rect.size
	window.position = rect.position
