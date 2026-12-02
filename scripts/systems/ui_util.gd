extends RefCounted

const FONT: Font = preload("res://assets/ui/default_font.tres")

## true 인 동안 ellipse·rounded 가 픽셀 대신 예전의 부드러운 도형으로 그린다.
## 빵·반죽·르방·크루처럼 부드러운 그림이 더 나은 것들은 begin_smooth() … end_smooth() 사이에서 그린다.
static var smooth := false


static func begin_smooth() -> void:
	smooth = true


static func end_smooth() -> void:
	smooth = false
## 임시 UI/도형 그리기 도우미. 최종 에셋이 들어오면 대부분 교체될 예정.


static func label(text: String, size: int = 12, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------- UI 그림 (시험판)
## assets/sprites/ui/<이름>.png 이 있으면 패널·버튼·이름표·말풍선을 그림(9조각)으로 그린다
static var _ui_cache := {}


static func ui_tex(n: String) -> Texture2D:
	if not _ui_cache.has(n):
		var path := "res://assets/sprites/ui/%s.png" % n
		_ui_cache[n] = load(path) if ResourceLoader.exists(path) else null
	return _ui_cache[n]


static func icon(n: String) -> Texture2D:
	var key := "icon/" + n
	if not _ui_cache.has(key):
		var path := "res://assets/sprites/icon/%s.png" % n
		_ui_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return _ui_cache[key]


## 아이콘을 center 가운데에 size 크기로. 그림이 없으면 false
static func draw_icon(ci: CanvasItem, n: String, center: Vector2, size: float, mod: Color = Color.WHITE) -> bool:
	var t := icon(n)
	if t == null:
		return false
	ci.draw_texture_rect(t, Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size)), false, mod)
	return true


## [그림 이름, 모서리(그림 픽셀: 왼·위·오른·아래), 축척]
const UI_NINE := {
	"panel": ["ui_panel", Vector4(48, 48, 48, 48), 1.0 / 3.0],
	"button": ["ui_button", Vector4(40, 18, 40, 22), 1.0 / 4.5],
	"button_pressed": ["ui_button_pressed", Vector4(40, 18, 40, 22), 1.0 / 4.5],
	"button_disabled": ["ui_button_disabled", Vector4(36, 18, 36, 22), 1.0 / 4.5],
	"tag": ["ui_tag", Vector4(26, 14, 26, 14), 1.0 / 4.0],
	"bubble": ["ui_bubble", Vector4(40, 36, 40, 36), 1.0 / 4.0],
}


static func ui_box(kind: String, pad: Vector4 = Vector4(8, 4, 8, 4), mod: Color = Color.WHITE) -> StyleBox:
	var spec: Array = UI_NINE[kind]
	var t := ui_tex(spec[0])
	if t == null:
		return null
	return TexBox.make(t, spec[1], spec[2], pad, mod)


## _draw 안에서 9조각 그림 상자 그리기. 그림이 없으면 false
static func nine(ci: CanvasItem, kind: String, rect: Rect2, mod: Color = Color.WHITE) -> bool:
	var spec: Array = UI_NINE[kind]
	var t := ui_tex(spec[0])
	if t == null:
		return false
	TexBox.draw_nine(ci.get_canvas_item(), t, rect, spec[1], spec[2], mod)
	return true


static func panel_style(bg: Color, border: Color, width: int = 2) -> StyleBox:
	# 밝은 패널은 패널 그림으로 (어두운 반투명 막대·알림은 그대로)
	if bg.a > 0.8 and bg.get_luminance() > 0.6:
		var tb := ui_box("panel", Vector4(12, 10, 12, 10))
		if tb != null:
			return tb
	# 픽셀 UI: 둥근 모서리 대신 각진 테두리와 제한된 색면
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(2, width))
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(6)
	return sb

static func button(text: String, size: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if ui_tex("ui_button") != null:   # 버튼 그림
		var pad := Vector4(14, 4, 14, 6)   # 양끝 밀 장식에 글자가 닿지 않게
		b.add_theme_stylebox_override("normal", ui_box("button", pad))
		b.add_theme_stylebox_override("hover", ui_box("button", pad, Color(1.15, 1.1, 1.05)))
		b.add_theme_stylebox_override("focus", ui_box("button", pad, Color(1.15, 1.1, 1.05)))
		b.add_theme_stylebox_override("pressed", ui_box("button_pressed", pad))
		b.add_theme_stylebox_override("disabled", ui_box("button_disabled", pad))
		b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.9))
		b.add_theme_color_override("font_pressed_color", Color(0.95, 0.85, 0.7))
		b.add_theme_color_override("font_focus_color", Color(1.0, 0.98, 0.9))
		b.add_theme_color_override("font_disabled_color", Color(0.42, 0.38, 0.34))
		return b
	b.add_theme_stylebox_override("normal", panel_style(Color(0.30, 0.20, 0.14), Color(0.55, 0.40, 0.28)))
	b.add_theme_stylebox_override("hover", panel_style(Color(0.42, 0.28, 0.18), Color(0.98, 0.85, 0.60)))
	b.add_theme_stylebox_override("focus", panel_style(Color(0.42, 0.28, 0.18), Color(0.98, 0.85, 0.60)))
	b.add_theme_stylebox_override("pressed", panel_style(Color(0.22, 0.14, 0.10), Color(0.98, 0.85, 0.60)))
	b.add_theme_stylebox_override("disabled", panel_style(Color(0.20, 0.17, 0.15), Color(0.30, 0.26, 0.22)))
	b.add_theme_color_override("font_color", Color(0.98, 0.90, 0.75))
	b.add_theme_color_override("font_disabled_color", Color(0.50, 0.45, 0.40))
	return b


