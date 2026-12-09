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

var cd := {"q": 0.0, "w": 0.0, "e": 0.0, "r": 0.0, "atk": 0.0, "item": 0.0}
var buff := {
	"stun": 0.0, "silence": 0.0, "slow": 0.0, "slow_t": 0.0,
	"haste": 0.0, "haste_spd": 0.0, "dr": 0.0,
	"shield": 0.0, "shield_t": 0.0, "invis": 0.0, "mark": 0.0,
}

var sprite: Sprite2D
var hpbar_bg: ColorRect
var hpbar_fg: ColorRect
var team_ring: Node2D   # 占位视觉（正式素材到位后替换为贴图动画）


func _ready() -> void:
	z_index = 10
	_build_placeholder_visual()


func _build_placeholder_visual() -> void:
	# 临时视觉：队伍色圆底 + 英雄色身体 + 血条。正式美术素材将替换此处。
	team_ring = Node2D.new()
	add_child(team_ring)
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


func setup_visual(body_color: Color, r: float) -> void:
	var size := int(r * 2)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := r - 0.5
	for y in range(size):
		for x in range(size):
			var px := float(x) - cx
			var py := float(y) - cx
			var d: float = Vector2(px, py).length()
			var c := Color(0, 0, 0, 0)
			match kind:
				"creep":
					# 菱形小兵
					if absf(px) + absf(py) < r:
						c = body_color.darkened(clamp((d / r) * 0.5, 0, 0.5))
						if absf(px) + absf(py) > r - 1.6:
							c = body_color.darkened(0.7)
				"bld":
					if is_vat:
						# 糖罐：圆肚 + 窄颈 + 金盖
						var jar := pow(px / (r * 0.80), 2) + pow((py - r * 0.12) / (r * 0.78), 2) < 1.0
						var neck := absf(px) < r * 0.34 and py < -r * 0.52 and py >= -r * 0.78
						var lid := absf(px) < r * 0.46 and py >= -r * 0.98 and py < -r * 0.78
						if jar or neck:
							c = body_color.darkened(clamp((absf(py) / r) * 0.45, 0, 0.45))
						elif lid:
							c = Color(0.82, 0.62, 0.28).darkened(clamp((absf(px) / r), 0, 0.4))
						if jar and pow(px / (r * 0.66), 2) + pow((py - r * 0.12) / (r * 0.64), 2) >= 1.0:
							c = c.darkened(0.5)  # 罐壁描边
						if jar and px < -r * 0.2 and px > -r * 0.5 and absf(py - r * 0.1) < r * 0.3:
							c = c.lightened(0.28)  # 高光
					else:
						# 糖井：石塔 + 垛口
						var tower := absf(px) < r * 0.62 and py > -r * 0.55 and py < r * 0.95
						var topw := absf(px) < r * 0.8 and py >= -r * 0.9 and py < -r * 0.55
						var cren := topw and (absf(fposmod(px + r * 0.8, r * 0.64)) > r * 0.32 or absf(px) > r * 0.62)
						if tower or cren:
							c = body_color.darkened(clamp((absf(py) / r) * 0.35, 0, 0.35))
							if absf(px) > r * 0.52 and py > -r * 0.55:
								c = c.darkened(0.45)
							if cren and absf(fposmod(px + r * 0.8, r * 0.64)) <= r * 0.42 and absf(px) <= r * 0.62:
								c = c.lightened(0.18)
				"rosh":
					# 巨兽：圆体 + 锯齿轮廓
					var jag := r * (0.94 + 0.08 * cos(atan2(py, px) * 9.0))
					if d < jag:
						c = body_color.darkened(clamp((d / r) * 0.5, 0, 0.5))
						if d > jag - 2.2:
							c = Color(0.1, 0.05, 0.05)
				_:
					# 英雄：圆体 + 描边
					if d < r:
						c = body_color.darkened(clamp((d / r) * 0.45, 0, 0.45))
						if d > r - 2.0:
							c = body_color.darkened(0.65)
						if d < r * 0.45 and py < 0:
							c = c.lightened(0.22)
			if c.a > 0:
				img.set_pixel(x, y, c)
	sprite.texture = ImageTexture.create_from_image(img)
	_refresh_hpbar()


func _process(_dt: float) -> void:
	_refresh_hpbar()


func _refresh_hpbar() -> void:
	if hpbar_fg == null:
		return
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
	var m := max_hp + (level - 1) * 46.0 + (220.0 if has_item("ring") else 0.0)
	m *= maxf(0.12, 1.0 - candy * Config.CARRY_HP_PENALTY)
	return m


func dmg_now() -> float:
	var d := dmg_base + (level - 1) * 5.0
	if has_item("blade"):
		d += 20.0
	return d


func spd() -> float:
	var s := spd_base
	if buff.slow_t > 0:
		s *= 1.0 - buff.slow
	if buff.haste > 0:
		s *= 1.0 + buff.haste_spd
	if has_item("boots"):
		s *= 1.14
	return s


func has_item(id: String) -> bool:
	return id in items


func is_targetable(by_team: int) -> bool:
	return not dead and not (buff.invis > 0 and by_team != team)


func tick(dt: float) -> void:
	for k in cd:
		cd[k] = maxf(0.0, cd[k] - dt)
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
	var cap: int = Config.LEVEL_CAP[Game.round_i - 1]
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
