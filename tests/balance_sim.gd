extends SceneTree
## 밸런스 시뮬레이션: 실력·습관이 다른 가상의 플레이어가 7일을 끝까지 플레이한다.
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/balance_sim.gd -- <시드> [실력 0~1]
## 결과: 마지막 줄 "SIM {...}" 에 엔딩, 별점, 돈, 르방, 르방 변화 기록(이유별)이 JSON 으로 나온다.
##
## 플레이어 모델 (시드로 무작위):
##   skill   0.4~1.0  반죽 타이밍 오차, 문지르기 속도, 성형 정확도, 발효·굽기 꺼내는 타이밍, 데우기 오차, 손님 응대 속도, 실수
##   kneads  하루 반죽 판 수 상한 9~14
##   reward  frugal(무료만) / balanced(손상이 높으면 돈 씀) / spender(살 수 있는 가장 좋은 것)
##   care    쉬는 시간 르방 돌보기: diligent(돈 써서) / effort(체력으로) / lazy(오븐 옆·그냥 둠) / mixed
##   own     5일차에 내 르방을 쓸지 (아니면 사장님 발효종)
## 모든 플레이어는 '나만의 빵'을 목표로 명부에 이름을 올리지 않는다.

const ProcessRules = preload("res://scripts/game/process.gd")

var frame := 0
var started := false
var rng := RandomNumberGenerator.new()
var skill := 0.7
var kneads_cap := 12
var reward_style := "balanced"
var care_style := "mixed"
var use_own := true
var serve_every := 20
var kneads := {}
var spent := 0
var rewards := []
var lev_start := -1.0
var log_phase := -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_v := int(args[0]) if args.size() > 0 else 1
	rng.seed = seed_v
	seed(seed_v)
	skill = float(args[1]) if args.size() > 1 else rng.randf_range(0.4, 1.0)
	kneads_cap = rng.randi_range(9, 14)
	reward_style = ["frugal", "balanced", "spender"][rng.randi() % 3]
	care_style = ["diligent", "effort", "lazy", "mixed"][rng.randi() % 4]
	use_own = rng.randf() < 0.7
	serve_every = int(round(18 + (1.0 - skill) * 45))
	change_scene_to_file("res://scenes/main/title.tscn")


func _noise(sd: float) -> float:
	return rng.randfn(0.0, sd)


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 400000:
		print("SIM FAIL timeout")
		quit(1)
		return false
	var scene := current_scene
	var gs := root.get_node("GameState")
	if scene == null or gs.busy:
		return false
	match scene.name:
		"Title":
			if frame > 20 and not started:
				started = true
				gs.log_levain = true
				scene.call("_start")
		"Game":
			_drive_game(scene, gs)
		"DayEnd":
			if frame % 30 == 0:
				if gs.screen == "settle":
					scene.call("_go_home")
				elif gs.s.night == "":
					var pick := _pick_reward(gs.s)
					var r: Dictionary = scene.D.reward_by_id(pick)
					spent += int(r.cost)
					rewards.append(pick)
					scene.call("_take_reward", pick)
				else:
					gs.next_day()
		"Ending":
			if frame % 30 == 0:
				_finish(gs)
	return false


func _pick_reward(s: Dictionary) -> String:
	var D = load("res://scripts/systems/game_data.gd")
	var day := int(s.day)
	var avail: Array = D.rewards_for(day).filter(func(r: Dictionary) -> bool: return int(r.cost) <= int(s.money))
	var dmg := float(s.damage)
	var mood := float(s.mood)
	var free := func() -> String:
		if dmg >= 45.0:
			return "sleep"
		if mood < 45.0 and day >= 3:
			return "walk"
		return "youtube" if float(s.stamina) < 70.0 or mood < 60.0 else "sleep"
	match reward_style:
		"frugal":
			return free.call()
		"balanced":
			if dmg >= 40.0:
				# 손상을 가장 많이 줄이는 것 중 5만 원 이하
				var best := ""
				var bd := 0
				for r in avail:
					if int(r.cost) <= 50000 and -int(r.dmg) > bd:
						bd = -int(r.dmg)
						best = r.id
				if best != "":
					return best
			return free.call()
		_:
			var best2 := "sleep"
			var bv := -1.0
			for r in avail:
				var v := -float(r.dmg) * (1.0 if dmg >= 25.0 else 0.3) + float(r.st) * 0.5 + float(r.mood) * 0.3
				if v > bv:
					bv = v
					best2 = r.id
			return best2


