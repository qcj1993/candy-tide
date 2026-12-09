class_name Building
extends Unit
# 糖罐 / 糖井（移植自 entities.js Building）

var lane := -1
var atk_t := 0.0
var max_hp0 := 0.0


func setup(o: Dictionary) -> void:
	kind = "bld"
	team = o.team
	is_vat = o.get("is_vat", false)
	lane = o.get("lane", -1)
	unit_name = o.get("name", "糖井")
	position = o.pos
	radius = o.r
	max_hp = o.hp
	max_hp0 = o.hp
	dmg_base = o.get("atk", 0.0)
	atk_range = o.get("atk_range", 0.0)
	spd_base = 0.0
	hp = max_hp
	# 建筑视觉：更大更亮的底座
	scale = Vector2(1.6, 1.6) if is_vat else Vector2(1.25, 1.25)
	var col: Color = Config.team(team).color
	setup_visual(col, radius / maxf(scale.x, 1.0))
	radius = o.r  # 碰撞半径保持逻辑值


func respawn_unit() -> void:
	if is_vat:
		return
	dead = false
	hp = max_hp0
	visible = true
