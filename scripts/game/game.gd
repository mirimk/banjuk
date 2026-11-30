extends Control
## 하루 진행 메인 씬 (주방 ↔ 빵집).
## 시간표: 05~08 빵 만들기 / 08~11 영업 / 11~13 쉬는 시간(스토리) / 13~15 빵 만들기 / 15~18 영업 → 정산
## 상태는 모두 GameState.s 에 있고, 이 스크립트는 규칙과 화면 연결을 담당한다.

const D = preload("res://scripts/systems/game_data.gd")
const P = preload("res://scripts/game/process.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const KitchenView = preload("res://scripts/game/kitchen_view.gd")
const BakeryView = preload("res://scripts/game/bakery_view.gd")
const Hud = preload("res://scripts/game/hud.gd")
const KneadPanel = preload("res://scripts/game/knead_panel.gd")
const ShapePanel = preload("res://scripts/game/shape_panel.gd")
const HeatPanel = preload("res://scripts/game/heat_panel.gd")
const CutPanel = preload("res://scripts/game/cut_panel.gd")
const PackPanel = preload("res://scripts/game/pack_panel.gd")
const BreadPicker = preload("res://scripts/game/bread_picker.gd")
const DialogueBox = preload("res://scripts/dialogue/dialogue_box.gd")

const MOVE_LABELS := {"bake1": "빵집으로", "sale1": "주방으로 (쉬는 시간)", "bake2": "빵집으로", "sale2": "퇴근하기"}
const TIME_UP_MSG := {
	"bake1": ["08:00 빵집 오픈!", "진행 중인 빵을 마무리하고 아래 '빵집으로' 버튼을 누르세요"],
	"sale1": ["11:00 오전 영업 끝", "남은 손님을 응대하고 주방으로 가서 쉬는 시간을 가지세요"],
	"bake2": ["15:00 오후 영업 시간!", "진행 중인 빵을 마무리하고 빵집으로 가세요"],
	"sale2": ["18:00 퇴근 시간!", "남은 손님을 응대하고 '퇴근하기'를 누르세요"],
}
const RIDERS := ["빵배달 라이더 정우", "빵배달 라이더 수진", "빵배달 라이더 하산", "빵배달 라이더 민지"]

var S: Dictionary
var kitchen: KitchenView
var bakery: BakeryView
var hud: Hud
var knead: KneadPanel
var shaper: ShapePanel
var heat_panel: HeatPanel
var cut_panel: CutPanel
var pack_panel: PackPanel
var picker: BreadPicker
var dialogue: DialogueBox
var story_running := false

var _tip: Label
var _btn_eat: Button
var _btn_speed: Button
var _btn_skip: Button
var _btn_move: Button
var _t := 0.0
var _tired_warned := false
var _mood_warned := false


func _ready() -> void:
	S = GameState.s
	kitchen = KitchenView.new()
	kitchen.S = S
	kitchen.hit.connect(_on_kitchen_hit)
	add_child(kitchen)
	bakery = BakeryView.new()
	bakery.S = S
	bakery.hit.connect(_on_bakery_hit)
	add_child(bakery)
	hud = Hud.new()
	add_child(hud)
	_build_bottom()

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	picker = BreadPicker.new()
	picker.picked.connect(_start_knead)
	picker.blocked.connect(func(msg: String) -> void:
		GameState.toast(msg)
		Sound.sfx("bad"))
	picker.hide()
	layer.add_child(picker)
	knead = KneadPanel.new()
	knead.finished.connect(_finish_knead)
	knead.hide()
	layer.add_child(knead)
	shaper = ShapePanel.new()
	shaper.finished.connect(_finish_shape)
	shaper.hide()
	layer.add_child(shaper)
	heat_panel = HeatPanel.new()
	heat_panel.finished.connect(_on_req_done)
	heat_panel.hide()
	layer.add_child(heat_panel)
	cut_panel = CutPanel.new()
	cut_panel.finished.connect(_on_req_done)
	cut_panel.hide()
	layer.add_child(cut_panel)
	pack_panel = PackPanel.new()
	pack_panel.finished.connect(_on_pack_done)
	pack_panel.hide()
	layer.add_child(pack_panel)

	dialogue = DialogueBox.new()
	add_child(dialogue)

	_refresh()
	if S.story != null:
		_run_story()


func _build_bottom() -> void:
	var bar := Panel.new()
	bar.position = Vector2(0, 326)
	bar.size = Vector2(640, 34)
	bar.add_theme_stylebox_override("panel", UIUtil.panel_style(Color(0.16, 0.10, 0.06, 0.9), Color(0, 0, 0, 0), 0))
	add_child(bar)
	_tip = UIUtil.label("", 9, Color(1.0, 0.97, 0.92))
	_tip.position = Vector2(8, 10)
	bar.add_child(_tip)
	var box := HBoxContainer.new()
	box.position = Vector2(236, 4)
	box.size = Vector2(398, 26)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 4)
	bar.add_child(box)
	_btn_eat = UIUtil.button("빵 먹기", 10)
	_btn_eat.focus_mode = Control.FOCUS_NONE
	_btn_eat.tooltip_text = "빵을 먹어 체력 회복 (빵값은 일급에서 차감)"
	_btn_eat.pressed.connect(open_eat)
	box.add_child(_btn_eat)
	_btn_speed = UIUtil.button("시간 x1", 10)
	_btn_speed.focus_mode = Control.FOCUS_NONE
	_btn_speed.pressed.connect(func() -> void:
		S.speed = 3 if int(S.speed) == 1 else 1
		Sound.sfx("click"))
	box.add_child(_btn_speed)
	_btn_skip = UIUtil.button("건너뛰기", 10)
	_btn_skip.focus_mode = Control.FOCUS_NONE
	_btn_skip.pressed.connect(_on_skip)
	box.add_child(_btn_skip)
	_btn_move = UIUtil.button("이동", 10)
	_btn_move.focus_mode = Control.FOCUS_NONE
	_btn_move.pressed.connect(try_move)
	box.add_child(_btn_move)


func _phase() -> Dictionary:
	return D.PHASES[int(S.phase_idx)]


func _day() -> int:
	return int(S.day)


# ---------------------------------------------------------------- 루프

func _process(delta: float) -> void:
	_t += delta
	var blocked := GameState.busy or dialogue.active or GameState.overlay.modal_open()
	if not blocked:
		_update(delta)
		if knead.visible:
			knead.tick(delta)
		if shaper.visible:
			shaper.tick(delta)
		for pnl in [heat_panel, cut_panel, pack_panel]:
			if pnl.visible:
				pnl.tick(delta)
	_refresh()


