extends Control
## 픽셀 아트 주방 장면: 2px 스냅과 공용 픽셀 도형 렌더러를 사용한다.
## 주방 화면: 반죽대 → 발효실(1차·2차) → 성형대 → 오븐 → 식힘대, 사장과 크루.
## 그리기와 클릭(탭) 판정만 담당하고, 실제 처리는 game.gd 가 hit 신호를 받아서 한다.

signal hit(what: String, idx: int)

const D = preload("res://scripts/systems/game_data.gd")
const P = preload("res://scripts/game/process.gd")
const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")

const KNEAD := Rect2(8, 196, 100, 92)
const PROOF := Rect2(114, 76, 108, 212)
const SHAPE := Rect2(228, 172, 104, 116)
const OVEN := Rect2(338, 76, 132, 212)
const RACK := Rect2(478, 128, 154, 160)
const BOSS_FEET := Vector2(280, 170)
const CREW_FEET := Vector2(594, 124)
const INK := Color(0.2, 0.15, 0.1)

var S: Dictionary
var say_who := ""
var say_text := ""
var say_t := 0.0
var _t := 0.0
var _boss: BreadCharacter
var _crew: BreadCharacter


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_boss = BreadCharacter.new()
	_boss.kind = "boss"
	_boss.position = BOSS_FEET
	add_child(_boss)
	_crew = BreadCharacter.new()
	_crew.kind = "crew"
	_crew.position = CREW_FEET
	_crew.scale = Vector2(1.3, 1.3)
	add_child(_crew)


## 설비 그림(시험판): assets/sprites/station/<이름>.png 이 있으면 도형 대신 그리고, 칸 위치도 그림에 맞춘다
static func st_tex(n: String) -> Texture2D:
	return Art.sprite("station", n)


static func proof_slot(i: int) -> Rect2:
	if st_tex("st_proof") != null:   # 유리장 선반 4칸
		return Rect2(PROOF.position.x + 14, PROOF.position.y + [29, 66, 104, 143][i], 80, 36)
	return Rect2(PROOF.position.x + 6, PROOF.position.y + 14 + i * 49, PROOF.size.x - 12, 46)


static func shape_slot(i: int) -> Rect2:
	if st_tex("st_shape") != null:   # 작업대 위 반죽판 2장
		return Rect2(SHAPE.position.x + 7 + i * 46, SHAPE.position.y + 6, 42, 58)
	return Rect2(SHAPE.position.x + 4 + i * 49, SHAPE.position.y + 4, 47, 72)


static func oven_slot(i: int) -> Rect2:
	if st_tex("st_oven") != null:   # 3단 오븐의 내부
		return Rect2(OVEN.position.x + 16, OVEN.position.y + [22, 83, 142][i], 84, 46)
	return Rect2(OVEN.position.x + 8, OVEN.position.y + 14 + i * 65, OVEN.size.x - 16, 61)


static func rack_slot(i: int) -> Rect2:
	if st_tex("st_rack") != null:   # 와이어 선반 2단 × 2칸 (빵이 아래 선반 위에 놓이게)
		return Rect2(RACK.position.x + 6 + (i % 2) * 72, RACK.position.y + 4 + int(i / 2) * 60, 70, 66)
	return Rect2(RACK.position.x + 6 + (i % 2) * 72, RACK.position.y + 8 + int(i / 2) * 74, 70, 70)


func say(who: String, text: String) -> void:
	say_who = who
	say_text = text
	say_t = 2.6


func _process(delta: float) -> void:
	_t += delta
	if say_t > 0.0:
		say_t -= delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = event.position
	if KNEAD.has_point(p):
		hit.emit("knead", 0)
		return
	for i in D.PROOF_SLOTS:
		if proof_slot(i).has_point(p):
			hit.emit("proof", i)
			return
	for i in D.SHAPE_SLOTS:
		if shape_slot(i).has_point(p):
			hit.emit("shape", i)
			return
	for i in D.OVEN_SLOTS:
		if oven_slot(i).has_point(p):
			hit.emit("oven", i)
			return
	for i in D.RACK_SLOTS:
		if rack_slot(i).has_point(p):
			hit.emit("rack", i)
			return
	if Rect2(BOSS_FEET + Vector2(-24, -76), Vector2(48, 76)).has_point(p):
		hit.emit("staff", 0)
	elif Rect2(CREW_FEET + Vector2(-26, -36), Vector2(52, 38)).has_point(p):
		hit.emit("staff", 1)


