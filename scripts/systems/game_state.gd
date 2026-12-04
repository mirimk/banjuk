extends Node
## 전역 게임 상태 (Autoload: GameState)
## - s: 저장 대상이 되는 전체 게임 상태 (Dictionary → JSON 으로 그대로 저장)
## - 화면 전환(페이드), 저장/불러오기, 공용 UI(설정·확인 창·알림) 연결

const D = preload("res://scripts/systems/game_data.gd")
const OverlayUI = preload("res://scripts/systems/overlay_ui.gd")

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 3
const STORY_PATH := "res://data/dialogues/story.json"
const TALK_PATH := "res://data/dialogues/customers.json"
const SCENES := {
	"title": "res://scenes/main/title.tscn",
	"game": "res://scenes/main/game.tscn",
	"settle": "res://scenes/main/day_end.tscn",
	"home": "res://scenes/main/day_end.tscn",
	"ending": "res://scenes/main/ending.tscn",
}

var s: Dictionary = {}
## 현재 화면: title / game / settle / home / ending / quit
var screen := "title"
## 화면 전환 중 (게임 시간 정지, 입력 무시)
var busy := false
var overlay: OverlayUI
var stories: Dictionary = {}
## 손님·직원 대사 (customers.json)
var talk: Dictionary = {}


func _ready() -> void:
	_setup_input()
	overlay = OverlayUI.new()
	add_child(overlay)
	_load_stories()
	talk = _load_json(TALK_PATH)


# ---------------------------------------------------------------- 상태

func new_state() -> Dictionary:
	var st := {
		"v": SAVE_VERSION, "day": 1, "screen": "game",
		"money": D.START_MONEY, "stamina": 100.0, "damage": 0.0, "mood": 60.0,
		"total": 0, "flags": {}, "affinity": {"boss": 0, "crew": 0}, "story": null, "cid": 0,
		"peaks": [], "moods": [], "stars": [],
		"levain": null,      # {"type": "applemint", "v": 0~100}  검은 외투의 손님에게 받은 르방
		"stay_snap": null,   # 7일차에 명부에 이름을 올릴 때의 {체력, 반죽 손상, 기분}
		"said": {},          # 손님별로 이미 한 말 {"프로필 번호": [대사, …]} → 한 게임 안에서 같은 말을 반복하지 않는다
		"last_say": {},      # 손님·직원별 직전 반응 대사 (연달아 같은 말 피하기)
		"staff_i": {},       # 직원별 오늘 대사 차례
	}
	st.merge(day_reset(), true)
	return st


func day_reset() -> Dictionary:
	return {
		"phase_idx": 0, "minute": 300.0, "time_up": false, "location": "kitchen", "speed": 1,
		"proofer": _nulls(D.PROOF_SLOTS), "shaper": _nulls(D.SHAPE_SLOTS), "oven": _nulls(D.OVEN_SLOTS),
		"rack": _nulls(D.RACK_SLOTS), "shelf": [],
		"customers": [], "spawn_timer": 3.0, "secret_done": false, "last_profile": -1, "night": "",
		"delivery": null, "deliv_left": 0, "deliv_timer": 0.0,
		"today": {"made": 0, "sold": 0, "revenue": 0, "tips": 0, "missed": 0, "lost": 0, "discarded": 0,
			"wrong": 0, "fast_tips": 0, "soldout": 0, "soldout_cost": 0, "late": 0, "late_cost": 0, "eaten": 0, "eat_cost": 0, "deliv": 0, "deliv_rev": 0, "deliv_fee": 0, "deliv_fail": 0,
			"star10": 0, "star_n": 0, "star_bonus": 0, "orders": 0, "reqs": 0},
	}


static func _nulls(n: int) -> Array:
	var a := []
	a.resize(n)
	return a


