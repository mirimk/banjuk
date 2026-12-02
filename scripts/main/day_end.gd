extends Control
## 퇴근 후: 정산(영수증) → 집(번 돈으로 보상 하나 고르기) → 잠들기.
## GameState.screen 이 "settle" 이면 정산, "home" 이면 집 화면.

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Hud = preload("res://scripts/game/hud.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")
const RewardArt = preload("res://scripts/main/reward_art.gd")

var S: Dictionary
var _content: Control
var _t := 0.0


func _ready() -> void:
	S = GameState.s
	Sound.bgm("home")
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	add_child(Hud.new())
	_build()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _build() -> void:
	for c in _content.get_children():
		c.queue_free()
	if GameState.screen == "settle":
		_build_settle()
	else:
		_build_home()


# ---------------------------------------------------------------- 정산

func _build_settle() -> void:
	var t: Dictionary = S.today
	var panel := PanelContainer.new()
	var sb := UIUtil.panel_style(Color(1.0, 0.99, 0.97), Color(0.8, 0.75, 0.68), 1)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(280, 0)
	# 영수증이 길어지면 화면 밖으로 잘리지 않게 스크롤 (드래그·휠), '집으로' 버튼은 항상 아래에 보인다
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(176, 36)
	scroll.size = Vector2(292, 280)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	scroll.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	panel.add_child(box)
	var ink := Color(0.23, 0.16, 0.10)
	var title := UIUtil.label("%d일차 정산" % int(S.day), 18, ink)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UIUtil.label("빵집 「반죽」 · 18:00 퇴근", 9, Color(0.54, 0.49, 0.42))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	_row(box, "만든 빵 · 판매한 빵", "%d개 · %d개" % [int(t.made), int(t.sold)])
	_row(box, "그냥 돌아간 손님", "%d명" % int(t.missed))
	_row(box, "잘못 건넨 빵", "%d번" % int(t.wrong))
	_row(box, "버려진 반죽 · 남은 빵", "%d개 · %d개" % [int(t.lost), int(t.discarded)])
	if int(S.day) >= D.DELIVERY_START:
		_row(box, "배달 완료 · 취소", "%d건 · %d건" % [int(t.deliv), int(t.deliv_fail)])
		_row(box, "  배달 수입", D.fmt_money(float(t.deliv_rev)))
		_row(box, "  배달 수수료", "-" + D.fmt_money(float(t.deliv_fee)))
	_row(box, "팁", D.fmt_money(float(t.tips)))
	box.add_child(HSeparator.new())
	_row(box, "오늘 매출", D.fmt_money(float(t.revenue)))
	var n := int(t.get("star_n", 0))
	var avg := float(t.star10) / 10.0 / n if n > 0 else 3.0
	var star_row := "손님 별점 %s" % D.star_text(avg)
	_row(box, star_row, ("+" if int(t.star_bonus) >= 0 else "") + D.fmt_money(float(t.star_bonus)), 10,
		Color(0.70, 0.48, 0.02) if int(t.star_bonus) >= 0 else Color(0.75, 0.2, 0.15))
	if int(t.eaten) > 0:
		_row(box, "먹은 빵 %d개" % int(t.eaten), "-" + D.fmt_money(float(t.eat_cost)))
	if int(t.get("soldout", 0)) > 0:
		_row(box, "품절", "-" + D.fmt_money(float(t.soldout_cost)))
	if int(t.get("late", 0)) > 0:
		_row(box, "늦어서 떠난 손님 %d명" % int(t.late), "-" + D.fmt_money(float(t.late_cost)))
	_row(box, "오늘 일급", D.fmt_money(float(int(t.revenue) + int(t.star_bonus) - int(t.eat_cost) - int(t.get("soldout_cost", 0)) - int(t.get("late_cost", 0)))), 14)
	_row(box, "현재 소지금", D.fmt_money(float(S.money)))
	if S.flags.get("levain_door", false) and int(S.day) == 2 and S.get("levain") != null:
		var note := UIUtil.label("퇴근길, 가게 문 앞에 작은 유리병이 놓여 있었다.\n「%s」(상태 %s)를 얻었다." % [D.LEVAINS[S.levain.type].name, D.levain_grade(float(S.levain.v))], 9, Color(0.42, 0.30, 0.55))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note)
	var btn := UIUtil.button("집으로", 13)
	btn.pressed.connect(_go_home)
	btn.position = Vector2(270, 322)
	btn.size = Vector2(100, 30)
	_content.add_child(btn)
	btn.grab_focus()


