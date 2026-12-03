extends Control
## 7일차 밤 엔딩.
## - 7일차에 '르방을 들고 나간다'를 고르면: 별점 평균 4.1↑ · 소지금 70만 원↑ · 르방 상태 70↑ 을 모두 채우면 '나만의 빵',
##   하나라도 못 채우면 그 사람의 7일에서 가장 두드러진 특징을 닮은 빵으로 변신한다 (TRAITS).
## - '명부에 이름을 올린다'를 고르면: 그 순간의 체력·반죽 손상·기분에 따라 식빵 5종 중 하나가 된다.
## 엔딩 문장은 어떤 조건이 모자랐는지 직접 말하지 않고, 변신한 빵의 의미로만 이야기한다.

const D = preload("res://scripts/systems/game_data.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")

const OWN := {"title": "엔딩 · 나만의 빵",
	"text": "문이 잠기기 직전, 르방 병을 품에 안고 새벽 거리로 나섰다.\n몇 달 뒤, 골목 끝 작은 가게에 불이 켜진다. 손님들이 건네준 별 같은 말들, 한 푼 두 푼 모은 돈, 그리고 매일 밥을 먹여 키운 발효종.\n그 셋으로 구운 첫 빵은, 누구의 것도 아닌 나만의 빵이었다."}

## 르방을 들고 나갔지만 다 갖추지 못했을 때 변신하는 빵
const TRANSFORM := {
	"wholewheat": {"title": "엔딩 · 통밀빵",
		"text": "문턱까지는 왔다. 손잡이에 손끝이 닿았는데, 딱 한 줌이 모자랐다.\n덜 빻인 통밀처럼 다 갈리지 못한 꿈의 알갱이들이 몸 곳곳에 박힌 채, 반죽이는 묵직한 통밀빵이 되었다.\n단단하고, 씹을수록 조금은 아쉬운 맛."},
	"soboro": {"title": "엔딩 · 소보루빵",
		"text": "너무 많이 내어 주었다. 손끝부터 어깨까지, 매일 조금씩 떼어 준 반죽은 끝내 다시 붙지 않았다.\n울퉁불퉁 부서진 겉면을 소보로처럼 두른 채, 반죽이는 진열대 한쪽에서 바스러지지 않으려 애쓰는 소보루빵이 되었다."},
	"croquette": {"title": "엔딩 · 고로케",
		"text": "뜨거운 기름 속을 몇 번이나 오갔을까. 쉬지 않고 달려온 몸은 겉만 바삭하게 버틸 뿐, 속은 이미 흐물흐물 지쳐 있었다.\n마지막 숨까지 다 튀겨 낸 반죽이는, 노릇하게 지친 고로케가 되어 쟁반 위에 조용히 몸을 뉘었다."},
	"baguette": {"title": "엔딩 · 바게트",
		"text": "마지막으로 웃은 게 언제였는지 기억나지 않는다. 마음은 오븐 속에서 너무 오래 구워져 겉부터 단단하게 굳어 버렸다.\n누가 두드려도 열리지 않는 껍질 속에서, 반죽이는 길고 딱딱한 바게트가 되어 말없이 서 있었다."},
	"sausage": {"title": "엔딩 · 소시지빵",
		"text": "지갑은 두둑했다. 하지만 손님들의 얼굴도, 주머니 속 작은 병의 숨소리도 어느새 희미해졌다.\n돈이라는 속재료만 꽉 쥔 채 몸을 말아 버린 반죽이는, 속은 꽉 찼지만 어딘가 허전한 소시지빵이 되었다."},
	"redbean": {"title": "엔딩 · 단팥빵",
		"text": "손님들은 반죽이를 사랑했다. 오늘도 맛있었다고, 내일 또 오겠다고.\n그 달콤한 말들을 가슴 한가운데 팥소처럼 꼭꼭 눌러 담았지만, 그것만으로는 문밖의 내일을 살 수 없었다.\n반죽이는 속만 달콤한 단팥빵이 되어 오늘도 누군가를 기다린다."},
	"ciabatta": {"title": "엔딩 · 치아바타",
		"text": "르방만은 끝까지 지켰다. 매일 밥을 주고 숨을 불어 넣은 병 속 반죽은 그 어느 때보다 살아 있었다.\n하지만 정작 자신의 몸에는 숭숭 구멍이 뚫려 있었다. 공기만 가득 품은 채, 반죽이는 속이 텅 빈 치아바타가 되었다."},
	"cream": {"title": "엔딩 · 크림빵",
		"text": "힘든 날에도 반죽이는 웃었다. 그 부드러운 마음은 끝까지 뭉개지지 않았지만, 웃음만으로 문을 열 수는 없었다.\n반달처럼 접힌 몸 안에 하얀 크림 같은 미소를 품고, 반죽이는 말랑한 크림빵이 되었다."},
	"choco": {"title": "엔딩 · 초코소라빵",
		"text": "기운은 아직 남아 있었다. 어디로든 갈 수 있을 것 같았는데, 어디로 가야 할지 몰랐다.\n같은 자리를 빙글빙글 돌던 발걸음은 소라 껍데기처럼 말려 들어갔고, 그 끝에 달콤한 초코 한 방울을 숨긴 채 반죽이는 초코소라빵이 되었다."},
	"sandwich": {"title": "엔딩 · 샌드위치",
		"text": "사장님의 웃음과 크루의 경고 사이, 명부와 르방 사이. 어느 쪽으로도 기울지 못한 채 반죽이는 그 틈에 끼어 버렸다.\n이것저것 조금씩 끼워 넣은 채, 반죽이는 납작한 샌드위치가 되어 포장지 속에 잠들었다."},
}

