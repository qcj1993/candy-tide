class_name Roshan
extends Unit
# 肉山（移植自 entities.js Roshan）

var demand := 0
var feed := 0
var target = null
var enraged := false
var state := "walk"
var state_t := 0.0
var aura_t := 0.0
var last_victim = null
var last_team := -1
var rosh_dmg := 0.0


func setup(x: Vector2, round_i: int) -> void:
	kind = "rosh"
	team = -1
	position = x
	unit_name = "肉山"
	radius = 46.0
	max_hp = 2200.0 + round_i * 1200.0
	dmg_base = 110.0 + round_i * 40.0
	spd_base = 205.0
	atk_range = 210.0
	hp = max_hp
	scale = Vector2(1.8, 1.8)
	var d := "res://assets/rosh/"
	var move: Array = []
	var idle: Array = []
	var death: Array = []
	for suf in ["w", "w", "w", "wl"]:  # 0下 1右 2上 3左
		var mf: Array = []
		for i in range(6):
			mf.append(d + "%s%d.png" % [suf, i])
		move.append(mf)
		idle.append([d + "%s0.png" % suf])
	var df: Array = []
	for i in range(3):
		df.append(d + "die%d.png" % i)
	death.append(df)
	setup_textures(move, idle, [], death, Color(1, 1, 1, 0))
	radius = 46.0