## 대화 선택지: 르방 돌보기 · 5일차 발효종 · 명부(안 올림)는 성향대로, 나머지는 첫 번째
func _story_choice(gs: Node) -> int:
	var st = gs.s.get("story")
	if not (st is Dictionary):
		return 0
	var lines: Array = gs.stories.get(st.key, [])
	var idx := int(st.idx)
	if idx >= lines.size():
		return 0
	var ln: Dictionary = lines[idx]
	if not ln.has("choices"):
		return 0
	var ch: Array = ln.choices
	for i in ch.size():
		if ch[i].get("set", "") == "stay":
			return (i + 1) % ch.size()   # 명부에 이름을 올리지 않는다
	if ch.size() >= 2 and ch[0].get("set", "") == "kept_levain":
		return 0 if use_own else 1
	if ch.size() >= 4 and ch[0].has("lev"):
		match care_style:
			"diligent":
				return 0 if int(gs.s.money) > 60000 else 1
			"effort":
				return 1
			"lazy":
				return 2 if rng.randf() < 0.6 else 3
			_:
				return rng.randi() % 4
	return 0


func _drive_game(g: Node, gs: Node) -> void:
	var s: Dictionary = gs.s
	if s.get("levain") != null and lev_start < 0.0:
		lev_start = float(s.levain.v)
	if g.dialogue.active:
		if frame % 6 == 0:
			g.dialogue.debug_skip(_story_choice(gs))
		return
	if gs.overlay.modal_open():
		if gs.overlay.confirm_box.visible and frame % 10 == 0:
			gs.overlay._on_confirm_yes()
		return
	s.speed = 3
	var ph: Dictionary = g.D.PHASES[int(s.phase_idx)]
	if g.knead.visible:
		if frame % 10 == 0 and not g.knead.done:
			if g.knead.mode == "rub":
				g.knead.rub(g.knead.need * (0.12 + 0.38 * skill))
			else:
				g.knead.pos = clampf(g.knead.zc + _noise(0.01 + (1.0 - skill) * 0.12), 0.0, 1.0)
				g.knead.hit()
		return
	if g.shaper.visible:
		if frame % 10 == 0 and not g.shaper.done:
			g.shaper.debug_trace_all()
			g.shaper.score = clampf(100.0 * (skill + _noise(0.12)), 10.0, 100.0)
		return
	if g.heat_panel.visible:
		if frame % 10 == 0 and not g.heat_panel.done:
			g.heat_panel.debug_complete(maxf(0.2, g.heat_panel.target + _noise(0.15 + (1.0 - skill) * 1.5)))
		return
	if g.cut_panel.visible:
		if frame % 10 == 0 and not g.cut_panel.done:
			g.cut_panel.debug_cut_all()
		return
	if g.pack_panel.visible:
		if frame % 10 == 0 and not g.pack_panel.done:
			g.pack_panel.debug_complete()
		return
	if float(s.stamina) < 25.0 and frame % 15 == 0:
		var opts: Array = g.eat_options()
		g.eat(opts[0])
	if str(ph.id).begins_with("bake"):
		_drive_kitchen(g, s)
	elif str(ph.id).begins_with("sale") and frame % serve_every == 0:
		_drive_bakery(g, s)
	if s.time_up and frame % 20 == 0 and not g.knead.visible and not g.shaper.visible:
		g.advance_phase()


func _target(it: Dictionary, key: String, ideal: float) -> float:
	var k := "_sim_%s%s" % [key, str(it.get("stage", ""))]   # 반죽 판 자체에 꺼낼 타이밍을 적어 둔다 (시뮬 전용)
	if not it.has(k):
		it[k] = maxf(0.55, ideal + _noise(0.02 + (1.0 - skill) * 0.16))
	return float(it[k])


