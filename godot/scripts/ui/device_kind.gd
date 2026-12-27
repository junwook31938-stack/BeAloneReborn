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
