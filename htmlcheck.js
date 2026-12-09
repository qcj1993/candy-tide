const fs = require('fs');
const html = fs.readFileSync('www/index.html', 'utf8');
const js = ['ui.js', 'main.js', 'input.js', 'render.js'].map(f => fs.readFileSync('www/js/' + f, 'utf8')).join('\n');

const htmlIds = [...html.matchAll(/id="([^"]+)"/g)].map(m => m[1]);
const actIds = [...html.matchAll(/data-act="([^"]+)"/g)].map(m => m[1]);

// ui.js init 列表
const ui = fs.readFileSync('www/js/ui.js', 'utf8');
const initList = (ui.match(/\[([^\]]*)\]\.forEach\(id => el\[id\]/) || ['', ''])[1]
  .split(',').map(s => s.trim().replace(/'/g, '')).filter(Boolean);
const missing = initList.filter(id => !htmlIds.includes(id));
console.log('ui.init 里引用但 HTML 缺失的 id:', missing.length ? missing : '无');

// getElementById 调用
const gebi = [...js.matchAll(/getElementById\('([^']+)'\)/g)].map(m => m[1]);
const miss2 = [...new Set(gebi)].filter(id => !htmlIds.includes(id));
console.log('getElementById 引用但 HTML 缺失:', miss2.length ? miss2 : '无');

// data-act 处理
const handled = ['q', 'w', 'e', 'r', 'dep', 'feed', 'hand', 'tp', 'buyback', 'shop', 'blink'];
const unhandled = actIds.filter(a => !handled.includes(a));
console.log('HTML 里的 data-act:', actIds.join(','));
console.log('未处理的 data-act:', unhandled.length ? unhandled : '无');

// script 顺序 vs 文件
const scripts = [...html.matchAll(/src="js\/([^"]+)"/g)].map(m => m[1]);
const files = fs.readdirSync('www/js');
console.log('HTML 引用但磁盘缺失:', scripts.filter(s => !files.includes(s)).join(',') || '无');
console.log('磁盘有但未引用:', files.filter(f => !scripts.includes(f)).join(',') || '无');

// 图标引用
console.log('HTML 是否引用 icons:', /icons\//.test(html) ? '是' : '否（仅 iOS 用，OK）');