## 보유 빵 현황: 진열대에 있는 빵 수 + 만들고 있는 빵 수 (반죽 판 × 1판 개수)
func stock_counts() -> Dictionary:
	var out := {}
	for t in D.BREAD_ORDER:
		out[t] = [0, 0]
	for b in S.shelf:
		out[b.type][0] += 1
	for arr in [S.proofer, S.shaper, S.oven, S.rack]:
		for it in arr:
			if it != null:
				out[it.type][1] += D.batch_of(it.type)
	return out


func _draw_stock() -> void:
	var types := D.unlocked_breads(int(S.day))
	var counts := stock_counts()
	var r := Rect2(4, 35, 632, 24)
	UIUtil.rounded(self, r, Color(0.16, 0.10, 0.06, 0.82), Color(0, 0, 0, 0), 6)
	UIUtil.text(self, "보유 빵", r.position + Vector2(6, 15), 9, Color(1.0, 0.85, 0.55))
	var w := (r.size.x - 46) / maxf(1.0, types.size())
	for i in types.size():
		var t: String = types[i]
		var x := r.position.x + 46 + i * w
		var c: Array = counts[t]
		var empty: bool = int(c[0]) == 0
		Art.bread(self, t, Vector2(x + 10, r.position.y + 12), 0.6, Color(0, 0, 0, 0), 0.5 if empty and int(c[1]) == 0 else 1.0)
		var col := Color(1.0, 0.45, 0.4) if empty else Color(1.0, 0.97, 0.92)
		UIUtil.text(self, "x%d" % int(c[0]), Vector2(x + 20, r.position.y + 11), 9, col)
		if int(c[1]) > 0:
			UIUtil.text(self, "+%d" % int(c[1]), Vector2(x + 20, r.position.y + 21), 7, Color(0.6, 0.9, 0.6))