func _refresh() -> void:
	var in_kitchen: bool = S.location == "kitchen"
	Sound.bgm(S.location)
	kitchen.visible = in_kitchen
	bakery.visible = not in_kitchen
	var ph := _phase()
	var is_break: bool = ph.id == "break"
	_btn_move.get_parent().visible = not is_break
	_tip.visible = not is_break
	if is_break:
		return
	var end_t := D.fmt_time(float(ph.end))
	_btn_speed.text = "시간 x%d" % int(S.speed)
	_btn_skip.text = "%s까지 건너뛰기" % end_t
	_btn_skip.disabled = S.time_up
	_btn_move.disabled = not S.time_up
	_btn_move.text = MOVE_LABELS[ph.id] if S.time_up else "%s (%s~)" % [MOVE_LABELS[ph.id], end_t]
	_btn_move.modulate = Color(1, 1, 1).lerp(Color(1.3, 1.2, 0.9), 0.5 + 0.5 * sin(_t * 5.0)) if S.time_up else Color.WHITE
	var low := float(S.stamina) < 20.0
	_btn_eat.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.1, 0.7), 0.5 + 0.5 * sin(_t * 6.0)) if low else Color.WHITE
	if in_kitchen:
		if S.time_up:
			_tip.text = "오픈 시간! 진행 중인 빵을 마무리하고 나가세요."
		elif low:
			_tip.text = "체력이 부족해요! '빵 먹기'로 회복 (일급에서 차감)"
		else:
			_tip.text = "%s  ·  진열대 %d개" % [P.flow_text(D.max_tier(_day())).replace(" → ", "→"), S.shelf.size()]
	else:
		var extra := "  ·  배달 주문 중" if S.delivery != null else ""
		_tip.text = "영업 종료! 남은 손님을 응대하고 이동하세요." if S.time_up else "손님이 원하는 빵을 진열대에서 탭%s  ·  판매 %d개" % [extra, int(S.today.sold)]


func _update(dt: float) -> void:
	var ph := _phase()
	if ph.id != "break" and not S.time_up:
		var m0 := float(S.minute)
		S.minute = minf(float(ph.end), float(S.minute) + dt * int(S.speed) / D.SEC_PER_MIN)
		_levain_time(float(S.minute) - m0)
		if S.minute >= float(ph.end):
			S.minute = float(ph.end)
			S.time_up = true
			Sound.sfx("bell")
			GameState.announce(TIME_UP_MSG[ph.id][0], TIME_UP_MSG[ph.id][1], "time")
	# 시간 배속은 발효·굽기·손님 대기까지 모두 빠르게 한다 (미니게임은 제외)
	var sdt := dt * int(S.speed)
	if float(S.mood) < D.MOOD_BAD and not _mood_warned:
		_mood_warned = true
		GameState.announce("기분이 많이 가라앉았어요…", "미니게임 판정이 좁아지고 손님이 덜 와요. 빵을 먹거나 퇴근 후 쉬면 나아져요", "warn")
	if S.location == "kitchen":
		_update_kitchen(sdt)
	else:
		_update_bakery(sdt, ph)


## 일하는 시간이 흐르면 르방이 조금씩 지친다 (쉬는 시간에는 시계가 멈추므로 줄지 않는다)
func _levain_time(minutes: float) -> void:
	if minutes > 0.0:
		GameState.add_levain(-D.LEVAIN_DECAY_PER_HOUR * minutes / 60.0, "time")


func _update_kitchen(dt: float) -> void:
	var yogurt := GameState.levain_type() == "yogurt"
	for it in S.proofer:
		if it != null:
			var sp := 1.3 if yogurt and it.stage == "proof2" else 1.0   # 요구르트 르방: 2차 발효가 빠르다
			it.p = minf(D.PROOF_MAX + 0.1, float(it.p) + dt * sp / D.PROOF_TIME)
	for it in S.oven:
		if it == null:
			continue
		it.b = minf(D.BAKE_MAX + 0.05, float(it.b) + dt / D.BAKE_TIME)
		if not it.dinged and it.b >= 0.9:
			it.dinged = true
			Sound.sfx("ding")
		if not it.warned and it.b >= 1.2:
			it.warned = true
			GameState.toast("타는 냄새가 나요!")
	for it in S.rack:
		if it != null:
			it.c = minf(1.0, float(it.c) + dt / D.COOL_TIME)


func _update_bakery(dt: float, ph: Dictionary) -> void:
	if not S.time_up:
		S.spawn_timer = float(S.spawn_timer) - dt
		if S.spawn_timer <= 0.0:
			if _active_customers().size() < 4:
				_spawn_customer()
			var iv := D.spawn_interval(_day()) * D.mood_spawn(float(S.mood))   # 기분이 낮으면 손님이 덜 옴
			S.spawn_timer = randf_range(iv.x, iv.y)
		if ph.id == "sale2" and not S.secret_done and float(S.minute) >= D.SECRET_MINUTE:
			S.secret_done = true
			_spawn_secret()
		if S.delivery == null and int(S.deliv_left) > 0:
			S.deliv_timer = float(S.deliv_timer) - dt
			if S.deliv_timer <= 0.0:
				_spawn_delivery()
	var first := true
	for i in S.customers.size():
		var c: Dictionary = S.customers[i]
		if c.state == "leaving":
			# 카운터 손님의 마지막 말은 말풍선 자리에 그대로 보여 준다. 줄 서 있다 떠난 손님은 바로 사라진다.
			c.lt = float(c.lt) - (dt if i == 0 else 99.0)
			continue
		if c.state == "service":   # 요청사항·포장 중에는 기다려 준다
			first = false
			continue
		c.pat = float(c.pat) - dt / (float(c.maxT) if first else float(c.maxT) * 3.0)
		first = false
		if c.pat <= 0.0:
			if c.get("secret", false):
				_secret_leave(c, null)
			else:
				if not _sold_out_penalty(c):
					_late_penalty(c)
				GameState.add_stat("mood", -3)
				Sound.sfx("bad")
	S.customers = S.customers.filter(func(c: Dictionary) -> bool: return c.state != "leaving" or float(c.lt) > 0.0)
	_update_delivery(dt)
	bakery.S = S


# ---------------------------------------------------------------- 이동 / 시간대

func _on_skip() -> void:
	if S.time_up:
		return
	var ph := _phase()
	GameState.ask("%s까지 시간을 건너뛸까요?" % D.fmt_time(float(ph.end)), func() -> void:
		_levain_time(float(ph.end) - 0.01 - float(S.minute))   # 건너뛴 시간만큼 르방도 지친다
		S.minute = float(ph.end) - 0.01)


func try_move() -> void:
	if not S.time_up:
		return
	var ph := _phase()
	if ph.loc == "kitchen":
		var n := _count(S.proofer) + _count(S.shaper) + _count(S.oven)
		if n > 0:
			GameState.ask("발효실·성형대·오븐에 반죽 %d판이 남아 있어요.\n지금 나가면 버려집니다. 나갈까요?\n(식힘대의 빵은 크루가 진열대로 옮겨줘요)" % n, advance_phase)
			return
	else:
		var n := _active_customers().size()
		var deliv: bool = S.delivery != null and S.delivery.state == "wait"
		if n > 0 or deliv:
			GameState.ask("아직 손님 %d명%s이 기다리고 있어요.\n그래도 이동할까요?" % [n, " · 배달 주문 1건" if deliv else ""], advance_phase)
			return
	advance_phase()


