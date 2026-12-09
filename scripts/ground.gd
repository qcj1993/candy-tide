extends Node2D
# 地面：底色 + 网格 + 兵线 + 糖丛标记（正式版换手绘贴图）


func _ready() -> void:
	z_index = 0


func _draw() -> void:
	var w: Vector2 = Config.WORLD
	# 底色（天辉侧微绿 / 夜魇侧微红渐变）
	draw_rect(Rect2(Vector2.ZERO, w), Color8(0x14, 0x1d, 0x16))
	for i in range(24):
		var t := float(i) / 24.0
		var c := Color8(0x14, 0x1d, 0x16).lerp(Color8(0x1d, 0x15, 0x14), t)
		draw_rect(Rect2(Vector2(w.x * t, 0), Vector2(w.x / 24.0 + 1, w.y)), c)
	# 网格
	var grid := Color(1, 1, 1, 0.028)
	var x := 0.0
	while x < w.x:
		draw_line(Vector2(x, 0), Vector2(x, w.y), grid, 1.0)
		x += 130.0
	var y := 0.0
	while y < w.y:
		draw_line(Vector2(0, y), Vector2(w.x, y), grid, 1.0)
		y += 130.0
	# 兵线
	var lane_col := Color(214, 186, 140, 0.10)
	for lane in Config.MAP.lanes:
		for i in range(lane.size() - 1):
			draw_line(lane[i], lane[i + 1], lane_col, 92.0)
	# 糖丛
	for b in Config.MAP.bushes:
		draw_circle(b, 52.0, Color(0.13, 0.3, 0.14, 0.55))
		draw_arc(b, 52.0, 0, TAU, 32, Color(0.4, 0.75, 0.35, 0.25), 2.0)
	# 肉山坑
	draw_arc(Config.MAP.roshan_pit, 110.0, 0, TAU, 48, Color(0.75, 0.35, 0.3, 0.18), 3.0)
