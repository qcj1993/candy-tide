extends Node
# 糖果暗潮 · 全局静态配置（由网页版 config.js 逐字段移植）

var WORLD := Vector2(2600, 1700)
var RESPAWN_BASE := 5.0
var RESPAWN_PER_LVL := 0.55
var CAM_VIEW := 750.0
var ATK_CD := 1.0

var TEAMS := [
	{
		"name": "守糖小队", "short": "守方",
		"color": Color8(0x79, 0xd6, 0x6b), "dark": Color8(0x2c, 0x4a, 0x2a),
		"base": Vector2(1300, 850),
	},
	{
		"name": "糖果军团", "short": "敌兵",
		"color": Color8(0xe3, 0x60, 0x4f), "dark": Color8(0x4a, 0x26, 0x22),
		"base": Vector2(2560, 850),
	},
]

# ---------- 波次防守（夜魇暗潮式） ----------
var TOTAL_WAVES := 20
var BOSS_EVERY := 5              # 每 5 波一个 BOSS
var LEVEL_MAX := 25
var INTERMISSION := 14.0
var FIRST_INTERMISSION := 10.0

# 敌人从右侧 3 路进攻，终点 = 中央糖果基地
var LANES := [
	[Vector2(2560, 200), Vector2(2100, 330), Vector2(1780, 540), Vector2(1540, 700)],
	[Vector2(2560, 850), Vector2(2150, 850), Vector2(1800, 850)],
	[Vector2(2560, 1500), Vector2(2100, 1370), Vector2(1780, 1160), Vector2(1540, 1000)],
]

# 每路 2 座糖塔（可升级）
var TOWERS := [
	{"pos": Vector2(1980, 400), "lane": 0},
	{"pos": Vector2(1660, 620), "lane": 0},
	{"pos": Vector2(2060, 850), "lane": 1},
	{"pos": Vector2(1720, 850), "lane": 1},
	{"pos": Vector2(1980, 1300), "lane": 2},
	{"pos": Vector2(1660, 1080), "lane": 2},
]

# 糖果升级（暗潮商店：档位制，糖果为货币）
var UPGRADES := [
	{"id": "dmg", "name": "糖刃研磨", "desc": "攻击 +15%", "costs": [8, 16, 28, 44, 66]},
	{"id": "aspd", "name": "疾速糖指", "desc": "攻速 +12%", "costs": [8, 16, 28, 44]},
	{"id": "hp", "name": "糖铠锻造", "desc": "生命上限 +140", "costs": [6, 12, 22, 36, 54]},
	{"id": "rng", "name": "远糖之瞳", "desc": "射程 +28", "costs": [10, 22, 40]},
	{"id": "skill", "name": "秘糖浓缩", "desc": "技能伤害 +20%", "costs": [12, 24, 40, 60]},
	{"id": "spd", "name": "蜜光之靴", "desc": "移速 +7%", "costs": [8, 16, 28]},
	{"id": "tower", "name": "糖塔共鸣", "desc": "全部糖塔伤害 +25%", "costs": [15, 30, 50, 75]},
]

var MAP := {
	"base": {"pos": Vector2(1300, 850), "hp": 4500.0, "r": 90.0},
	"camps": [
		{"pos": Vector2(520, 420), "n": 3}, {"pos": Vector2(520, 1280), "n": 3},
		{"pos": Vector2(980, 850), "n": 2}, {"pos": Vector2(1300, 300), "n": 3},
		{"pos": Vector2(1300, 1400), "n": 3},
	],
	"bushes": [
		Vector2(950, 640), Vector2(950, 1060), Vector2(1300, 480),
		Vector2(1300, 1220), Vector2(700, 850), Vector2(1650, 850),
	],
	"boss_spawn": Vector2(2560, 850),
	"walls": [
		{"pos": Vector2(1000, 500), "size": Vector2(130, 130)},
		{"pos": Vector2(1000, 1200), "size": Vector2(130, 130)},
		{"pos": Vector2(620, 850), "size": Vector2(110, 110)},
		{"pos": Vector2(1300, 250), "size": Vector2(180, 90)},
		{"pos": Vector2(1300, 1450), "size": Vector2(180, 90)},
		{"pos": Vector2(2350, 560), "size": Vector2(110, 110)},
		{"pos": Vector2(2350, 1140), "size": Vector2(110, 110)},
	],
}

