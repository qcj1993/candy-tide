extends Node
# 技能系统（autoload "Skills"，移植自 skills.js）

var projectiles: Array = []   # {pos, vel, range, dist, dmg, src, node}


func cast_skill(h, key: String, target_pos: Vector2) -> bool:
	var def: Dictionary = h.def.get(key, {})
	if def.is_empty():
		return false
	if h.dead or h.buff.stun > 0 or h.buff.silence > 0:
		return false
	if h.cd[key] > 0:
		if h.is_player:
			Game.log_msg("技能冷却中", Color("#ffd76b"))
		return false
	if h.mana < def.mana:
		if h.is_player:
			Game.log_msg("魔法不足", Color("#8fd3ff"))
		return false
	# 空放保护：瞬击/重击必须有目标；范围技圈内必须有敌人（不扣蓝不转CD）
	match def.type:
		"strike", "bash":
			if _nearest_at(h, target_pos, def.range + 90) == null:
				if h.is_player:
					Game.log_msg("范围内没有目标", Color("#aaaaaa"))
				return false
		"aoe", "silence", "slow":
			if not _hostile_near(h, target_pos, def.radius + 60):
				if h.is_player:
					Game.log_msg("圈内没有敌人，未施放", Color("#aaaaaa"))
				return false
	h.mana -= def.mana
	h.cd[key] = def.cd * (1.0 if h.is_player else 1.1)
	h.face = 1.0 if target_pos.x >= h.position.x else -1.0
	match def.type:
		"blink": _blink(h, def, target_pos)
		"shot": _shot(h, def, target_pos)
		"strike": _strike(h, def, target_pos)
		"bash": _bash(h, def, target_pos)
		"aoe": _aoe(h, def, target_pos)
		"silence": _silence(h, def, target_pos)
		"slow": _slow(h, def, target_pos)
		"shield": _shield(h, def)
		"heal": _heal(h, def, target_pos)
		"invis": _invis(h, def)
		"magnet": _magnet(h, def)
		"haste": _haste(h, def)
	return true


func _blink(h, def: Dictionary, target_pos: Vector2) -> void:
	var a: float = (target_pos - h.position).angle()
	var d := minf(def.dist, maxf(h.position.distance_to(target_pos), 0.001))
	var np: Vector2 = h.position + Vector2.RIGHT.rotated(a) * d
	if not U.in_wall(np, h.radius):
		Game.fx_ring(h.position, 40, Color("#9ad8ff"))
		h.position = np
		U.resolve_walls(h)
		Game.fx_ring(h.position, 46, Color("#9ad8ff"))
	else:
		Game.fx_text(h.position + Vector2(0, -40), "受阻", Color("#ff8a8a"))


func _shot(h, def: Dictionary, target_pos: Vector2) -> void:
	var a: float = (target_pos - h.position).angle()
	var vel: Vector2 = Vector2.RIGHT.rotated(a) * def.speed
	var node := Sprite2D.new()
	var img := Image.create(20, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color("#ffe9a8"))
	node.texture = ImageTexture.create_from_image(img)
	node.modulate = Color(1, 1, 1, 0.95)
	node.rotation = a
	if Game.world != null:
		Game.world.add_child(node)
	node.position = h.position
	projectiles.append({
		"pos": h.position, "vel": vel, "range": def.range, "dmg": def.dmg * h.skill_mul(),
		"src": h, "dist": 0.0, "r": 18.0, "node": node,
	})


func _hostile_near(h, c: Vector2, r: float) -> bool:
	# 圈内是否存在可命中的敌人（敌兵/野怪/BOSS/敌英雄）——空放保护用
	for e in Game.heroes:
		if e.team != h.team and not e.dead and is_instance_valid(e):
			if U.d2(e.position.x, e.position.y, c.x, c.y) < pow(r + e.radius, 2):
				return true
	for e in Game.creeps:
		if e.dead or not is_instance_valid(e):
			continue
		if e.team == h.team:
			continue
		if U.d2(e.position.x, e.position.y, c.x, c.y) < pow(r + e.radius, 2):
			return true
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		if U.d2(Game.roshan.position.x, Game.roshan.position.y, c.x, c.y) < pow(r + 60.0, 2):
			return true
	return false


