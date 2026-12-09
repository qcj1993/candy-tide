class_name Hero
extends Unit
# 英雄（移植自 entities.js Hero）

var def: Dictionary = {}
var is_player := false
var role := ""
var ai = null
var home := Vector2.ZERO
var hero_id := ""


func setup(def: Dictionary, p_team: int, spawn: Vector2, player: bool) -> void:
	def = def
	hero_id = def.id
	kind = "hero"
	team = p_team
	position = spawn
	home = spawn
	unit_name = def.name
	role = def.role
	is_player = player
	radius = 26.0
	max_hp = def.hp
	dmg_base = def.dmg
	spd_base = def.spd * (1.0 if player else 0.97)
	atk_range = def.range
	mana_base = def.mana
	mana = def.mana
	hp = max_hp
	setup_visual(def.color, radius)
	if not player:
		ai = preload("res://scripts/hero_ai.gd").new()
		ai.h = self


func respawn_unit() -> void:
	dead = false
	var b: Vector2 = Config.team(team).base
	position = b + Vector2(U.randf_range(-60, 60), U.randf_range(-90, 90))
	hp = max_hp_now()
	mana = mana_base
	buff.stun = 0.0
	buff.slow = 0.0
	buff.slow_t = 0.0
	visible = true


func drop_candy(all: bool) -> void:
	var n := candy if all else mini(candy, U.irand(2, 5))
	for i in range(n):
		Game.candies.append({
			"pos": position + Vector2(U.randf_range(-40, 40), U.randf_range(-40, 40)),
			"t": 40.0, "vel": Vector2(U.randf_range(-40, 40), U.randf_range(-40, 40)),
			"fly": null,
		})
	candy -= n
