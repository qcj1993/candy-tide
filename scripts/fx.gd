extends Node2D
# 特效层：糖果渲染 + 扩散环 + 爆炸 + 飘字（游戏内每帧重绘，量小）

var rings: Array = []   # {pos, r, color, t, t0, boom}
var texts: Array = []   # {pos, text, color, t}
var lines: Array = []   # {a, b, color, t, t0, w} 攻击弹道线
var candy_tex: Texture2D
var _st := 0.0          # 状态指示动画时钟


func _ready() -> void:
	z_index = 30
	candy_tex = load("res://assets/build/gold.png")  # 金币堆贴图（Kenney CC0）


func spawn_ring(p: Vector2, r: float, color: Color) -> void:
	rings.append({"pos": p, "r": r, "color": color, "t": 0.34, "t0": 0.34, "boom": false})


func spawn_boom(p: Vector2, r: float, color: Color) -> void:
	rings.append({"pos": p, "r": r, "color": color, "t": 0.5, "t0": 0.5, "boom": true})


func spawn_text(p: Vector2, text: String, color: Color) -> void:
	texts.append({"pos": p, "text": text, "color": color, "t": 1.15})


func spawn_line(a: Vector2, b: Vector2, color: Color, life := 0.16, w := 2.5) -> void:
	lines.append({"a": a, "b": b, "color": color, "t": life, "t0": life, "w": w})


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
	for i in range(lines.size() - 1, -1, -1):
		lines[i].t -= dt
		if lines[i].t <= 0:
			lines.remove_at(i)
	_st += dt
	queue_redraw()


func _draw() -> void:
	# 糖果
	for c in Game.candies:
		var alpha := clampf(c.t / 4.0, 0.25, 1.0)
		draw_texture_rect(candy_tex, Rect2(c.pos - Vector2(13, 13), Vector2(26, 26)), false, Color(1, 1, 1, alpha))
	# 环 / 爆炸
	for r in rings:
		var k: float = r.t / r.t0
		if r.boom:
			draw_circle(r.pos, r.r * (1.0 - k) + 10, Color(r.color.r, r.color.g, r.color.b, 0.2 * k))
		else:
			draw_arc(r.pos, r.r * (1.15 - 0.5 * k), 0, TAU, 40, Color(r.color.r, r.color.g, r.color.b, k), 3.0)
	# 攻击弹道线（阵营色，敌我一目了然）
	for l in lines:
		var k: float = l.t / l.t0
		draw_line(l.a, l.b, Color(l.color.r, l.color.g, l.color.b, 0.85 * k), l.w, true)
	# 技能弹道拖尾
	for s in Skills.projectiles:
		if not is_instance_valid(s.node):
			continue
		var dir: Vector2 = s.vel.normalized()
		var tail: Vector2 = s.pos - dir * 46.0
		draw_line(tail, s.pos, Color(1.0, 0.92, 0.62, 0.5), 7.0, true)
		draw_circle(s.pos, 9.0, Color(1.0, 0.95, 0.72, 0.95))
		if s.src != null and is_instance_valid(s.src) and s.src.team >= 0:
			draw_circle(s.pos, 13.0, Color(Config.team(s.src.team).color, 0.5))
	# 状态指示：眩晕=头顶旋转星标 减速=蓝点 护盾=青圈 隐身=半透明提示
	for h in Game.heroes:
		if h.dead or not is_instance_valid(h):
			continue
		_draw_status(h)
	for c in Game.creeps:
		if not c.dead and is_instance_valid(c) and c.buff.stun > 0:
			_draw_status(c)
	# 英雄名牌 + 玩家金圈 + 肉山目标红箭头
	var font := ThemeDB.fallback_font
	for h in Game.heroes:
		if h.dead or not is_instance_valid(h):
			continue
		var name_off: float = -(h.visual_top_abs() + 24.0)  # 相对单位原点的头顶偏移
		if h.is_player:
			# 攻击范围圈：让玩家清楚自动普攻能打多远
			draw_arc(h.position + Vector2(0, h.radius * 0.55), h.atk_range_now(), 0, TAU, 64,
				Color(1.0, 0.85, 0.35, 0.16), 2.0)
			draw_arc(h.position + Vector2(0, h.radius * 0.55), h.radius * 1.15, 0, TAU, 32,
				Color(1.0, 0.85, 0.35, 0.9), 3.0)
			_name_text(font, h.position + Vector2(-40, name_off - 4), "▼ 你", 17, Color(1.0, 0.87, 0.4, 0.95))
		else:
			var tc: Color = Config.team(h.team).color
			_name_text(font, h.position + Vector2(-40, name_off), h.unit_name, 13, Color(tc.r, tc.g, tc.b, 0.95))
		if Game.roshan != null and is_instance_valid(Game.roshan) and Game.roshan.target == h:
			var ay: float = name_off - 14.0 - absf(sin(_st * 5.0)) * 5.0
			draw_colored_polygon(PackedVector2Array([
				h.position + Vector2(-9, ay - 12), h.position + Vector2(9, ay - 12), h.position + Vector2(0, ay)]),
				Color(1.0, 0.35, 0.3, 0.95))
	# 飘字（黑描底 + 正文）
	for t in texts:
		var alpha := clampf(t.t / 1.15, 0, 1)
		draw_string(font, t.pos + Vector2(-29, 1), t.text, HORIZONTAL_ALIGNMENT_CENTER, 60, 20,
			Color(0, 0, 0, alpha * 0.7))
		draw_string(font, t.pos + Vector2(-30, 0), t.text, HORIZONTAL_ALIGNMENT_CENTER, 60, 20,
			Color(t.color.r, t.color.g, t.color.b, alpha))


func _name_text(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	# 名牌：黑描底 + 正文（居中 80 宽）
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_CENTER, 80, size,
		Color(0, 0, 0, color.a * 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 80, size, color)


func _draw_status(u) -> void:
	var top: Vector2 = u.position + Vector2(0, -(u.visual_top_abs() + 6.0))
	if u.buff.stun > 0:
		for i in range(3):
			var a := _st * 6.0 + i * TAU / 3.0
			var p := top + Vector2(cos(a) * 16.0, sin(a) * 6.0)
			draw_circle(p, 4.0, Color(1.0, 0.85, 0.3, 0.95))
			draw_circle(p, 6.0, Color(1.0, 0.85, 0.3, 0.35))
	if u.buff.slow_t > 0:
		draw_circle(u.position + Vector2(0, u.radius * 0.55), u.radius * 0.9, Color(0.4, 0.75, 1.0, 0.28))
		draw_arc(u.position + Vector2(0, u.radius * 0.55), u.radius * 0.9, 0, TAU, 24, Color(0.5, 0.85, 1.0, 0.8), 2.0)
	if u.buff.shield > 0:
		draw_arc(u.position, u.radius + 8.0, 0, TAU, 28, Color(0.5, 0.9, 1.0, 0.75), 3.0)
	if u.buff.haste > 0:
		var off := fposmod(_st * 40.0, 14.0)
		draw_line(u.position + Vector2(-u.radius, u.radius * 0.3 + off), u.position + Vector2(-u.radius, -u.radius * 0.5 + off), Color(1.0, 0.9, 0.5, 0.5), 2.5)
	if u.buff.silence > 0:
		draw_circle(top + Vector2(14, 0), 5.0, Color(0.78, 0.55, 1.0, 0.9))
		var pp := top + Vector2(14, 0)
		draw_line(pp + Vector2(-3, -3), pp + Vector2(3, 3), Color(0.1, 0.05, 0.15, 0.9), 2.0)
