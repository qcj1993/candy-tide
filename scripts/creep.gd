class_name Creep
extends Unit
# 小兵 / 野怪（移植自 entities.js Creep）

var lane := 0
var wave := 0
var neutral := false
var baby := false
var candy_drop := 1
var wp := 0
var home := Vector2.ZERO
var camp: Array = []


func setup(o: Dictionary) -> void:
	kind = "creep"
	team = o.team
	neutral = o.get("neutral", false)
	baby = o.get("baby", false)
	unit_name = o.get("name", "小兵")
	position = o.pos
	radius = 18.0
	max_hp = o.max_hp
	dmg_base = o.dmg0
	spd_base = o.spd0
	atk_range = o.range
	candy_drop = o.get("candy_drop", 1)
	lane = o.get("lane", 0)
	wave = o.get("wave", 0)
	home = o.get("home", position)
	hp = max_hp
	_setup_creep_textures()


func _setup_creep_textures() -> void:
	# 天辉=绿史莱姆 g，夜魇=红史莱姆 r，野怪=原色 n
	var pk := "n"
	if not neutral:
		pk = "g" if team == 0 else "r"
	var d := "res://assets/creeps/"
	var move: Array = []
	var idle: Array = []
	var death: Array = []
	for suf in ["", "", "", "l"]:  # 0下 1右 2上 3左（史莱姆只有右向+镜像）
		var mf: Array = []
		for i in range(6):
			mf.append(d + "%s%s%d.png" % [pk, suf, i])
		move.append(mf)
		idle.append([d + "%s%s0.png" % [pk, suf]])
	var df: Array = []
	for i in range(3):
		df.append(d + "%sdie%d.png" % [pk, i])
	death.append(df)
	if baby:
		scale = Vector2(1.5, 1.5)
	setup_textures(move, idle, [], death, Color(1, 1, 1, 0))
