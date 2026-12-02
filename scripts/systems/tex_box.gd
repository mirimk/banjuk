extends StyleBox
class_name TexBox
## 9조각 그림 상자 (시험판 UI): 모서리는 그대로 두고 가운데만 늘린다.
## 고해상도 그림을 scale 배로 줄여 그리므로 어떤 화면에서도 모서리가 선명하다.
##   tex    그림 (assets/sprites/ui/*.png)
##   margin 그림 픽셀 기준 모서리 두께 (왼쪽, 위, 오른쪽, 아래)
##   scale  그림 1픽셀 = 게임 좌표 몇 칸 (예: 1/3)

var tex: Texture2D
var margin := Vector4(16, 16, 16, 16)
var scale := 1.0 / 3.0
var modulate := Color.WHITE


static func make(t: Texture2D, m: Vector4, sc: float, pad: Vector4 = Vector4(8, 4, 8, 4), mod: Color = Color.WHITE) -> TexBox:
	var b := TexBox.new()
	b.tex = t
	b.margin = m
	b.scale = sc
	b.modulate = mod
	b.content_margin_left = pad.x
	b.content_margin_top = pad.y
	b.content_margin_right = pad.z
	b.content_margin_bottom = pad.w
	return b


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	draw_nine(to_canvas_item, tex, rect, margin, scale, modulate)


## 캔버스에 9조각으로 그린다 (StyleBox 밖에서도 쓰기 위해 static)
static func draw_nine(ci: RID, t: Texture2D, rect: Rect2, m: Vector4, sc: float, mod: Color = Color.WHITE) -> void:
	if t == null:
		return
	var ts := t.get_size()
	# 상자가 모서리보다 작으면 모서리를 줄인다
	var k := minf(1.0, minf(rect.size.x / ((m.x + m.z) * sc), rect.size.y / ((m.y + m.w) * sc)))
	var d := Vector4(m.x, m.y, m.z, m.w) * sc * k
	var sx := [0.0, m.x, ts.x - m.z, ts.x]
	var sy := [0.0, m.y, ts.y - m.w, ts.y]
	var dx := [rect.position.x, rect.position.x + d.x, rect.end.x - d.z, rect.end.x]
	var dy := [rect.position.y, rect.position.y + d.y, rect.end.y - d.w, rect.end.y]
	for j in 3:
		for i in 3:
			var src := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0 or src.size.x <= 0.0 or src.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(ci, dst, t.get_rid(), src, mod)


## StyleBoxFlat 처럼 쓰던 곳과 호환 (그림 상자에는 의미 없음)
func set_corner_radius_all(_r: int) -> void:
	pass


func set_border_width_all(_w: int) -> void:
	pass