func add_stat(key: String, delta: float) -> void:
	var before := float(s[key])
	s[key] = clampf(before + delta, 0.0, 100.0)
	# 기분은 체력과 어느 정도 함께 움직인다 (지치면 기분도 가라앉고, 쉬면 같이 오른다)
	if key == "stamina":
		var real := float(s[key]) - before
		var k := D.MOOD_PER_ST_LOSS if real < 0.0 else D.MOOD_PER_ST_GAIN
		s.mood = clampf(float(s.mood) + real * k, 0.0, 100.0)
		# 르방은 주인이 지칠 때만 같이 지친다 (체력이 오를 때는 그대로)
		if real < 0.0:
			add_levain(real * D.LEVAIN_PER_ST_LOSS, "st")


## 밸런스 테스트용 기록 (tests/balance_sim.gd 가 켬): [[이유, 변화량], …]
var levain_log: Array = []
var log_levain := false


## 르방 상태 변화 (르방이 없으면 무시). 지쳐서 등급이 내려가면 알림.
## why: time(일하는 시간) / use(3단계 빵) / st(체력 소모) / night(밤사이) / care(돌보기) / story
func add_levain(delta: float, why: String = "story") -> void:
	if s.get("levain") == null:
		return
	if log_levain:   # 같은 이유가 이어지면 합쳐서 기록
		if not levain_log.is_empty() and levain_log[-1][0] == why:
			levain_log[-1][1] += delta
		else:
			levain_log.append([why, delta])
	var before := float(s.levain.v)
	s.levain.v = clampf(before + delta, 0.0, 100.0)
	var g0 := D.levain_grade(before)
	var g1 := D.levain_grade(float(s.levain.v))
	if delta < 0.0 and g0 != g1 and screen == "game" and overlay != null:
		toast("%s이(가) 지쳐 가요 (%s → %s) · 쉬는 시간에 돌봐 주세요" % [D.LEVAINS[s.levain.type].name, g0, g1])


func levain_value() -> float:
	return 0.0 if s.get("levain") == null else float(s.levain.v)


func levain_type() -> String:
	return "" if s.get("levain") == null else str(s.levain.type)


func cond(c: String) -> bool:
	match c:
		"dmgHi":
			return float(s.damage) >= 30.0
		"dmgLo":
			return float(s.damage) < 30.0
		"dmgMid":
			return float(s.damage) >= 15.0
		"secret1", "secret2", "levain", "levain_door", "roster", "asked", "kept_levain", "gave_levain", "fed_levain":
			return s.flags.get(c, false)
		"noLevainDoor":
			return not s.flags.get("levain_door", false)
		"levainGood":
			return levain_value() >= 60.0
		"levainBad":
			return s.get("levain") != null and levain_value() < 40.0
		"crewClose":
			return int(s.affinity.get("crew", 0)) >= 2
		"bossClose":
			return int(s.affinity.get("boss", 0)) >= 2
	if c.begins_with("lv_"):
		return levain_type() == c.substr(3)
	if c.begins_with("!"):
		return not cond(c.substr(1))
	return true


func start_new_game() -> void:
	s = new_state()
	s.story = {"key": "morning1", "idx": 0, "ret": null}
	await change_scene("game", "1일차", "새벽 05:00 · 주방")


## 퇴근 후 잠들기 → 다음 날 또는 엔딩
func next_day() -> void:
	if int(s.day) >= D.LAST_DAY:
		await change_scene("ending", "…", "")
		_write_save()
		return
	s.day = int(s.day) + 1
	add_levain(-D.LEVAIN_DECAY, "night")   # 하룻밤 사이 르방이 조금 지친다 (쉬는 시간에 돌봐 주면 회복)
	var late := int(D.reward_by_id(str(s.get("night", ""))).get("late", 0))
	s.merge(day_reset(), true)
	s.minute = 300.0 + late   # 늦잠을 잤으면 그만큼 늦게 출근
	s.story = {"key": "morning%d" % int(s.day), "idx": 0, "ret": null}
	await change_scene("game", "%d일차" % int(s.day), "새벽 %s · 주방%s" % [D.fmt_time(float(s.minute)), " (늦잠)" if late > 0 else ""])


func quit_to_title() -> void:
	get_tree().paused = false
	await change_scene("title")
	s = {}