func advance_phase() -> void:
	var ph := _phase()
	if str(ph.id).begins_with("bake"):
		for arr in [S.proofer, S.shaper, S.oven]:
			for it in arr:
				if it != null:
					S.today.lost = int(S.today.lost) + D.batch_of(it.type)
		for it in S.rack:
			if it != null:
				var q := int(it.q)
				if float(it.c) < 1.0:
					q = mini(q, D.SKIP_Q)   # 덜 식은 채로 옮겨짐
				_shelve(it.type, q, true)
		S.proofer = GameState._nulls(D.PROOF_SLOTS)
		S.shaper = GameState._nulls(D.SHAPE_SLOTS)
		S.oven = GameState._nulls(D.OVEN_SLOTS)
		S.rack = GameState._nulls(D.RACK_SLOTS)
	if str(ph.id).begins_with("sale"):
		S.today.missed = int(S.today.missed) + _active_customers().size()
		S.customers = []
		if S.delivery != null and S.delivery.state == "wait":
			_fail_delivery("주문이 취소됐어요…")
		S.delivery = null
	knead.hide()
	shaper.hide()
	picker.hide()
	heat_panel.hide()
	cut_panel.hide()
	pack_panel.hide()
	_svc_target = null
	if int(S.phase_idx) == D.PHASES.size() - 1:
		_go_settle()
		return
	var next_idx := int(S.phase_idx) + 1
	var np: Dictionary = D.PHASES[next_idx]
	Sound.sfx("door")
	var subs := {"sale1": "08:00 · 빵집 오픈", "break": "11:00 · 주방 · 쉬는 시간", "bake2": "13:00 · 오후 빵 만들기", "sale2": "15:00 · 오후 영업"}
	await GameState.transition("주방" if np.loc == "kitchen" else "빵집", subs[np.id], _apply_phase.bind(next_idx))
	if S.story != null:
		_run_story()


func _apply_phase(idx: int) -> void:
	var np: Dictionary = D.PHASES[idx]
	S.phase_idx = idx
	S.minute = float(np.start)
	S.time_up = false
	S.location = np.loc
	S.spawn_timer = 1.0
	S.speed = 1
	_tired_warned = false
	_mood_warned = false
	if str(np.id).begins_with("sale"):
		S.deliv_left = D.deliveries_per_phase(_day())
		S.deliv_timer = randf_range(8.0, 16.0)
		S.delivery = null
	if np.id == "break":
		S.story = {"key": "break%d" % _day(), "idx": 0, "ret": null}


func _go_settle() -> void:
	S.today.discarded = S.shelf.size()
	S.shelf = []
	# 손님 별점: 하루 평균에 따라 매출에 배율 (★4.5↑ ×1.2 … ★2 미만 ×0.8) → 차액을 일당에 더하거나 뺀다
	var avg := today_star_avg() if int(S.today.star_n) > 0 else 3.0
	var bonus := int(round(int(S.today.revenue) * (D.star_mult(avg) - 1.0) / 100.0)) * 100
	S.today.star_bonus = bonus
	S.money = int(S.money) + bonus
	S.total = int(S.total) + bonus
	S.stars.append(snappedf(avg, 0.01))
	S.peaks.append(int(round(float(S.damage))))
	S.last_stamina = float(S.stamina)   # 엔딩 판정용 (7일차 퇴근할 때의 체력)
	S.moods.append(int(round(float(S.mood))))
	# 2일차에 비밀 손님을 놓쳤다면, 퇴근길 문 앞에 르방 병이 놓여 있다
	if _day() >= 2 and S.get("levain") == null:
		_give_levain(null)
		S.flags.levain_door = true
		S.flags.secret2 = true
	Sound.sfx("door")
	GameState.change_scene("settle", "퇴근", "%d일차 18:00" % _day())


# ---------------------------------------------------------------- 스토리

func _run_story() -> void:
	if story_running:
		return
	story_running = true
	while S.story != null:
		var st: Dictionary = S.story
		var lines: Array = GameState.stories.get(st.key, [])
		var idx := int(st.idx)
		if idx >= lines.size():
			if st.ret != null:
				S.story = st.ret
				continue
			var key: String = st.key
			S.story = null
			story_running = false
			_on_story_end(key)
			return
		var ln: Dictionary = lines[idx]
		if ln.has("cond") and not GameState.cond(ln.cond):
			st.idx = idx + 1
			continue
		var r: int = await dialogue.say(ln, float(S.damage))
		if not is_inside_tree():
			return
		st.idx = idx + 1
		if r >= 0 and ln.has("choices"):
			var o: Dictionary = ln.choices[r]
			if o.has("set"):
				S.flags[o.set] = true
			if o.has("aff"):
				for k in o.aff:
					S.affinity[k] = int(S.affinity.get(k, 0)) + int(o.aff[k])
			if o.has("dmg"):
				GameState.add_stat("damage", float(o.dmg))
			if o.has("mood"):
				GameState.add_stat("mood", float(o.mood))
			if o.has("st"):
				GameState.add_stat("stamina", float(o.st))
			if o.has("money"):
				S.money = int(S.money) + int(o.money)
			if o.has("lev") and S.get("levain") != null:
				var before := GameState.levain_value()
				GameState.add_levain(float(o.lev), "care")
				var lvd: Dictionary = D.LEVAINS[S.levain.type]
				GameState.announce("%s 상태 %s → %s" % [lvd.name, D.levain_grade(before), D.levain_grade(GameState.levain_value())],
					"%d → %d / 100" % [int(before), int(GameState.levain_value())], "levain")
			if o.get("set", "") == "stay":   # 명부에 이름을 올리는 순간의 몸과 마음 상태가 어떤 식빵이 될지 정한다
				S.stay_snap = {"st": float(S.stamina), "dmg": float(S.damage), "mood": float(S.mood)}
			Sound.sfx("good")
			if o.has("go"):
				S.story = {"key": o.go, "idx": 0, "ret": st}
	story_running = false


func _on_story_end(key: String) -> void:
	if key.begins_with("break"):
		advance_phase()


# ---------------------------------------------------------------- 주방

func _busy_ui() -> bool:
	return dialogue.active or GameState.busy or knead.visible or shaper.visible or picker.visible or _service_open()


func _on_kitchen_hit(what: String, idx: int) -> void:
	if _busy_ui():
		return
	match what:
		"knead":
			open_picker()
		"proof":
			click_proof(idx)
		"shape":
			click_shape(idx)
		"oven":
			click_oven(idx)
		"rack":
			click_rack(idx)
		"staff":
			var who := "boss" if idx == 0 else "crew"
			kitchen.say(who, GameState.staff_line(who))
			Sound.sfx("click")


