<div align="center">

<img src="assets/icon/icon.png" width="120" alt="QingSpace" />

# QingSpace 晴空

**一款以 Git 仓库为后端的情侣共同纪念应用 —— 你们的回忆、瞬间与纪念日，都存在自己的仓库里。**

[![CI](https://github.com/Taboo725/QingSpace/actions/workflows/ci.yml/badge.svg)](https://github.com/Taboo725/QingSpace/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Taboo725/QingSpace?label=release)](https://github.com/Taboo725/QingSpace/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[English](README.md) · [下载](#-下载) · [功能](#-主要功能) · [快速上手](#-快速上手)

</div>

---

## 📦 下载

前往 [**Releases**](https://github.com/Taboo725/QingSpace/releases/latest) 下载最新版本。

| 平台 | 文件 | 说明 |
|------|------|------|
| Android（绝大多数手机） | `QingSpace-<版本>-android-arm64-v8a.apk` | 直接安装，需允许「安装未知来源应用」 |
| Android（2015 年前的 32 位机型） | `QingSpace-<版本>-android-armeabi-v7a.apk` | 仅当 arm64 版装不上时使用 |
| Windows 安装版 | `QingSpace-<版本>-windows-x64-setup.exe` | 推荐。无需管理员权限，可从「设置 > 应用」卸载 |
| Windows 便携版 | `QingSpace-<版本>-windows-x64.zip` | 解压到任意目录后运行 `qing_space.exe` |

不确定选哪个就装 `arm64-v8a`，应用内更新会自动挑对应架构。

Windows 安装版与便携版内容完全相同。两者的配置都存放在 `%APPDATA%`，
所以便携版只是「免安装」而非「绿色版」—— 把目录复制到另一台电脑不会带走设置。

应用每天最多检查一次更新。Android 可在应用内直接下载安装；Windows 会提示并跳转到下载页面。
可在 **设置 → 关于 → 启动时自动检查** 中关闭。

iOS / macOS 可自行从源码构建，但因 Apple 要求付费开发者账号签名，未提供预编译包。

## ✨ 主要功能

- **主页**：恋爱天数、纪念日倒计时、随机「那年今日」回忆卡片
- **随记**：带情绪 emoji 和图片的日常记录，按月份分组
- **日记与信件**：所见即所得的编辑器，图片直接显示在正文里，可拖入、可粘贴；保存下来的仍是纯 Markdown，支持标签与自定义字段
- **相册**：瀑布流图片墙，支持手势缩放
- **双历支持**：同时支持公历与农历，不错过任何农历生日和节日
- **双数据源**：GitHub 为唯一写入源；可选 Gitee 镜像加速国内读取
- **应用内更新**：从 GitHub Releases 检查并安装新版本
- **多主题**：内置六套配色
- **中英双语**：跟随系统语言，也可在设置中指定
- **数据自持**：内容存在你自己的仓库里，没有第三方服务器，没有厂商锁定

## 🚀 快速上手

### 准备

- Flutter SDK 3.41 或更新版本
- 一个 GitHub [Personal Access Token](https://github.com/settings/tokens)（经典令牌需要 `repo` 权限；细粒度令牌需要 *Contents* 读写权限）
- 一个用于存放数据的 GitHub 仓库 —— **建议设为私有**，空仓库即可

### 从源码运行

```bash
git clone https://github.com/Taboo725/QingSpace.git
cd QingSpace
flutter pub get
flutter run
```

首次启动按引导填写双方姓名、纪念日与生日；随后在 **设置 → 数据来源** 填入
Token、用户名与仓库名，保存后会立即告诉你能否连上。

### 常用命令

```bash
flutter analyze    # 代码检查，应当零问题
flutter test       # 运行测试
dart format lib test
flutter build apk  # 构建 Android 包
```

## 🗂️ 数据结构

内容存放在你自己创建的数据仓库中，结构如下（应用会按需创建）：

```
<你的数据仓库>/
├── data/
│   ├── posts/           # 每篇日记一个 .md 文件（含 YAML frontmatter）
│   ├── moments.yml      # 随记列表
│   └── gallery.yml      # 相册条目列表
└── images/
    ├── posts/
    ├── moments/
    └── gallery/
```

手写的文章只要符合下面的格式，也会显示出来：

```markdown
---
title: 海边的一天
id: 12
date: 2025-08-02 21:30:00
category: Diaries # 或 Letters
author: [Alex]
tags: [旅行]
---

正文，Markdown 格式。

![图片说明](/images/posts/2025.08.02_1f3870be.jpg)
```

全部是纯文本的 Markdown 与 YAML。即使有一天不再使用 QingSpace，
这些回忆依然是你仓库里可读的文本文件。

## 🔒 数据与隐私

QingSpace 没有自己的后端。Token 仅存于本地 SharedPreferences，
只会发送给它所属的代码托管平台。更新检查以**匿名方式**访问
`api.github.com/repos/Taboo725/QingSpace/releases/latest`，不会附带你的 Token。

## 🤝 参与贡献

欢迎提交 Issue 与 Pull Request，详见 [CONTRIBUTING.md](CONTRIBUTING.md)。
较大的改动请先开 Issue 讨论。

## 📄 许可证

[MIT](LICENSE)。内置第三方资源见 [NOTICE](NOTICE)，思源宋体遵循 SIL Open Font License 1.1。
