extends Node2D
# 特效层：糖果渲染 + 扩散环 + 爆炸 + 飘字（游戏内每帧重绘，量小）

var rings: Array = []   # {pos, r, color, t, t0, boom}
var texts: Array = []   # {pos, text, color, t}
var candy_tex: Texture2D


func _ready() -> void:
	z_index = 30
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for yy in range(18):
		for xx in range(18):
			var d := Vector2(xx - 8.5, yy - 8.5).length()
			if d < 7.5:
				img.set_pixel(xx, yy, Color("#ffd76b").lightened(-clampf((d / 7.5) * 0.5, 0, 0.5)))
			elif d < 8.8:
				img.set_pixel(xx, yy, Color(1, 1, 1, 0.85))
	candy_tex = ImageTexture.create_from_image(img)


func spawn_ring(p: Vector2, r: float, color: Color) -> void:
	rings.append({"pos": p, "r": r, "color": color, "t": 0.34, "t0": 0.34, "boom": false})


func spawn_boom(p: Vector2, r: float, color: Color) -> void:
	rings.append({"pos": p, "r": r, "color": color, "t": 0.5, "t0": 0.5, "boom": true})


func spawn_text(p: Vector2, text: String, color: Color) -> void:
	texts.append({"pos": p, "text": text, "color": color, "t": 1.15})


func _process(dt: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		rings[i].t -= dt
		if rings[i].t <= 0:
			rings.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		texts[i].t -= dt
		texts[i].pos.y -= 34.0 * dt
		if texts[i].t <= 0:
			texts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	# 糖果
	for c in Game.candies:
		var alpha := clampf(c.t / 4.0, 0.25, 1.0)
		draw_texture_rect(candy_tex, Rect2(c.pos - Vector2(9, 9), Vector2(18, 18)), false, Color(1, 1, 1, alpha))
	# 环 / 爆炸
	for r in rings:
		var k: float = r.t / r.t0
		if r.boom:
			draw_circle(r.pos, r.r * (1.0 - k) + 10, Color(r.color.r, r.color.g, r.color.b, 0.35 * k))
		else:
			draw_arc(r.pos, r.r * (1.15 - 0.5 * k), 0, TAU, 40, Color(r.color.r, r.color.g, r.color.b, k), 3.0)
	# 飘字
	var font := ThemeDB.fallback_font
	for t in texts:
		var alpha := clampf(t.t / 1.15, 0, 1)
		draw_string(font, t.pos + Vector2(-30, 0), t.text, HORIZONTAL_ALIGNMENT_CENTER, 60, 20,
			Color(t.color.r, t.color.g, t.color.b, alpha))