func _no_stamina(need: float) -> bool:
	if float(S.stamina) >= need:
		return false
	GameState.announce("체력이 부족해요! (필요 %d · 현재 %d)" % [int(need), int(S.stamina)], "아래 '빵 먹기'로 회복하세요. 빵값은 일급에서 차감돼요", "warn")
	return true


func _check_tired() -> void:
	if float(S.stamina) < 10.0 and not _tired_warned:
		_tired_warned = true
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			GameState.announce("체력이 바닥나고 있어요!", "아래 '빵 먹기'로 회복할 수 있어요 (일급에서 차감)", "warn"))


func open_picker() -> void:
	var ph := _phase()
	if not str(ph.id).begins_with("bake"):
		return
	if S.time_up:
		GameState.toast("영업 시간이에요! 진행 중인 빵만 마무리하세요.")
		Sound.sfx("bad")
		return
	if not S.proofer.has(null):
		GameState.toast("발효실이 꽉 찼어요! 발효된 반죽을 먼저 다음 공정으로 옮기세요.")
		Sound.sfx("bad")
		return
	if _no_stamina(float(D.TIERS[1].st_knead)):
		return
	Sound.sfx("click")
	picker.open(_day(), S.flags.get("levain", false))


func _start_knead(type: String) -> void:
	var t: Dictionary = D.TIERS[D.tier_of(type)]
	if _no_stamina(float(t.st_knead)):
		return
	GameState.add_stat("stamina", -float(t.st_knead))
	var dmg := float(t.dmg_knead)
	if D.tier_of(type) == 3:
		if S.flags.get("boss_starter", false):
			dmg += D.BOSS_STARTER_DMG   # 사장님 발효종: 내 르방은 아끼지만, 항아리가 손을 더 붙잡는다
		else:
			GameState.add_levain(-D.LEVAIN_USE, "use")   # 내 르방을 덜어 쓰면 병이 빨리 지친다
	if GameState.levain_type() == "applemint" and D.tier_of(type) == 3:
		dmg = maxf(0.0, dmg - 1.0)   # 애플민트 르방: 손끝이 덜 끈적하다
	GameState.add_stat("damage", dmg)
	knead.start(type, float(S.stamina), float(S.damage))
	_check_tired()


func _finish_knead(type: String, score: float) -> void:
	var i: int = S.proofer.find(null)
	if i < 0:
		GameState.toast("발효실에 자리가 없어 반죽을 버렸어요…")
		S.today.lost = int(S.today.lost) + D.batch_of(type)
		return
	S.proofer[i] = P.new_item(type, score)
	GameState.toast("%s 반죽을 발효실에 넣었어요" % D.BREADS[type].name)


## 발효실의 반죽을 탭: 다음 공정(성형대 또는 오븐)으로. 성형이 필요한 빵은 건너뛸지 고를 수 있다.
func click_proof(i: int) -> void:
	var it = S.proofer[i]
	if it == null:
		return
	var score := P.proof_score(float(it.p))
	if it.stage == "proof2":
		_proof_to_oven(i, score, false)
		return
	if P.needs(it.type, "shape"):
		var skip_msg := "바로 오븐에 넣기 (성형%s 생략 → 등급 F)" % (" · 2차 발효" if P.needs(it.type, "proof2") else "")
		GameState.overlay.choose("%s 발효 %s (%d)\n다음 공정은 성형이에요." % [D.BREADS[it.type].name, KneadPanel.word(score), int(score)],
			["성형대로 옮기기 (정상 공정)", skip_msg], func(k: int) -> void:
				if k == 0:
					_proof_to_shaper(i, score)
				else:
					_proof_to_oven(i, score, true), [], 1)
		return
	_proof_to_oven(i, score, false)


func _proof_to_shaper(i: int, score: float) -> void:
	var it = S.proofer[i]
	if it == null:
		return
	var j: int = S.shaper.find(null)
	if j < 0:
		GameState.toast("성형대가 꽉 찼어요! 성형대의 반죽을 먼저 처리하세요.")
		Sound.sfx("bad")
		return
	it.ps = score
	it.shaped = false
	S.shaper[j] = it
	S.proofer[i] = null
	GameState.toast("발효 %s (%d) → 성형대로! 탭해서 모양을 잡으세요" % [KneadPanel.word(score), int(score)])
	Sound.sfx("good" if score >= 70.0 else "click")


func _proof_to_oven(i: int, score: float, skip: bool) -> void:
	var it = S.proofer[i]
	if it == null:
		return
	if not _put_in_oven(it, skip):
		return
	S.proofer[i] = null
	if it.stage == "proof2":
		it.ps2 = score
		GameState.toast("2차 발효 %s (%d) → 오븐으로!" % [KneadPanel.word(score), int(score)])
	else:
		it.ps = score
		GameState.toast(("공정 생략! " if skip else "") + "발효 %s (%d) → 오븐으로!" % [KneadPanel.word(score), int(score)])
	Sound.sfx("good" if score >= 70.0 and not skip else "click")


## 오븐 빈칸에 넣는다. skip 이면 남은 공정을 건너뛴 것(등급 F).
func _put_in_oven(it: Dictionary, skip: bool) -> bool:
	var j: int = S.oven.find(null)
	if j < 0:
		GameState.toast("오븐이 꽉 찼어요! 오븐의 빵을 먼저 꺼내세요.")
		Sound.sfx("bad")
		return false
	if skip:
		it.skip = true
	it.b = 0.0
	it.dinged = false
	it.warned = false
	S.oven[j] = it
	return true


## 성형대의 반죽을 탭: 성형 전이면 성형 미니게임, 성형 후면 다음 공정(오븐 또는 2차 발효).
func click_shape(i: int) -> void:
	var it = S.shaper[i]
	if it == null:
		return
	if not it.get("shaped", false):
		var t: Dictionary = D.TIERS[D.tier_of(it.type)]
		if _no_stamina(float(t.st_shape)):
			return
		Sound.sfx("click")
		shaper.start(i, it.type, float(S.stamina), float(S.damage))
		return
	if P.needs(it.type, "proof2"):
		GameState.overlay.choose("%s 성형 완료 (%d)\n다음 공정은 2차 발효예요." % [D.BREADS[it.type].name, int(it.ss)],
			["2차 발효실로 옮기기 (정상 공정)", "바로 오븐에 넣기 (2차 발효 생략 → 등급 F)"], func(k: int) -> void:
				if k == 0:
					_shaper_to_proof(i)
				else:
					_shaper_to_oven(i, true), [], 1)
		return
	_shaper_to_oven(i, false)


func _shaper_to_proof(i: int) -> void:
	var it = S.shaper[i]
	if it == null:
		return
	var j: int = S.proofer.find(null)
	if j < 0:
		GameState.toast("발효실이 꽉 찼어요!")
		Sound.sfx("bad")
		return
	it.stage = "proof2"
	it.p = 0.0
	S.proofer[j] = it
	S.shaper[i] = null
	GameState.toast("%s → 2차 발효 시작" % D.BREADS[it.type].name)
	Sound.sfx("click")


