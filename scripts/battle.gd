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
	# 世界边界墙（视觉）
	for w in Config.MAP.walls:
		var rect := ColorRect.new()
		rect.color = Color8(0x18, 0x20, 0x18)
		var half: Vector2 = w.size * 0.5
		rect.position = w.pos - half
		rect.size = w.size
		rect.z_index = 5
		add_child(rect)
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
	# 镜头跟随 + 震屏
	Game.cam = Game.cam.lerp(p.position if p else Game.cam, 1.0 - pow(0.0016, dt))
	var shake_off := Vector2.ZERO
	if Game.shake > 0:
		shake_off = Vector2(randf_range(-Game.shake, Game.shake), randf_range(-Game.shake, Game.shake))
	cam.position = Game.cam + shake_off


# ---------- HUD 调用 ----------
func cast_or_aim(key: String) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	var def: Dictionary = p.def.get(key, {})
	var tgt_pos: Vector2 = p.position
	var tgt = _nearest_target(p)
	if def.get("type", "") in ["shield", "invis", "haste"]:
		tgt_pos = p.position
	elif def.get("type", "") == "heal" and tgt == null:
		tgt_pos = p.position
	elif tgt != null:
		tgt_pos = tgt.position
	Skills.cast_skill(p, key, tgt_pos)


func _nearest_target(p):
	var best = null
	var bd := 700.0 * 700.0
	for e in Game.heroes:
		if e.team == p.team or e.dead or not e.is_targetable(p.team):
			continue
		var d := U.d2(e.position.x, e.position.y, p.position.x, p.position.y)
		if d < bd:
			bd = d
			best = e
	if Game.roshan != null and is_instance_valid(Game.roshan):
		if U.d2(Game.roshan.position.x, Game.roshan.position.y, p.position.x, p.position.y) < bd:
			best = Game.roshan
	return best


func act(key: String) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	match key:
		"dep":
			var n := Game.deposit(p)
			if n == 0:
				Game.log_msg("走到己方糖罐旁才能交糖", Color("#ffd76b"))
		"feed":
			if not Game.feed_rosh(p):
				Game.log_msg("需要靠近肉山且有糖果", Color("#ffd76b"))
		"hand":
			Game.transfer_candy(p, p.position)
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
			if not p.has_item("blink"):
				Game.log_msg("需要购买闪现之刃", Color("#ffd76b"))
				return
			if p.cd.item > 0:
				Game.log_msg("闪现冷却 %ds" % ceili(p.cd.item), Color("#8fd3ff"))
				return
			p.cd.item = 18.0
			var dir: Vector2 = Vector2.RIGHT * p.face
			p.position += dir * 480.0
			U.resolve_walls(p)
			Game.fx_ring(p.position, 60, Color("#c9a0ff"))


func buy_item(id: String) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	var base: Vector2 = Config.team(p.team).base
	if U.dist(p, base) > 300.0:
		Game.log_msg("需回到基地旁才能购物", Color("#ffd76b"))
		return
	if id in p.items:
		return
	var it = Config.ITEMS.filter(func(i): return i.id == id)
	if it.is_empty():
		return
	if p.gold < it[0].cost:
		Game.log_msg("金币不足（需 %d）" % it[0].cost, Color("#ffd76b"))
		return
	p.gold -= it[0].cost
	p.items.append(id)
	Game.log_msg("购入 %s" % it[0].name, Color("#9fe89a"))
	Game.fx_ring(p.position, 50, Color("#ffd76b"))


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q: cast_or_aim("q")
			KEY_W: cast_or_aim("w")
			KEY_E: cast_or_aim("e")
			KEY_R: cast_or_aim("r")
			KEY_SPACE: act("dep")
			KEY_F: act("feed")
			KEY_G: act("hand")
			KEY_T: act("tp")
			KEY_B: hud.toggle_shop()
			KEY_V: act("item")
