extends CanvasLayer
# HUD：虚拟摇杆 + 技能键 + 功能键 + 顶栏比分 + 日志（移动端优先）

const JOY_R := 62.0

var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_vec := Vector2.ZERO
var joy_visual: Control

var skill_btns := {}
var act_btns := {}
var score_label: Label
var time_label: Label
var candy_label: Label
var log_box: VBoxContainer
var overlay: Control

var battle: Node2D:
	get:
		return get_parent()


func _ready() -> void:
	layer = 10
	# 摇杆视觉（自绘控件）
	joy_visual = JoyVis.new()
	joy_visual.hud = self
	joy_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_visual.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(joy_visual)
	# 顶栏
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 8
	add_child(top)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 22)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(score_label)
	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 26)
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(time_label)
	candy_label = Label.new()
	candy_label.add_theme_font_size_override("font_size", 22)
	candy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	candy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(candy_label)
	# 日志
	log_box = VBoxContainer.new()
	log_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	log_box.offset_left = 12
	log_box.offset_top = 48
	add_child(log_box)
	# 技能/功能键
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var keys := ["q", "w", "e", "r"]
	for i in range(4):
		var b := _make_btn(keys[i].to_upper(), 74)
		b.add_theme_font_size_override("font_size", 15)
		b.position = Vector2(vs.x - 190 + (i % 2) * 84, vs.y - 170 + (i / 2) * 84)
		b.pressed.connect(func(): battle.cast_or_aim(keys[i]))
		add_child(b)
		skill_btns[keys[i]] = b
	_build_skill_info(vs)
	var acts := {"tp": "回城", "item": "闪现"}
	var ai := 0
	for k in acts:
		var b := _make_btn(acts[k], 58)
		b.position = Vector2(vs.x - 366 + (ai % 3) * 66, vs.y - 130 + (ai / 3) * 66)
		b.pressed.connect(func(): battle.act(k))
		add_child(b)
		act_btns[k] = b
		ai += 1
	# 升级商店按钮 + 面板
	var sb := _make_btn("升级\nB", 58)
	sb.position = Vector2(vs.x - 366, vs.y - 196)
	sb.pressed.connect(toggle_shop)
	add_child(sb)
	_build_shop(vs)
	# 结算遮罩
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0.72)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(panel)
	var ob := VBoxContainer.new()
	ob.set_anchors_preset(Control.PRESET_CENTER)
	ob.offset_left = -220
	ob.offset_top = -140
	ob.offset_right = 220
	ob.offset_bottom = 140
	overlay.add_child(ob)
	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ob.add_child(title)
	var detail := Label.new()
	detail.name = "Detail"
	detail.add_theme_font_size_override("font_size", 22)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ob.add_child(detail)
	var btn := Button.new()
	btn.text = "继续"
	btn.custom_minimum_size = Vector2(160, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func(): overlay.visible = false)
	ob.add_child(btn)
	Game.log_message.connect(_on_log)
	Game.round_banner.connect(_on_round_banner)
	Game.game_over.connect(_on_game_over)


