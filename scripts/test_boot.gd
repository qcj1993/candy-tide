extends Node
# 截图测试（暗潮 v4）：强制进入第 5 波 BOSS 交战，验证
# 3 路兵线 / 糖塔 / 基地 / BOSS 海妖 / 名牌血条 / 升级商店面板。

var f := 0
var gathered := false
var battle: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("C:/tmp/godot_shots")
	Game.new_game("bulwark", 1.0)
	battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	# 锁血：全员站场供截图
	for h in Game.heroes:
		h.max_hp = 90000.0
		h.hp = 90000.0
	# 直接跳到第 5 波（BOSS 波）交战
	Game.round_i = 4
	Game._start_intermission(0.1)
	Game._start_wave()
	Game.player.position = Vector2(1620, 850)
	Game.player.candy = 40


func _process(_dt: float) -> void:
	f += 1
	var p = Game.player
	if p != null and not gathered:
		# 聚拢敌兵到玩家前方混战
		var i := 0
		for c in Game.creeps:
			if c.dead:
				continue
			c.position = p.position + Vector2(140 + (i % 5) * 52.0, -130 + (i / 5) * 60.0)
			i += 1
		if Game.roshan != null:
			Game.roshan.position = p.position + Vector2(430, -40)
			Game.roshan.target = p
		# 队友站位
		var j := 0
		for h in Game.heroes:
			if h == p:
				continue
			h.position = p.position + Vector2(-120 - j * 60.0, -140 + j * 120.0)
			j += 1
		if f > 20:
			gathered = true
	if f % 30 == 0 and p != null:
		p.cd.q = 0.0
		p.cd.w = 0.0
		p.mana = p.mana_base
		Skills.cast_skill(p, "q", p.position + Vector2(260, 0))
		Skills.cast_skill(p, "w", p.position)
		for c in Game.creeps:
			if not c.dead:
				c.do_stun(2.0)
				break
	if f == 380:
		battle.hud.toggle_shop()   # 打开升级商店面板
	if f in [200, 400]:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/tmp/godot_shots/wave_%d.png" % f)
	if f >= 430:
		get_tree().quit()