func _shaper_to_oven(i: int, skip: bool) -> void:
	var it = S.shaper[i]
	if it == null or not _put_in_oven(it, skip):
		return
	S.shaper[i] = null
	GameState.toast(("공정 생략! " if skip else "") + "%s → 오븐으로!" % D.BREADS[it.type].name)
	Sound.sfx("click" if skip else "good")


func _finish_shape(slot: int, score: float) -> void:
	var it = S.shaper[slot]
	if it == null or score < 0.0:
		return
	var t: Dictionary = D.TIERS[D.tier_of(it.type)]
	GameState.add_stat("stamina", -float(t.st_shape))
	GameState.add_stat("damage", float(t.dmg_shape))
	it.ss = score
	it.shaped = true
	GameState.toast("성형 %s (%d) · 다시 탭하면 다음 공정으로" % [KneadPanel.word(score), int(score)])
	_check_tired()


func click_oven(i: int) -> void:
	var it = S.oven[i]
	if it == null:
		return
	var j: int = S.rack.find(null)
	if j < 0:
		GameState.toast("식힘대가 꽉 찼어요! 다 식은 빵을 진열대로 옮기세요.")
		Sound.sfx("bad")
		return
	var bs := P.bake_score(float(it.b))
	var q := P.quality(it, bs)
	S.rack[j] = {"type": it.type, "q": q, "c": 0.0}
	S.oven[i] = null
	var t: Dictionary = D.TIERS[D.tier_of(it.type)]
	GameState.add_stat("damage", float(t.dmg_oven) + (3.0 if float(it.b) > 1.25 else 0.0))   # 오븐 열기
	S.today.made = int(S.today.made) + D.batch_of(it.type)
	var g: String = D.grade_of(q).g
	GameState.toast("굽기 %s (%d) → 빵 완성! 등급 %s · 개당 %s%s" % [KneadPanel.word(bs), int(bs), g, D.fmt_money(D.sale_price(it.type, g)), " (공정 생략)" if it.get("skip", false) else ""])
	Sound.sfx("great" if g == "S" or g == "A" else "good")
	if float(S.damage) >= 30.0 and not S.flags.get("heat_hint", false):
		S.flags.heat_hint = true
		get_tree().create_timer(0.9).timeout.connect(func() -> void:
			GameState.toast("손끝에 반죽이 들러붙어 잘 떨어지지 않는다…"))


func click_rack(i: int) -> void:
	var it = S.rack[i]
	if it == null:
		return
	if float(it.c) < 1.0:
		GameState.ask("아직 뜨거워요! 지금 진열하면 식히기 공정을 건너뛰어\n등급이 최하(F)가 됩니다. 그래도 옮길까요?", func() -> void:
			_rack_to_shelf(i, true))
		return
	_rack_to_shelf(i, false)


func _rack_to_shelf(i: int, hot: bool) -> void:
	var it = S.rack[i]
	if it == null:
		return
	var q := mini(int(it.q), D.SKIP_Q) if hot else int(it.q)
	for k in D.batch_of(it.type):
		_shelve(it.type, q, false)
	S.rack[i] = null
	GameState.toast("%s %d개를 진열대로 옮겼어요%s" % [D.BREADS[it.type].name, D.batch_of(it.type), " (덜 식음 · F)" if hot else ""])
	Sound.sfx("cash")


func _shelve(type: String, q: int, whole_batch: bool) -> void:
	for k in (D.batch_of(type) if whole_batch else 1):
		S.shelf.append({"type": type, "q": q, "g": D.grade_of(float(q)).g})


## 진열대에서 그 종류 중 가장 등급이 좋은 빵의 번호 (없으면 -1). worst 면 가장 나쁜 빵.
func shelf_pick(type: String, worst: bool = false) -> int:
	var best := -1
	for i in S.shelf.size():
		var b: Dictionary = S.shelf[i]
		if b.type != type:
			continue
		if best < 0 or (int(b.q) < int(S.shelf[best].q) if worst else int(b.q) > int(S.shelf[best].q)):
			best = i
	return best


# ---------------------------------------------------------------- 빵 먹기 (체력 회복, 일급에서 차감)

## 먹을 수 있는 빵: 진열대의 (종류, 등급) 조합마다 하나씩, 비싼 순 (최대 9개) + 사장님 빵
func eat_options() -> Array:
	var seen := {}
	var opts := []
	for b in S.shelf:
		var key := "%s/%s" % [b.type, b.g]
		if seen.has(key):
			continue
		seen[key] = true
		var cost := D.sale_price(b.type, b.g)
		opts.append({"type": b.type, "g": b.g, "cost": cost, "st": D.eat_stamina(cost)})
	opts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cost) > int(b.cost))
	opts = opts.slice(0, 9)
	var staff := int(D.STAFF_BREAD.price)
	opts.append({"type": "", "g": "", "cost": staff, "st": D.eat_stamina(staff)})
	return opts


func open_eat() -> void:
	if _busy_ui() or _phase().id == "break":
		return
	var opts := eat_options()
	var labels := []
	for k in opts.size():
		var o: Dictionary = opts[k]
		var nm: String = D.STAFF_BREAD.name if o.type == "" else "%s (%s)" % [D.BREADS[o.type].name, o.g]
		labels.append("%s  체력+%d · -%s" % [nm, int(o.st), D.fmt_money(float(o.cost))])
	Sound.sfx("click")
	GameState.overlay.choose("무엇을 먹을까요?  (체력 %d · 기분 %d)\n비싼 빵일수록 체력과 기분이 많이 올라요. 빵값은 일급에서 차감 (모자라면 빚)" % [int(S.stamina), int(S.mood)], labels, func(k: int) -> void:
		eat(opts[k]))


func eat(o: Dictionary) -> void:
	if o.type != "":
		var i := -1
		for k in S.shelf.size():
			if S.shelf[k].type == o.type and S.shelf[k].g == o.g:
				i = k
				break
		if i < 0:
			return
		S.shelf.remove_at(i)
	S.money = int(S.money) - int(o.cost)
	S.today.eaten = int(S.today.eaten) + 1
	S.today.eat_cost = int(S.today.eat_cost) + int(o.cost)
	var mood_before := float(S.mood)
	GameState.add_stat("stamina", float(o.st))   # 체력이 오르면 기분도 조금 같이 오른다
	GameState.add_stat("mood", float(o.st) * (D.MOOD_PER_EAT_ST - D.MOOD_PER_ST_GAIN))   # 먹는 즐거움 (합쳐서 체력의 절반만큼)
	_tired_warned = false
	var nm: String = "빵" if o.type == "" else D.BREADS[o.type].name
	GameState.toast("%s을(를) 먹었다. 체력 +%d · 기분 +%d · 일급 -%s" % [nm, int(o.st), int(round(float(S.mood) - mood_before)), D.fmt_money(float(o.cost))])
	Sound.sfx("good")