## 명부에 이름을 올렸을 때: 그 순간의 몸과 마음에 따라 식빵 5종
const LOAVES := {
	"blackrice": {"name": "흑미식빵", "title": "엔딩 · 명부의 마지막 줄 — 흑미식빵", "color": Color(0.30, 0.22, 0.30),
		"text": "펜을 든 손은 이미 반죽이었다. 이름을 다 적기도 전에, 까맣게 스며든 발효종이 몸 구석구석을 물들였다.\n다음 날 아침, 진열대 맨 윗단에 처음 보는 흑미식빵이 놓였다. 깊고 어두운 빛깔, 그리고 아주 진한 냄새."},
	"mugwort": {"name": "쑥식빵", "title": "엔딩 · 명부의 마지막 줄 — 쑥식빵", "color": Color(0.52, 0.66, 0.36),
		"text": "이름을 적으며 반죽이는 조금 안도했다. 이제 그만 쉬어도 된다고.\n시들 대로 시든 몸은 쌉싸름한 쑥 향을 풍기며 틀 속에 차분히 가라앉았다. 다음 날 아침, 진열대에는 초록빛 쑥식빵이 조용히 놓여 있었다."},
	"milk": {"name": "우유식빵", "title": "엔딩 · 명부의 마지막 줄 — 우유식빵", "color": Color(0.98, 0.95, 0.88),
		"text": "후회는 없었다. 반죽이는 웃으며 마지막 줄에 이름을 적었다. 정말로 이곳이 좋았으니까.\n뽀얗고 보드라운 결이 한 겹 한 겹 겹쳐지고, 다음 날 아침 진열대에는 세상에서 가장 부드러운 우유식빵이 놓였다. 사장님은 그 빵을 오래오래 쓰다듬었다."},
	"chestnut": {"name": "밤식빵", "title": "엔딩 · 명부의 마지막 줄 — 밤식빵", "color": Color(0.88, 0.66, 0.38),
		"text": "아직 힘이 남아 있었다. 그래서 더 단단하게 붙잡혔다.\n끝까지 버티던 마음은 단단한 밤알이 되어 반죽 곳곳에 박혔고, 다음 날 아침 진열대에는 묵직한 밤식빵이 놓였다. 씹을 때마다 누군가의 고집 같은 단맛이 났다."},
	"pumpkin": {"name": "단호박식빵", "title": "엔딩 · 명부의 마지막 줄 — 단호박식빵", "color": Color(0.98, 0.72, 0.25),
		"text": "적당히 지치고, 적당히 웃고, 적당히 내어 주었다. 이름을 적는 순간 몸이 노랗게 익어 갔다.\n다음 날 아침, 진열대에는 늦가을 햇살 같은 단호박식빵이 놓였다. 사장님이 새 공고를 붙인다. 「성실한 제빵사 구함」."},
}

