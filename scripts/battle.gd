extends Node2D
# 战场场景：地面绘制 + 镜头 + 特效层 + HUD 挂载

var ground: Node2D
var fx_layer: Node2D
var cam: Camera2D
var hud: CanvasLayer


func _ready() -> void:
	Game.world = self
	RenderingServer.set_default_clear_color(Color8(0x0a, 0x0e, 0x0b))
	# 地面
	ground = preload("res://scripts/ground.gd").new()
	add_child(ground)
	# 岩石障碍已烘焙进地面贴图，仅保留逻辑碰撞
	# 特效层（糖果 + 环 + 飘字）
	fx_layer = preload("res://scripts/fx.gd").new()
	add_child(fx_layer)
	Game.fx_root = fx_layer
	# 镜头
	cam = Camera2D.new()
	cam.position = Game.cam
	var vs: Vector2 = get_viewport_rect().size
	cam.zoom = Vector2.ONE * maxf(vs.x / Config.CAM_VIEW, 0.55)
	add_child(cam)
	cam.make_current()
	# HUD
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)


func _process(dt: float) -> void:
	# 玩家输入
	var p = Game.player
	if p != null and not p.dead and Game.state == "play" and not Game.paused:
		var mv: Vector2 = hud.joystick_vector()
		if mv.length() > 0.12:
			var k := minf(1.0, mv.length()) / mv.length()
			p.position += mv * k * p.spd() * dt
			U.resolve_walls(p)
			if absf(mv.x) > 0.05:
				p.face = 1.0 if mv.x >= 0 else -1.0
		# 自动普攻（Dota 式）：射程内有敌兵/BOSS 就自动开火，走位即是风筝
		if p.buff.stun <= 0 and p.buff.silence <= 0:
			var aa = _auto_attack_target(p)
			if aa != null:
				Game.basic_attack(p, aa)
	# 镜头跟随 + 震屏
	Game.cam = Game.cam.lerp(p.position if p else Game.cam, 1.0 - pow(0.0016, dt))
	var shake_off := Vector2.ZERO
	if Game.shake > 0:
		shake_off = Vector2(randf_range(-Game.shake, Game.shake), randf_range(-Game.shake, Game.shake))
	cam.position = Game.cam + shake_off


func _auto_attack_target(p):
	# 自动普攻索敌：最近敌兵优先，BOSS 其次；野怪不自动打（避免抢自家打野节奏）
	var best = null
	var bd := 1e18
	var ar: float = p.atk_range_now()
	for e in Game.creeps:
		if e.dead or e.neutral or not is_instance_valid(e):
			continue
		var d := U.d2(e.position.x, e.position.y, p.position.x, p.position.y)
		if d < pow(ar + e.radius, 2) and d < bd:
			bd = d
			best = e
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		var e = Game.roshan
		var d := U.d2(e.position.x, e.position.y, p.position.x, p.position.y)
		if d < pow(ar + e.radius, 2) and d < bd:
			best = e
	return best


# ---------- HUD 调用 ----------
func cast_or_aim(key: String) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	var def: Dictionary = p.def.get(key, {})
	var tgt = _nearest_target(p)
	var tgt_pos: Vector2 = p.position
	match def.get("type", ""):
		"shield", "invis", "haste", "magnet":
			tgt_pos = p.position
		"heal":
			# 以最残血友军为中心（没受伤友军就放脚下）
			var worst = null
			var wr := 2.0
			for a in Game.heroes:
				if a.team != p.team or a.dead:
					continue
				var r: float = a.hp / maxf(a.max_hp_now(), 1.0)
				if r < wr and r < 0.85:
					wr = r
					worst = a
			tgt_pos = worst.position if worst != null else p.position
		"blink":
			# 朝目标（或面朝方向）位移，永不原地空闪
			if tgt != null and U.dist(p, tgt) > p.atk_range * 0.8:
				tgt_pos = tgt.position
			else:
				tgt_pos = p.position + Vector2.RIGHT * p.face * 300.0
		"shot":
			# 弹道预判：朝目标预计位置射击
			if tgt != null:
				tgt_pos = _lead_position(p, tgt, def.get("speed", 900.0))
			elif tgt == null:
				tgt_pos = p.position + Vector2.RIGHT * p.face * def.get("range", 600.0) * 0.6
		"aoe", "silence", "slow":
			# 群伤技自动找“人堆”：敌兵最密集处（在合理射程内）
			var spot = _densest_spot(p, def.get("radius", 260.0))
			tgt_pos = spot if spot != Vector2.INF else (tgt.position if tgt != null else p.position)
		"strike", "bash":
			if tgt != null:
				tgt_pos = tgt.position
	Skills.cast_skill(p, key, tgt_pos)