var HEROES := [
	{
		"id": "gale", "name": "疾风游侠", "role": "机动",
		"hp": 590.0, "dmg": 48.0, "spd": 292.0, "range": 250.0, "mana": 260.0,
		"color": Color8(0x43, 0xc7, 0x6f),
		"desc": "高机动运糖手：闪现抢糖，长箭截杀。",
		"q": {"name": "疾影闪", "type": "blink", "cd": 7.0, "mana": 45, "dist": 430.0},
		"w": {"name": "穿云箭", "type": "shot", "cd": 5.5, "mana": 50, "dmg": 130.0, "range": 700.0, "speed": 900.0},
		"e": {"name": "糖果磁引", "type": "magnet", "cd": 12.0, "mana": 60, "radius": 520.0},
		"r": {"name": "糖潮奔涌", "type": "haste", "cd": 42.0, "mana": 100, "dur": 6.0, "spd": 0.55},
	},
	{
		"id": "shade", "name": "影爪刺客", "role": "爆发",
		"hp": 600.0, "dmg": 56.0, "spd": 272.0, "range": 130.0, "mana": 240.0,
		"color": Color8(0x8f, 0x7a, 0xe8),
		"desc": "隐身偷家专精：潜行绕后，一击夺糖。",
		"q": {"name": "影袭", "type": "blink", "cd": 8.0, "mana": 50, "dist": 380.0},
		"w": {"name": "割喉", "type": "strike", "cd": 6.0, "mana": 45, "dmg": 210.0, "range": 190.0},
		"e": {"name": "潜行", "type": "invis", "cd": 16.0, "mana": 55, "dur": 5.0},
		"r": {"name": "暗影处刑", "type": "strike", "cd": 40.0, "mana": 110, "dmg": 430.0, "range": 260.0, "burst": true},
	},
	{
		"id": "ember", "name": "熔火术士", "role": "团战",
		"hp": 610.0, "dmg": 44.0, "spd": 258.0, "range": 300.0, "mana": 340.0,
		"color": Color8(0xff, 0x8a, 0x4d),
		"desc": "范围输出：一波清兵，一团定胜负。",
		"q": {"name": "爆燃", "type": "aoe", "cd": 6.0, "mana": 60, "dmg": 150.0, "radius": 250.0},
		"w": {"name": "沉默焰", "type": "silence", "cd": 9.0, "mana": 55, "dmg": 70.0, "radius": 270.0, "dur": 2.6},
		"e": {"name": "炽护", "type": "shield", "cd": 14.0, "mana": 60, "amount": 260.0, "dur": 6.0},
		"r": {"name": "陨火", "type": "aoe", "cd": 44.0, "mana": 130, "dmg": 420.0, "radius": 340.0, "stun": 1.1},
	},
	{
		"id": "bulwark", "name": "巨力守卫", "role": "前排",
		"hp": 780.0, "dmg": 42.0, "spd": 250.0, "range": 140.0, "mana": 220.0,
		"color": Color8(0x7f, 0x9f, 0xc4),
		"desc": "扛线保糖：击退开道，替队友挡肉山。",
		"q": {"name": "震地", "type": "aoe", "cd": 7.0, "mana": 50, "dmg": 90.0, "radius": 230.0, "stun": 0.9},
		"w": {"name": "铁壁", "type": "shield", "cd": 12.0, "mana": 50, "amount": 420.0, "dur": 7.0},
		"e": {"name": "嘲讽击", "type": "bash", "cd": 10.0, "mana": 45, "dmg": 110.0, "range": 200.0},
		"r": {"name": "不动如山", "type": "haste", "cd": 40.0, "mana": 100, "dur": 7.0, "spd": 0.2, "dr": 0.45},
	},
	{
		"id": "mist", "name": "秘术匠", "role": "辅助",
		"hp": 640.0, "dmg": 40.0, "spd": 262.0, "range": 280.0, "mana": 320.0,
		"color": Color8(0x3f, 0xc9, 0xb8),
		"desc": "续航与传送：奶住全队，糖袋速运。",
		"q": {"name": "治疗雾", "type": "heal", "cd": 8.0, "mana": 65, "amount": 200.0, "radius": 300.0},
		"w": {"name": "缓行泥", "type": "slow", "cd": 7.0, "mana": 50, "dmg": 60.0, "radius": 260.0, "dur": 2.4},
		"e": {"name": "糖袋传送", "type": "magnet", "cd": 11.0, "mana": 55, "radius": 460.0},
		"r": {"name": "群体回城", "type": "heal", "cd": 38.0, "mana": 120, "amount": 380.0, "radius": 420.0, "tp": true},
	},
	{
		"id": "thorn", "name": "荆棘萨满", "role": "控制",
		"hp": 650.0, "dmg": 43.0, "spd": 258.0, "range": 270.0, "mana": 300.0,
		"color": Color8(0xb0, 0xd2, 0x4a),
		"desc": "定身锁运糖手：藤蔓缠人，群体沉默。",
		"q": {"name": "缠足藤", "type": "slow", "cd": 7.0, "mana": 55, "dmg": 70.0, "radius": 250.0, "dur": 3.2},
		"w": {"name": "荆棘爆", "type": "aoe", "cd": 8.0, "mana": 60, "dmg": 120.0, "radius": 240.0, "stun": 0.7},
		"e": {"name": "静默咒", "type": "silence", "cd": 12.0, "mana": 65, "dmg": 50.0, "radius": 280.0, "dur": 3.0},
		"r": {"name": "万藤噬魂", "type": "aoe", "cd": 42.0, "mana": 125, "dmg": 330.0, "radius": 330.0, "stun": 1.6},
	},
	{
		"id": "quake", "name": "雷尊", "role": "团战",
		"hp": 600.0, "dmg": 45.0, "spd": 262.0, "range": 290.0, "mana": 330.0,
		"color": Color8(0xff, 0xd7, 0x5e),
		"desc": "无视隐身的全图打击：真视之眼，落雷成阵。",
		"q": {"name": "落雷", "type": "aoe", "cd": 6.0, "mana": 55, "dmg": 140.0, "radius": 220.0},
		"w": {"name": "感电", "type": "slow", "cd": 8.0, "mana": 50, "dmg": 80.0, "radius": 260.0, "dur": 2.0},
		"e": {"name": "真视", "type": "haste", "cd": 15.0, "mana": 45, "dur": 6.0, "spd": 0.15, "sight": true},
		"r": {"name": "天雷阵", "type": "aoe", "cd": 45.0, "mana": 135, "dmg": 460.0, "radius": 320.0, "stun": 0.8},
	},
	{
		"id": "hex", "name": "巫医学徒", "role": "辅助",
		"hp": 620.0, "dmg": 41.0, "spd": 265.0, "range": 275.0, "mana": 310.0,
		"color": Color8(0xc5, 0x8c, 0xff),
		"desc": "削弱与偷取：诅咒减速，顺手牵糖。",
		"q": {"name": "虚弱咒", "type": "slow", "cd": 6.5, "mana": 50, "dmg": 55.0, "radius": 250.0, "dur": 3.0},
		"w": {"name": "偷糖手", "type": "magnet", "cd": 10.0, "mana": 60, "radius": 400.0},
		"e": {"name": "护体雾", "type": "shield", "cd": 13.0, "mana": 55, "amount": 240.0, "dur": 6.0},
		"r": {"name": "群疗蛊", "type": "heal", "cd": 40.0, "mana": 115, "amount": 340.0, "radius": 400.0},
	},
	{
		"id": "titan", "name": "碎地泰坦", "role": "前排",
		"hp": 820.0, "dmg": 44.0, "spd": 244.0, "range": 145.0, "mana": 210.0,
		"color": Color8(0xc9, 0x8a, 0x5a),
		"desc": "开团机器：跳进人堆，一脚定乾坤。",
		"q": {"name": "碎地", "type": "aoe", "cd": 7.5, "mana": 55, "dmg": 100.0, "radius": 250.0, "stun": 1.1},
		"w": {"name": "岩肤", "type": "shield", "cd": 13.0, "mana": 55, "amount": 460.0, "dur": 7.0},
		"e": {"name": "投掷", "type": "bash", "cd": 9.5, "mana": 50, "dmg": 120.0, "range": 210.0},
		"r": {"name": "大地震击", "type": "aoe", "cd": 43.0, "mana": 110, "dmg": 350.0, "radius": 360.0, "stun": 1.8},
	},
	{
		"id": "wraith", "name": "怨灵", "role": "机动",
		"hp": 570.0, "dmg": 50.0, "spd": 288.0, "range": 235.0, "mana": 270.0,
		"color": Color8(0x6f, 0xd8, 0xe8),
		"desc": "幽灵般抢糖：潜行穿墙位，来去无痕。",
		"q": {"name": "幽步", "type": "blink", "cd": 6.5, "mana": 40, "dist": 400.0},
		"w": {"name": "怨火", "type": "shot", "cd": 5.0, "mana": 45, "dmg": 120.0, "range": 620.0, "speed": 880.0},
		"e": {"name": "虚化", "type": "invis", "cd": 14.0, "mana": 50, "dur": 5.5},
		"r": {"name": "亡者之拥", "type": "aoe", "cd": 40.0, "mana": 115, "dmg": 300.0, "radius": 300.0, "stun": 0.6},
	},
]

