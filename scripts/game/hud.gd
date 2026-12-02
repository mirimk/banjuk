extends Control
## 상단 HUD: 반죽이 얼굴, 체력/반죽 손상/기분, 날짜·시각·시간대, 위치, 돈.

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")

var _avatar: BreadCharacter


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar = BreadCharacter.new()
	_avatar.position = Vector2(17, 29)
	_avatar.scale = Vector2(0.95, 0.95)
	add_child(_avatar)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var S: Dictionary = GameState.s
	if S.is_empty():
		return
	_avatar.damage = float(S.damage)
	# 상태바 그림(ui_hud_bar)은 가운데 모자 장식이 시간 글자를 가려서 쓰지 않는다 (어두운 막대 + 아이콘)
	var bar_tex: Texture2D = null
	var ink := Color(0.30, 0.17, 0.07) if bar_tex != null else Color(1.0, 0.97, 0.92)
	var accent := Color(0.72, 0.36, 0.05) if bar_tex != null else Color(1.0, 0.84, 0.54)
	if bar_tex != null:
		TexBox.draw_nine(get_canvas_item(), bar_tex, Rect2(0, 0, 640, 34), Vector4(90, 40, 90, 40), 0.2)
	else:
		draw_rect(Rect2(0, 0, 640, 32), Color(0.16, 0.10, 0.06, 0.88))
	_bar("stamina", "체력", float(S.stamina), Color(0.35, 0.65, 0.41), 38, ink)
	_bar("damage", "반죽 손상", float(S.damage), Color(0.78, 0.45, 0.18), 106, ink)
	_bar("mood", "기분", float(S.mood), Color(0.89, 0.70, 0.24), 174, ink)

	var scr := GameState.screen
	var ph: Dictionary = D.PHASES[int(S.phase_idx)]
	var label: String = ph.name if scr == "game" else ("퇴근 · 정산" if scr == "settle" else "퇴근 후 · 집")
	var time: String = D.fmt_time(float(S.minute)) if scr == "game" else ("18:00" if scr == "settle" else "21:00")
	var loc := "주방" if S.location == "kitchen" else "빵집"
	if scr != "game":
		loc = "집"
	UIUtil.text(self, "%d일차" % int(S.day), Vector2(244, 20), 13, ink)
	UIUtil.draw_icon(self, "time", Vector2(292, 16), 13.0)
	UIUtil.text(self, time, Vector2(300, 23), 17, accent)
	var lw := UIUtil.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 12.0
	UIUtil.rounded(self, Rect2(352, 9, lw, 15), Color(ink, 0.13), Color(0, 0, 0, 0), 5)
	UIUtil.text(self, label, Vector2(358, 20), 9, ink)
	var lx := 440.0
	if UIUtil.draw_icon(self, "place", Vector2(444, 10), 10.0):
		lx = 451.0
	UIUtil.text(self, loc, Vector2(lx, 14), 8, Color(ink, 0.85))
	var n := int(S.today.get("star_n", 0))
	if n > 0:
		UIUtil.draw_icon(self, "star", Vector2(444, 21), 9.0)
		UIUtil.text(self, "오늘 %.1f" % (float(S.today.star10) / 10.0 / n), Vector2(451, 24), 8, accent)
	if S.get("levain") != null:
		var lv: Dictionary = D.LEVAINS[S.levain.type]
		var v := float(S.levain.v)
		UIUtil.text(self, "르방 %s" % D.levain_grade(v), Vector2(440, 33), 7, lv.color.darkened(0.3) if bar_tex != null else lv.color.lightened(0.2))
		draw_rect(Rect2(470, 28, 22, 3), Color(ink, 0.18))
		draw_rect(Rect2(470, 28, 22 * v / 100.0, 3), lv.color)
	var mw := UIUtil.FONT.get_string_size(D.fmt_money(float(S.money)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	UIUtil.draw_icon(self, "money", Vector2(600 - mw - 10, 16), 14.0)   # 동전 아이콘은 금액 바로 왼쪽
	UIUtil.text(self, D.fmt_money(float(S.money)), Vector2(490, 22), 13, ink if int(S.money) >= 0 else Color(0.85, 0.2, 0.15), HORIZONTAL_ALIGNMENT_RIGHT, 110)


func _bar(icon: String, name: String, v: float, col: Color, x: float, ink: Color) -> void:
	var tx := x
	if UIUtil.draw_icon(self, icon, Vector2(x + 4, 9), 9.0):   # 체력·손상·기분 아이콘
		tx = x + 10
	UIUtil.text(self, name, Vector2(tx, 12), 8, Color(ink, 0.9))
	UIUtil.text(self, str(int(round(v))), Vector2(x, 12), 8, Color(ink, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 60)
	draw_rect(Rect2(x, 16, 60, 5), Color(ink, 0.18))
	draw_rect(Rect2(x, 16, 60 * clampf(v / 100.0, 0.0, 1.0), 5), col)