## 픽셀 타원: 2px 높이의 수평 블록을 쌓아 계단형 실루엣으로 표현한다.
static func ellipse(ci: CanvasItem, center: Vector2, radius: Vector2, color: Color, segments: int = 8) -> void:
	if smooth:
		var pts := PackedVector2Array()
		for i in 24:
			var ang := TAU * float(i) / 24.0
			pts.append(center + Vector2(cos(ang) * radius.x, sin(ang) * radius.y))
		ci.draw_colored_polygon(pts, color)
		return
	var block := 2.0
	var cy := roundf(center.y / block) * block
	var cx := roundf(center.x / block) * block
	var ry := maxi(1, int(ceil(radius.y / block)))
	for row in range(-ry, ry + 1):
		var yy := float(row) * block
		var ratio := 1.0 - (yy * yy) / maxf(1.0, radius.y * radius.y)
		if ratio <= 0.0:
			continue
		var half_width := floorf(sqrt(ratio) * radius.x / block) * block
		var x0 := cx - half_width
		var y0 := cy + yy
		ci.draw_rect(Rect2(x0, y0, half_width * 2.0 + block, block), color)

## 글자를 그린다. width > 0 이면 그 폭 안에서 정렬한다. pos 는 글자 기준선(baseline) 왼쪽.
static func text(ci: CanvasItem, s: String, pos: Vector2, size: int = 10, color: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	ci.draw_string(FONT, pos, s, align, width, size, color)


## 여러 줄 글자 (자동 줄바꿈)
static func text_wrap(ci: CanvasItem, s: String, pos: Vector2, width: float, size: int = 10, color: Color = Color.WHITE, max_lines: int = -1) -> void:
	ci.draw_multiline_string(FONT, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, max_lines, color)


## 픽셀 사각형: 모서리를 둥글게 하지 않고 2px 단위의 각진 면으로 그린다.
static func rounded(ci: CanvasItem, rect: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 6, border_width: int = 0) -> void:
	if smooth:
		var sbs := StyleBoxFlat.new()
		sbs.bg_color = bg
		sbs.set_corner_radius_all(radius)
		if border_width > 0:
			sbs.border_color = border
			sbs.set_border_width_all(border_width)
		sbs.draw(ci.get_canvas_item(), rect)
		return
	var r := Rect2(roundf(rect.position.x / 2.0) * 2.0, roundf(rect.position.y / 2.0) * 2.0,
		roundf(rect.size.x / 2.0) * 2.0, roundf(rect.size.y / 2.0) * 2.0)
	ci.draw_rect(r, bg)
	if border_width > 0 and border.a > 0.0:
		var bw := maxf(2.0, float(border_width))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, bw)), border)
		ci.draw_rect(Rect2(r.position.x, r.end.y - bw, r.size.x, bw), border)
		ci.draw_rect(Rect2(r.position, Vector2(bw, r.size.y)), border)
		ci.draw_rect(Rect2(r.end.x - bw, r.position.y, bw, r.size.y), border)

## 게이지: v / max, 최적 구간 band(x~y) 표시
static func gauge(ci: CanvasItem, rect: Rect2, v: float, max_v: float, band: Vector2) -> void:
	ci.draw_rect(rect, Color(0, 0, 0, 0.3))
	ci.draw_rect(Rect2(rect.position.x + rect.size.x * band.x / max_v, rect.position.y, rect.size.x * (band.y - band.x) / max_v, rect.size.y), Color(0.47, 0.86, 0.47, 0.75))
	var w := rect.size.x * clampf(v / max_v, 0.0, 1.0)
	ci.draw_rect(Rect2(rect.position, Vector2(w, rect.size.y)), Color(1, 1, 1, 0.75))
	ci.draw_rect(Rect2(rect.position.x + w - 1.5, rect.position.y - 1, 2, rect.size.y + 2), Color(0.9, 0.2, 0.2))


## 이름표 (어두운 배경 + 흰 글자), center 는 이름표 중앙
static func tag(ci: CanvasItem, s: String, center: Vector2, size: int = 9) -> void:
	var w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0
	if ui_tex("ui_tag") != null:   # 이름표 그림 (양끝 장식만큼 넓게)
		w += 10.0
		nine(ci, "tag", Rect2(center.x - w / 2.0, center.y - size * 0.9, w, size * 1.8))
	else:
		rounded(ci, Rect2(center.x - w / 2.0, center.y - size * 0.8, w, size * 1.6), Color(0.35, 0.23, 0.12), Color(0, 0, 0, 0), 5)
	text(ci, s, Vector2(center.x - w / 2.0, center.y + size * 0.38), size, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
