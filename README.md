# 糖果暗潮 Candy Tide

Dota2「夜魇暗潮」玩法致敬的单机游戏（原创素材）：3 轮糖果采集、肉山索糖/狂暴、糖井糖缸攻防、加权积分结算，10 名英雄、AI 对手、纯触屏操作。

纯 HTML5 Canvas + 原生 JS，用 Capacitor 套壳，GitHub Actions 云端出包，无需本机任何 SDK。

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
