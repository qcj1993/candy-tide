(function(){
/* 糖果暗潮 - 配置 (原创素材, 玩法致敬 Night Tide 类夺糖模式) */
window.NT = window.NT || {};
window.NT.net = window.NT.net || {}; // 联机层 stub（net.js 未加载的页面用 .on 判断即可）

NT.CFG = {
  WORLD: { w: 2600, h: 1700 },
  ROUND_TIME: 105,
  ROUNDS: 3,
  LEVEL_CAP: [8, 14, 20],
  RESPAWN_BASE: 5,
  RESPAWN_PER_LVL: 0.55,
  CARRY_HP_PENALTY: 0.05,
  DEPOSIT_RADIUS: 130,
  WELL_STEAL: 10,
  VAT_HIT_STEAL: 1,
  ROSTHAN_AT: 45,
  ROSH_SCORE: 300,
  SCORE_PER_CANDY: 7,
  SCORE_PER_ROSH: 3,
  CANDY_BUSH: 11,
  BUYBACK_PER_ROUND: 1,
  CREEP_WAVE: 22,
  MAX_HP: 620,
  ATK_RANGE: 240,
  ATK_CD: 1.0,
  ATK_DMG: 46,
  MOVE: 265,
  CAM_VIEW: 750,
};

NT.TEAM = {
  0: { name: '天辉', short: '天辉', color: '#79d66b', dark: '#2c4a2a', base: { x: 200, y: 850 } },
  1: { name: '夜魇', short: '夜魇', color: '#e3604f', dark: '#4a2622', base: { x: 2400, y: 850 } },
};

NT.MAP = {
  vats: [
    { team: 0, x: 210, y: 850, hp: 1600, r: 62 },
    { team: 1, x: 2390, y: 850, hp: 1600, r: 62 },
  ],
  wells: [
    { team: 0, lane: 0, x: 700, y: 470, hp: 1150, r: 44 },
    { team: 0, lane: 1, x: 700, y: 1230, hp: 1150, r: 44 },
    { team: 1, lane: 0, x: 1900, y: 470, hp: 1150, r: 44 },
    { team: 1, lane: 1, x: 1900, y: 1230, hp: 1150, r: 44 },
  ],
  camps: [
    { x: 1010, y: 300, n: 3 }, { x: 1590, y: 300, n: 3 },
    { x: 1010, y: 1400, n: 3 }, { x: 1590, y: 1400, n: 3 },
    { x: 1300, y: 520, n: 2 }, { x: 1300, y: 1180, n: 2 },
    { x: 620, y: 850, n: 2 }, { x: 1980, y: 850, n: 2 },
  ],
  bushes: [
    { x: 880, y: 700 }, { x: 1720, y: 1000 }, { x: 1300, y: 240 }, { x: 1300, y: 1460 },
    { x: 880, y: 1000 }, { x: 1720, y: 700 },
  ],
  roshanPit: { x: 1300, y: 850 },
  lanes: [
    [[620, 470], [1050, 400], [1550, 400], [1980, 470]],
    [[620, 1230], [1050, 1300], [1550, 1300], [1980, 1230]],
  ],
  walls: [
    { x: 1180, y: 180, w: 240, h: 90 }, { x: 1180, y: 1430, w: 240, h: 90 },
    { x: 830, y: 700, w: 120, h: 120 }, { x: 1650, y: 880, w: 120, h: 120 },
    { x: 430, y: 250, w: 110, h: 110 }, { x: 2060, y: 1340, w: 110, h: 110 },
    { x: 430, y: 1340, w: 110, h: 110 }, { x: 2060, y: 250, w: 110, h: 110 },
  ],
};

NT.HEROES = [
  {
    id: 'gale', name: '疾风游侠', role: '机动', hp: 590, dmg: 48, spd: 292, range: 250, mana: 260,
    desc: '高机动运糖手：闪现抢糖，长箭截杀。',
    q: { name: '疾影闪', type: 'blink', cd: 7, mana: 45, dist: 430 },
    w: { name: '穿云箭', type: 'shot', cd: 5.5, mana: 50, dmg: 130, range: 700, speed: 900 },
    e: { name: '糖果磁引', type: 'magnet', cd: 12, mana: 60, radius: 520 },
    r: { name: '糖潮奔涌', type: 'haste', cd: 42, mana: 100, dur: 6, spd: 0.55 },
  },
  {
    id: 'shade', name: '影爪刺客', role: '爆发', hp: 600, dmg: 56, spd: 272, range: 130, mana: 240,
    desc: '隐身偷家专精：潜行绕后，一击夺糖。',
    q: { name: '影袭', type: 'blink', cd: 8, mana: 50, dist: 380 },
    w: { name: '割喉', type: 'strike', cd: 6, mana: 45, dmg: 210, range: 190 },
    e: { name: '潜行', type: 'invis', cd: 16, mana: 55, dur: 5 },
    r: { name: '暗影处刑', type: 'strike', cd: 40, mana: 110, dmg: 430, range: 260, burst: true },
  },
  {
    id: 'ember', name: '熔火术士', role: '团战', hp: 610, dmg: 44, spd: 258, range: 300, mana: 340,
    desc: '范围输出：一波清兵，一团定胜负。',
    q: { name: '爆燃', type: 'aoe', cd: 6, mana: 60, dmg: 150, radius: 250 },
    w: { name: '沉默焰', type: 'silence', cd: 9, mana: 55, dmg: 70, radius: 270, dur: 2.6 },
    e: { name: '炽护', type: 'shield', cd: 14, mana: 60, amount: 260, dur: 6 },
    r: { name: '陨火', type: 'aoe', cd: 44, mana: 130, dmg: 420, radius: 340, stun: 1.1 },
  },
  {
    id: 'bulwark', name: '巨力守卫', role: '前排', hp: 780, dmg: 42, spd: 250, range: 140, mana: 220,
    desc: '扛线保糖：击退开道，替队友挡肉山。',
    q: { name: '震地', type: 'aoe', cd: 7, mana: 50, dmg: 90, radius: 230, stun: 0.9 },
    w: { name: '铁壁', type: 'shield', cd: 12, mana: 50, amount: 420, dur: 7 },
    e: { name: '嘲讽击', type: 'bash', cd: 10, mana: 45, dmg: 110, range: 200 },
    r: { name: '不动如山', type: 'haste', cd: 40, mana: 100, dur: 7, spd: 0.2, dr: 0.45 },
  },
  {
    id: 'mist', name: '秘术匠', role: '辅助', hp: 640, dmg: 40, spd: 262, range: 280, mana: 320,
    desc: '续航与传送：奶住全队，糖袋速运。',
    q: { name: '治疗雾', type: 'heal', cd: 8, mana: 65, amount: 200, radius: 300 },
    w: { name: '缓行泥', type: 'slow', cd: 7, mana: 50, dmg: 60, radius: 260, dur: 2.4 },
    e: { name: '糖袋传送', type: 'magnet', cd: 11, mana: 55, radius: 460 },
    r: { name: '群体回城', type: 'heal', cd: 38, mana: 120, amount: 380, radius: 420, tp: true },
  },
  {
    id: 'thorn', name: '荆棘萨满', role: '控制', hp: 650, dmg: 43, spd: 258, range: 270, mana: 300,
    desc: '定身锁运糖手：藤蔓缠人，群体沉默。',
    q: { name: '缠足藤', type: 'slow', cd: 7, mana: 55, dmg: 70, radius: 250, dur: 3.2 },
    w: { name: '荆棘爆', type: 'aoe', cd: 8, mana: 60, dmg: 120, radius: 240, stun: 0.7 },
    e: { name: '静默咒', type: 'silence', cd: 12, mana: 65, dmg: 50, radius: 280, dur: 3 },
    r: { name: '万藤噬魂', type: 'aoe', cd: 42, mana: 125, dmg: 330, radius: 330, stun: 1.6 },
  },
  {
    id: 'quake', name: '雷尊', role: '团战', hp: 600, dmg: 45, spd: 262, range: 290, mana: 330,
    desc: '无视隐身的全图打击：真视之眼，落雷成阵。',
    q: { name: '落雷', type: 'aoe', cd: 6, mana: 55, dmg: 140, radius: 220 },
    w: { name: '感电', type: 'slow', cd: 8, mana: 50, dmg: 80, radius: 260, dur: 2 },
    e: { name: '真视', type: 'haste', cd: 15, mana: 45, dur: 6, spd: 0.15, sight: true },
    r: { name: '天雷阵', type: 'aoe', cd: 45, mana: 135, dmg: 460, radius: 320, stun: 0.8 },
  },
  {
    id: 'hex', name: '巫医学徒', role: '辅助', hp: 620, dmg: 41, spd: 265, range: 275, mana: 310,
    desc: '削弱与偷取：诅咒减速，顺手牵糖。',
    q: { name: '虚弱咒', type: 'slow', cd: 6.5, mana: 50, dmg: 55, radius: 250, dur: 3 },
    w: { name: '偷糖手', type: 'magnet', cd: 10, mana: 60, radius: 400 },
    e: { name: '护体雾', type: 'shield', cd: 13, mana: 55, amount: 240, dur: 6 },
    r: { name: '群疗蛊', type: 'heal', cd: 40, mana: 115, amount: 340, radius: 400 },
  },
  {
    id: 'titan', name: '碎地泰坦', role: '前排', hp: 820, dmg: 44, spd: 244, range: 145, mana: 210,
    desc: '开团机器：跳进人堆，一脚定乾坤。',
    q: { name: '碎地', type: 'aoe', cd: 7.5, mana: 55, dmg: 100, radius: 250, stun: 1.1 },
    w: { name: '岩肤', type: 'shield', cd: 13, mana: 55, amount: 460, dur: 7 },
    e: { name: '投掷', type: 'bash', cd: 9.5, mana: 50, dmg: 120, range: 210 },
    r: { name: '大地震击', type: 'aoe', cd: 43, mana: 110, dmg: 350, radius: 360, stun: 1.8 },
  },
  {
    id: 'wraith', name: '怨灵', role: '机动', hp: 570, dmg: 50, spd: 288, range: 235, mana: 270,
    desc: '幽灵般抢糖：潜行穿墙位，来去无痕。',
    q: { name: '幽步', type: 'blink', cd: 6.5, mana: 40, dist: 400 },
    w: { name: '怨火', type: 'shot', cd: 5, mana: 45, dmg: 120, range: 620, speed: 880 },
    e: { name: '虚化', type: 'invis', cd: 14, mana: 50, dur: 5.5 },
    r: { name: '亡者之拥', type: 'aoe', cd: 40, mana: 115, dmg: 300, radius: 300, stun: 0.6 },
  },
];

/* 每个英雄专属颜色（选人头像、战场本体、小地图统一使用） */
NT.HERO_COLORS = {
  gale: '#43c76f', shade: '#8f7ae8', ember: '#ff8a4d', bulwark: '#7f9fc4', mist: '#3fc9b8',
  thorn: '#b0d24a', quake: '#ffd75e', hex: '#c58cff', titan: '#c98a5a', wraith: '#6fd8e8',
};
NT.heroColor = function (id) { return NT.HERO_COLORS[id] || '#9ab'; };

NT.ITEMS = [
  { id: 'boots', name: '疾风靴', cost: 260, desc: '移速 +14%' },
  { id: 'blade', name: '裂糖刃', cost: 420, desc: '攻击 +20' },
  { id: 'ring', name: '守护指环', cost: 320, desc: '生命 +220' },
  { id: 'ward', name: '侦形真眼', cost: 200, desc: '识破隐身 (半径520)' },
  { id: 'blink', name: '闪现之刃', cost: 900, desc: '主动闪现 480' },
];

NT.ROSH_DEMAND = (round, lead) => 5 + round * 2 + Math.floor(lead / 6);

})();
