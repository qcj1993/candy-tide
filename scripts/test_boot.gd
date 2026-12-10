extends Node
# 截图测试：锁血聚拢英雄，验证名牌/玩家标记/血蓝条/飘字

var f := 0
var gathered := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("C:/tmp/godot_shots")
	Game.new_game("gale", 1.0)
	add_child(load("res://scenes/battle.tscn").instantiate())
	# 锁血：没人会死，全员站场供截图
	for h in Game.heroes:
		h.max_hp = 90000.0
		h.hp = 90000.0


func _process(_dt: float) -> void:
	f += 1
	var p = Game.player
	if p != null and not gathered:
		var i := 0
		for h in Game.heroes:
			if h == p:
				continue
			var a := i * TAU / 5.0
			h.position = p.position + Vector2(cos(a), sin(a) * 0.7) * 170.0
			i += 1
		if f > 20:
			gathered = true
	if f % 30 == 0 and p != null:
		p.cd.q = 0.0
		p.cd.e = 0.0
		p.mana = p.mana_base
		Skills.cast_skill(p, "q", p.position + Vector2(300, 0))
		Skills.cast_skill(p, "e", p.position)
		# 给敌方英雄上眩晕/减速，验证状态指示
		for h in Game.heroes:
			if h.team != p.team:
				h.buff.stun = 2.0
				h.do_slow(0.45, 2.0)
				break
	if f in [200, 400]:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/tmp/godot_shots/read_%d.png" % f)
	if f >= 430:
		get_tree().quit()