# ---------------------------------------------------------------- 빵집 / 손님

func _on_bakery_hit(what: String, idx: int) -> void:
	if dialogue.active or GameState.busy:
		return
	match what:
		"give":
			give_bread(D.BREAD_ORDER[idx])
		"sorry":
			sorry()
		"deliv_cancel":
			if S.delivery != null and S.delivery.state == "wait":
				GameState.ask("배달 주문을 거절할까요?\n(담아 둔 빵은 진열대로 돌아와요)", func() -> void:
					_fail_delivery("아, 다른 가게에 맡길게요."))


func _active_customers() -> Array:
	return S.customers.filter(func(c: Dictionary) -> bool: return c.state != "leaving")


## 카운터의 손님. 앞 손님이 인사하고 떠나는 중이면(말풍선 표시 중) null.
func counter_customer():
	if not S.customers.is_empty() and S.customers[0].state == "leaving":
		return null
	var a := _active_customers()
	return null if a.is_empty() else a[0]


## 손님·배달이 원할 수 있는 빵 (해금 + 3단계는 발효종이 있을 때만)
func _wantable() -> Array:
	var lv: bool = S.flags.get("levain", false)
	return D.unlocked_breads(_day()).filter(func(t: String) -> bool:
		return lv or not D.TIERS[D.tier_of(t)].get("levain", false))


func _pick_want() -> String:
	var pool := _wantable()
	var on_shelf := pool.filter(func(t: String) -> bool: return shelf_pick(t) >= 0)
	if not on_shelf.is_empty() and randf() < 0.75:
		return on_shelf.pick_random()
	return pool.pick_random()


func _order_size() -> int:
	var w: Array = D.ORDER_SIZE.get(_day(), D.ORDER_SIZE[7])
	var total := 0
	for x in w:
		total += int(x)
	var r := randi() % maxi(1, total)
	for i in w.size():
		r -= int(w[i])
		if r < 0:
			return i + 1
	return 1


## 주문 빵 목록: 같은 빵을 여러 개 살 수도 있다
func _make_items(n: int) -> Array:
	var items := []
	for k in n:
		var t := _pick_want() if k == 0 or randf() < 0.6 else str(items[randi() % items.size()].type)
		items.append({"type": t, "got": null})
	return items


func _pick_request() -> Dictionary:
	if randf() >= D.request_chance(_day()):
		return {}
	return D.REQUESTS.pick_random().duplicate()


func _spawn_customer() -> void:
	var p := randi() % D.PROFILES.size()
	while p == int(S.last_profile):
		p = randi() % D.PROFILES.size()
	S.last_profile = p
	var items := _make_items(_order_size())
	S.cid = int(S.cid) + 1
	S.customers.append({"id": S.cid, "p": p, "items": items, "req": _pick_request(), "line": GameState.customer_line(p), "pat": 1.0,
		"maxT": D.patience(_day()) + D.EXTRA_PAT_PER_ITEM * (items.size() - 1), "state": "wait",
		"say": "", "say2": "", "lt": 0.0, "wrong": 0, "fast": 0.0})
	Sound.sfx("door")


func _spawn_secret() -> void:
	var info: Dictionary = D.SECRET_LINES.get(_day(), D.SECRET_LINES[1])
	var line: String = info.line
	if _day() == 2 and float(S.damage) < 30.0:
		line = "아직은 괜찮군. 다행이야. …그래도 받아 갈 게 있지."
	S.cid = int(S.cid) + 1
	S.customers.append({"id": S.cid, "secret": true, "p": -1, "items": [{"type": "any", "got": null}], "req": {}, "pat": 1.0, "maxT": 30.0,
		"state": "wait", "say": "", "say2": "", "lt": 0.0, "line": line, "ask": info.req, "wrong": 0, "fast": 0.0})
	Sound.sfx("ding")
	GameState.announce("검은 외투의 손님", "말없이 카운터 앞에 섰다…", "secret")


func _leave(c: Dictionary, say: String, secs: float = 2.0) -> void:
	c.state = "leaving"
	c.say = say
	c.lt = secs


## 손님이 아직 받지 못한 빵 종류들
static func remaining(c: Dictionary) -> Array:
	var out := []
	for it in c.items:
		if it.got == null:
			out.append(it.type)
	return out


func _secret_leave(c: Dictionary, bread) -> void:
	var d := _day()
	S.flags["secret%d" % d] = true
	match d:
		1:
			_leave(c, "…좋은 반죽이군. 아직은.", 2.6)
		2:
			_give_levain(bread)
			var lv: Dictionary = D.LEVAINS[S.levain.type]
			var good := float(S.levain.v) >= 60.0
			if bread == null:
				_leave(c, "빵은 됐소. 이건 두고 가지. …잘 키워 보든가.", 3.0)
			elif good:
				_leave(c, "좋은 빵이군. 그럼 좋은 걸 주지. 이건 당신만의 발효종이야.", 3.0)
			else:
				_leave(c, "…이 정도 빵이라면, 이 정도 발효종이겠지. 키우는 건 당신 몫이야.", 3.0)
			get_tree().create_timer(0.5).timeout.connect(func() -> void:
				GameState.announce("「%s」을(를) 얻었다!" % lv.name, "상태 %s (%d/100) · %s" % [D.levain_grade(float(S.levain.v)), int(S.levain.v), lv.perk], "levain"))
		7:
			_leave(c, "…잘 가. 어느 쪽으로든.", 2.8)
		_:
			var bye := {3: ["병은 따뜻하게. 주인보다 먼저 지치면 안 되지.", "바쁘군. 병이나 잘 챙기게."],
				4: ["명부의 빈 줄, 아직 비어 있겠지. …그대로 둬.", "빵이 없군. 반죽도 지쳤나."],
				5: ["당신 르방 냄새가 나는군. 아직 살아 있어.", "오늘은 됐소. 내일 봅시다."],
				6: ["내일 밤, 문 앞에서 기다리지. 르방만 들고 와.", "…내일이야. 잊지 마."]}
			var pair: Array = bye.get(d, ["…곧 다시 보지.", "바쁘군. 그럼 이만."])
			_leave(c, pair[0] if bread != null else pair[1], 2.6)


## 2일차 검은 외투의 손님: 건넨 빵 종류 → 르방 종류, 빵 등급 → 처음 상태
func _give_levain(bread) -> void:
	S.flags.levain = true
	if bread == null:
		S.levain = {"type": ["applemint", "makgeolli", "yogurt", "cactus"].pick_random(), "v": float(D.LEVAIN_NO_BREAD)}
		return
	var t: String = D.LEVAIN_BY_BREAD.get(bread.type, "makgeolli")
	S.levain = {"type": t, "v": float(D.LEVAIN_BY_GRADE.get(bread.g, 35))}


