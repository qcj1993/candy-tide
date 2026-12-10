class_name Unit
extends Node2D
# 单位基类（移植自 entities.js Unit）

var kind := "unit"          # hero / creep / bld / rosh
var is_vat := false         # 建筑子类的糖罐标记（基类占位，供视觉分支使用）
var team := -1
var unit_name := ""
var radius := 20.0
var max_hp := 100.0
var dmg_base := 10.0
var spd_base := 0.0
var atk_range := 100.0
var mana_base := 0.0

var hp := 100.0
var mana := 0.0
var level := 1
var xp := 0.0
var gold := 600
var candy := 0
var items: Array[String] = []

var dead := false
var dead_t := 0.0
var respawn_t := 0.0
var kills := 0
var deposited := 0
var face := 1.0
var aggro = null          # 反击仇恨目标（creep 专用，基类占位供 take() 通用赋值）
var aggro_t := 0.0

var cd := {"q": 0.0, "w": 0.0, "e": 0.0, "r": 0.0, "atk": 0.0, "item": 0.0}
var buff := {
	"stun": 0.0, "silence": 0.0, "slow": 0.0, "slow_t": 0.0,
	"haste": 0.0, "haste_spd": 0.0, "dr": 0.0,
	"shield": 0.0, "shield_t": 0.0, "invis": 0.0, "mark": 0.0,
}

var sprite: Sprite2D
var hpbar_bg: ColorRect
var hpbar_fg: ColorRect
var mpbar_bg: ColorRect
var mpbar_fg: ColorRect
var shadow: Node2D        # 脚下椭圆阴影（每帧重绘）
var tex_move: Array = []  # 贴图动画：[dir][frame] -> Texture2D（dir: 0下 1右 2上 3左）
var tex_idle: Array = []
var tex_attack: Array = []
var tex_death: Array = []
var anim_t := 0.0
var anim_f := 0
var atk_anim_t := 0.0
var last_pos := Vector2.ZERO
var base_mod := Color(1, 1, 1, 1)   # 基准 modulate（受击闪色后需还原）
var base_scale := Vector2.ONE       # 基准 sprite 缩放
var hit_t := 0.0                    # 受击闪红计时
const HIT_FLASH := 0.16


func _ready() -> void:
	z_index = 10
	_build_visual()


func _build_visual() -> void:
	shadow = Node2D.new()
	shadow.set_script(preload("res://scripts/unit_shadow.gd"))
	add_child(shadow)
	sprite = Sprite2D.new()
	add_child(sprite)
	hpbar_bg = ColorRect.new()
	hpbar_bg.color = Color(0.05, 0.05, 0.05, 0.85)
	hpbar_bg.offset_left = -24
	hpbar_bg.offset_top = -radius - 18
	hpbar_bg.offset_right = 24
	hpbar_bg.offset_bottom = -radius - 12
	add_child(hpbar_bg)
	hpbar_fg = ColorRect.new()
	hpbar_fg.color = Color(0.45, 0.9, 0.4)
	hpbar_fg.offset_left = -23
	hpbar_fg.offset_top = -radius - 17
	hpbar_fg.offset_right = 23
	hpbar_fg.offset_bottom = -radius - 13
	add_child(hpbar_fg)
	# 蓝条（仅英雄显示，_ready 时属性未注入故始终创建）
	mpbar_bg = ColorRect.new()
	mpbar_bg.color = Color(0.05, 0.05, 0.08, 0.8)
	add_child(mpbar_bg)
	mpbar_fg = ColorRect.new()
	mpbar_fg.color = Color(0.35, 0.55, 0.95)
	add_child(mpbar_fg)


# ---------- 贴图视觉（Kenney CC0 素材，序列帧动画） ----------
var visual_top := 0.0  # 视觉顶端（节点空间），血条贴它上方


func _align_sprite() -> void:
	# 脚底对齐阴影：贴图底边放在局部 y = r*0.55，血条移到贴图头顶
	var tex: Texture2D = sprite.texture
	var sy: float = sprite.scale.y
	var bottom := radius * 0.55
	if tex == null:
		visual_top = -radius - 18
	else:
		var tex_h := float(tex.get_height())
		sprite.offset = Vector2(0.0, bottom - tex_h * sy * 0.5)
		visual_top = bottom - tex_h * sy
	hpbar_bg.offset_top = visual_top - 16
	hpbar_bg.offset_bottom = visual_top - 10
	hpbar_fg.offset_top = visual_top - 15
	hpbar_fg.offset_bottom = visual_top - 11
	if mpbar_bg != null:
		var show_mp := mana_base > 0
		mpbar_bg.visible = show_mp
		mpbar_fg.visible = show_mp
		mpbar_bg.offset_left = -24
		mpbar_bg.offset_right = 24
		mpbar_bg.offset_top = visual_top - 9
		mpbar_bg.offset_bottom = visual_top - 5
		mpbar_fg.offset_left = -23
		mpbar_fg.offset_right = -23 + 46.0 * clampf(mana / maxf(mana_base, 1.0), 0, 1)
		mpbar_fg.offset_top = visual_top - 8
		mpbar_fg.offset_bottom = visual_top - 6


