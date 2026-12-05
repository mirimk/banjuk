extends Control
## 타이틀 화면: 새 게임 / 이어하기 / 종료  (저장 후 종료는 설정 창에서)

const UIUtil = preload("res://scripts/systems/ui_util.gd")
const Art = preload("res://scripts/systems/art.gd")
const BreadCharacter = preload("res://scripts/characters/bread_character.gd")

var _t := 0.0
var _btn_continue: Button


func _ready() -> void:
	GameState.screen = "title"
	Sound.bgm("title")
	# 오른쪽 아래 빌드 번호 (테스터가 어떤 버전인지 바로 알 수 있게)
	var ver := UIUtil.label("v%s.%s" % [str(ProjectSettings.get_setting("application/config/version", "")), load("res://scripts/systems/build_info.gd").BUILD], 8, Color(0.30, 0.18, 0.12, 0.75))
	ver.position = Vector2(500, 344)
	ver.size = Vector2(134, 12)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)

	var has_art := Art.sprite("bg", "title_bg") != null
	var logo_tex := UIUtil.ui_tex("title_logo")
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.position = Vector2(200, 16)
		logo.size = Vector2(240, 92)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(logo)
	else:
		var title := UIUtil.label("반죽", 56, Color(0.98, 0.88, 0.66))
		title.position = Vector2(0, 30)
		title.size = Vector2(640, 76)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(title)

	var sub := UIUtil.label("빵을 만들수록, 나는 조금씩 사라진다", 11, Color(0.36, 0.20, 0.30) if has_art else Color(0.75, 0.62, 0.48))
	sub.position = Vector2(0, 106)
	sub.size = Vector2(640, 20)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var hero := BreadCharacter.new()
	hero.kind = "banjuk"
	hero.position = Vector2(320, 190) if not has_art else Vector2(196, 318)   # 그림 배경에서는 버튼 왼쪽 길 위에
	hero.scale = Vector2(2.5, 2.5) if not has_art else Vector2(2.2, 2.2)
	add_child(hero)

	var box := VBoxContainer.new()
	box.position = Vector2(250, 200)
	box.size = Vector2(140, 120)
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var start_btn := UIUtil.button("새 게임")
	start_btn.pressed.connect(_on_new)
	box.add_child(start_btn)

	_btn_continue = UIUtil.button("이어하기")
	_btn_continue.disabled = not GameState.has_save()
	_btn_continue.pressed.connect(_on_continue)
	box.add_child(_btn_continue)

	var quit_btn := UIUtil.button("종료")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit_btn)

	if GameState.has_save():
		_btn_continue.grab_focus()
	else:
		start_btn.grab_focus()


func _on_new() -> void:
	if GameState.busy:
		return
	if GameState.has_save():
		GameState.ask("저장된 게임이 있어요.\n새로 시작해도 저장하기 전까지는 기존 데이터가 남아 있어요.", _start)
	else:
		_start()


func _start() -> void:
	Sound.sfx("good")
	GameState.start_new_game()


func _on_continue() -> void:
	if GameState.busy:
		return
	Sound.sfx("good")
	GameState.load_game()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if Art.draw_bg(self, "title_bg"):
		UIUtil.rounded(self, Rect2(200, 105, 240, 19), Color(1.0, 0.95, 0.90, 0.82), Color(0, 0, 0, 0), 9)   # 부제 뒤 받침
		return
	draw_rect(Rect2(0, 0, 640, 360), Color(0.16, 0.10, 0.08))
	UIUtil.ellipse(self, Vector2(320, 150), Vector2(260, 150), Color(0.24, 0.15, 0.10))
	var types := ["cream", "choco", "sausage", "baguette", "wholewheat", "soboro"]
	for i in types.size():
		var y := fmod(380.0 - _t * (14.0 + i * 3.0) + i * 70.0, 420.0) - 30.0
		Art.bread(self, types[i], Vector2(50 + i * 108, y), 2.0, Color(0, 0, 0, 0), 0.18)