func _nearest_at(h, target_pos: Vector2, r: float):
	# 索敌优先级：敌兵 > BOSS > 敌英雄；野怪仅在别无目标时兜底（别把技能喂野怪）
	var best = null
	var bd := r * r
	var neu = null
	var nd := r * r
	for e in Game.creeps:
		if e.dead or not is_instance_valid(e) or e.team == h.team:
			continue
		var d := U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y)
		if e.neutral:
			if d < nd:
				nd = d
				neu = e
		elif d < bd:
			bd = d
			best = e
	if best == null and Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		var e = Game.roshan
		if U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y) < (r + 50) * (r + 50):
			best = e
	if best == null:
		for e in Game.heroes:
			if e.team == h.team or e.dead or not is_instance_valid(e) or not e.is_targetable(h.team):
				continue
			var d := U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y)
			if d < bd:
				bd = d
				best = e
	if best == null:
		best = neu
	return best


func _strike(h, def: Dictionary, target_pos: Vector2) -> void:
	var e = _nearest_at(h, target_pos, def.range + 90)
	if e == null:
		Game.fx_text(h.position + Vector2(0, -40), "无目标", Color("#aaaaaa"))
		return
	var d: float = e.take(def.dmg * (1.0 + (h.level - 1) * 0.03) * h.skill_mul(), h)
	Game.fx_ring(e.position, 56, Color("#ff5ec4") if def.get("burst", false) else Color("#ffd76b"))
	Game.fx_text(e.position + Vector2(0, -46), str(roundi(d)), Color("#ffd76b"))
	if def.get("burst", false):
		e.do_stun(0.5)


func _bash(h, def: Dictionary, target_pos: Vector2) -> void:
	var e = _nearest_at(h, target_pos, def.range + 90)
	if e == null:
		return
	e.take(def.dmg * h.skill_mul(), h)
	e.do_stun(1.2)
	var a: float = (e.position - h.position).angle()
	e.position += Vector2.RIGHT.rotated(a) * 90.0
	U.resolve_walls(e)
	Game.fx_ring(e.position, 50, Color("#ffe08a"))


func _aoe(h, def: Dictionary, target_pos: Vector2) -> void:
	var c := target_pos
	Game.fx_ring(c, def.radius, Color("#ff9a4d"))
	if def.get("stun", 0) > 0:
		Game._shake(10)
	var dmg_mul: float = h.skill_mul()
	for e in Game.heroes:
		if e.team == h.team or e.dead or not is_instance_valid(e) or not e.is_targetable(h.team):
			continue
		if U.d2(e.position.x, e.position.y, c.x, c.y) < pow(def.radius + e.radius, 2):
			var d: float = e.take(def.dmg * (1.0 + (h.level - 1) * 0.03) * dmg_mul, h)
			Game.fx_text(e.position + Vector2(0, -46), str(roundi(d)), Color("#ffb27a"))
			if def.get("stun", 0) > 0:
				e.do_stun(def.stun)
	for c2 in Game.creeps:
		if c2.dead or not is_instance_valid(c2) or c2.team == h.team:
			continue
		if U.d2(c2.position.x, c2.position.y, c.x, c.y) < pow(def.radius + c2.radius, 2):
			c2.take(def.dmg * 0.7 * dmg_mul, h)
			if def.get("stun", 0) > 0:
				c2.do_stun(def.stun)
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		var r = Game.roshan
		if U.d2(r.position.x, r.position.y, c.x, c.y) < pow(def.radius + 50, 2):
			r.take(def.dmg * dmg_mul, h)
			r.rosh_dmg += def.dmg
	for b in Game.buildings:
		if b.team == h.team or b.dead:
			continue
		if U.d2(b.position.x, b.position.y, c.x, c.y) < pow(def.radius + b.radius, 2):
			b.take(def.dmg * 0.6, h)


func _silence(h, def: Dictionary, target_pos: Vector2) -> void:
	Game.fx_ring(target_pos, def.radius, Color("#c58cff"))
	for e in Game.heroes:
		if e.team == h.team or e.dead or not is_instance_valid(e):
			continue
		if U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y) < pow(def.radius + e.radius, 2):
			e.buff.silence = def.dur
			e.take(def.dmg * h.skill_mul(), h)
	# PVE：沉默对敌兵同样生效（精英怪的法术/特殊攻击被打断）
	for e in Game.creeps:
		if e.dead or not is_instance_valid(e) or e.team == h.team:
			continue
		if U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y) < pow(def.radius + e.radius, 2):
			e.buff.silence = def.dur
			e.take(def.dmg * h.skill_mul(), h)