func _make_btn(text: String, size: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(size, size)
	b.add_theme_font_size_override("font_size", int(size * 0.36))
	return b


# ---------- 技能说明面板 ----------
var skill_panel: PanelContainer
var skill_rows := {}
var skill_toggle: Button
var _cur_hero_id := ""


func _build_skill_info(vs: Vector2) -> void:
	skill_panel = PanelContainer.new()
	skill_panel.visible = false
	skill_panel.position = Vector2(vs.x - 470, vs.y - 410)
	add_child(skill_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	skill_panel.add_child(vb)
	for k in ["q", "w", "e", "r"]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.custom_minimum_size = Vector2(440, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
		skill_rows[k] = l
	skill_toggle = _make_btn("说明", 52)
	skill_toggle.position = Vector2(vs.x - 274, vs.y - 196)
	skill_toggle.pressed.connect(func(): skill_panel.visible = not skill_panel.visible)
	add_child(skill_toggle)


func _refresh_skill_texts(p) -> void:
	if p == null or p.def.is_empty():
		return
	if p.hero_id != _cur_hero_id:
		_cur_hero_id = p.hero_id
		for k in ["q", "w", "e", "r"]:
			var sd: Dictionary = p.def[k]
			(skill_rows[k] as Label).text = "[%s] %s：%s" % [k.to_upper(), sd.name, Config.skill_desc(sd)]
			(skill_rows[k] as Label).add_theme_color_override("font_color",
				Color("#ffd76b") if k == "r" else Color("#cfe3cf"))


# ---------- 商店 ----------
var shop_panel: Control
var shop_rows := {}
var gold_label: Label


func _build_shop(vs: Vector2) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.position = Vector2(16, 96)
	shop_panel.visible = false
	add_child(shop_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	shop_panel.add_child(vb)
	gold_label = Label.new()
	gold_label.add_theme_font_size_override("font_size", 20)
	gold_label.add_theme_color_override("font_color", Color("#ffd76b"))
	vb.add_child(gold_label)
	for it in Config.UPGRADES:
		var b := Button.new()
		b.text = "%s Lv0/%d · %d糖\n%s" % [it.name, it.costs.size(), it.costs[0], it.desc]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 60)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): Game.buy_upgrade(it.id))
		vb.add_child(b)
		shop_rows[it.id] = b


func toggle_shop() -> void:
	shop_panel.visible = not shop_panel.visible


func _update_shop() -> void:
	if not shop_panel.visible:
		return
	var p = Game.player
	if p == null:
		return
	gold_label.text = "我的糖果 %d（波间随时可买）" % p.candy
	for it in Config.UPGRADES:
		var b: Button = shop_rows[it.id]
		var lv: int = p.up(it.id)
		if lv >= it.costs.size():
			b.text = "%s Lv%d · 已满级" % [it.name, lv]
			b.disabled = true
			b.modulate = Color(0.5, 0.7, 0.5, 0.9)
		else:
			var cost: int = it.costs[lv]
			b.text = "%s Lv%d→%d · %d糖\n%s" % [it.name, lv, lv + 1, cost, it.desc]
			b.disabled = p.candy < cost
			b.modulate = Color(1, 1, 1, 1) if p.candy >= cost else Color(0.6, 0.6, 0.6, 0.8)


func joystick_vector() -> Vector2:
	return joy_vec


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != "play":
		return
	if event is InputEventScreenTouch:
		var vs: Vector2 = get_viewport().get_visible_rect().size
		if event.pressed:
			if joy_id == -1 and event.position.x < vs.x * 0.5 and event.position.y > vs.y * 0.3:
				joy_id = event.index
				joy_origin = event.position
				joy_pos = event.position
				joy_vec = Vector2.ZERO
		elif event.index == joy_id:
			joy_id = -1
			joy_vec = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == joy_id:
		joy_pos = event.position
		var d := joy_pos - joy_origin
		if d.length() > JOY_R:
			d = d.normalized() * JOY_R
		joy_vec = d / JOY_R
	# 桌面调试：鼠标当摇杆
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var vs2: Vector2 = get_viewport().get_visible_rect().size
		if event.pressed and joy_id == -1 and event.position.x < vs2.x * 0.5 and event.position.y > vs2.y * 0.3:
			joy_id = 999
			joy_origin = event.position
			joy_pos = event.position
		elif not event.pressed and joy_id == 999:
			joy_id = -1
			joy_vec = Vector2.ZERO
	elif event is InputEventMouseMotion and joy_id == 999:
		joy_pos = event.position
		var d2 := joy_pos - joy_origin
		if d2.length() > JOY_R:
			d2 = d2.normalized() * JOY_R
		joy_vec = d2 / JOY_R


func _process(_dt: float) -> void:
	# 顶栏数据
	var p = Game.player
	if p != null:
		score_label.text = "波次 %d/%d · 总糖 %d" % [Game.round_i, Config.TOTAL_WAVES, Game.candy_total]
		if Game.phase == "inter":
			time_label.text = "备战 %ds（买升级）" % maxi(0, int(Game.t))
			time_label.add_theme_color_override("font_color", Color("#8fd3ff"))
		else:
			var alive := 0
			for c in Game.creeps:
				if not c.dead and not c.neutral:
					alive += 1
			if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
				alive += 1
			time_label.text = "交战中 · 敌剩 %d" % alive
			time_label.add_theme_color_override("font_color", Color("#ff9a8f"))
		candy_label.text = "我持糖 %d · 基地 %d%%" % [p.candy,
			int(100.0 * (Game.base.hp / maxf(Game.base.max_hp0, 1.0))) if Game.base != null and is_instance_valid(Game.base) else 0]
	# 技能冷却显示（带技能名）
	_refresh_skill_texts(p)
	for k in skill_btns:
		var b: Button = skill_btns[k]
		var cdv: float = p.cd[k] if p != null else 0.0
		b.modulate = Color(1, 1, 1, 1) if cdv <= 0 else Color(0.5, 0.5, 0.5, 0.8)
		var sname: String = ""
		if p != null and not p.def.is_empty() and k in p.def:
			sname = p.def[k].name
		if cdv > 0:
			b.text = "%s\n%s\n%d" % [k.to_upper(), sname, ceili(cdv)]
		else:
			b.text = "%s\n%s" % [k.to_upper(), sname]
	# 摇杆视觉刷新
	joy_visual.visible = joy_id != -1
	if joy_id != -1:
		joy_visual.queue_redraw()
	_update_shop()
	# 闪现道具冷却
	if p != null and "item" in act_btns:
		var ib: Button = act_btns["item"]
		var icd: float = p.cd.item
		ib.modulate = Color(1, 1, 1, 1) if icd <= 0 else Color(0.5, 0.5, 0.5, 0.8)
		ib.text = ("闪现\n%d" % ceili(icd)) if icd > 0 else "闪现"


func _on_log(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", color)
	log_box.add_child(l)
	while log_box.get_child_count() > 6:
		log_box.get_child(0).free()
	l.create_tween().tween_property(l, "modulate:a", 0.0, 4.5).set_delay(4.0)
	l.create_tween().tween_callback(l.queue_free).set_delay(4.6)


func _on_round_banner(result: Dictionary) -> void:
	var title: Label = overlay.find_child("Title", true, false)
	var detail: Label = overlay.find_child("Detail", true, false)
	title.text = "第 %d 波守住！" % result.round
	detail.text = "累计糖果 %d\n抓紧备战，按 B 买升级！" % result.a
	# 波间横幅短暂显示后自动收起（不打断商店操作）
	overlay.visible = true
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func(): overlay.visible = false)


func _on_game_over() -> void:
	overlay.visible = true
	var r: Dictionary = Game.round_result
	var title: Label = overlay.find_child("Title", true, false)
	var detail: Label = overlay.find_child("Detail", true, false)
	var win: bool = r.get("win", false)
	title.text = "防守成功！" if win else "基地失守……"
	detail.text = "坚守 %d/%d 波 · 累计糖果 %d" % [r.get("waves", 0), Config.TOTAL_WAVES, r.get("candy", 0)]
	var btn: Button = overlay.find_child("Button", true, false)
	if btn != null:
		btn.text = "回主菜单"
		btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))


# ---------- 摇杆自绘控件 ----------
class JoyVis:
	extends Control
	const JR := 62.0
	var hud  # 指向外层 Hud

	func _draw() -> void:
		if hud == null or hud.joy_id == -1:
			return
		var o: Vector2 = hud.joy_origin
		draw_circle(o, JR, Color(0.05, 0.08, 0.06, 0.45))
		draw_arc(o, JR, 0, TAU, 48, Color(0.55, 0.8, 0.6, 0.6), 2.0)
		draw_circle(o, 10.0, Color(0.55, 0.8, 0.6, 0.7))
		var k: Vector2 = hud.joy_pos - o
		if k.length() > JR:
			k = k.normalized() * JR
		draw_circle(o + k, 22.0, Color(0.85, 0.95, 0.85, 0.55))
		draw_arc(o + k, 22.0, 0, TAU, 32, Color(0.9, 1.0, 0.9, 0.9), 2.0)
