extends Control
## 포장 미니게임 (모든 주문): 쟁반 위의 빵을 손가락으로 끌어 봉투(배달은 상자)에 넣고, 마지막에 스티커를 눌러 봉한다.
## 빨리 끝낼수록 점수가 높고, 봉투 밖에 떨어뜨리면 감점.

signal finished(score: float)

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")

const PANEL := Rect2(120, 50, 400, 252)
const TRAY := Rect2(146, 104, 168, 136)
const BAG := Rect2(372, 104, 116, 136)
const STICKER_R := 22.0

var types: Array = []
var pos: Array = []          # 각 빵의 현재 위치 (Vector2), 봉투에 넣으면 null
var home: Array = []
var drag := -1
var drag_off := Vector2.ZERO
var misses := 0
var elapsed := 0.0
var limit := 8.0
var ideal := 3.0
var box := false
var sealed := false
var done := false
var score := 0.0
var feedback := ""
var _end_t := 0.0
var _skill := 1.0


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP


func start(bread_types: Array, mood: float, delivery_box: bool) -> void:
	types = bread_types.duplicate()
	pos.clear()
	home.clear()
	for i in types.size():
		var p := TRAY.position + Vector2(44 + (i % 2) * 80, 36 + int(i / 2) * 62)
		pos.append(p)
		home.append(p)
	drag = -1
	misses = 0
	elapsed = 0.0
	_skill = D.mood_skill(mood)
	limit = 5.0 + types.size() * 1.5
	ideal = (1.6 + types.size() * 1.0) / _skill
	box = delivery_box
	sealed = false
	done = false
	score = 0.0
	feedback = ""
	show()


func packed_count() -> int:
	return pos.count(null)


func tick(dt: float) -> void:
	if done:
		_end_t -= dt
		if _end_t <= 0.0:
			hide()
			finished.emit(score)
		return
	elapsed += dt
	if elapsed >= limit:
		_finish(false)
	queue_redraw()


func _finish(ok: bool) -> void:
	if done:
		return
	if ok:
		score = clampf(100.0 - maxf(0.0, elapsed - ideal) * 9.0 - misses * 15.0, 20.0, 100.0)
	else:
		score = 20.0 + 40.0 * float(packed_count()) / maxf(1.0, types.size())
	done = true
	_end_t = 1.0
	drag = -1
	feedback = ("포장 완료! " if ok else "시간 끝! 대충 싸서 건넸어요. ") + "점수 %d" % int(score)
	Sound.sfx("good" if score >= 70.0 else "bad")


func _sticker_pos() -> Vector2:
	return BAG.position + Vector2(BAG.size.x / 2, 26)