func _lead_position(p, tgt, speed: float) -> Vector2:
	# 简易弹道预判：按目标移速与飞行时间外推（敌兵沿行进方向）
	var tv := Vector2.ZERO
	if tgt is Creep and not tgt.neutral:
		var lane: Array = Config.LANES[tgt.lane]
		if tgt.wp < lane.size():
			tv = (lane[tgt.wp] - tgt.position).normalized() * tgt.spd() * 0.5
	var t: float = p.position.distance_to(tgt.position) / maxf(speed, 1.0)
	return tgt.position + tv * t


func _densest_spot(p, radius: float) -> Vector2:
	# 以每个敌兵为圆心数圈内敌兵，取最密处；距离超过施法可用范围则忽略
	var best := Vector2.INF
	var best_n := 0
	var best_d := 1e18
	var reach: float = p.atk_range_now() + radius + 80.0
	for e in Game.creeps:
		if e.dead or e.neutral:
			continue
		var d := U.dist(p, e)
		if d > reach:
			continue
		var n := 0
		for e2 in Game.creeps:
			if e2.dead or e2.neutral:
				continue
			if U.d2(e2.position.x, e2.position.y, e.position.x, e.position.y) < radius * radius:
				n += 1
		if n > best_n or (n == best_n and d < best_d):
			best_n = n
			best = e.position
			best_d = d
	return best


func _nearest_target(p):
	# 暗潮式自动索敌：敌兵 + BOSS（无敌方英雄）
	var best = null
	var bd := 700.0 * 700.0
	for e in Game.creeps:
		if e.dead or e.neutral:
			continue
		var d := U.d2(e.position.x, e.position.y, p.position.x, p.position.y)
		if d < bd:
			bd = d
			best = e
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		if U.d2(Game.roshan.position.x, Game.roshan.position.y, p.position.x, p.position.y) < bd:
			best = Game.roshan
	return best


func act(key: String) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	match key:
		"tp":
			if p.cd.tp > 0:
				Game.log_msg("回城冷却 %ds" % ceili(p.cd.tp), Color("#8fd3ff"))
				return
			var b: Vector2 = Config.team(p.team).base
			p.cd.tp = 26.0
			p.position = b + Vector2(40, 0)
			U.resolve_walls(p)
			Game.fx_ring(p.position, 70, Color("#8fd3ff"))
			Game.log_msg("已回城", Color("#8fd3ff"))
		"item":
			if p.cd.item > 0:
				Game.log_msg("闪现冷却 %ds" % ceili(p.cd.item), Color("#8fd3ff"))
				return
			p.cd.item = 18.0
			var dir: Vector2 = Vector2.RIGHT * p.face
			p.position += dir * 480.0
			U.resolve_walls(p)
			Game.fx_ring(p.position, 60, Color("#c9a0ff"))


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q: cast_or_aim("q")
			KEY_W: cast_or_aim("w")
			KEY_E: cast_or_aim("e")
			KEY_R: cast_or_aim("r")
			KEY_T: act("tp")
			KEY_B: hud.toggle_shop()
			KEY_V: act("item")