func _drive_kitchen(g: Node, s: Dictionary) -> void:
	var P = g.P
	for i in s.proofer.size():
		var p = s.proofer[i]
		if p == null or float(p.p) < _target(p, "p", 0.85):
			continue
		if p.stage == "proof2":
			g.click_proof(i)
		elif P.needs(p.type, "shape"):
			g._proof_to_shaper(i, P.proof_score(float(p.p)))
		else:
			g.click_proof(i)
	for i in s.shaper.size():
		var it = s.shaper[i]
		if it == null:
			continue
		if not it.get("shaped", false):
			g.click_shape(i)
			return
		if P.needs(it.type, "proof2"):
			g._shaper_to_proof(i)
		else:
			g.click_shape(i)
	for i in s.oven.size():
		var o = s.oven[i]
		if o != null and float(o.b) >= _target(o, "b", 0.95):
			g.click_oven(i)
	for i in s.rack.size():
		var r = s.rack[i]
		if r != null and float(r.c) >= 1.0:
			g.click_rack(i)
	if s.time_up:
		return
	var dk := int(kneads.get(int(s.day), 0))
	if dk >= kneads_cap:
		return
	if s.proofer.has(null) and frame % 30 == 0:
		kneads[int(s.day)] = dk + 1
		g.open_picker()
		if g.picker.visible:
			g.picker.hide()
			var pool: Array = []
			for t in g.D.unlocked_breads(int(s.day)):
				if g.picker.lock_reason(t) == "":
					pool.append(t)
			var top: Array = pool.filter(func(t: String) -> bool: return g.D.tier_of(t) == g.D.max_tier(int(s.day)))
			var src: Array = top if rng.randf() < 0.6 and not top.is_empty() else pool
			g._start_knead(src.pick_random())


func _drive_bakery(g: Node, s: Dictionary) -> void:
	var c = g.counter_customer()
	var want: Array = [] if c == null or c.get("secret", false) else g.remaining(c)
	if s.delivery != null and s.delivery.state == "wait":
		for it in s.delivery.items:
			if it.got == null and g.shelf_pick(it.type) >= 0 and not want.has(it.type):
				g.give_bread(it.type)
				return
	if c == null:
		return
	if c.get("secret", false):
		if s.shelf.is_empty():
			g.sorry()
			return
		var best: Dictionary = s.shelf[0]
		for b in s.shelf:
			if int(b.q) > int(best.q):
				best = b
		g.give_bread(best.type)
		return
	# 실력이 낮을수록 가끔 엉뚱한 빵을 건넨다
	if rng.randf() < (1.0 - skill) * 0.06:
		for b in s.shelf:
			if not want.has(b.type) and not g._delivery_needs(b.type):
				g.give_bread(b.type)
				return
	for t in want:
		if g.shelf_pick(t) < 0:
			g.sorry()
			return
	g.give_bread(want[0])


func _finish(gs: Node) -> void:
	var s: Dictionary = gs.s
	var Ending = load("res://scripts/main/ending.gd")
	var e: Array = Ending.pick_ending(s)
	var by := {}
	for ev in gs.levain_log:
		by[ev[0]] = float(by.get(ev[0], 0.0)) + float(ev[1])
	for k in by:
		by[k] = snappedf(by[k], 0.1)
	var lg := []
	for ev in gs.levain_log:
		lg.append([ev[0], snappedf(float(ev[1]), 0.01)])
	var out := {"ending": "%s:%s" % [e[0], e[1]], "skill": snappedf(skill, 0.01), "kneads": kneads_cap, "reward": reward_style,
		"care": care_style, "own": use_own, "stars": snappedf(Ending.avg_stars(s), 0.01), "money": int(s.money), "spent": spent,
		"levain": snappedf(Ending.levain_v(s), 0.1), "lev_start": lev_start, "lev_by": by, "lev_log": lg,
		"dmg": snappedf(Ending.avg_damage(s), 0.1), "mood": snappedf(Ending.avg_mood(s), 0.1), "rewards": rewards, "stars_d": s.stars,
		"boss": s.flags.get("boss_starter", false), "last_st": snappedf(Ending.last_stamina(s), 0.1), "moods": s.moods, "peaks": s.peaks}
	print("SIM ", JSON.stringify(out))
	quit(0)