func _slow(h, def: Dictionary, target_pos: Vector2) -> void:
	Game.fx_ring(target_pos, def.radius, Color("#6fd0c0"))
	for e in Game.heroes:
		if e.team == h.team or e.dead or not is_instance_valid(e):
			continue
		if U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y) < pow(def.radius + e.radius, 2):
			e.do_slow(0.45, def.dur)
			e.take(def.dmg * h.skill_mul(), h)
	for e in Game.creeps:
		if e.dead or not is_instance_valid(e) or e.team == h.team:
			continue
		if U.d2(e.position.x, e.position.y, target_pos.x, target_pos.y) < pow(def.radius + e.radius, 2):
			e.do_slow(0.45, def.dur)
			e.take(def.dmg * h.skill_mul(), h)
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		if U.d2(Game.roshan.position.x, Game.roshan.position.y, target_pos.x, target_pos.y) \
				< pow(def.radius + 60.0, 2):
			Game.roshan.take(def.dmg * h.skill_mul(), h)


func _shield(h, def: Dictionary) -> void:
	h.buff.shield = def.amount
	h.buff.shield_t = def.dur
	if def.get("dr", 0) > 0:
		h.buff.dr = def.dr
		h.buff.shield_t = maxf(h.buff.shield_t, def.dur)
	Game.fx_ring(h.position, 60, Color("#7fe3ff"))


func _heal(h, def: Dictionary, target_pos: Vector2) -> void:
	var c := target_pos
	if not def.get("tp", false) and h.position.distance_to(target_pos) > def.radius:
		c = h.position
	Game.fx_ring(c, def.radius, Color("#8fffa8"))
	for a in Game.heroes:
		if a.team != h.team or a.dead:
			continue
		if U.d2(a.position.x, a.position.y, c.x, c.y) < pow(def.radius + a.radius, 2):
			a.hp = minf(a.max_hp_now(), a.hp + def.amount)
			Game.fx_text(a.position + Vector2(0, -46), "+%d" % def.amount, Color("#8fffa8"))
	if def.get("tp", false):
		for a in Game.heroes:
			if a.team != h.team or a.dead or a == h:
				continue
			if U.d2(a.position.x, a.position.y, c.x, c.y) < pow(def.radius + a.radius, 2):
				var b: Vector2 = Config.team(a.team).base
				a.position = b + Vector2(U.randf_range(-40, 40), U.randf_range(-90, 90))
				U.resolve_walls(a)
				Game.fx_ring(a.position, 50, Color("#8fffa8"))


func _invis(h, def: Dictionary) -> void:
	h.buff.invis = def.dur
	Game.fx_ring(h.position, 46, Color("#b9a6ff"))


func _magnet(h, def: Dictionary) -> void:
	Game.fx_ring(h.position, def.radius, Color("#ffd76b"))
	for c in Game.candies:
		if U.d2(c.pos.x, c.pos.y, h.position.x, h.position.y) < pow(def.radius, 2):
			c.fly = h


func _haste(h, def: Dictionary) -> void:
	h.buff.haste = def.dur
	h.buff.haste_spd = def.get("spd", 0.0)
	if def.get("dr", 0) > 0:
		h.buff.dr = def.dr
		h.buff.shield_t = maxf(h.buff.shield_t, def.dur)
	Game.fx_ring(h.position, 56, Color("#ffe08a"))


func skills_update(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var s = projectiles[i]
		var step: float = s.vel.length() * dt
		s.pos += s.vel * dt
		s.dist += step
		if is_instance_valid(s.node):
			s.node.position = s.pos
		var hit = null
		for e in Game.heroes:
			if e.team == s.src.team or e.dead or not is_instance_valid(e) or not e.is_targetable(s.src.team):
				continue
			if U.d2(e.position.x, e.position.y, s.pos.x, s.pos.y) < pow(e.radius + s.r, 2):
				hit = e
				break
		if hit == null:
			for e in Game.creeps:
				# 弹道穿过野怪（别把穿云箭喂打野）
				if e.dead or not is_instance_valid(e) or e.team == s.src.team or e.neutral:
					continue
				if U.d2(e.position.x, e.position.y, s.pos.x, s.pos.y) < pow(e.radius + s.r, 2):
					hit = e
					break
		if hit == null and Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
			var e = Game.roshan
			if U.d2(e.position.x, e.position.y, s.pos.x, s.pos.y) < pow(e.radius + s.r, 2):
				hit = e
		if hit != null:
			var d: float = hit.take(s.dmg, s.src)
			Game.fx_text(hit.position + Vector2(0, -46), str(roundi(d)), Color("#ffe9a8"))
			Game.fx_ring(s.pos, 34, Color("#ffe9a8"))
			if is_instance_valid(s.node):
				s.node.queue_free()
			projectiles.remove_at(i)
			continue
		if s.dist > s.range:
			if is_instance_valid(s.node):
				s.node.queue_free()
			projectiles.remove_at(i)