var _t := 0.0
var _dark := true
var _kind := ""      # "own" / "bread" / "loaf"
var _key := ""


static func _mean(arr: Array, fallback: float) -> float:
	if arr.is_empty():
		return fallback
	var sum := 0.0
	for v in arr:
		sum += float(v)
	return sum / arr.size()


static func avg_damage(S: Dictionary) -> float:
	return _mean(S.get("peaks", []), float(S.get("damage", 0.0)))


static func avg_mood(S: Dictionary) -> float:
	return _mean(S.get("moods", []), float(S.get("mood", 60.0)))


static func avg_stars(S: Dictionary) -> float:
	return _mean(S.get("stars", []), 3.0)


static func levain_v(S: Dictionary) -> float:
	return 0.0 if S.get("levain") == null else float(S.levain.v)


## 7일차 퇴근할 때의 체력
static func last_stamina(S: Dictionary) -> float:
	return float(S.get("last_stamina", S.get("stamina", 50.0)))


## 변신하는 빵: 그 사람의 7일에서 가장 두드러진 특징 하나로 정한다 (예전처럼 순서대로 확인하면 앞 조건만 계속 걸려서
## 한 빵으로 쏠렸다). 특징 점수 = (값 - lo) / (hi - lo), 1 에서 멈춤. 가장 큰 점수의 빵, 모두 SANDWICH_MIN 미만이면 샌드위치.
## lo · hi 는 tests/balance_sim.gd 로 가상 플레이어 70명을 돌려, 엔딩 11종이 비슷하게(각 6~13%) 나오도록 맞춘 값.
const TRAITS := {
	"soboro": {"lo": 74.0, "hi": 86.0},      # 반죽 손상 7일 평균 ↑ (너무 많이 내어 줌)
	"croquette": {"lo": -35.0, "hi": -29.0}, # 7일차 퇴근 체력 ↓ (쉬지 않고 달림)
	"choco": {"lo": 59.0, "hi": 70.0},       # 7일차 퇴근 체력 ↑ (기운은 남았는데 갈 곳을 모름)
	"baguette": {"lo": -74.0, "hi": -65.0},  # 기분 7일 평균 ↓ (마음이 굳음)
	"cream": {"lo": 81.0, "hi": 86.0},       # 기분 7일 평균 ↑ (끝까지 웃음)
	"sausage": {"lo": 0.62, "hi": 1.0},      # 소지금 / 목표 금액 (돈만 꽉 쥠)
	"redbean": {"lo": 3.9, "hi": 4.1},       # 별점 평균 (손님의 사랑만 품음)
	"ciabatta": {"lo": 90.0, "hi": 98.0},    # 르방 상태 (르방만 지킴)
}
const SANDWICH_MIN := 0.4
## 통밀빵: 세 조건 중 둘을 채우고, 나머지 하나도 거의 닿았을 때 ("딱 한 줌이 모자랐다")
const NEAR_STARS := 0.15
const NEAR_MONEY := 0.85
const NEAR_LEVAIN := 15.0


static func trait_value(S: Dictionary, key: String) -> float:
	match key:
		"soboro":
			return avg_damage(S)
		"croquette":
			return -last_stamina(S)
		"choco":
			return last_stamina(S)
		"baguette":
			return -avg_mood(S)
		"cream":
			return avg_mood(S)
		"sausage":
			return float(S.get("money", 0)) / D.ENDING_MONEY
		"redbean":
			return avg_stars(S)
		"ciabatta":
			return levain_v(S)
	return 0.0


## 특징별 점수 (디버그·테스트용으로도 씀)
static func trait_scores(S: Dictionary) -> Dictionary:
	var out := {}
	for k in TRAITS:
		var t: Dictionary = TRAITS[k]
		out[k] = minf(1.0, (trait_value(S, k) - float(t.lo)) / (float(t.hi) - float(t.lo)))
	return out


