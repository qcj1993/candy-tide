# 糖果暗潮 Candy Tide

Dota2「夜魇暗潮」玩法致敬游戏（原创素材）：3 轮糖果采集、肉山索糖/狂暴、糖井糖缸攻防、加权积分结算，10 名英雄、AI 对手、纯触屏操作，支持双人联网组队合作。

纯 HTML5 Canvas + 原生 JS，用 Capacitor 套壳，GitHub Actions 云端出包，无需本机任何 SDK。

## 双人联机组队（可部署 NAS / DDNS，不限局域网）

房主开房间，队友填同一地址 + 房间号加入，两人同队合作打 AI 夜魇。服务器只做消息中继（房主手机负责模拟），负载极低，任何能跑 Node/Docker 的机器都行——NAS、软路由、家里电脑、VPS 均可。

### NAS Docker 部署（推荐）

把本仓库（或只拷 `Dockerfile`、`docker-compose.yml`、`room-server.js`、`www/`）放到 NAS，然后：

```bash
docker compose up -d          # 或手动:
# docker build -t candy-tide-room .
# docker run -d --name candy-tide-room -p 8573:8573 --restart unless-stopped candy-tide-room
```

群晖/威联通可在 Container Manager / Container Station 里用 compose 直接粘贴 `docker-compose.yml` 的内容创建。自带健康检查（/healthz），崩溃自动重启。

### 飞牛 fnOS 离线包（NAS 不方便联网拉镜像时）

1. 本页 **Actions** → 「打包 联机服务器 Docker 离线包」→ 下载 `candy-tide-room-docker-offline`，解压得到 `candy-tide-room.tar.gz`
2. 传到 NAS，SSH 执行 `docker load -i candy-tide-room.tar.gz`（或在 fnOS Docker「镜像-导入」里直接选这个文件）
3. 用导入的镜像创建容器，端口映射 `8573:8573`，勾选「重启总是」

### 裸机部署（装了 Node 16+ 也行）

```bash
node room-server.js 8573
```

1. **部署**：把本仓库 `room-server.js` + `www/` 拷到 NAS，上面命令启动；路由器把 8573 端口映射到 NAS；有 DDNS 的话直接得到 `你的域名:8573`
2. **联机**：两台设备打开游戏 → 选人页点「联网组队」→ 服务器地址填 `域名:端口`（如 `nas.example.com:8573`，IP 直连也行）→ 房间号填一样的（3-6 位字母数字）→ 先进入的是房主，房主选难度点「开始对局」
3. 服务器同时是**网页版**：电脑/手机浏览器直接开 `http://域名:8573` 也能进房玩
4. 队友掉线会自动 AI 接管，重连自动归队；房主退出则对局结束

## 拿安装包（不用装任何开发工具）

1. 等本页 **Actions** 页里两条流水线跑完（约 5-10 分钟）
2. 各自 Summary 页底部 **Artifacts** 下载：
   - `CandyTide-android-apk` → 解压出 `app-debug.apk`，传到手机直接安装（Android 5.1+）
   - `CandyTide-trollstore-ipa` → 解压出 `CandyTide.ipa`，iPhone 用 **TrollStore** 打开安装
3. 改动代码 push 后自动重新出包；也可在 Actions 页点「运行工作流」手动触发

## 本地跑（可选）

```bash
npm install
npx cap add android && npx cap add ios   # 首次生成原生工程（仓库不存二进制模板产物）
node icon.js                              # 生成全部应用图标/开屏图
npx cap sync
# Android: 用 Android Studio 打开 android/ 目录运行
# iOS: 用 Xcode 打开 ios/App/App.xcworkspace 运行
```

规则细节：夜魇暗潮（Night Tide）为 Valve  Dota 2 游廊模式，本项目仅玩法致敬，未使用任何 V 社素材。