func _row(box: VBoxContainer, k: String, v: String, size: int = 10, col: Color = Color(0.23, 0.16, 0.10)) -> void:
	var row := HBoxContainer.new()
	var a := UIUtil.label(k, size, col)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(UIUtil.label(v, size, col))
	box.add_child(row)


func _go_home() -> void:
	if GameState.busy:
		return
	Sound.sfx("door")
	await GameState.transition("집", "19:00 · 퇴근 후", func() -> void:
		GameState.screen = "home"
		S.screen = "home"
		_build())


# ---------------------------------------------------------------- 집

func _build_home() -> void:
	var panel := PanelContainer.new()
	var sb := UIUtil.panel_style(Color(1.0, 0.97, 0.92, 0.97), Color(0.54, 0.35, 0.17), 2)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(70, 40)
	panel.custom_minimum_size = Vector2(500, 0)
	_content.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var ink := Color(0.23, 0.16, 0.10)

	if S.night == "":
		box.add_child(UIUtil.label("%d일차 밤 · 오늘 번 돈으로 무엇을 할까?" % int(S.day), 15, ink))
		var rewards := D.rewards_for(int(S.day))
		box.add_child(UIUtil.label("하나만 고를 수 있어요.", 9, Color(0.42, 0.31, 0.25)))
		var row := GridContainer.new()
		row.columns = 3
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		box.add_child(row)
		for r in rewards:
			var b := UIUtil.button("%s\n%s" % [r.name, "무료" if int(r.cost) == 0 else D.fmt_money(float(r.cost))], 11)
			b.custom_minimum_size = Vector2(160, 52)
			b.disabled = int(r.cost) > 0 and int(S.money) < int(r.cost)   # 무료 보상은 빚이 있어도 고를 수 있다
			b.pressed.connect(_take_reward.bind(r.id))
			row.add_child(b)
	else:
		var r := _reward(S.night)
		var title := UIUtil.label(r.name, 18, ink)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		var art := RewardArt.new()
		art.art = str(r.get("art", r.id))
		art.damage = float(S.damage)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(art)
		var msg := UIUtil.label(r.msg, 12, ink)
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.custom_minimum_size = Vector2(470, 0)
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(msg)
		var label := "잠들기 → 이야기 마무리" if int(S.day) >= D.LAST_DAY else "잠들기 → %d일차 출근" % (int(S.day) + 1)
		var btn := UIUtil.button(label, 13)
		btn.pressed.connect(func() -> void:
			if not GameState.busy:
				GameState.next_day())
		box.add_child(btn)
		btn.grab_focus()


func _reward(id: String) -> Dictionary:
	for r in D.REWARDS:
		if r.id == id:
			return r
	return D.REWARDS[0]


func _take_reward(id: String) -> void:
	var r := _reward(id)
	if int(r.cost) > 0 and int(S.money) < int(r.cost):
		GameState.toast("돈이 부족해요")
		Sound.sfx("bad")
		return
	S.money = int(S.money) - int(r.cost)
	GameState.add_stat("stamina", float(r.st))
	GameState.add_stat("damage", float(r.dmg))
	GameState.add_stat("mood", float(r.mood))
	S.night = id
	Sound.sfx("great")
	_build()


# ---------------------------------------------------------------- 배경

