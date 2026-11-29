extends Control
## 데우기 미니게임: 버튼(또는 Space)을 누르고 있는 동안 전자레인지가 돌아간다.
## 손님이 말한 초(秒)에 맞춰 손을 떼면 성공. 중간부터 유리문에 김이 서려 타이머가 안 보이니 감으로 맞춰야 한다.
## 누르기 → 떼기 방식이라 모바일에서는 화면을 꾹 누르고 있다가 떼면 된다.

signal finished(score: float)

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")

const PANEL := Rect2(140, 50, 360, 252)
const OVEN := Rect2(190, 92, 200, 124)
const WINDOW := Rect2(202, 104, 128, 100)
const BUTTON := Rect2(400, 122, 84, 84)
const FOG_AT := 0.55        # 목표 시간의 이 비율이 지나면 타이머에 김이 서림

var type := "cream"
var target := 5.0
var held := 0.0
var holding := false
var tol := 0.5              # 이 오차(초) 안이면 만점
var done := false
var score := 0.0
var feedback := ""
var _end_t := 0.0
var _t := 0.0
var _started := false


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP


func start(bread_type: String, secs: int, mood: float) -> void:
	type = bread_type
	target = float(secs)
	held = 0.0
	holding = false
	_started = false
	tol = 0.5 * D.mood_skill(mood)
	done = false
	score = 0.0
	feedback = ""
	show()


func tick(dt: float) -> void:
	_t += dt
	if done:
		_end_t -= dt
		if _end_t <= 0.0:
			hide()
			finished.emit(score)
		return
	if holding:
		held += dt
		if held >= target * 2.0 + 2.0:   # 너무 오래 누르면 자동으로 멈춤
			release()
	queue_redraw()


func press() -> void:
	if done or holding:
		return
	holding = true
	_started = true
	Sound.sfx("click")


func release() -> void:
	if done or not holding:
		return
	holding = false
	var diff := absf(held - target)
	score = 100.0 if diff <= tol else clampf(100.0 - (diff - tol) * 45.0, 0.0, 100.0)
	done = true
	_end_t = 1.1
	Sound.sfx("ding")
	var how := "딱 맞아요!" if score >= 90.0 else ("조금 %s" % ("덜 데웠어요" if held < target else "뜨거워요") if score >= 55.0 else ("너무 미지근해요…" if held < target else "너무 뜨거워요!"))
	feedback = "%.1f초 데움 (요청 %d초) — %s 점수 %d" % [held, int(target), how, int(score)]
	Sound.sfx("good" if score >= 70.0 else "bad")


## 테스트용
func debug_complete(secs: float) -> void:
	press()
	held = secs
	release()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.08, 0.05, 0.02, 0.55))
	UIUtil.rounded(self, PANEL, Color(1.0, 0.97, 0.92), Color(0.54, 0.35, 0.17), 10, 2)
	UIUtil.text(self, "%s %d초 데우기" % [D.BREADS[type].name, int(target)], PANEL.position + Vector2(0, 24), 15, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	UIUtil.text(self, "버튼을 꾹 누르고 있다가 %d초에 손을 떼세요 (Space 도 가능)" % int(target), PANEL.position + Vector2(0, 38), 9, Color(0.54, 0.35, 0.17), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	# 전자레인지
	UIUtil.rounded(self, Rect2(OVEN.position, Vector2(OVEN.size.x + 104, OVEN.size.y)), Color(0.82, 0.84, 0.86), Color(0.45, 0.48, 0.52), 8, 2)
	var glow := 0.25 + 0.15 * sin(_t * 12.0) if holding else 0.0
	UIUtil.rounded(self, WINDOW, Color(0.15, 0.13, 0.12).lerp(Color(1.0, 0.75, 0.3), glow), Color(0.3, 0.3, 0.32), 6, 2)
	var spin := _t * 3.0 if holding else 0.0
	var bc := WINDOW.get_center() + Vector2(cos(spin) * 10.0, sin(spin) * 3.0 + 14)
	UIUtil.ellipse(self, WINDOW.get_center() + Vector2(0, 26), Vector2(44, 8), Color(0.85, 0.85, 0.82, 0.6))
	Art.bread(self, type, bc, 2.2)
	if held > 0.0:
		for k in 3:
			var ph := fmod(_t * 0.9 + k * 0.33, 1.0)
			var x := bc.x - 14 + k * 14
			draw_line(Vector2(x, bc.y - 14 - ph * 26), Vector2(x + 3, bc.y - 22 - ph * 26), Color(1, 1, 1, 0.7 * (1.0 - ph) * minf(1.0, held / 2.0)), 2.0)
	# 디지털 타이머 (김이 서리면 안 보임)
	var disp := Rect2(OVEN.end.x - 4 - 60, OVEN.position.y + 14, 56, 22)
	draw_rect(disp, Color(0.08, 0.12, 0.08))
	var fog := clampf((held / maxf(0.1, target) - FOG_AT) / 0.15, 0.0, 1.0) if not done else 0.0
	var digits := "%.1f" % held
	UIUtil.text(self, digits, disp.position + Vector2(0, 17), 14, Color(0.4, 1.0, 0.5, 1.0 - fog), HORIZONTAL_ALIGNMENT_CENTER, disp.size.x)
	if fog > 0.0:
		UIUtil.rounded(self, disp.grow(2), Color(0.95, 0.95, 0.97, 0.85 * fog), Color(0, 0, 0, 0), 4)
		UIUtil.text(self, "김 서림", disp.position + Vector2(0, 16), 9, Color(0.4, 0.4, 0.45, fog), HORIZONTAL_ALIGNMENT_CENTER, disp.size.x)
	UIUtil.text(self, "요청: %d초" % int(target), Vector2(disp.position.x - 4, disp.end.y + 16), 10, Color(0.25, 0.25, 0.3), HORIZONTAL_ALIGNMENT_CENTER, disp.size.x + 8)
	# 누르는 버튼
	var pressed_c := Color(0.85, 0.35, 0.2) if holding else Color(0.95, 0.55, 0.25)
	draw_circle(BUTTON.get_center() + Vector2(0, 3), BUTTON.size.x / 2, Color(0.5, 0.25, 0.12))
	draw_circle(BUTTON.get_center() + (Vector2(0, 3) if holding else Vector2.ZERO), BUTTON.size.x / 2, pressed_c)
	UIUtil.text(self, "데우는 중" if holding else ("꾹 누르기" if not done else "완료"), BUTTON.position + Vector2(0, BUTTON.size.y / 2 + 5 + (3 if holding else 0)), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, BUTTON.size.x)
	var fb := feedback
	if fb == "":
		fb = "손을 떼는 순간 멈춰요" if _started else "준비되면 버튼을 누르세요"
	UIUtil.text(self, fb, Vector2(PANEL.position.x, PANEL.end.y - 22), 11, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and BUTTON.grow(16).has_point(event.position):
			press()
		elif not event.pressed:
			release()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		press()
	elif event.is_action_released("interact"):
		get_viewport().set_input_as_handled()
		release()
