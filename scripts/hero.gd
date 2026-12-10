class_name Hero
extends Unit
# 英雄（移植自 entities.js Hero）

var def: Dictionary = {}
var is_player := false
var role := ""
var ai = null
var home := Vector2.ZERO
var hero_id := ""


func setup(hdef: Dictionary, p_team: int, spawn: Vector2, player: bool) -> void:
	def = hdef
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
	_setup_hero_textures()
	if not player:
		ai = preload("res://scripts/hero_ai.gd").new()
		ai.h = self


func _setup_hero_textures() -> void:
	var d := "res://assets/heroes/%s/" % hero_id
	var move: Array = []
	var idle: Array = []
	var atk: Array = []
	for suf in ["d", "r", "u", "l"]:
		var mf: Array = []
		for i in range(4):
			mf.append(d + "walk_%s%d.png" % [suf, i])
		move.append(mf)
		idle.append([d + "idle_%s.png" % suf])
		atk.append([d + "atk_%s.png" % suf])
	setup_textures(move, idle, atk, [], Color(1, 1, 1, 0))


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