## 진열대의 빵 종류를 탭: 카운터 손님 → 배달 주문 순으로 원하는 쪽에 건넨다.
## 아무도 원하지 않는 빵을 카운터 손님에게 주면 패널티.
func give_bread(type: String) -> void:
	if _service_open():
		return
	var i := shelf_pick(type)
	if i < 0:
		return
	var c = counter_customer()
	if c != null and c.get("secret", false):
		var b: Dictionary = S.shelf[i]
		S.shelf.remove_at(i)
		_earn(D.sale_price(b.type, b.g))
		S.today.sold = int(S.today.sold) + 1
		Sound.sfx("cash")
		_secret_leave(c, b)
		return
	if c != null and remaining(c).has(type):
		_give_customer(c, i)
		return
	if _delivery_needs(type):
		_give_delivery(i)
		return
	if c == null:
		GameState.toast("지금 %s을(를) 찾는 손님이 없어요" % D.BREADS[type].name)
		Sound.sfx("click")
		return
	_wrong_bread(c, type)


func _wrong_bread(c: Dictionary, type: String) -> void:
	c.wrong = int(c.get("wrong", 0)) + 1
	c.pat = float(c.pat) - D.WRONG_PAT
	GameState.add_stat("mood", -D.WRONG_MOOD)
	S.today.wrong = int(S.today.wrong) + 1
	Sound.sfx("bad")
	if int(c.wrong) >= D.WRONG_LIMIT or float(c.pat) <= 0.0:
		_unserved(c, "이건 %s잖아요! 됐어요, 안 살래요." % D.BREADS[type].name)
		GameState.add_stat("mood", -2)
		return
	var want: Array = remaining(c)
	c.say2 = "어… 이건 %s인데요? 저는 %s요." % [D.BREADS[type].name, D.BREADS[want[0]].name]
	GameState.toast("빵을 잘못 건넸어요! 손님 인내심 -%d%% · 기분 -%d" % [int(D.WRONG_PAT * 100), D.WRONG_MOOD])


## 주문한 빵 하나를 손님 쟁반에 담는다. 다 담으면 요청사항 → 포장 미니게임.
func _give_customer(c: Dictionary, i: int) -> void:
	var b: Dictionary = S.shelf[i]
	S.shelf.remove_at(i)
	for it in c.items:
		if it.type == b.type and it.got == null:
			it.got = b
			break
	c.say2 = ""
	Sound.sfx("click")
	if remaining(c).is_empty():
		c.fast = float(c.pat)
		c.state = "service"
		_start_service(c)


# ---------------------------------------------------------------- 요청사항 · 포장 (손님 / 배달)

func _service_open() -> bool:
	return heat_panel.visible or cut_panel.visible or pack_panel.visible


## 주문 하나의 마무리: 요청사항(데우기/자르기) → 포장. who = 손님 dict 또는 "delivery"
var _svc_target = null
var _svc_scores := {}


func _start_service(target) -> void:
	_svc_target = target
	_svc_scores = {}
	var req: Dictionary = target.req if target is Dictionary else {}
	var items: Array = target.items if target is Dictionary else S.delivery.items
	var first: String = items[0].type
	match str(req.get("id", "")):
		"heat":
			S.today.reqs = int(S.today.reqs) + 1
			heat_panel.start(first, int(req.secs), float(S.mood))
		"cut":
			S.today.reqs = int(S.today.reqs) + 1
			cut_panel.start(first, int(req.pieces), float(S.mood))
		_:
			_start_pack()


func _on_req_done(score: float) -> void:
	_svc_scores.req = score
	_start_pack()


func _start_pack() -> void:
	var items: Array = _svc_target.items if _svc_target is Dictionary else S.delivery.items
	var types := []
	for it in items:
		types.append(it.type)
	pack_panel.start(types, float(S.mood), not (_svc_target is Dictionary))


func _on_pack_done(score: float) -> void:
	_svc_scores.pack = score
	var t = _svc_target
	_svc_target = null
	if t is Dictionary:
		_finish_order(t)
	elif S.delivery != null:
		_complete_delivery()


## 별점(1~5): 빵 등급 평균 ± 기다린 시간, 요청사항, 포장, 실수
func _order_stars(items: Array, fast: float, wrong: int, scores: Dictionary, delivery: bool) -> float:
	var sum := 0.0
	var lv_bonus := 0.0
	for it in items:
		sum += float(D.GRADE_STARS.get(it.got.g, 3.0))
		if GameState.levain_type() == "cactus" and D.tier_of(it.type) == 3:
			lv_bonus = 0.5
	var st := sum / maxf(1.0, items.size()) + lv_bonus
	if not delivery:
		if fast >= 0.6:
			st += 0.5
		elif fast < 0.25:
			st -= 1.0
	if scores.has("req"):
		st += 0.5 if float(scores.req) >= 80.0 else (-1.0 if float(scores.req) < 50.0 else 0.0)
	if scores.has("pack"):
		st += 0.3 if float(scores.pack) >= 85.0 else (-0.7 if float(scores.pack) < 50.0 else 0.0)
	st -= 0.5 * wrong
	return clampf(round(st * 2.0) / 2.0, 1.0, 5.0)


func _add_star(st: float) -> void:
	S.today.star10 = int(S.today.star10) + int(round(st * 10.0))
	S.today.star_n = int(S.today.star_n) + 1


func today_star_avg() -> float:
	var n := int(S.today.star_n)
	return 0.0 if n == 0 else float(S.today.star10) / 10.0 / n


func _item_price(it: Dictionary) -> int:
	var p := D.sale_price(it.type, it.got.g)
	if GameState.levain_type() == "makgeolli" and D.tier_of(it.type) == 3:
		p = int(round(p * 1.15 / 100.0)) * 100
	return p


func _finish_order(c: Dictionary) -> void:
	var price := 0
	for it in c.items:
		price += _item_price(it)
	var tip := 300 if float(S.mood) >= 70.0 else 0   # 기분이 좋으면 기본 팁
	var fast := D.fast_tip(float(c.fast))
	var fast_amt := 0
	if not fast.is_empty():
		fast_amt = maxi(100, int(round(price * float(fast.rate) / 100.0)) * 100)
		tip += fast_amt
		S.today.fast_tips = int(S.today.get("fast_tips", 0)) + 1
		GameState.add_stat("mood", 0.5)
	_earn(price + tip)
	S.today.tips = int(S.today.tips) + tip
	S.today.sold = int(S.today.sold) + c.items.size()
	S.today.orders = int(S.today.orders) + 1
	GameState.add_stat("stamina", -1)
	var st := _order_stars(c.items, float(c.fast), int(c.wrong), _svc_scores, false)
	_add_star(st)
	if st >= 4.5:
		GameState.add_stat("mood", 0.5)
	Sound.sfx("cash")
	var msg: String = GameState.customer_react(int(c.p), "thanks", D.THANKS) if fast.is_empty() else str(fast.msg)
	if st >= 4.5 and fast.is_empty():
		msg = GameState.customer_react(int(c.p), "great", ["와, 완벽해요! 또 올게요!"])
	elif st <= 2.0:
		msg = GameState.customer_react(int(c.p), "meh", ["…음, 다음엔 더 신경 써 주세요."])
	var money := "+%s" % D.fmt_money(float(price)) + (" · 팁 %s" % D.fmt_money(float(tip)) if tip > 0 else "")
	_leave(c, "%s\n%s  %s" % [msg, D.star_text(st), money], 2.4)
	if fast_amt > 0:
		GameState.toast("빨리 건네서 팁 +%s!" % D.fmt_money(float(fast_amt)))


