extends Control
## 상단 HUD: 반죽이 얼굴, 체력/반죽 손상/기분, 날짜·시각·시간대, 위치, 돈.

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")
const Art = preload("res://scripts/systems/art.gd")

var _avatar: BreadCharacter


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Art.sprite("char", "portrait_banjuk") == null:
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
	# 상태바: 어두운 갈색 막대 그림(양 끝 밀 장식) + 밝은 글자
	var bar_tex := UIUtil.ui_tex("ui_hud_bar")
	var ink := Color(1.0, 0.97, 0.92)
	var accent := Color(1.0, 0.84, 0.54)
	if bar_tex != null:
		TexBox.draw_nine(get_canvas_item(), bar_tex, Rect2(0, 0, 606, 34), Vector4(120, 12, 120, 12), 34.0 / 123.0)
	else:
		draw_rect(Rect2(0, 0, 640, 32), Color(0.16, 0.10, 0.06, 0.88))
	var face := Art.sprite("char", "portrait_banjuk")
	var bx := 38.0
	var bw := 60.0
	if face != null:
		# 반죽 손상이 클수록 얼굴이 조금 어두워진다
		var dk := clampf(float(S.damage) / 100.0, 0.0, 1.0) * 0.35
		draw_texture_rect(face, Rect2(35, 4, 30, 25.3), false, Color(1.0 - dk, 1.0 - dk * 1.1, 1.0 - dk * 1.2))
		bx = 70.0
		bw = 50.0
	elif _avatar != null:
		_avatar.damage = float(S.damage)
	_bar("stamina", "체력", float(S.stamina), Color(0.35, 0.65, 0.41), bx, ink, bw)
	_bar("damage", "손상", float(S.damage), Color(0.78, 0.45, 0.18), bx + bw + 6, ink, bw)
	_bar("mood", "기분", float(S.mood), Color(0.89, 0.70, 0.24), bx + (bw + 6) * 2, ink, bw)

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
		UIUtil.text(self, "르방 %s" % D.levain_grade(v), Vector2(440, 33), 7, lv.color.lightened(0.2))
		draw_rect(Rect2(470, 28, 22, 3), Color(ink, 0.18))
		draw_rect(Rect2(470, 28, 22 * v / 100.0, 3), lv.color)
	var mw := UIUtil.FONT.get_string_size(D.fmt_money(float(S.money)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var mr := 572.0 if bar_tex != null else 600.0   # 오른쪽 밀 장식은 비워 둔다
	UIUtil.draw_icon(self, "money", Vector2(mr - mw - 10, 16), 14.0)   # 동전 아이콘은 금액 바로 왼쪽
	UIUtil.text(self, D.fmt_money(float(S.money)), Vector2(mr - 110, 22), 13, ink if int(S.money) >= 0 else Color(0.85, 0.2, 0.15), HORIZONTAL_ALIGNMENT_RIGHT, 110)


func _bar(icon: String, name: String, v: float, col: Color, x: float, ink: Color, w: float = 60.0) -> void:
	var tx := x
	if UIUtil.draw_icon(self, icon, Vector2(x + 4, 9), 9.0):   # 체력·손상·기분 아이콘
		tx = x + 10
	UIUtil.text(self, name, Vector2(tx, 12), 8, Color(ink, 0.9))
	UIUtil.text(self, str(int(round(v))), Vector2(x, 12), 8, Color(ink, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, w)
	draw_rect(Rect2(x, 16, w, 5), Color(ink, 0.18))
	draw_rect(Rect2(x, 16, w * clampf(v / 100.0, 0.0, 1.0), 5), col)
