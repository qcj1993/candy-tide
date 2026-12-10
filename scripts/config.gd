extends Node
# 糖果暗潮 · 全局静态配置（由网页版 config.js 逐字段移植）

var WORLD := Vector2(2600, 1700)
var ROUND_TIME := 105.0
var ROUNDS := 3
var LEVEL_CAP := [8, 14, 20]
var RESPAWN_BASE := 5.0
var RESPAWN_PER_LVL := 0.55
var CARRY_HP_PENALTY := 0.05
var DEPOSIT_RADIUS := 130.0
var WELL_STEAL := 10
var ROSTHAN_AT := 45.0
var ROSH_SCORE := 300
var SCORE_PER_CANDY := 7
var CANDY_BUSH := 11
var BUYBACK_PER_ROUND := 1
var CREEP_WAVE := 22.0
var CAM_VIEW := 750.0
var ATK_CD := 1.0

var TEAMS := [
	{
		"name": "天辉", "short": "天辉",
		"color": Color8(0x79, 0xd6, 0x6b), "dark": Color8(0x2c, 0x4a, 0x2a),
		"base": Vector2(200, 850),
	},
	{
		"name": "夜魇", "short": "夜魇",
		"color": Color8(0xe3, 0x60, 0x4f), "dark": Color8(0x4a, 0x26, 0x22),
		"base": Vector2(2400, 850),
	},
]

var MAP := {
	"vats": [
		{"team": 0, "pos": Vector2(210, 850), "hp": 1600.0, "r": 62.0},
		{"team": 1, "pos": Vector2(2390, 850), "hp": 1600.0, "r": 62.0},
	],
	"wells": [
		{"team": 0, "lane": 0, "pos": Vector2(700, 470), "hp": 1150.0, "r": 44.0},
		{"team": 0, "lane": 1, "pos": Vector2(700, 1230), "hp": 1150.0, "r": 44.0},
		{"team": 1, "lane": 0, "pos": Vector2(1900, 470), "hp": 1150.0, "r": 44.0},
		{"team": 1, "lane": 1, "pos": Vector2(1900, 1230), "hp": 1150.0, "r": 44.0},
	],
	"camps": [
		{"pos": Vector2(1010, 300), "n": 3}, {"pos": Vector2(1590, 300), "n": 3},
		{"pos": Vector2(1010, 1400), "n": 3}, {"pos": Vector2(1590, 1400), "n": 3},
		{"pos": Vector2(1300, 520), "n": 2}, {"pos": Vector2(1300, 1180), "n": 2},
		{"pos": Vector2(620, 850), "n": 2}, {"pos": Vector2(1980, 850), "n": 2},
	],
	"bushes": [
		Vector2(880, 700), Vector2(1720, 1000), Vector2(1300, 240),
		Vector2(1300, 1460), Vector2(880, 1000), Vector2(1720, 700),
	],
	"roshan_pit": Vector2(1300, 850),
	"lanes": [
		[Vector2(620, 470), Vector2(1050, 400), Vector2(1550, 400), Vector2(1980, 470)],
		[Vector2(620, 1230), Vector2(1050, 1300), Vector2(1550, 1300), Vector2(1980, 1230)],
	],
	"walls": [
		{"pos": Vector2(1180, 180), "size": Vector2(240, 90)},
		{"pos": Vector2(1180, 1430), "size": Vector2(240, 90)},
		{"pos": Vector2(830, 700), "size": Vector2(120, 120)},
		{"pos": Vector2(1650, 880), "size": Vector2(120, 120)},
		{"pos": Vector2(430, 250), "size": Vector2(110, 110)},
		{"pos": Vector2(2060, 1340), "size": Vector2(110, 110)},
		{"pos": Vector2(430, 1340), "size": Vector2(110, 110)},
		{"pos": Vector2(2060, 250), "size": Vector2(110, 110)},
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


func rosh_demand(round: int, lead: int) -> int:
	return 5 + round * 2 + int(lead / 6.0)
