extends Node2D
## 임시 캐릭터: 도형으로 그린 빵 캐릭터들.
## 원점(0,0)은 발밑 중앙. 좌우 반전은 scale.x 로 한다.

const UIUtil = preload("res://scripts/systems/ui_util.gd")

## "banjuk"(주인공) / "boss"(사장) / "crew"(크루) / "child"(꼬마 손님)
@export var kind: String = "banjuk"
var walking := false
var stain := 0.0  # 손에 묻은 반죽 0~1
## 반죽 손상 0~100: 높을수록 몸이 반죽처럼 허옇게 질척해지고 손에 반죽이 들러붙는다
var damage := 0.0

var _t := 0.0


func _px(v: float) -> float:
	return roundf(v / 2.0) * 2.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var bob := 0.0
	if walking:
		bob = -absf(sin(_t * 12.0)) * 2.0
	else:
		bob = sin(_t * 2.0) * 0.6
	if kind != "crew":   # 크루는 픽셀화하지 않고 예전처럼 부드럽게 움직인다
		bob = _px(bob)
	if _draw_sprite(bob):
		return
	match kind:
		"banjuk":
			_draw_banjuk(bob)
		"boss":
			_draw_boss(bob)
		"crew":
			UIUtil.begin_smooth()   # 크루는 픽셀화하지 않고 부드럽게
			_draw_crew(bob)
			UIUtil.end_smooth()
		"child":
			_draw_child(bob)


## 스프라이트(시험판): 그림이 있으면 도형 대신 그린다. [그림 이름, 키(게임 좌표)]
## 반죽이는 반죽 손상 단계별 그림 4장 (banjuk_0 / 30 / 60 / 90)
const SPRITE := {"banjuk": ["banjuk", 30.0], "boss": ["boss", 80.0], "crew": ["crew", 28.0]}


func _draw_sprite(bob: float) -> bool:
	if not SPRITE.has(kind):
		return false
	var Art = load("res://scripts/systems/art.gd")
	var key: String = SPRITE[kind][0]
	if kind == "banjuk":
		key = "banjuk_%d" % (0 if damage < 15.0 else (30 if damage < 45.0 else (60 if damage < 75.0 else 90)))
	var tex: Texture2D = Art.sprite("char", key)
	if tex == null:
		return false
	Art.draw_sprite_feet(self, tex, Vector2(0, bob), float(SPRITE[kind][1]))
	return true


func _draw_banjuk(bob: float) -> void:
	var t := clampf(damage / 100.0, 0.0, 1.0)
	var dough_col := Color(0.93, 0.90, 0.82)
	var crust := Color(0.80, 0.52, 0.26).lerp(dough_col.darkened(0.1), t * 0.7)
	var bun := Color(0.95, 0.77, 0.48).lerp(dough_col, t * 0.8)
	var st := maxf(stain, t)
	var o := Vector2(0, bob)
	# 발
	draw_rect(Rect2(Vector2(-8, -3) + o, Vector2(5, 3)), Color(0.45, 0.28, 0.15))
	draw_rect(Rect2(Vector2(3, -3) + o, Vector2(5, 3)), Color(0.45, 0.28, 0.15))
	# 몸통
	UIUtil.ellipse(self, Vector2(0, -14) + o, Vector2(15, 12), bun)
	UIUtil.ellipse(self, Vector2(0, -19) + o, Vector2(13, 7), crust)
	# 팔(손)
	UIUtil.ellipse(self, Vector2(-15, -10) + o, Vector2(3.5, 3.5), bun)
	UIUtil.ellipse(self, Vector2(15, -10) + o, Vector2(3.5, 3.5), bun)
	# 손에 붙은 반죽
	if st > 0.05:
		var dough := Color(0.88, 0.85, 0.76)
		UIUtil.ellipse(self, Vector2(16, -9) + o, Vector2(2.5 + st * 2.0, 2.0 + st * 2.5), dough)
		draw_line(Vector2(16, -7) + o, Vector2(16.5, -4 + st * 3.0) + o, dough, 1.5)
		if st > 0.5:
			UIUtil.ellipse(self, Vector2(-16, -9) + o, Vector2(1.5 + st * 1.5, 1.5 + st * 2.0), dough)
			draw_line(Vector2(-16, -7) + o, Vector2(-16.5, -5 + st * 2.0) + o, dough, 1.2)
	# 얼굴
	draw_circle(Vector2(-5, -13) + o, 1.6, Color(0.15, 0.08, 0.05))
	draw_circle(Vector2(5, -13) + o, 1.6, Color(0.15, 0.08, 0.05))
	UIUtil.ellipse(self, Vector2(-9, -9) + o, Vector2(2.5, 1.4), Color(0.98, 0.58, 0.55))
	UIUtil.ellipse(self, Vector2(9, -9) + o, Vector2(2.5, 1.4), Color(0.98, 0.58, 0.55))
	draw_line(Vector2(-1.5, -10) + o, Vector2(1.5, -10) + o, Color(0.3, 0.15, 0.08), 1.0)


