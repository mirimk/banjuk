extends Control
## 퇴근 후 보상 그림: 반죽이가 보상을 즐기는 장면을 2px 블록 픽셀 도형으로 표현한다.
## art: sleep / youtube / ramen / chicken / walk / karaoke / sauna / spa / massage

const UIUtil = preload("res://scripts/systems/ui_util.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")
const Art = preload("res://scripts/systems/art.gd")

const W := 320.0
const H := 150.0

var art := "sleep"
var damage := 0.0
var _hero: BreadCharacter
var _front: Control
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_hero = BreadCharacter.new()
	_hero.kind = "banjuk"
	add_child(_hero)
	_front = Control.new()
	_front.size = Vector2(W, H)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	setup(art, damage)


func setup(a: String, dmg: float) -> void:
	art = a
	damage = dmg
	if _hero == null:
		return
	_hero.damage = dmg
	var has_pic := Art.sprite("reward", "reward_" + art) != null   # 그림이 있으면 그림만 보여 준다
	_hero.visible = not has_pic
	_front.visible = not has_pic
	_hero.rotation = 0.0
	_hero.walking = false
	_hero.scale = Vector2(3, 3)
	match art:
		"sleep":
			_hero.position = Vector2(178, 108)   # 누운 자세: 머리는 왼쪽 베개 쪽
			_hero.rotation = -PI / 2.0
			_hero.scale = Vector2(2.0, 2.0)
		"walk":
			_hero.position = Vector2(160 + 20 * sin(_t), 128)
			_hero.walking = true
		"spa", "sauna":
			_hero.position = Vector2(150, 126)
		_:
			_hero.position = Vector2(140, 130)


func _process(delta: float) -> void:
	_t += delta
	if art == "walk" and _hero != null:
		_hero.position.x = 160.0 + 30.0 * sin(_t * 0.8)
		_hero.scale.x = 3.0 if cos(_t * 0.8) >= 0.0 else -3.0
	queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	var pic := Art.sprite("reward", "reward_" + art)
	if pic != null:
		draw_texture_rect(pic, Rect2(0, 0, W, H), false)
		return
	match art:
		"sleep":
			_bg(Color(0.16, 0.17, 0.32))
			_window_moon(Vector2(250, 22))
			UIUtil.rounded(self, Rect2(40, 100, 240, 40), Color(0.62, 0.48, 0.62), Color(0.40, 0.28, 0.40), 10, 2)
			UIUtil.rounded(self, Rect2(70, 86, 60, 26), Color.WHITE, Color(0.8, 0.8, 0.85), 10, 1)
		"youtube":
			_bg(Color(0.20, 0.20, 0.32))
			UIUtil.rounded(self, Rect2(30, 112, 260, 30), Color(0.55, 0.40, 0.30), Color(0.40, 0.28, 0.2), 6, 2)
		"ramen":
			_bg(Color(0.28, 0.25, 0.22))
			UIUtil.rounded(self, Rect2(60, 20, 200, 60), Color(0.95, 0.95, 0.9), Color(0.7, 0.7, 0.7), 4, 2)
			for k in 4:
				draw_rect(Rect2(70 + k * 48, 30, 40, 40), [Color(0.95, 0.5, 0.3), Color(0.4, 0.7, 0.9), Color(0.9, 0.8, 0.3), Color(0.5, 0.8, 0.5)][k])
			UIUtil.text(self, "24시 편의점", Vector2(60, 16), 10, Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 200)
			draw_rect(Rect2(20, 118, 280, 32), Color(0.70, 0.62, 0.52))
		"chicken":
			_bg(Color(0.30, 0.22, 0.28))
			draw_rect(Rect2(20, 116, 280, 34), Color(0.55, 0.38, 0.25))
		"walk":
			_bg(Color(0.10, 0.14, 0.30))
			_window_moon(Vector2(250, 24), false)
			for k in 7:   # 건너편 빌딩 불빛
				draw_rect(Rect2(10 + k * 44, 58 - (k % 3) * 10, 30, 30 + (k % 3) * 10), Color(0.18, 0.20, 0.35))
				draw_rect(Rect2(16 + k * 44, 64 - (k % 3) * 10, 4, 4), Color(1.0, 0.9, 0.5, 0.8))
			draw_rect(Rect2(0, 88, W, 30), Color(0.15, 0.30, 0.55))
			for k in 5:
				draw_line(Vector2(240 + sin(_t * 2 + k) * 6, 92 + k * 5), Vector2(262 + sin(_t * 2 + k) * 6, 92 + k * 5), Color(1.0, 0.95, 0.7, 0.6), 2.0)
			draw_rect(Rect2(0, 118, W, 32), Color(0.35, 0.45, 0.30))
		"karaoke":
			_bg(Color(0.18, 0.08, 0.25))
			for k in 6:
				var a := _t * 1.5 + k
				draw_circle(Vector2(160 + cos(a) * 130, 40 + sin(a * 1.3) * 25), 14.0, Color.from_hsv(fmod(k * 0.17 + _t * 0.1, 1.0), 0.6, 1.0, 0.25))
			UIUtil.rounded(self, Rect2(196, 22, 110, 64), Color(0.05, 0.05, 0.12), Color(0.5, 0.5, 0.6), 4, 2)
			for k in 3:
				draw_rect(Rect2(206, 34 + k * 16, 90 * (0.5 + 0.5 * fmod(_t * 0.4 + k * 0.3, 1.0)), 6), Color(0.4, 0.9, 1.0, 0.8))
			draw_rect(Rect2(0, 122, W, 28), Color(0.35, 0.15, 0.40))
		"sauna":
			_bg(Color(0.62, 0.42, 0.26))
			for x in range(0, int(W), 22):
				draw_line(Vector2(x, 0), Vector2(x, 120), Color(0.52, 0.34, 0.20), 2.0)
			draw_rect(Rect2(0, 120, W, 30), Color(0.78, 0.58, 0.36))
			for k in 3:   # 맥반석 달걀
				UIUtil.ellipse(self, Vector2(236 + k * 18, 130), Vector2(7, 9), Color(0.80, 0.62, 0.42))
		"spa":
			_bg(Color(0.70, 0.86, 0.88))
			for k in 4:
				draw_rect(Rect2(10 + k * 80, 10, 60, 60), Color(1, 1, 1, 0.25))
		"massage":
			_bg(Color(0.88, 0.78, 0.82))
			UIUtil.rounded(self, Rect2(20, 116, 280, 24), Color(0.95, 0.95, 0.97), Color(0.75, 0.75, 0.8), 6, 2)
			draw_circle(Vector2(270, 100), 8.0, Color(0.95, 0.85, 0.5))
			draw_line(Vector2(270, 92), Vector2(270, 84 - 2 * sin(_t * 6)), Color(1.0, 0.7, 0.2), 3.0)