## 저장 후 게임(프로그램) 종료. 진행 중인 게임이 없으면 설정만 저장하고 종료한다.
func save_and_quit() -> void:
	var ok := true
	if can_save():
		ok = _write_save()
	if not ok:
		toast("저장에 실패했어요")
		return
	Sound.save_now()
	get_tree().paused = false
	busy = true
	await overlay.fade_in("저장 완료", "게임을 종료합니다")
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()


# ---------------------------------------------------------------- 저장 / 불러오기

func can_save() -> bool:
	return not s.is_empty() and screen in ["game", "settle", "home"] and not busy


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	if not can_save():
		return false
	var ok := _write_save()
	toast("저장했어요" if ok else "저장에 실패했어요")
	return ok


func _write_save() -> bool:
	s.screen = screen
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(s, "\t"))
	return true


func load_game() -> bool:
	if not has_save():
		toast("저장된 게임이 없어요")
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if not (d is Dictionary):
		toast("저장 파일을 읽을 수 없어요")
		return false
	s = new_state()
	s.merge(d, true)
	if int(d.get("v", 1)) < SAVE_VERSION:
		_migrate()
	_normalize()
	var target: String = s.get("screen", "game")
	if not SCENES.has(target):
		target = "game"
	await change_scene(target, "%d일차" % int(s.day), "이어하기 · %s" % D.fmt_time(float(s.minute)))
	return true


## 이전 버전 저장 파일(v1 · v2): 능력치·날짜만 살리고 하루 상태는 그날 아침부터 다시 시작한다.
func _migrate() -> void:
	var t: Dictionary = day_reset()
	var today: Dictionary = t.today
	for k in s.get("today", {}):
		today[k] = s.today[k]
	s.merge(t, true)
	s.today = today
	s.v = SAVE_VERSION
	# v0.3 이전에는 르방이 '있다/없다'뿐이었다: 종류와 상태를 기본값으로 채운다
	if s.flags.get("levain", false) and s.get("levain") == null:
		s.levain = {"type": "makgeolli", "v": 50.0}
	if s.screen == "game":
		s.story = {"key": "morning%d" % int(s.day), "idx": 0, "ret": null}


## JSON 은 숫자를 모두 실수로 읽으므로 정수여야 하는 값들을 되돌린다.
func _normalize() -> void:
	for k in ["day", "phase_idx", "speed", "cid", "last_profile", "money", "total", "deliv_left"]:
		s[k] = int(s[k])
	for k in s.today:
		s.today[k] = int(s.today[k])
	for c in s.customers:
		c.p = int(c.p)
		c.wrong = int(c.get("wrong", 0))
	# 알 수 없는 빵(이전 버전)은 진열대에서 뺀다
	s.shelf = s.shelf.filter(func(b) -> bool: return b is Dictionary and D.BREADS.has(b.get("type", "")))
	# 칸 수가 바뀐 이전 저장 파일: 모자라면 빈칸 추가, 넘치면 잘라냄
	var sizes := {"proofer": D.PROOF_SLOTS, "shaper": D.SHAPE_SLOTS, "oven": D.OVEN_SLOTS, "rack": D.RACK_SLOTS}
	for key in sizes:
		s[key].resize(int(sizes[key]))
	for key in ["proofer", "shaper", "oven", "rack"]:
		for i in s[key].size():
			var it = s[key][i]
			if it is Dictionary and not D.BREADS.has(it.get("type", "")):
				s[key][i] = null
	var st = s.story
	while st is Dictionary:
		st.idx = int(st.idx)
		st = st.get("ret")


# ---------------------------------------------------------------- 화면 전환

func change_scene(target: String, title: String = "", sub: String = "") -> void:
	overlay.clear_announce()
	busy = true
	await overlay.fade_in(title, sub)
	screen = target
	if not s.is_empty() and target != "title":
		s.screen = target
	get_tree().change_scene_to_file(SCENES[target])
	await get_tree().process_frame
	if title != "":
		await get_tree().create_timer(0.7).timeout
	await overlay.fade_out()
	busy = false