## 테스트용: 전부 넣고 봉하기
func debug_complete() -> void:
	for i in pos.size():
		pos[i] = null
	sealed = true
	_finish(true)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.08, 0.05, 0.02, 0.55))
	UIUtil.rounded(self, PANEL, Color(1.0, 0.97, 0.92), Color(0.54, 0.35, 0.17), 10, 2)
	UIUtil.text(self, "%s하기 (빵 %d개)" % ["배달 상자 포장" if box else "봉투 포장", types.size()], PANEL.position + Vector2(0, 24), 15, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	var all_in := packed_count() == types.size()
	var how := "빵을 끌어서 %s에 넣으세요" % ("상자" if box else "봉투") if not all_in else "스티커를 눌러 봉하세요!"
	UIUtil.text(self, how, PANEL.position + Vector2(0, 38), 10, Color(0.54, 0.35, 0.17), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	# 쟁반
	UIUtil.rounded(self, TRAY, Color(0.80, 0.80, 0.78), Color(0.55, 0.55, 0.55), 10, 2)
	UIUtil.text(self, "쟁반", TRAY.position + Vector2(0, TRAY.size.y - 6), 8, Color(0.4, 0.4, 0.4), HORIZONTAL_ALIGNMENT_CENTER, TRAY.size.x)
	# 화살표
	for k in 3:
		var a := 0.3 + 0.4 * fmod(elapsed * 1.5 + k * 0.33, 1.0)
		UIUtil.text(self, "›", Vector2(326 + k * 12, 178), 22, Color(0.54, 0.35, 0.17, a))
	# 봉투 / 상자
	var bag_c := Color(0.86, 0.72, 0.52) if not box else Color(0.78, 0.60, 0.40)
	if box:
		UIUtil.rounded(self, BAG, bag_c, bag_c.darkened(0.3), 4, 2)
		draw_line(BAG.position + Vector2(0, 40), BAG.position + Vector2(BAG.size.x, 40), bag_c.darkened(0.3), 2.0)
	else:
		draw_colored_polygon(PackedVector2Array([BAG.position + Vector2(8, 0), BAG.position + Vector2(BAG.size.x - 8, 0), BAG.end, Vector2(BAG.position.x, BAG.end.y)]), bag_c)
		draw_polyline(PackedVector2Array([BAG.position + Vector2(8, 0), BAG.position + Vector2(BAG.size.x - 8, 0), BAG.end, Vector2(BAG.position.x, BAG.end.y), BAG.position + Vector2(8, 0)]), bag_c.darkened(0.3), 2.0)
		for k in 6:
			draw_line(BAG.position + Vector2(8 + k * 17, 2), BAG.position + Vector2(6 + k * 18, 10), bag_c.darkened(0.15), 1.0)
	UIUtil.text(self, "반죽 BAKERY", BAG.position + Vector2(0, BAG.size.y - 16), 9, bag_c.darkened(0.45), HORIZONTAL_ALIGNMENT_CENTER, BAG.size.x)
	UIUtil.text(self, "%d / %d" % [packed_count(), types.size()], BAG.position + Vector2(0, 80), 18, bag_c.darkened(0.45), HORIZONTAL_ALIGNMENT_CENTER, BAG.size.x)
	# 스티커
	if all_in:
		var sp := _sticker_pos()
		var pulse := 1.0 + (0.0 if sealed else 0.08 * sin(elapsed * 10.0))
		draw_circle(sp, STICKER_R * pulse, Color(0.85, 0.30, 0.25) if not sealed else Color(0.35, 0.65, 0.35))
		UIUtil.text(self, "봉하기" if not sealed else "완료", sp + Vector2(-STICKER_R, 4), 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, STICKER_R * 2)
	# 빵 (끌고 있는 빵은 맨 위에)
	for i in types.size():
		if pos[i] == null or i == drag:
			continue
		Art.bread(self, types[i], pos[i], 2.0)
	if drag >= 0 and pos[drag] != null:
		Art.bread(self, types[drag], pos[drag], 2.3)
	# 시간
	var left := maxf(0.0, limit - elapsed)
	var bar := Rect2(PANEL.position.x + 24, PANEL.end.y - 40, PANEL.size.x - 48, 5)
	draw_rect(bar, Color(0.90, 0.83, 0.73))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left / limit, bar.size.y)), Color(0.9, 0.45, 0.2))
	var fb := feedback if feedback != "" else "남은 시간 %.1f초%s" % [left, " · 떨어뜨림 %d" % misses if misses > 0 else ""]
	UIUtil.text(self, fb, Vector2(PANEL.position.x, PANEL.end.y - 18), 11, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)


func _gui_input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if packed_count() == types.size():
				if event.position.distance_to(_sticker_pos()) <= STICKER_R + 12:
					sealed = true
					Sound.sfx("ding")
					_finish(true)
				return
			for i in range(types.size() - 1, -1, -1):
				if pos[i] != null and (pos[i] as Vector2).distance_to(event.position) <= 26.0:
					drag = i
					drag_off = (pos[i] as Vector2) - event.position
					Sound.sfx("click")
					return
		elif drag >= 0:
			var i := drag
			drag = -1
			if BAG.grow(10).has_point(pos[i]):
				pos[i] = null
				Sound.sfx("knead")
				if packed_count() == types.size():
					feedback = ""
			else:
				if not TRAY.grow(10).has_point(pos[i]):
					misses += 1
					feedback = "앗, 떨어뜨렸어요! 다시 넣어 주세요"
					Sound.sfx("bad")
				pos[i] = home[i]
	elif event is InputEventMouseMotion and drag >= 0:
		pos[drag] = event.position + drag_off