func _earn(n: int) -> void:
	S.money = int(S.money) + n
	S.total = int(S.total) + n
	S.today.revenue = int(S.today.revenue) + n


## 사지 못하고 떠나는 손님: 담아 둔 빵은 진열대로 돌아오고, 별점 1점 (품절이라 못 산 경우 2점)
func _unserved(c: Dictionary, say: String, star: float = 1.0) -> void:
	for it in c.items:
		if it.got != null:
			S.shelf.append(it.got)
			it.got = null
	S.today.missed = int(S.today.missed) + 1
	_add_star(star)
	_leave(c, say + "\n" + D.star_text(star), 2.2)


func sorry() -> void:
	var c = counter_customer()
	if c == null or _service_open():
		return
	if c.get("secret", false):
		_secret_leave(c, null)
		return
	GameState.add_stat("mood", -1)
	if not _sold_out_penalty(c):
		_unserved(c, GameState.customer_react(int(c.p), "sad", ["아, 그럼 다음에 올게요."]))
	Sound.sfx("click")


## 빵은 있었는데 늦게 줘서 손님이 기다리다 떠남: 일당에서 차감
func _late_penalty(c: Dictionary) -> void:
	var p := D.LATE_PENALTY
	S.money = int(S.money) - p
	S.today.late = int(S.today.get("late", 0)) + 1
	S.today.late_cost = int(S.today.get("late_cost", 0)) + p
	_unserved(c, "%s (대기 초과 -%s)" % [GameState.customer_react(int(c.p), "sad", D.SAD), D.fmt_money(float(p))])
	GameState.toast("손님이 기다리다 떠났어요! 일당에서 %s 차감" % D.fmt_money(float(p)))


## 손님이 찾는 빵이 진열대에 없어서 그냥 돌아가면 일당에서 일정 금액 차감. 차감했으면 true.
func _sold_out_penalty(c: Dictionary) -> bool:
	if c.get("secret", false):
		return false
	var missing := ""
	for t in remaining(c):
		if shelf_pick(t) < 0:
			missing = t
			break
	if missing == "":
		return false
	var p := D.SOLD_OUT_PENALTY
	S.money = int(S.money) - p
	S.today.soldout = int(S.today.get("soldout", 0)) + 1
	S.today.soldout_cost = int(S.today.get("soldout_cost", 0)) + p
	_unserved(c, "%s이(가) 없네요… (품절 -%s)" % [D.BREADS[missing].name, D.fmt_money(float(p))], 2.0)
	GameState.toast("%s 품절! 일당에서 %s 차감" % [D.BREADS[missing].name, D.fmt_money(float(p))])
	return true


# ---------------------------------------------------------------- 배달

func _spawn_delivery() -> void:
	var n := 2 if _day() < 5 else randi_range(2, 3)
	var items := []
	for k in n:
		items.append({"type": _pick_want(), "got": null})
	S.delivery = {"items": items, "pat": 1.0, "maxT": D.DELIVERY_PAT, "rider": RIDERS.pick_random(),
		"state": "wait", "say": "", "lt": 0.0}
	S.deliv_left = int(S.deliv_left) - 1
	Sound.sfx("bell")
	GameState.announce("배달 주문이 들어왔어요!", "오른쪽 주문표의 빵을 진열대에서 탭하세요 (수수료 %d%%)" % int(D.DELIVERY_FEE * 100), "info")


func _delivery_needs(type: String) -> bool:
	if S.delivery == null or S.delivery.state != "wait":
		return false
	for it in S.delivery.items:
		if it.type == type and it.got == null:
			return true
	return false


func _give_delivery(i: int) -> void:
	var b: Dictionary = S.shelf[i]
	for it in S.delivery.items:
		if it.type == b.type and it.got == null:
			it.got = b
			break
	S.shelf.remove_at(i)
	Sound.sfx("click")
	var left: Array = S.delivery.items.filter(func(it: Dictionary) -> bool: return it.got == null)
	if left.is_empty():
		S.delivery.state = "service"
		_start_service("delivery")
	else:
		GameState.toast("배달 봉투에 %s을(를) 담았어요 (남은 빵 %d개)" % [D.BREADS[b.type].name, left.size()])


func _complete_delivery() -> void:
	var dv: Dictionary = S.delivery
	var gross := 0
	for it in dv.items:
		gross += _item_price(it)
	var st := _order_stars(dv.items, 1.0, 0, _svc_scores, true)
	_add_star(st)
	var fee := int(round(gross * D.DELIVERY_FEE / 100.0)) * 100
	var pay := gross - fee
	_earn(pay)
	S.today.sold = int(S.today.sold) + dv.items.size()
	S.today.deliv = int(S.today.deliv) + 1
	S.today.deliv_rev = int(S.today.deliv_rev) + pay
	S.today.deliv_fee = int(S.today.deliv_fee) + fee
	GameState.add_stat("stamina", -1)
	dv.state = "leaving"
	dv.say = "배달 출발! %s\n+%s (수수료 -%s)" % [D.star_text(st), D.fmt_money(float(pay)), D.fmt_money(float(fee))]
	dv.lt = 2.0
	S.deliv_timer = randf_range(14.0, 26.0)
	Sound.sfx("cash")


func _fail_delivery(say: String) -> void:
	var dv: Dictionary = S.delivery
	for it in dv.items:
		if it.got != null:
			S.shelf.append(it.got)
			it.got = null
	S.today.deliv_fail = int(S.today.deliv_fail) + 1
	_add_star(1.0)
	GameState.add_stat("mood", -3)
	dv.state = "leaving"
	dv.say = say
	dv.lt = 2.0
	S.deliv_timer = randf_range(14.0, 26.0)
	Sound.sfx("bad")


func _update_delivery(dt: float) -> void:
	if S.delivery == null:
		return
	var dv: Dictionary = S.delivery
	if dv.state == "leaving":
		dv.lt = float(dv.lt) - dt
		if dv.lt <= 0.0:
			S.delivery = null
		return
	if dv.state == "service":
		return
	dv.pat = float(dv.pat) - dt / float(dv.maxT)
	if dv.pat <= 0.0:
		_fail_delivery("너무 늦어서 주문이 취소됐어요…")


static func _count(arr: Array) -> int:
	var n := 0
	for x in arr:
		if x != null:
			n += 1
	return n


func _unhandled_input(event: InputEvent) -> void:
	if not knead.visible or dialogue.active:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		knead.hit()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		knead.key_rub(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		knead.key_rub(1)
