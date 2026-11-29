extends Control
## 자르기 미니게임: 빵 위의 점선(자를 자리)을 칼로 위에서 아래로 쓱 긋는다 (스와이프 / 마우스 드래그).
## 점선에 가깝고 곧게 그을수록 점수가 높다. 시간 안에 모든 점선을 잘라야 한다.

signal finished(score: float)

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")

const PANEL := Rect2(140, 50, 360, 252)
const BOARD := Rect2(176, 92, 288, 132)
const BREAD := Rect2(206, 112, 228, 92)
const TIME := 6.0

var type := "cream"
var pieces := 2
var guides: Array[float] = []      # 자를 x 위치
var cuts: Array = []               # 자른 결과 {"x", "score", "guide"}
var tol := 1.0
var elapsed := 0.0
var done := false
var score := 0.0
var feedback := ""
var _end_t := 0.0
var _stroke: PackedVector2Array = PackedVector2Array()
var _dragging := false
var _flash := 0.0


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP


func start(bread_type: String, n_pieces: int, mood: float) -> void:
	type = bread_type
	pieces = n_pieces
	guides.clear()
	for k in range(1, pieces):
		guides.append(BREAD.position.x + BREAD.size.x * float(k) / pieces)
	cuts.clear()
	tol = D.mood_skill(mood)
	elapsed = 0.0
	done = false
	score = 0.0
	feedback = ""
	_stroke = PackedVector2Array()
	_dragging = false
	show()


func tick(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 3.0)
	if done:
		_end_t -= dt
		if _end_t <= 0.0:
			hide()
			finished.emit(score)
		return
	elapsed += dt
	if elapsed >= TIME:
		_finish("시간 끝!")
	queue_redraw()


## 한 번 그은 선을 판정한다. 빵을 위아래로 충분히 가로질러야 자른 것으로 친다.
func stroke(pts: PackedVector2Array) -> void:
	if done or pts.size() < 2:
		return
	var top := INF
	var bottom := -INF
	var sx := 0.0
	for p in pts:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
		sx += p.x
	if bottom - top < BREAD.size.y * 0.6:
		feedback = "빵 위에서 아래까지 끝까지 그어 주세요!"
		return
	var mx := sx / pts.size()
	var wobble := 0.0
	for p in pts:
		wobble = maxf(wobble, absf(p.x - mx))
	# 아직 안 자른 점선 중 가장 가까운 것
	var best := -1
	var bd := INF
	for i in guides.size():
		if _cut_for(i):
			continue
		var d := absf(guides[i] - mx)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return
	var sc := clampf(100.0 - maxf(0.0, bd - 3.0 * tol) * 4.0 / tol - maxf(0.0, wobble - 6.0) * 2.0, 0.0, 100.0)
	cuts.append({"x": mx, "score": sc, "guide": best})
	_flash = 1.0
	Sound.sfx("knead")
	feedback = "싹둑! %s" % ("정확해요" if sc >= 85.0 else ("조금 비뚤어요" if sc >= 55.0 else "많이 빗나갔어요"))
	if cuts.size() >= guides.size():
		_finish("다 잘랐어요!")


func _cut_for(i: int) -> bool:
	for c in cuts:
		if int(c.guide) == i:
			return true
	return false


func _finish(msg: String) -> void:
	if done:
		return
	var sum := 0.0
	for c in cuts:
		sum += float(c.score)
	score = sum / maxf(1.0, guides.size())   # 못 자른 점선은 0점
	done = true
	_end_t = 1.1
	_dragging = false
	feedback = "%s 점수 %d" % [msg, int(score)]
	Sound.sfx("good" if score >= 70.0 else "bad")


## 테스트용: 모든 점선을 정확히 자른다
func debug_cut_all() -> void:
	for x in guides.duplicate():
		stroke(PackedVector2Array([Vector2(x, BREAD.position.y - 8), Vector2(x, BREAD.end.y + 8)]))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.08, 0.05, 0.02, 0.55))
	UIUtil.rounded(self, PANEL, Color(1.0, 0.97, 0.92), Color(0.54, 0.35, 0.17), 10, 2)
	var how := "반으로" if pieces == 2 else "%d조각으로" % pieces
	UIUtil.text(self, "%s %s 자르기" % [D.BREADS[type].name, how], PANEL.position + Vector2(0, 24), 15, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	UIUtil.text(self, "점선을 따라 위에서 아래로 쓱 그으세요", PANEL.position + Vector2(0, 38), 9, Color(0.54, 0.35, 0.17), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	# 도마
	UIUtil.rounded(self, BOARD, Color(0.82, 0.64, 0.42), Color(0.62, 0.45, 0.28), 10, 2)
	for k in 4:
		draw_line(BOARD.position + Vector2(10, 20 + k * 28), BOARD.position + Vector2(BOARD.size.x - 10, 24 + k * 28), Color(0.74, 0.56, 0.36), 1.0)
	# 빵 (자른 조각은 살짝 벌어진다)
	var xs: Array = [BREAD.position.x]
	var sorted_cuts := cuts.duplicate()
	sorted_cuts.sort_custom(func(a, b) -> bool: return float(a.x) < float(b.x))
	for c in sorted_cuts:
		xs.append(float(c.x))
	xs.append(BREAD.end.x)
	var col: Color = Art.BREAD_COLORS.get(type, Color(0.85, 0.6, 0.3))
	for i in range(xs.size() - 1):
		var off := (i - (xs.size() - 2) / 2.0) * 4.0
		var r := Rect2(float(xs[i]) + off + 1, BREAD.position.y, float(xs[i + 1]) - float(xs[i]) - 2, BREAD.size.y)
		UIUtil.rounded(self, r, col, col.darkened(0.25), 14 if i == 0 or i == xs.size() - 2 else 4, 2)
		draw_rect(Rect2(r.position + Vector2(4, 6), Vector2(r.size.x - 8, 10)), col.lightened(0.25))
	Art.bread(self, type, BREAD.position + Vector2(BREAD.size.x - 18, -4), 0.9)
	# 점선
	for i in guides.size():
		if _cut_for(i):
			continue
		var x := guides[i]
		var y := BREAD.position.y - 10
		while y < BREAD.end.y + 10:
			draw_line(Vector2(x, y), Vector2(x, y + 6), Color(0.95, 0.25, 0.2, 0.9), 2.0)
			y += 11
	# 칼질 자국
	if _stroke.size() >= 2:
		draw_polyline(_stroke, Color(0.85, 0.88, 0.92, 0.9), 3.0, true)
	if _flash > 0.0:
		draw_rect(BREAD.grow(6), Color(1, 1, 1, 0.25 * _flash))
	# 진행 · 시간
	var left := maxf(0.0, TIME - elapsed)
	var bar := Rect2(BOARD.position.x, BOARD.end.y + 8, BOARD.size.x, 5)
	draw_rect(bar, Color(0.90, 0.83, 0.73))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left / TIME, bar.size.y)), Color(0.9, 0.45, 0.2))
	var fb := feedback if feedback != "" else "자른 곳 %d / %d · 남은 시간 %.1f초" % [cuts.size(), guides.size(), left]
	UIUtil.text(self, fb, Vector2(PANEL.position.x, PANEL.end.y - 22), 11, Color(0.35, 0.23, 0.12), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)


func _gui_input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_stroke = PackedVector2Array([event.position])
		elif _dragging:
			_dragging = false
			stroke(_stroke)
			_stroke = PackedVector2Array()
	elif event is InputEventMouseMotion and _dragging:
		_stroke.append(event.position)
