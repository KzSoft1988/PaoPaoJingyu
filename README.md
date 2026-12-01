# 泡泡鲸鱼 / PaoPaoJingyu

一只住在手机里的小鲸鱼，安安静静陪着你。

A little whale living in your phone, quietly keeping you company.

> 私人、治愈、不联网也能用。所有数据默认只存在本机。
> Private, healing, and usable offline. All data stays on your device by default.

---

## 简介 / Introduction

**中文**

泡泡鲸鱼是一个私人治愈系 Android App。它不是效率工具，也不是商业产品，而是一间只属于你的小房间：写纸条、听雨声、发会儿呆、把心事烧成琉璃珠、跟小鲸鱼说悄悄话。放松小屋里收纳了 18 个小工具，全部本地存储；唯一联网的功能是可选的 DeepSeek「悄悄话」，API Key 由用户自己填写并加密保存在本机。

**English**

PaoPaoJingyu (Bubble Whale) is a personal, healing-oriented Android app. It is not a productivity suite or a commercial product — it is a small room that belongs only to you: leave notes, listen to rain, stare at the sea for a minute, melt your worries into glass beads, or whisper to the little whale. The Relax Hub collects 18 small tools, all stored locally. The only online feature is an optional DeepSeek "whisper" companion; the API key is entered by the user and stored encrypted on device.

---

## 功能 / Features

- 📖 小说阅读、章节管理与本地导入 / Novel reader with chapter management and local import
- 🎵 本地音乐、在线搜索、歌单、歌词与系统媒体通知 / Local & online music, playlists, lyrics, media notification
- 🌧️ 专注番茄钟与 7 种白噪音（雨声、海浪、森林等） / Focus timer and 7 white-noise tracks
- 🃏 塔罗每日一抽 / Daily tarot draw
- 🏡 放松小屋 18 个小工具 / 18 tools in the Relax Hub:
  - 心愿清单、情绪急救箱、捏泡泡、记忆翻牌、决策转盘、照料日记
  - 小鲸鱼悄悄话（DeepSeek + 本地记忆体）、树洞信箱、温柔提醒、睡前语音小结
  - 沙画解压、秘密暗号本、情绪琉璃厂、小鲸鱼修理铺
  - 一起发呆、鲸鱼替你沉默、口袋车票、耳机里的地点
- 🔐 本地暗号登录（默认暗号 `123456`），支持 7 天免登录 / Local passcode login (default `123456`), optional 7-day session

---

## 技术栈 / Tech Stack

- Flutter / Dart
- SQLite (`sqflite`) + `shared_preferences` + `flutter_secure_storage`
- `audioplayers` / `record` / `dio`
- Android 原生媒体通知（`MediaSessionCompat`）
- 自定义 `CustomPainter`（琉璃珠、沙画、捏泡泡）

---

## 构建 / Build

```bash
flutter pub get
flutter build apk --release --split-per-abi
```

产物在 `build/app/outputs/flutter-apk/`，arm64 版可直接安装。
Release 构建使用你自己的签名：把 keystore 放到 `android/`，并在 `android/key.properties` 配置（该文件已被 `.gitignore` 忽略，不会上传）。

The APK output is in `build/app/outputs/flutter-apk/`; the arm64 build is ready to install.
For release signing, place your own keystore under `android/` and configure `android/key.properties` (ignored by git, never committed).

预编译安装包请到 [Releases 页面](https://github.com/KzSoft1988/PaoPaoJingyu/releases/tag/v6.8) 下载 `bubble-whale-v6.8.apk`。
Download the prebuilt `bubble-whale-v6.8.apk` from the [Releases page](https://github.com/KzSoft1988/PaoPaoJingyu/releases/tag/v6.8).

---

## 隐私说明 / Privacy

- 不做账号体系，不上传你的笔记、信件和情绪记录。 / No account system; notes, letters and mood records are never uploaded.
- DeepSeek 功能是**可选**的：只有你在设置里填写 API Key 并主动开启后，悄悄话才会联网。 / The DeepSeek feature is **optional**: whispering goes online only after you enter your own API key and enable it in settings.
- 默认暗号仅用于本地门禁，请在设置里改成自己的。 / The default passcode is only a local gate — please change it in settings.

---

## 联系 / Contact

如果需要开发新功能，或者其他的，欢迎私信联系。如果对你的生活有点用，请作者喝杯奶茶也是可以的。
If you need new features developed, or anything else, feel free to contact me privately. If it’s somewhat useful to your life, you’re welcome to buy the author a cup of milk tea!