## [종류, 키]: ["own", ""] / ["bread", 빵 종류] / ["loaf", 식빵 종류]
static func pick_ending(S: Dictionary) -> Array:
	var f: Dictionary = S.get("flags", {})
	if f.get("stay", false):
		var snap = S.get("stay_snap")
		if snap == null:
			snap = {"st": S.get("stamina", 50.0), "dmg": S.get("damage", 30.0), "mood": S.get("mood", 50.0)}
		return ["loaf", pick_loaf(snap)]
	var stars := avg_stars(S)
	var money := int(S.get("money", 0))
	var lev := levain_v(S)
	var stars_ok := stars >= D.ENDING_STARS
	var money_ok := money >= D.ENDING_MONEY
	var lev_ok := lev >= D.LEVAIN_ENDING
	var met := int(stars_ok) + int(money_ok) + int(lev_ok)
	if met == 3:
		return ["own", ""]
	if met == 2:
		var near := false
		if not stars_ok:
			near = stars >= D.ENDING_STARS - NEAR_STARS
		elif not money_ok:
			near = money >= D.ENDING_MONEY * NEAR_MONEY
		else:
			near = lev >= D.LEVAIN_ENDING - NEAR_LEVAIN
		if near:
			return ["bread", "wholewheat"]
	var best := "sandwich"
	var best_v := SANDWICH_MIN
	var sc := trait_scores(S)
	for k in sc:
		if float(sc[k]) > best_v:
			best_v = float(sc[k])
			best = k
	return ["bread", best]


static func pick_loaf(snap: Dictionary) -> String:
	var st := float(snap.get("st", 50.0))
	var dmg := float(snap.get("dmg", 30.0))
	var mood := float(snap.get("mood", 50.0))
	if dmg >= 70.0:
		return "blackrice"
	if st <= 30.0:
		return "mugwort"
	if mood >= 60.0 and dmg < 40.0:
		return "milk"
	if st >= 60.0:
		return "chestnut"
	return "pumpkin"


func _ready() -> void:
	var S: Dictionary = GameState.s
	Sound.bgm("ending")
	var e := pick_ending(S)
	_kind = e[0]
	_key = e[1]
	var title := ""
	var text := ""
	match _kind:
		"own":
			title = OWN.title
			text = OWN.text
			_dark = false
		"bread":
			title = TRANSFORM[_key].title
			text = TRANSFORM[_key].text
		"loaf":
			title = LOAVES[_key].title
			text = LOAVES[_key].text
	S.flags["ending_%s_%s" % [_kind, _key]] = true
	if Art.sprite("bg", "ending_bg_light") != null:
		_dark = _kind == "loaf"   # 그림 배경: 명부(식빵) 엔딩은 어두운 방, 나머지는 새벽 골목

	if _kind == "own":
		var hero := BreadCharacter.new()
		hero.kind = "banjuk"
		hero.damage = avg_damage(S)
		hero.position = Vector2(300, 86)
		hero.scale = Vector2(2.2, 2.2)
		add_child(hero)

	var box := VBoxContainer.new()
	box.position = Vector2(50, 96)
	box.size = Vector2(540, 250)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var fg := Color(0.95, 0.92, 1.0) if _dark else Color(0.30, 0.20, 0.12)
	_line(box, title, 20, fg)
	_line(box, text, 11, fg)
	if _kind == "own" and S.flags.get("promise", false):
		_line(box, "옆에는 오른쪽 끝마디가 바랜 크루아상 하나가, 3년 만에 새벽 공기를 마시고 있었다.", 10, Color(fg, 0.85))
	var lv := "르방 없음" if S.get("levain") == null else "%s %s" % [D.LEVAINS[S.levain.type].name, D.levain_grade(levain_v(S))]
	_line(box, "7일의 기록 · 별점 ★%.1f · 소지금 %s · %s" % [avg_stars(S), D.fmt_money(float(S.money)), lv], 9, Color(fg, 0.6))
	_line(box, "다른 선택, 다른 7일을 보내면 다른 결말을 볼 수 있어요", 8, Color(fg, 0.5))
	var btn := UIUtil.button("타이틀로", 13)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func() -> void:
		if not GameState.busy:
			GameState.quit_to_title())
	box.add_child(btn)
	btn.grab_focus()


