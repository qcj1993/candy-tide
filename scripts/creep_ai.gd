extends RefCounted
# 敌兵 AI（暗潮式）：沿 Config.LANES 路点向中央基地行军，
# 途中被守方英雄/糖塔吸引则反击，走完路线后攻击基地。


static func creep_ai(c, dt: float) -> void:
	# 1) 索敌：守方英雄（近身圈）与糖塔（推进圈内）
	var tgt = null
	var bd := 430.0 * 430.0
	for h in Game.heroes:
		if h.dead or not h.is_targetable(c.team):
			continue
		var d := U.d2(c.position.x, c.position.y, h.position.x, h.position.y)
		if d < 360.0 * 360.0 and d < bd:
			bd = d
			tgt = h
	for b in Game.buildings:
		if b.dead:
			continue
		var d := U.d2(c.position.x, c.position.y, b.position.x, b.position.y)
		# 基地仇恨圈小一些（避免全队还没到塔就先围基地），糖塔圈大
		var aggro := 300.0 if b.is_vat else 430.0
		if d < aggro * aggro and d < bd:
			bd = d
			tgt = b
	if tgt != null:
		if U.dist(c, tgt) > c.atk_range + tgt.radius:
			U.move_toward_pos(c, tgt.position, dt, c.spd())
			U.resolve_walls(c)
		Game.basic_attack(c, tgt)
		return
	# 2) 沿路点行军
	var lane: Array = Config.LANES[c.lane]
	if c.wp < lane.size() - 1:
		var goal: Vector2 = lane[c.wp]
		var d2 := U.move_toward_pos(c, goal, dt, c.spd())
		if d2 < 70.0:
			c.wp += 1
		U.resolve_walls(c)
	else:
		# 路线尽头：直取基地
		if Game.base != null and is_instance_valid(Game.base) and not Game.base.dead:
			U.move_toward_pos(c, Game.base.position, dt, c.spd())
			U.resolve_walls(c)
			Game.basic_attack(c, Game.base)