func setup_textures(move: Array, idle: Array, attack: Array, death: Array, tint: Color) -> void:
	# move/idle/attack/death: 长度 4 的数组（0下 1右 2上 3左），元素为路径字符串数组
	tex_move = _pack_dirs(move)
	tex_idle = _pack_dirs(idle)
	tex_attack = _pack_dirs(attack)
	tex_death = _pack_dirs(death)
	if tint.a > 0:
		sprite.modulate = tint
	base_mod = sprite.modulate
	if tex_idle.size() > 0 and tex_idle[0].size() > 0:
		sprite.texture = tex_idle[0][0]
	elif tex_move.size() > 0 and tex_move[0].size() > 0:
		sprite.texture = tex_move[0][0]
	base_scale = sprite.scale
	_align_sprite()
	last_pos = global_position
	_refresh_hpbar()


func setup_static(path: String, tint: Color, sprite_scale: float) -> void:
	sprite.texture = load(path)
	if tint.a > 0:
		sprite.modulate = tint
	base_mod = sprite.modulate
	sprite.scale = Vector2(sprite_scale, sprite_scale)
	base_scale = sprite.scale
	_align_sprite()
	_refresh_hpbar()


func visual_top_abs() -> float:
	# 视觉顶端到单位原点的距离（世界坐标，正值）
	return global_position.y - to_global(Vector2(0, visual_top)).y


func flash_hit() -> void:
	hit_t = HIT_FLASH


func _hit_visual(dt: float) -> void:
	if hit_t <= 0.0:
		return
	hit_t -= dt
	var k := clampf(hit_t / HIT_FLASH, 0.0, 1.0)
	sprite.modulate = base_mod * Color(1.0 + k, 1.0 - k * 0.55, 1.0 - k * 0.55)
	var s := 1.0 + 0.12 * k
	sprite.scale = base_scale * s
	if hit_t <= 0.0:
		sprite.modulate = base_mod
		sprite.scale = base_scale


func _pack_dirs(dirs: Array) -> Array:
	var out: Array = []
	if dirs.is_empty():
		return out
	for d in dirs:
		var frames: Array = []
		for p in d:
			frames.append(load(p))
		out.append(frames)
	return out


func play_death() -> void:
	if not tex_death.is_empty() and tex_death[0].size() > 0:
		death_t = 0.001
		vdir = 1
	else:
		visible = false


var death_t := -1.0


func _process(dt: float) -> void:
	_refresh_hpbar()
	if shadow != null:
		shadow.queue_redraw()
	_hit_visual(dt)
	_anim(dt)


var vdir := 1
var prev_cd_atk := 0.0


func _anim(dt: float) -> void:
	if death_t >= 0.0:
		death_t += dt
		var fr: Array = tex_death[0]
		var i := mini(int(death_t * 9.0), fr.size() - 1)
		sprite.texture = fr[i]
		if death_t > float(fr.size()) / 9.0 + 0.15:
			visible = false
			death_t = -1.0
		return
	# 普攻触发：cd.atk 被重置时插播攻击帧
	if cd.atk > prev_cd_atk + 0.001 and not tex_attack.is_empty():
		atk_anim_t = 0.26
	prev_cd_atk = cd.atk
	var moving := global_position.distance_to(last_pos) > 0.6
	var dir := _facing_dir()
	if atk_anim_t > 0.0:
		atk_anim_t -= dt
		if tex_attack.size() > dir and tex_attack[dir].size() > 0:
			sprite.texture = tex_attack[dir][0]
			return
	if tex_move.size() == 0 or tex_move[dir].size() == 0:
		return
	if moving:
		anim_t += dt
		var frames: Array = tex_move[dir]
		sprite.texture = frames[int(anim_t * 8.0) % frames.size()]
	else:
		anim_t = 0.0
		if tex_idle.size() > dir and tex_idle[dir].size() > 0:
			sprite.texture = tex_idle[dir][0]


func _facing_dir() -> int:
	var delta := global_position - last_pos
	if delta.length() > 0.6:
		if absf(delta.x) >= absf(delta.y):
			vdir = 1 if delta.x >= 0 else 3
		else:
			vdir = 0 if delta.y >= 0 else 2
		last_pos = global_position
	return vdir


