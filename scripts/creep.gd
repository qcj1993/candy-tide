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
	var col: Color = Config.team(team).color if team >= 0 else Color8(0x9a, 0x8a, 0x6a)
	if baby:
		col = col.lightened(0.3)
		scale = Vector2(1.5, 1.5)
	setup_visual(col, radius)
