extends Control
# 主菜单：标题 + 选英雄 + 难度 + 开战


var selected := "gale"
var diff := 1.0
var hero_btns := {}
var diff_btns := {}
var desc_label: Label
var skills_label: Label


func _ready() -> void:
	# 暗色背景
	var bg := ColorRect.new()
	bg.color = Color8(0x10, 0x16, 0x12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_top = 24
	root.offset_right = -40
	root.offset_bottom = -24
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var title := Label.new()
	title.text = "糖果暗潮 · CANDY TIDE"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#ffd76b"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var sub := Label.new()
	sub.text = "守卫糖果基地 · 守住 20 波糖果军团 · 每 5 波一个 BOSS"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#8a9a8a"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)

	# 英雄网格
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	root.add_child(grid)
	for h in Config.HEROES:
		var b := Button.new()
		b.text = "%s\n%s" % [h.name, h.role]
		b.custom_minimum_size = Vector2(210, 100)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_constant_override("icon_max_width", 52)
		b.icon = load("res://assets/heroes/%s/idle_d.png" % h.id)
		b.expand_icon = false
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.modulate = h.color.lightened(0.25)
		b.pressed.connect(_select.bind(h.id))
		grid.add_child(b)
		hero_btns[h.id] = b

	desc_label = Label.new()
	desc_label.add_theme_font_size_override("font_size", 18)
	desc_label.add_theme_color_override("font_color", Color("#cfe3cf"))
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(desc_label)

	skills_label = Label.new()
	skills_label.add_theme_font_size_override("font_size", 15)
	skills_label.add_theme_color_override("font_color", Color("#9db8a8"))
	skills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skills_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(skills_label)

	# 难度
	var dr := HBoxContainer.new()
	dr.alignment = BoxContainer.ALIGNMENT_CENTER
	dr.add_theme_constant_override("separation", 16)
	root.add_child(dr)
	var diffs := {"easy": ["手下留情", 0.65], "normal": ["公平对决", 1.0], "hard": ["噩梦难度", 1.45]}
	for k in diffs:
		var b := Button.new()
		b.text = diffs[k][0]
		b.custom_minimum_size = Vector2(150, 52)
		b.pressed.connect(_set_diff.bind(k))
		dr.add_child(b)
		diff_btns[k] = b

	# 开战
	var go := Button.new()
	go.text = "开 战"
	go.custom_minimum_size = Vector2(260, 68)
	go.add_theme_font_size_override("font_size", 28)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(_start)
	root.add_child(go)

	_select("gale")
	_set_diff("normal")


func _select(id: String) -> void:
	selected = id
	for k in hero_btns:
		var b: Button = hero_btns[k]
		b.modulate = (Config.hero_by_id(k).color.lightened(0.25)) if k == id else Color(0.55, 0.55, 0.55, 0.75)
	var h := Config.hero_by_id(id)
	desc_label.text = "%s — %s" % [h.name, h.desc]
	var lines: Array[String] = []
	for key in ["q", "w", "e", "r"]:
		var sd: Dictionary = h[key]
		lines.append("[%s] %s：%s" % [key.to_upper(), sd.name, Config.skill_desc(sd)])
	skills_label.text = "\n".join(lines)


func _set_diff(k: String) -> void:
	diff = diff_btns[k].get_meta("d") if diff_btns[k].has_meta("d") else 1.0
	var diffs := {"easy": 0.65, "normal": 1.0, "hard": 1.45}
	diff = diffs[k]
	for kk in diff_btns:
		(diff_btns[kk] as Button).modulate = Color(1, 1, 1, 1) if kk == k else Color(0.55, 0.55, 0.55, 0.75)


func _start() -> void:
	Game.new_game(selected, diff)
	get_tree().change_scene_to_file("res://scenes/battle.tscn")
