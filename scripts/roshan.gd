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
	scale = Vector2(2.2, 2.2)
	setup_visual(Color8(0xb8, 0x5a, 0x7a), radius / scale.x)
	radius = 46.0