var ITEMS := [
	{"id": "boots", "name": "疾风靴", "cost": 260, "desc": "移速 +14%"},
	{"id": "blade", "name": "裂糖刃", "cost": 420, "desc": "攻击 +20"},
	{"id": "ring", "name": "守护指环", "cost": 320, "desc": "生命 +220"},
	{"id": "ward", "name": "侦形真眼", "cost": 200, "desc": "识破隐身"},
	{"id": "blink", "name": "闪现之刃", "cost": 900, "desc": "主动闪现 480"},
]


# 技能说明文案（供菜单/HUD 悬浮说明使用）
func skill_desc(sd: Dictionary) -> String:
	match sd.get("type", ""):
		"blink":
			return "朝目标方向闪现，最远 %d 距离" % int(sd.dist)
		"shot":
			return "射出直线弹道箭矢，%d 伤害，射程 %d" % [int(sd.dmg), int(sd.range)]
		"strike":
			return "瞬击 %d 范围内目标，%d 伤害" % [int(sd.range), int(sd.dmg)] \
				+ ("，并眩晕 0.5 秒" if sd.get("burst", false) else "")
		"bash":
			return "重击 %d 范围内目标，%d 伤害 + 眩晕 1.2 秒并击退" % [int(sd.range), int(sd.dmg)]
		"aoe":
			var s := "范围爆炸（半径 %d），%d 伤害" % [int(sd.radius), int(sd.dmg)]
			if sd.get("stun", 0) > 0:
				s += " + 眩晕 %.1f 秒" % sd.stun
			return s
		"silence":
			return "范围沉默 %.1f 秒（半径 %d），%d 伤害" % [sd.dur, int(sd.radius), int(sd.dmg)]
		"slow":
			return "范围内敌人减速 45%% 持续 %.1f 秒，%d 伤害" % [sd.dur, int(sd.radius), int(sd.dmg)]
		"shield":
			var s := "获得 %d 点护盾，持续 %.0f 秒" % [int(sd.amount), sd.dur]
			if sd.get("dr", 0) > 0:
				s += "，减伤 %d%%" % int(sd.dr * 100)
			return s
		"heal":
			var s := "治疗圈内友军 %d 点（半径 %d）" % [int(sd.amount), int(sd.radius)]
			if sd.get("tp", false):
				s += "，并将他们传送回城"
			return s
		"invis":
			return "进入隐身 %.1f 秒，攻击或受伤现形" % sd.dur
		"magnet":
			return "吸取半径 %d 内所有糖果飞向自己" % int(sd.radius)
		"haste":
			var s := "移速 +%d%% 持续 %.0f 秒" % [int(sd.get("spd", 0) * 100), sd.dur]
			if sd.get("dr", 0) > 0:
				s += "，减伤 %d%%" % int(sd.dr * 100)
			if sd.get("sight", false):
				s += "，同时获得真视（看破隐身）"
			return s
	return ""


func skill_line(sd: Dictionary) -> String:
	return "%s · CD %.0fs · 蓝 %d" % [skill_desc(sd), sd.cd, sd.mana]


func hero_by_id(id: String) -> Dictionary:
	for h in HEROES:
		if h["id"] == id:
			return h
	return {}


func team(i: int) -> Dictionary:
	return TEAMS[i]