func _line(box: VBoxContainer, text: String, size: int, color: Color) -> void:
	var l := UIUtil.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	box.add_child(l)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if Art.draw_bg(self, "ending_bg_dark" if _dark else "ending_bg_light"):
		# 글자가 잘 읽히도록 글 상자 뒤를 은은하게 가린다
		var scrim := Color(0.06, 0.04, 0.08, 0.62) if _dark else Color(1.0, 0.96, 0.90, 0.78)
		UIUtil.rounded(self, Rect2(36, 90, 568, 262), scrim, Color(0, 0, 0, 0), 12)
		UIUtil.ellipse(self, Vector2(320, 56), Vector2(90, 52), Color(1.0, 0.9, 0.7, 0.22 + 0.06 * sin(_t)) if not _dark else Color(0.75, 0.6, 1.0, 0.18 + 0.05 * sin(_t)))
	elif _dark:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.07, 0.05, 0.09))
		UIUtil.ellipse(self, Vector2(320, 120), Vector2(300, 200), Color(0.23, 0.17, 0.31, 0.8 + 0.1 * sin(_t)))
	else:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.98, 0.90, 0.78))
		UIUtil.ellipse(self, Vector2(320, 120), Vector2(300, 200), Color(1.0, 0.82, 0.58, 0.7 + 0.1 * sin(_t)))
	var c := Vector2(320, 56 + sin(_t * 1.5) * 2.0)
	match _kind:
		"own":
			# 작은 가게 간판과 르방 병
			UIUtil.rounded(self, Rect2(372, 30, 92, 26), Color(0.55, 0.35, 0.18), Color(0.35, 0.2, 0.1), 4, 2)
			UIUtil.text(self, "나만의 빵집", Vector2(372, 48), 11, Color(1.0, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 92)
			if GameState.s.get("levain") != null:
				var jar := Rect2(224, 50, 22, 32)
				UIUtil.rounded(self, jar, Color(0.85, 0.92, 0.95, 0.8), Color(0.5, 0.6, 0.65), 4, 1)
				draw_rect(Rect2(jar.position.x + 3, jar.end.y - 26, jar.size.x - 6, 23), D.LEVAINS[GameState.s.levain.type].color)
		"bread":
			UIUtil.ellipse(self, c + Vector2(0, 30), Vector2(80, 8), Color(0, 0, 0, 0.3))
			Art.bread(self, _key, c, 5.0)
			_face(c + Vector2(0, -2))
		"loaf":
			UIUtil.ellipse(self, c + Vector2(0, 32), Vector2(70, 8), Color(0, 0, 0, 0.3))
			Art.loaf(self, _key, LOAVES[_key].color, c)
			_face(c + (Vector2(-14, 8) if Art.sprite("loaf", "loaf_" + _key) != null else Vector2(0, 4)))


## 빵이 된 반죽이의 얼굴 (작은 눈과 입)
func _face(c: Vector2) -> void:
	var ink := Color(0.22, 0.13, 0.08)
	if fmod(_t, 3.5) < 0.12:
		draw_line(c + Vector2(-12, 0), c + Vector2(-6, 0), ink, 2.0)
		draw_line(c + Vector2(6, 0), c + Vector2(12, 0), ink, 2.0)
	else:
		draw_circle(c + Vector2(-9, 0), 2.6, ink)
		draw_circle(c + Vector2(9, 0), 2.6, ink)
	draw_arc(c + Vector2(0, 5), 4.0, 0.2, PI - 0.2, 8, ink, 1.6)
	UIUtil.ellipse(self, c + Vector2(-15, 5), Vector2(3.5, 2), Color(1.0, 0.55, 0.5, 0.5))
	UIUtil.ellipse(self, c + Vector2(15, 5), Vector2(3.5, 2), Color(1.0, 0.55, 0.5, 0.5))