func _refresh_hpbar() -> void:
	if hpbar_fg == null:
		return
	# 死亡（含死亡动画播放中）不显示血蓝条，避免黑色条残留
	hpbar_bg.visible = not dead
	hpbar_fg.visible = not dead
	if mpbar_bg != null and mana_base > 0:
		mpbar_bg.visible = not dead
		mpbar_fg.visible = not dead
	if dead:
		return
	if mpbar_fg != null and mana_base > 0:
		mpbar_fg.offset_right = -23 + 46.0 * clampf(mana / maxf(mana_base, 1.0), 0, 1)
	var ratio := clampf(hp / max_hp_now(), 0, 1)
	hpbar_fg.offset_right = -23 + 46.0 * ratio
	if team == Game.player_team():
		hpbar_fg.color = Color(0.45, 0.9, 0.4)
	elif team == 1 - Game.player_team():
		hpbar_fg.color = Color(0.95, 0.42, 0.35)
	else:
		hpbar_fg.color = Color(0.85, 0.75, 0.35)


# ---------- 属性 ----------
func max_hp_now() -> float:
	return max_hp + (level - 1) * 46.0 + (220.0 if has_item("ring") else 0.0) + 140.0 * up("hp")


func dmg_now() -> float:
	var d := dmg_base + (level - 1) * 5.0
	if has_item("blade"):
		d += 20.0
	return d * (1.0 + 0.15 * up("dmg"))


func spd() -> float:
	var s := spd_base
	if buff.slow_t > 0:
		s *= 1.0 - buff.slow
	if buff.haste > 0:
		s *= 1.0 + buff.haste_spd
	if has_item("boots"):
		s *= 1.14
	s *= 1.0 + 0.07 * up("spd")
	return s


func has_item(id: String) -> bool:
	return id in items


# ---------- 糖果升级（暗潮商店档位） ----------
var upg := {}


func up(id: String) -> int:
	return upg.get(id, 0)


func atk_cd() -> float:
	return Config.ATK_CD / (1.0 + 0.12 * up("aspd"))


func atk_range_now() -> float:
	return atk_range + 28.0 * up("rng")


func skill_mul() -> float:
	return 1.0 + 0.2 * up("skill")


func is_targetable(by_team: int) -> bool:
	return not dead and not (buff.invis > 0 and by_team != team)


func tick(dt: float) -> void:
	for k in cd:
		cd[k] = maxf(0.0, cd[k] - dt)
	if aggro_t > 0:
		aggro_t -= dt
		if aggro_t <= 0:
			aggro = null
	for k in ["stun", "silence", "haste", "invis", "mark"]:
		buff[k] = maxf(0.0, buff[k] - dt)
	if buff.slow_t > 0:
		buff.slow_t -= dt
		if buff.slow_t <= 0:
			buff.slow = 0.0
	if buff.shield_t > 0:
		buff.shield_t -= dt
		if buff.shield_t <= 0:
			buff.shield = 0.0
			if buff.haste <= 0:
				buff.dr = 0.0
	if mana_base > 0 and mana < mana_base:
		mana = minf(mana_base, mana + (3.0 + level * 0.4) * dt)
	if hp < max_hp_now():
		hp = minf(max_hp_now(), hp + (2.5 + level * 0.5) * dt)


func take(dmg: float, src) -> float:
	if dead:
		return 0.0
	# 敌兵被攻击 → 短期反击仇恨（被打不还手不合理）
	if kind == "creep" and src != null and is_instance_valid(src) and src != self and not get("neutral"):
		aggro = src
		aggro_t = 3.0
	flash_hit()
	var d: float = dmg * (1.0 - buff.dr)
	if buff.shield > 0:
		var a := minf(buff.shield, d)
		buff.shield -= a
		d -= a
	hp -= d
	if buff.invis > 0 and dmg > 0:
		buff.invis = 0.0
	if hp <= 0:
		Game.kill_unit(self, src)
	return d


func do_stun(t: float) -> void:
	buff.stun = maxf(buff.stun, t)


func do_slow(v: float, t: float) -> void:
	buff.slow = maxf(buff.slow, v)
	buff.slow_t = maxf(buff.slow_t, t)


func gain_xp(v: float) -> void:
	var cap: int = Config.LEVEL_MAX
	if level >= cap:
		return
	xp += v
	while xp >= xp_next() and level < cap:
		xp -= xp_next()
		level += 1
		hp += 46.0
		Game.fx_text(position, "Lv%d" % level, Color("#ffe08a"))


func xp_next() -> float:
	return 90.0 + level * 55.0
