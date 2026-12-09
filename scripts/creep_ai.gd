extends RefCounted
# 小兵 AI（移植自 ai.js creepAI）


static func creep_ai(c, dt: float) -> void:
	var lane: Array = Config.MAP.lanes[c.lane]
	var goal: Vector2 = lane[c.wp]
	var tgt = null
	var bd := 460.0 * 460.0
	for e in Game.creeps:
		if e.team == c.team or e.dead:
			continue
		var d := U.d2(c.position.x, c.position.y, e.position.x, e.position.y)
		if d < bd:
			bd = d
			tgt = e
	if tgt == null:
		for h in Game.heroes:
			if h.team == c.team or h.dead or not h.is_targetable(c.team):
				continue
			var d := U.d2(c.position.x, c.position.y, h.position.x, h.position.y)
			if d < 340 * 340 and d < bd:
				bd = d
				tgt = h
	if tgt == null:
		for b in Game.buildings:
			if b.team == c.team or b.dead:
				continue
			var d := U.d2(c.position.x, c.position.y, b.position.x, b.position.y)
			if d < 420 * 420 and d < bd:
				bd = d
				tgt = b
	if tgt != null:
		if U.dist(c, tgt) > c.atk_range + tgt.radius:
			U.move_toward_pos(c, tgt.position, dt, c.spd())
		Game.basic_attack(c, tgt)
		return
	if c.wp < lane.size():
		var d := U.move_toward_pos(c, goal, dt, c.spd())
		if d < 60 and c.wp < lane.size() - 1:
			c.wp += 1
		elif d < 40:
			var vats := Game.buildings.filter(func(b): return b.is_vat and b.team != c.team and not b.dead)
			if not vats.is_empty():
				U.move_toward_pos(c, vats[0].position, dt, c.spd())
				Game.basic_attack(c, vats[0])
	U.resolve_walls(c)