## 반죽이 앞에 그려지는 소품들
func _draw_front() -> void:
	var f := _front
	match art:
		"sleep":
			UIUtil.rounded(f, Rect2(156, 80, 124, 50), Color(0.85, 0.72, 0.88), Color(0.55, 0.42, 0.58), 12, 2)
			for k in 3:
				var ph := fmod(_t * 0.5 + k * 0.33, 1.0)
				UIUtil.text(f, "Z", Vector2(150 + k * 14 + ph * 20, 70 - ph * 40), 12 + k * 3, Color(1, 1, 1, 1.0 - ph))
		"youtube":
			UIUtil.rounded(f, Rect2(164, 74, 70, 44), Color(0.15, 0.15, 0.18), Color(0.35, 0.35, 0.4), 4, 2)
			draw_glow(f, Rect2(168, 78, 62, 36), Color(0.95, 0.30, 0.25, 0.75 + 0.15 * sin(_t * 4.0)))
			f.draw_colored_polygon(PackedVector2Array([Vector2(193, 88), Vector2(193, 104), Vector2(206, 96)]), Color.WHITE)
			UIUtil.text(f, "빵 굽는 영상 #47", Vector2(150, 70), 8, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 100)
		"ramen":
			UIUtil.rounded(f, Rect2(178, 96, 46, 30), Color(0.95, 0.35, 0.25), Color(0.7, 0.2, 0.15), 4, 2)
			UIUtil.text(f, "라면", Vector2(178, 116), 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 46)
			f.draw_line(Vector2(196, 96), Vector2(214, 64), Color(0.85, 0.70, 0.45), 2.0)
			f.draw_line(Vector2(202, 96), Vector2(222, 66), Color(0.85, 0.70, 0.45), 2.0)
			_steam(f, Vector2(200, 92))
		"chicken":
			UIUtil.rounded(f, Rect2(180, 100, 92, 26), Color(0.95, 0.90, 0.82), Color(0.75, 0.25, 0.2), 3, 2)
			UIUtil.text(f, "치킨", Vector2(180, 120), 10, Color(0.75, 0.25, 0.2), HORIZONTAL_ALIGNMENT_CENTER, 92)
			for k in 4:
				_drumstick(f, Vector2(192 + k * 20, 98 - (k % 2) * 4))
			_drumstick(f, Vector2(166, 94))   # 손에 든 닭다리
			UIUtil.rounded(f, Rect2(280, 92, 14, 32), Color(0.20, 0.12, 0.10), Color(0.1, 0.05, 0.05), 3, 1)
		"walk":
			for k in 3:
				var x := fmod(_t * 18.0 + k * 110.0, W + 40) - 20
				UIUtil.text(f, "~", Vector2(x, 104), 12, Color(1, 1, 1, 0.4))
		"karaoke":
			f.draw_line(Vector2(168, 102), Vector2(178, 82), Color(0.25, 0.25, 0.28), 4.0)
			f.draw_circle(Vector2(180, 78), 7.0, Color(0.55, 0.55, 0.6))
			for k in 3:
				var ph := fmod(_t * 0.7 + k * 0.33, 1.0)
				UIUtil.text(f, "♪", Vector2(110 - ph * 30 + k * 10, 80 - ph * 50), 14, Color.from_hsv(k * 0.3, 0.5, 1.0, 1.0 - ph))
		"sauna":
			_sheep_towel(f, Vector2(150, 74))
			_steam(f, Vector2(110, 110))
			_steam(f, Vector2(200, 110))
		"spa":
			UIUtil.rounded(f, Rect2(70, 108, 180, 40), Color(0.95, 0.97, 1.0), Color(0.7, 0.75, 0.8), 18, 2)
			f.draw_rect(Rect2(78, 108, 164, 8), Color(0.55, 0.80, 0.95, 0.8))
			for k in 6:
				f.draw_circle(Vector2(90 + k * 26, 108 + sin(_t * 3 + k) * 2), 4.0, Color(1, 1, 1, 0.9))
			UIUtil.ellipse(f, Vector2(150, 76), Vector2(18, 7), Color(1, 1, 1))   # 머리 수건
			f.draw_circle(Vector2(143, 88), 3.5, Color(0.55, 0.80, 0.45))   # 오이
			f.draw_circle(Vector2(157, 88), 3.5, Color(0.55, 0.80, 0.45))
			_steam(f, Vector2(110, 104))
			_steam(f, Vector2(200, 104))
		"massage":
			for side in [-1, 1]:
				var p := Vector2(140 + side * 52, 104 + sin(_t * 5.0 + side) * 3)
				UIUtil.ellipse(f, p, Vector2(12, 8), Color(0.92, 0.76, 0.62))
				for k in 4:
					UIUtil.ellipse(f, p + Vector2(-8 + k * 5, -7), Vector2(2.2, 4), Color(0.92, 0.76, 0.62))
			UIUtil.text(f, "꾹 꾹", Vector2(110, 70), 11, Color(0.55, 0.30, 0.35, 0.6 + 0.4 * sin(_t * 5.0)), HORIZONTAL_ALIGNMENT_CENTER, 60)