func _draw_boss(bob: float) -> void:
	# 덩치 큰 사장: 살짝 까무잡잡한 피부, 짙은 회색 옷, 수염 없음
	var white := Color(0.97, 0.96, 0.92)
	var skin := Color(0.74, 0.55, 0.40)
	var cloth := Color(0.27, 0.27, 0.29)
	var cloth_hi := Color(0.34, 0.34, 0.36)
	var o := Vector2(0, bob * 0.5)
	# 다리
	draw_rect(Rect2(Vector2(-11, -10) + o, Vector2(8, 10)), Color(0.18, 0.18, 0.19))
	draw_rect(Rect2(Vector2(3, -10) + o, Vector2(8, 10)), Color(0.18, 0.18, 0.19))
	# 몸 (넓은 어깨, 둥근 배)
	UIUtil.rounded(self, Rect2(Vector2(-17, -40) + o, Vector2(34, 32)), cloth, Color(0, 0, 0, 0), 6)
	UIUtil.ellipse(self, Vector2(0, -18) + o, Vector2(15, 10), cloth_hi)
	# 단추
	for k in 3:
		draw_circle(Vector2(0, -34 + k * 7) + o, 1.1, Color(0.16, 0.16, 0.17))
	# 팔 (굵게) + 손
	draw_rect(Rect2(Vector2(-23, -38) + o, Vector2(7, 21)), cloth)
	draw_rect(Rect2(Vector2(16, -38) + o, Vector2(7, 21)), cloth)
	draw_circle(Vector2(-19.5, -16) + o, 3.6, skin)
	draw_circle(Vector2(19.5, -16) + o, 3.6, skin)
	# 목 + 머리
	draw_rect(Rect2(Vector2(-4, -44) + o, Vector2(8, 5)), skin.darkened(0.1))
	draw_circle(Vector2(0, -50) + o, 9.5, skin)
	# 감은 눈(웃는 눈) + 미소
	draw_line(Vector2(-6, -51) + o, Vector2(-2.5, -52.5) + o, Color(0.15, 0.08, 0.05), 1.3)
	draw_line(Vector2(2.5, -52.5) + o, Vector2(6, -51) + o, Color(0.15, 0.08, 0.05), 1.3)
	draw_arc(Vector2(0, -47) + o, 3.0, 0.3, PI - 0.3, 8, Color(0.35, 0.15, 0.08), 1.2)
	# 제빵사 모자
	draw_rect(Rect2(Vector2(-9, -66) + o, Vector2(18, 8)), white)
	draw_circle(Vector2(-7, -68) + o, 5.5, white)
	draw_circle(Vector2(0, -71) + o, 6.5, white)
	draw_circle(Vector2(7, -68) + o, 5.5, white)


func _draw_crew(bob: float) -> void:
	var gold := Color(0.86, 0.58, 0.24)
	var dark := Color(0.62, 0.38, 0.14)
	var o := Vector2(0, bob)
	draw_rect(Rect2(Vector2(-7, -3) + o, Vector2(4, 3)), Color(0.40, 0.25, 0.12))
	draw_rect(Rect2(Vector2(3, -3) + o, Vector2(4, 3)), Color(0.40, 0.25, 0.12))
	# 크루아상 마디 (오른쪽 끝 마디만 색이 바래 있다... 이미 흡수된 흔적)
	var xs := [-16.0, -8.0, 0.0, 8.0, 16.0]
	for i in xs.size():
		var x: float = xs[i]
		var t := absf(x) / 16.0
		var y := -16.0 + t * t * 7.0
		var r := Vector2(6.5 - t * 2.0, 10.0 - t * 4.0)
		var col := gold
		if i == xs.size() - 1:
			col = Color(0.80, 0.74, 0.62)
		UIUtil.ellipse(self, Vector2(x, y) + o, r, col)
		if i > 0:
			draw_line(Vector2(x - 4, y - r.y * 0.8) + o, Vector2(x - 4, y + r.y * 0.8) + o, dark, 1.0)
	# 반쯤 감긴 눈
	draw_line(Vector2(-6, -18) + o, Vector2(-2, -18) + o, Color(0.2, 0.1, 0.05), 1.2)
	draw_line(Vector2(2, -18) + o, Vector2(6, -18) + o, Color(0.2, 0.1, 0.05), 1.2)
	draw_circle(Vector2(-4, -16.8) + o, 1.0, Color(0.2, 0.1, 0.05))
	draw_circle(Vector2(4, -16.8) + o, 1.0, Color(0.2, 0.1, 0.05))
	draw_line(Vector2(-2, -12) + o, Vector2(2, -12.5) + o, Color(0.35, 0.18, 0.08), 1.0)


func _draw_child(bob: float) -> void:
	var bun := Color(0.99, 0.88, 0.66)
	var o := Vector2(0, bob)
	draw_rect(Rect2(Vector2(-5, -2) + o, Vector2(3, 2)), Color(0.6, 0.3, 0.3))
	draw_rect(Rect2(Vector2(2, -2) + o, Vector2(3, 2)), Color(0.6, 0.3, 0.3))
	UIUtil.ellipse(self, Vector2(0, -10) + o, Vector2(10, 9), bun)
	# 리본
	UIUtil.ellipse(self, Vector2(-4, -19) + o, Vector2(4, 2.5), Color(0.95, 0.45, 0.60))
	UIUtil.ellipse(self, Vector2(4, -19) + o, Vector2(4, 2.5), Color(0.95, 0.45, 0.60))
	draw_circle(Vector2(0, -19) + o, 1.5, Color(0.80, 0.30, 0.45))
	draw_circle(Vector2(-3.5, -10) + o, 1.4, Color(0.15, 0.08, 0.05))
	draw_circle(Vector2(3.5, -10) + o, 1.4, Color(0.15, 0.08, 0.05))
	draw_arc(Vector2(0, -8) + o, 2.0, 0.2, PI - 0.2, 6, Color(0.4, 0.15, 0.1), 1.0)