## 같은 씬 안에서 페이드 + 큰 글자 안내. mid 는 화면이 가려진 동안 실행된다.
func transition(title: String, sub: String, mid: Callable) -> void:
	busy = true
	await overlay.fade_in(title, sub)
	if mid.is_valid():
		mid.call()
	await get_tree().create_timer(0.7).timeout
	await overlay.fade_out()
	busy = false


func toast(msg: String) -> void:
	overlay.toast(msg)


func announce(title: String, sub: String = "", kind: String = "info") -> void:
	overlay.announce(title, sub, kind)
	Sound.sfx("bell" if kind == "time" else ("bad" if kind == "warn" else "ding"))


func ask(msg: String, on_yes: Callable) -> void:
	overlay.ask(msg, on_yes)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("%s 을 열 수 없습니다" % path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


# ---------------------------------------------------------------- 손님 · 직원 대사

func _talk_of(p: int) -> Dictionary:
	var arr: Array = talk.get("customers", [])
	return arr[p] if p >= 0 and p < arr.size() else {}


## 손님 p 가 카운터에서 건네는 말. 날짜(1~2 / 3~4 / 5~7일차)에 맞는 대사 중 이번 게임에서 아직 안 한 말을 고른다.
## 반죽 손상이 높으면 몸이 변한 걸 알아채는 대사(hi)가 섞여 나온다.
func customer_line(p: int) -> String:
	var t := _talk_of(p)
	if t.is_empty():
		return "안녕하세요."
	if not s.has("said"):
		s.said = {}
	var key := str(p)
	var used: Array = s.said.get(key, [])
	var day := int(s.get("day", 1))
	var stage := "1" if day <= 2 else ("3" if day <= 4 else "5")
	var order: Array = []
	if float(s.get("damage", 0.0)) >= 40.0 and randf() < 0.4:
		order.append("hi")
	order.append(stage)
	for k in ["5", "3", "1"]:   # 오늘 몫을 다 했으면 지난 날짜 중 안 한 말
		if k != stage and int(k) < int(stage):
			order.append(k)
	if float(s.get("damage", 0.0)) >= 40.0:
		order.append("hi")
	for k in order:
		var fresh: Array = t.get(k, []).filter(func(l) -> bool: return not used.has(l))
		if not fresh.is_empty():
			var line: String = fresh.pick_random()
			used.append(line)
			s.said[key] = used
			return line
	# 정말 다 했으면 오늘 몫에서 다시 (직전 말은 피함)
	return _pick_avoid(t.get(stage, ["안녕하세요."]), "line%d" % p)


## 손님 반응: kind = thanks(계산) / great(완벽) / meh(별로) / sad(떠남). 같은 손님의 직전 말은 피한다.
func customer_react(p: int, kind: String, fallback: Array) -> String:
	var t := _talk_of(p)
	var pool: Array = t.get(kind, fallback)
	return _pick_avoid(pool if not pool.is_empty() else fallback, "%s%d" % [kind, p])


## 주방에서 사장·크루를 탭했을 때: 그날의 대사를 차례로 (다 하면 처음부터)
func staff_line(who: String) -> String:
	var days: Dictionary = talk.get("staff", {}).get(who, {})
	var pool: Array = days.get(str(int(s.get("day", 1))), days.get("1", ["…"]))
	if not s.has("staff_i"):
		s.staff_i = {}
	var k := "%s%d" % [who, int(s.get("day", 1))]
	var i := int(s.staff_i.get(k, 0))
	s.staff_i[k] = i + 1
	return str(pool[i % pool.size()])


func _pick_avoid(pool: Array, key: String) -> String:
	if not s.has("last_say"):
		s.last_say = {}
	var last = s.last_say.get(key, "")
	var cand := pool.filter(func(l) -> bool: return l != last)
	var line: String = (cand if not cand.is_empty() else pool).pick_random()
	s.last_say[key] = line
	return line


func _load_stories() -> void:
	var f := FileAccess.open(STORY_PATH, FileAccess.READ)
	if f == null:
		push_error("story.json 을 열 수 없습니다")
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		stories = d


# ---------------------------------------------------------------- 입력

func _setup_input() -> void:
	_add_action("interact", [KEY_SPACE, KEY_ENTER, KEY_E])


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