func _draw() -> void:
	if GameState.screen == "settle":
		draw_rect(Rect2(0, 0, 640, 360), Color(0.16, 0.11, 0.08))
		# 계단식 픽셀 원형 후광
		for i in range(8):
			var w := 300.0 - i * 28.0
			var h := 150.0 - i * 13.0
			draw_rect(Rect2(320.0 - w / 2.0, 190.0 - h / 2.0, w, h), Color(0.29, 0.20, 0.14, 0.10))
		return

	# 퇴근 후 집: 배경 그림이 있으면 그림으로
	if load("res://scripts/systems/art.gd").draw_bg(self, "bg_home"):
		return
	# 퇴근 후 집: 따뜻한 16비트 픽셀 침실
	# 벽과 나무 바닥
	draw_rect(Rect2(0, 0, 640, 252), Color("#272b43"))
	draw_rect(Rect2(0, 252, 640, 108), Color("#79513b"))
	draw_rect(Rect2(0, 244, 640, 10), Color("#4a3028"))
	for x in range(0, 640, 32):
		draw_rect(Rect2(x, 0, 2, 244), Color("#343951"))
		draw_rect(Rect2(x, 254, 2, 106), Color("#654331"))
	for y in range(270, 360, 28):
		draw_rect(Rect2(0, y, 640, 2), Color("#573a2d"))
	for x in range(0, 640, 64):
		draw_rect(Rect2(x, 270, 2, 28), Color("#573a2d"))
		draw_rect(Rect2(x + 32, 298, 2, 28), Color("#573a2d"))

	# 창문, 밤하늘, 달, 별
	draw_rect(Rect2(438, 34, 164, 124), Color("#4c3a35"))
	draw_rect(Rect2(446, 42, 148, 108), Color("#182541"))
	draw_rect(Rect2(450, 46, 140, 100), Color("#24395c"))
	draw_rect(Rect2(520, 46, 4, 100), Color("#75513a"))
	draw_rect(Rect2(450, 94, 140, 4), Color("#75513a"))
	draw_rect(Rect2(548, 60, 20, 20), Color("#f6dfa0"))
	draw_rect(Rect2(556, 54, 18, 18), Color("#24395c"))
	for p in [Vector2(474, 62), Vector2(496, 118), Vector2(570, 112), Vector2(536, 78), Vector2(580, 54)]:
		draw_rect(Rect2(roundf(p.x / 2.0) * 2.0, roundf(p.y / 2.0) * 2.0, 4, 4), Color("#f6e7b5"))

	# 창가 커튼
	draw_rect(Rect2(430, 30, 10, 136), Color("#9a6570"))
	draw_rect(Rect2(602, 30, 10, 136), Color("#9a6570"))
	draw_rect(Rect2(430, 30, 182, 8), Color("#bd8790"))

	# 침대 프레임과 매트리스
	draw_rect(Rect2(34, 218, 254, 20), Color("#4b3027"))
	draw_rect(Rect2(42, 174, 238, 52), Color("#d9b6a2"))
	draw_rect(Rect2(48, 180, 226, 40), Color("#ead4c4"))
	draw_rect(Rect2(52, 164, 72, 28), Color("#f2e6d7"))
	draw_rect(Rect2(42, 226, 12, 34), Color("#4b3027"))
	draw_rect(Rect2(270, 226, 12, 34), Color("#4b3027"))
	# 이불의 접힌 픽셀 무늬
	draw_rect(Rect2(142, 184, 126, 34), Color("#8b718d"))
	draw_rect(Rect2(142, 184, 126, 8), Color("#b69ab0"))
	draw_rect(Rect2(158, 198, 22, 6), Color("#c9adc0"))
	draw_rect(Rect2(198, 204, 34, 6), Color("#c9adc0"))

	# 침대 옆 협탁과 스탠드
	draw_rect(Rect2(310, 202, 76, 12), Color("#5a3929"))
	draw_rect(Rect2(318, 214, 8, 38), Color("#5a3929"))
	draw_rect(Rect2(370, 214, 8, 38), Color("#5a3929"))
	draw_rect(Rect2(340, 166, 8, 36), Color("#e0b96e"))
	draw_rect(Rect2(326, 150, 36, 18), Color("#f4d38a"))
	draw_rect(Rect2(332, 142, 24, 8), Color("#ffe7ad"))
	draw_rect(Rect2(320, 168, 52, 42), Color(0.95, 0.83, 0.54, 0.08))

	# 책장과 책
	draw_rect(Rect2(24, 74, 116, 126), Color("#4b3027"))
	draw_rect(Rect2(30, 80, 104, 114), Color("#79513b"))
	draw_rect(Rect2(30, 116, 104, 6), Color("#4b3027"))
	draw_rect(Rect2(30, 158, 104, 6), Color("#4b3027"))
	for r in [Rect2(40, 88, 12, 26), Rect2(56, 84, 14, 30), Rect2(74, 92, 12, 22), Rect2(92, 86, 16, 28),
		Rect2(42, 128, 14, 26), Rect2(62, 126, 12, 28), Rect2(80, 132, 18, 22)]:
		draw_rect(r, Color("#c47d50"))
	draw_rect(Rect2(98, 130, 18, 24), Color("#6d8290"))

	# 작은 화분
	draw_rect(Rect2(390, 224, 28, 22), Color("#b96c4a"))
	draw_rect(Rect2(386, 220, 36, 6), Color("#d99a67"))
	draw_rect(Rect2(402, 196, 4, 26), Color("#58754d"))
	draw_rect(Rect2(390, 202, 14, 10), Color("#78965b"))
	draw_rect(Rect2(404, 190, 14, 12), Color("#78965b"))

	# 포근한 러그
	draw_rect(Rect2(88, 278, 286, 54), Color("#a76f68"))
	draw_rect(Rect2(96, 284, 270, 42), Color("#c28b7e"))
	for x in range(108, 360, 24):
		draw_rect(Rect2(x, 290, 8, 4), Color("#e0b6a0"))
		draw_rect(Rect2(x + 8, 314, 8, 4), Color("#e0b6a0"))