func _bg(c: Color) -> void:
	draw_rect(Rect2(0, 0, W, H), c)


func _window_moon(p: Vector2, frame: bool = true) -> void:
	if frame:
		UIUtil.rounded(self, Rect2(p - Vector2(30, 14), Vector2(60, 44)), Color(0.06, 0.08, 0.20), Color(0.5, 0.45, 0.4), 3, 3)
	draw_circle(p + Vector2(4, 6), 9.0, Color(1.0, 0.95, 0.75))
	draw_circle(p + Vector2(8, 3), 8.0, Color(0.06, 0.08, 0.20) if frame else Color(0.10, 0.14, 0.30))


static func draw_glow(ci: CanvasItem, r: Rect2, c: Color) -> void:
	ci.draw_rect(r, c)


func _steam(ci: CanvasItem, p: Vector2) -> void:
	for k in 3:
		var ph := fmod(_t * 0.8 + k * 0.33, 1.0)
		ci.draw_circle(p + Vector2(sin(_t * 2.0 + k) * 4.0 + k * 6 - 6, -ph * 30), 3.0 + ph * 5.0, Color(1, 1, 1, 0.5 * (1.0 - ph)))


func _drumstick(ci: CanvasItem, p: Vector2) -> void:
	UIUtil.ellipse(ci, p, Vector2(8, 6), Color(0.78, 0.46, 0.18))
	ci.draw_line(p + Vector2(5, 3), p + Vector2(11, 8), Color(0.98, 0.95, 0.88), 3.0)
	ci.draw_circle(p + Vector2(12, 9), 2.2, Color(0.98, 0.95, 0.88))


## 찜질방 양머리 수건
func _sheep_towel(ci: CanvasItem, c: Vector2) -> void:
	UIUtil.ellipse(ci, c + Vector2(0, -6), Vector2(26, 11), Color(0.98, 0.92, 0.80))
	ci.draw_circle(c + Vector2(-22, -2), 8.0, Color(0.98, 0.92, 0.80))
	ci.draw_circle(c + Vector2(22, -2), 8.0, Color(0.98, 0.92, 0.80))
	ci.draw_circle(c + Vector2(-22, -2), 4.0, Color(0.90, 0.80, 0.65))
	ci.draw_circle(c + Vector2(22, -2), 4.0, Color(0.90, 0.80, 0.65))