func _draw() -> void:
	if S.is_empty():
		return
	var ph: Dictionary = D.PHASES[int(S.phase_idx)]
	var can_knead: bool = str(ph.id).begins_with("bake") and not S.time_up
	# 벽 / 타일 / 바닥 (배경 그림이 있으면 그림으로)
	var has_bg := Art.draw_bg(self, "bg_kitchen")
	if not has_bg:
		draw_rect(Rect2(0, 0, 640, 232), Color(0.87, 0.91, 0.89))
		for x in range(0, 640, 24):
			draw_line(Vector2(x, 32), Vector2(x, 232), Color(1, 1, 1, 0.7), 1.0)
		for y in range(32, 232, 24):
			draw_line(Vector2(0, y), Vector2(640, y), Color(1, 1, 1, 0.7), 1.0)
		draw_rect(Rect2(0, 232, 640, 128), Color(0.55, 0.48, 0.40))
		draw_rect(Rect2(0, 232, 640, 3), Color(0.45, 0.38, 0.31))
		draw_colored_polygon(PackedVector2Array([Vector2(354, 34), Vector2(454, 34), Vector2(474, 66), Vector2(334, 66)]), Color(0.66, 0.70, 0.71))

	# 벽 선반: 발효종(르방) 병 (배경 그림에는 선반이 그려져 있다)
	if not has_bg:
		draw_rect(Rect2(10, 150, 96, 4), Color(0.55, 0.40, 0.25))
	if S.get("levain") != null:
		var lvd: Dictionary = D.LEVAINS[S.levain.type]
		var v := float(S.levain.v)
		var jar := Rect2(44, 112, 26, 36)
		var ltex: Texture2D = Art.sprite("levain", S.levain.type)
		if ltex != null:   # 르방 병 그림 (시험판)
			Art.draw_sprite_feet(self, ltex, Vector2(88, 106) if has_bg else Vector2(57, 150), 34.0 if has_bg else 40.0)
		else:
			UIUtil.begin_smooth()   # 르방 병은 픽셀화하지 않고 부드럽게
			UIUtil.rounded(self, jar, Color(0.85, 0.92, 0.95, 0.75), Color(0.5, 0.6, 0.65), 4, 1)
			var lv := (0.2 + 0.7 * v / 100.0) + 0.04 * sin(_t * 1.5)
			draw_rect(Rect2(jar.position.x + 3, jar.end.y - 3 - 30 * lv, jar.size.x - 6, 30 * lv), lvd.color)
			for k in 3:
				draw_circle(Vector2(jar.position.x + 8 + k * 5, jar.end.y - 8 - k * 4), 1.2, Color(1, 1, 1, 0.8 if v >= 50.0 else 0.3))
			draw_rect(Rect2(jar.position.x - 1, jar.position.y - 3, jar.size.x + 2, 4), Color(0.6, 0.45, 0.3))
			UIUtil.end_smooth()
		UIUtil.tag(self, "%s %s" % [str(lvd.name).replace(" 르방", ""), D.levain_grade(v)], Vector2(57, 104), 8)

	# 반죽대
	if st_tex("st_knead") != null:
		draw_texture_rect(st_tex("st_knead"), KNEAD, false)
	else:
		draw_rect(Rect2(KNEAD.position + Vector2(0, 34), Vector2(KNEAD.size.x, KNEAD.size.y - 34)), Color(0.66, 0.48, 0.29))
		draw_rect(Rect2(KNEAD.position, Vector2(KNEAD.size.x, 36)), Color(0.91, 0.78, 0.60))
		draw_rect(Rect2(KNEAD.position + Vector2(0, KNEAD.size.y - 4), Vector2(KNEAD.size.x, 4)), Color(0.44, 0.30, 0.17))
		UIUtil.ellipse(self, KNEAD.position + Vector2(50, 18), Vector2(40, 10), Color(1, 1, 1, 0.45))
		UIUtil.ellipse(self, KNEAD.position + Vector2(50, 16), Vector2(20, 12), Color(0.97, 0.91, 0.81))
	if can_knead:
		draw_rect(KNEAD.grow(2), Color(1.0, 0.85, 0.4, 0.35 + 0.25 * sin(_t * 4.0)), false, 2.0)
	var khint := "탭해서 반죽" if can_knead else ("쉬는 시간" if ph.id == "break" else "지금은 반죽 불가")
	UIUtil.text(self, khint, KNEAD.position + Vector2(0, 76), 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, KNEAD.size.x)
	UIUtil.tag(self, "반죽대", KNEAD.position + Vector2(KNEAD.size.x / 2, 52))

	# 발효실
	var ptex := st_tex("st_proof")
	if ptex != null:
		draw_texture_rect(ptex, PROOF, false)
	else:
		UIUtil.rounded(self, PROOF, Color(0.74, 0.79, 0.81), Color(0.42, 0.48, 0.50), 6, 2)
	for i in D.PROOF_SLOTS:
		var r := proof_slot(i)
		if ptex == null:
			UIUtil.rounded(self, r, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.85), 5, 2)
		var it = S.proofer[i]
		if it == null:
			UIUtil.text(self, "비어 있음", r.position + Vector2(0, 22 if ptex != null else 27), 9, Color(0.3, 0.3, 0.3, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		var p: float = it.p
		var second: bool = it.stage == "proof2"
		var txt := "발효 중" if p < 0.55 else ("부푸는 중" if p < 0.75 else ("딱 좋아요!" if p < 1.0 else ("많이 부풂" if p < 1.25 else "과발효!")))
		var stage_name := "2차" if second else ("1차" if P.needs(it.type, "proof2") or P.needs(it.type, "shape") else "")
		if ptex != null:   # 유리장 칸이 낮아서 한 줄로
			Art.dough(self, it.type, r.position + Vector2(r.size.x / 2, 10), 0.85, p, second)
			UIUtil.gauge(self, Rect2(r.position + Vector2(6, 20), Vector2(r.size.x - 12, 4)), p, D.PROOF_MAX, D.PROOF_BAND)
			UIUtil.text(self, "%s %s · %s" % [D.BREADS[it.type].name, stage_name, txt], r.position + Vector2(0, 32), 7, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		Art.dough(self, it.type, r.position + Vector2(r.size.x / 2, 13), 1.0, p, second)
		UIUtil.gauge(self, Rect2(r.position + Vector2(6, 25), Vector2(r.size.x - 12, 4)), p, D.PROOF_MAX, D.PROOF_BAND)
		UIUtil.text(self, "%s %s" % [D.BREADS[it.type].name, stage_name], r.position + Vector2(0, 36), 7, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		UIUtil.text(self, txt, r.position + Vector2(0, 44), 7, Color(0.35, 0.3, 0.25), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	UIUtil.tag(self, "발효실", PROOF.position + Vector2(PROOF.size.x / 2, -2))

	# 성형대
	var tier2 := D.tier_unlocked(2, int(S.day))
	var stex := st_tex("st_shape")
	if stex != null:
		draw_texture_rect(stex, SHAPE, false)
	else:
		draw_rect(Rect2(SHAPE.position + Vector2(0, 74), Vector2(SHAPE.size.x, SHAPE.size.y - 74)), Color(0.62, 0.45, 0.28))
		draw_rect(Rect2(SHAPE.position + Vector2(0, 66), Vector2(SHAPE.size.x, 10)), Color(0.85, 0.72, 0.54))
	for i in D.SHAPE_SLOTS:
		var r := shape_slot(i)
		if stex == null:
			UIUtil.rounded(self, Rect2(r.position + Vector2(0, 40), Vector2(r.size.x, 30)), Color(0.93, 0.84, 0.68), Color(0.72, 0.58, 0.40), 4, 1)
		var it = S.shaper[i]
		if it == null:
			continue
		var shaped: bool = it.get("shaped", false)
		if not shaped:
			draw_rect(r.grow(1), Color(1.0, 0.85, 0.4, 0.35 + 0.25 * sin(_t * 4.0)), false, 2.0)
		Art.dough(self, it.type, r.position + Vector2(r.size.x / 2, 40 if stex != null else 52), 1.2, 1.0 if shaped else 0.9, shaped)
		UIUtil.rounded(self, Rect2(r.position + Vector2(1, 2), Vector2(r.size.x - 2, 24)), Color(1, 1, 1, 0.85), Color(0, 0, 0, 0), 3)
		UIUtil.text(self, D.BREADS[it.type].name, r.position + Vector2(0, 12), 7, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if not shaped:
			UIUtil.text(self, "탭해서 성형", r.position + Vector2(0, 22), 7, Color(0.55, 0.3, 0.1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not tier2:
		UIUtil.text(self, "3일차부터 사용", SHAPE.position + Vector2(0, 110), 8, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, SHAPE.size.x)
	UIUtil.tag(self, "성형대", SHAPE.position + Vector2(SHAPE.size.x / 2, 88))   # 아래 안내 문구와 겹치지 않게

	# 오븐
	var otex := st_tex("st_oven")
	if otex != null:
		draw_texture_rect(otex, OVEN, false)
	else:
		UIUtil.rounded(self, OVEN, Color(0.30, 0.27, 0.25), Color(0.16, 0.13, 0.12), 6, 2)
	for i in D.OVEN_SLOTS:
		var r := oven_slot(i)
		var it = S.oven[i]
		if otex == null:
			UIUtil.rounded(self, r, Color(0.18, 0.14, 0.12), Color(0.55, 0.52, 0.50), 5, 2)
		if it == null:
			UIUtil.text(self, "비어 있음", r.position + Vector2(0, 28 if otex != null else 34), 9, Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		draw_rect(r.grow(-3), Color(1.0, 0.5, 0.1, 0.18 + 0.06 * sin(_t * 5.0)))
		var b: float = it.b
		var txt := "굽는 중…" if b < 0.6 else ("노릇해지는 중" if b < 0.85 else ("황금빛!" if b < 1.08 else ("진한 갈색…" if b < 1.3 else "타고 있어요!")))
		if otex != null:   # 오븐 칸이 낮아서 한 줄로
			for k in 2:
				Art.bread(self, it.type, r.position + Vector2(r.size.x / 2 - 18 + k * 36, 14), 1.0, Art.oven_color(b))
			UIUtil.gauge(self, Rect2(r.position + Vector2(6, 27), Vector2(r.size.x - 12, 4)), b, D.BAKE_MAX, D.BAKE_BAND)
			UIUtil.text(self, "%s x%d · %s" % [D.BREADS[it.type].name, D.batch_of(it.type), txt], r.position + Vector2(0, 40), 7, Color(1.0, 0.88, 0.71), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		for k in 2:
			Art.bread(self, it.type, r.position + Vector2(r.size.x / 2 - 22 + k * 44, 18), 1.3, Art.oven_color(b))
		if b > 1.2:
			for k in 3:
				var ph2 := fmod(_t * 0.8 + k * 0.33, 1.0)
				draw_circle(r.position + Vector2(r.size.x / 2 - 10 + k * 10, 14 - ph2 * 12), 2.5 + ph2 * 3.0, Color(0.6, 0.6, 0.6, 0.6 * (1.0 - ph2)))
		UIUtil.gauge(self, Rect2(r.position + Vector2(8, 32), Vector2(r.size.x - 16, 5)), b, D.BAKE_MAX, D.BAKE_BAND)
		UIUtil.text(self, "%s x%d%s" % [D.BREADS[it.type].name, D.batch_of(it.type), " (공정 생략)" if it.get("skip", false) else ""], r.position + Vector2(0, 47), 7, Color(1.0, 0.88, 0.71, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		UIUtil.text(self, txt, r.position + Vector2(0, 57), 7, Color(1.0, 0.88, 0.71), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	UIUtil.tag(self, "오븐", OVEN.position + Vector2(OVEN.size.x / 2, -2))

	# 식힘대
	if st_tex("st_rack") != null:
		draw_texture_rect(st_tex("st_rack"), RACK, false)
	else:
		draw_rect(RACK, Color(0.71, 0.73, 0.73), false, 4.0)
		for x in range(int(RACK.position.x) + 8, int(RACK.end.x) - 4, 9):
			draw_line(Vector2(x, RACK.position.y + 2), Vector2(x, RACK.end.y - 2), Color(0.80, 0.82, 0.83), 1.0)
		draw_line(Vector2(RACK.position.x + 6, RACK.end.y), Vector2(RACK.position.x + 6, RACK.end.y + 18), Color(0.6, 0.62, 0.62), 3.0)
		draw_line(Vector2(RACK.end.x - 6, RACK.end.y), Vector2(RACK.end.x - 6, RACK.end.y + 18), Color(0.6, 0.62, 0.62), 3.0)
	for i in D.RACK_SLOTS:
		var r := rack_slot(i)
		var it = S.rack[i]
		if it == null:
			continue
		var ready: bool = float(it.c) >= 1.0
		if ready:
			UIUtil.rounded(self, r, Color(0.47, 0.86, 0.47, 0.30 + 0.15 * sin(_t * 4.0)), Color(0.3, 0.7, 0.3), 5, 1)
		_draw_cooling(r, it, ready)
	UIUtil.tag(self, "식힘대", RACK.position + Vector2(36, -2))

	_draw_stock()
	_draw_staff_bubble()


## 식힘대 빵 한 판: 식는 정도를 숫자 없이 그림으로만 보여 준다.
## 뜨거움(빨갛게 달아오른 빵 · 김 3줄) → 따뜻함(주황 · 김 2줄) → 거의 식음(김 1줄) → 다 식음(제 빛깔 · 반짝임 · 등급과 값)
func _draw_cooling(r: Rect2, it: Dictionary, ready: bool) -> void:
	var c: float = it.c
	var heat := 0 if ready else (3 if c < 0.4 else (2 if c < 0.75 else 1))
	var center := r.position + Vector2(r.size.x / 2, 30)
	var glow: float = [0.0, 0.14, 0.32, 0.55][heat]
	var tint: Color = Color(0, 0, 0, 0) if ready else Art.BREAD_COLORS[it.type].lerp(Color(0.95, 0.35, 0.15), glow)
	if heat >= 2:   # 아직 뜨거운 빵 둘레의 붉은 열기
		UIUtil.ellipse(self, center + Vector2(0, 2), Vector2(24, 12), Color(1.0, 0.45, 0.15, 0.10 + 0.06 * heat + 0.05 * sin(_t * 5.0)))
	Art.bread(self, it.type, center + Vector2(0, -2), 1.7, tint)
	for k in heat:   # 김: 뜨거울수록 많이, 진하게
		var ph3 := fmod(_t * 0.9 + k * 0.33, 1.0)
		var x := center.x - (heat - 1) * 6 + k * 12 + sin(_t * 3.0 + k) * 2.0
		var y0 := r.position.y + 16 - ph3 * 12
		draw_line(Vector2(x, y0), Vector2(x + 2, y0 - 3), Color(1, 1, 1, 0.85 * (1.0 - ph3)), 1.5)
		draw_line(Vector2(x + 2, y0 - 3), Vector2(x, y0 - 6), Color(1, 1, 1, 0.85 * (1.0 - ph3)), 1.5)
	var box := Rect2(r.position + Vector2(3, 52), Vector2(r.size.x - 6, 14))
	UIUtil.rounded(self, box, Color(1, 1, 1, 0.85), Color(0, 0, 0, 0), 3)
	if ready:
		for k in 3:   # 다 식은 빵: 반짝임
			var ph4 := fmod(_t * 0.7 + k * 0.33, 1.0)
			var sp := center + Vector2(-20 + k * 20, -14 + (k % 2) * 8)
			var a := sin(ph4 * PI)
			draw_line(sp + Vector2(-3, 0) * a, sp + Vector2(3, 0) * a, Color(1.0, 0.95, 0.6, a), 1.5)
			draw_line(sp + Vector2(0, -3) * a, sp + Vector2(0, 3) * a, Color(1.0, 0.95, 0.6, a), 1.5)
		var g: String = D.grade_of(float(it.q)).g
		UIUtil.text(self, "%s · %s" % [g, D.fmt_money(float(D.sale_price(it.type, g)))], r.position + Vector2(3, 62), 8, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6)
		return
	# 덜 식은 빵: 숫자 대신 열기 아이콘 3칸 (남은 열기만큼 붉게, 식은 칸은 하늘색)
	for k in 3:
		var hot := k < heat
		var ic := Vector2(box.get_center().x - 14 + k * 14, box.get_center().y)
		var col := Color(0.92, 0.32, 0.12) if hot else Color(0.55, 0.75, 0.90)
		if UIUtil.draw_icon(self, "hot" if hot else "cool", ic, 11.0):   # 불꽃·눈송이 아이콘 그림
			continue
		if hot:   # 불꽃 모양
			draw_colored_polygon(PackedVector2Array([ic + Vector2(0, -5), ic + Vector2(3.5, 1), ic + Vector2(0, 4), ic + Vector2(-3.5, 1)]), col)
			draw_circle(ic + Vector2(0, 1.5), 1.6, Color(1.0, 0.85, 0.3))
		else:     # 눈송이 모양
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0) * 4.0
				draw_line(ic - d, ic + d, col, 1.2)


func _draw_staff_bubble() -> void:
	# 직원 이름 / 말풍선
	UIUtil.tag(self, "사장", BOSS_FEET + Vector2(0, -86), 8)   # 모자 위 (덩치가 커져서 위로)
	UIUtil.tag(self, "크루", CREW_FEET + Vector2(0, -40), 8)
	if say_t > 0.0 and say_who != "":
		# 긴 대사는 두 줄로 (말풍선 너비 최대 200)
		var tw := UIUtil.FONT.get_string_size(say_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var w := minf(200.0, tw + 16.0)
		var two := tw + 16.0 > 200.0
		var h := 34.0 if two else 20.0
		var anchor := BOSS_FEET + Vector2(-w / 2, -94 - h) if say_who == "boss" else CREW_FEET + Vector2(-w - 10, -36 - h)
		UIUtil.rounded(self, Rect2(anchor, Vector2(w, h)), Color.WHITE, Color(0.6, 0.5, 0.4), 6, 1)
		UIUtil.text_wrap(self, say_text, anchor + Vector2(8, 14), w - 16, 10, INK, 2)
