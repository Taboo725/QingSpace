<div align="center">

<img src="assets/icon/icon.png" width="120" alt="QingSpace" />

# QingSpace

**A personal couple's app that uses a Git repository as its backend — store your memories, moments, and milestones together, forever.**

*QingSpace (晴空) is a Flutter application for couples to capture daily moments, write diaries, build a shared photo gallery, and track anniversaries — all backed by a repository you own and control.*

[![CI](https://github.com/Taboo725/QingSpace/actions/workflows/ci.yml/badge.svg)](https://github.com/Taboo725/QingSpace/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Taboo725/QingSpace?label=release)](https://github.com/Taboo725/QingSpace/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

[中文说明](README_cn.md) · [Download](#-download) · [Features](#-features) · [Getting Started](#-getting-started) · [Architecture](#-architecture) · [Contributing](CONTRIBUTING.md)

</div>

---

## 📦 Download

Grab the latest build from the [**Releases**](https://github.com/Taboo725/QingSpace/releases/latest) page.

| Platform | File | Notes |
|----------|------|-------|
| Android (almost every phone) | `QingSpace-<version>-android-arm64-v8a.apk` | Sideload it; you will need to allow installs from unknown sources. |
| Android (32-bit, pre-2015) | `QingSpace-<version>-android-armeabi-v7a.apk` | Only if the arm64 build refuses to install. |
| Windows (installer) | `QingSpace-<version>-windows-x64-setup.exe` | Recommended. No administrator rights needed; uninstall from Settings → Apps. |
| Windows (portable) | `QingSpace-<version>-windows-x64.zip` | Unzip anywhere and run `qing_space.exe`. |

Not sure which Android build? Take `arm64-v8a`. The in-app updater picks the
right architecture on its own.

The Windows installer and portable zip contain identical binaries. Both keep
settings in `%APPDATA%`, so the "portable" build is install-free rather than
fully self-contained — moving the folder to another machine will not carry your
configuration with it.

The app checks for updates once a day and can install them for you on Android.
Turn it off in **Settings → About → Check on startup**.

iOS and macOS build from source but are not published — Apple requires a paid
developer account to distribute signed builds.

## ✨ Features

- **Dashboard** — Days-together counter, countdown cards for anniversaries & birthdays, and a random "On This Day" memory card
- **Moments** — A timestamped feed of daily snippets with mood emojis and photos
- **Diaries & letters** — Long-form writing in an editor that shows the result as you type: pictures appear in the text itself, and can be dropped or pasted into it. What gets saved is plain Markdown.
- **Gallery** — A staggered photo grid with captions
- **Dual calendar** — Full support for both Gregorian and Chinese lunar calendar dates, so lunar birthdays and festivals are never missed
- **Dual data source** — GitHub as the single source of truth; optional Gitee mirror for faster reads inside China
- **In-app updates** — Checks GitHub Releases; downloads and installs on Android
- **Themes** — Six colour themes
- **English and Chinese** — Follows the system language, or the one you choose
- **Self-hosted** — Your data lives in *your* repository. No third-party server, no vendor lock-in.

## 🛠️ Tech Stack

| Layer | Technology |
|-------|-----------|
| Framework | Flutter 3.x |
| State management | Provider |
| Backend | GitHub REST and Git Data APIs (+ optional Gitee v5 mirror) |
| Local persistence | SharedPreferences |
| Image caching | flutter_cache_manager |
| Markdown rendering | flutter_markdown_plus |
| Localisation | gen-l10n (`lib/l10n/*.arb`) |
| Lunar calendar | lunar package |
| Typography | Source Han Serif CN (bundled, 5 weights, subset to GB2312) |

## 🚀 Getting Started

### Prerequisites

- Flutter SDK 3.41 or newer
- A GitHub account with a [Personal Access Token](https://github.com/settings/tokens) (classic with `repo` scope, or fine-grained with read and write access to *Contents*)
- A GitHub repository to store your data — **make it private**. It can be empty.

### Run from source

```bash
git clone https://github.com/Taboo725/QingSpace.git
cd QingSpace
flutter pub get
flutter run
```

On first launch, onboarding walks you through both names, your start date and
your birthdays. Open **Settings → Data Sources** to enter your token, username and
repository name; the app tells you right away whether it can connect.

### Build

```bash
flutter build apk        # Android
flutter build windows    # Windows desktop
flutter build ios        # iOS (needs a signing identity)
```

### Develop

```bash
flutter analyze          # must report zero issues
flutter test
dart format lib test
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for the conventions this codebase holds
itself to, and [docs/RELEASING.md](docs/RELEASING.md) for how releases are cut.

## 🗂️ Data Layout

Your content lives in a separate repository that you create and configure in
Settings. QingSpace expects this layout and will create the paths as you go:

```
<your-data-repo>/
├── data/
│   ├── posts/           # One .md file per diary post (with YAML frontmatter)
│   ├── moments.yml      # Dated list of moments
│   └── gallery.yml      # Gallery item list
└── images/
    ├── posts/
    ├── moments/
    └── gallery/
```

A post written by hand is picked up as well, if it looks like this:

```markdown
---
title: A day at the sea
id: 12
date: 2025-08-02 21:30:00
category: Diaries # or Letters
author: [Alex]
tags: [travel]
---

Text, in Markdown.

![A caption](/images/posts/2025.08.02_1f3870be.jpg)
```

Everything is plain Markdown and YAML. If you ever stop using QingSpace, your
memories are still readable text files in a repository you own.

## 🏗️ Architecture

```
lib/
├── main.dart, app.dart     # Start-up, and everything that is shared between pages
├── core/
│   ├── repo/               # The content repository: hosts, commits, stores, images
│   ├── theme/              # Palettes and the one place that defines the look
│   ├── widgets/            # Building blocks used by more than one feature
│   └── utils/
├── features/               # One directory per feature: model, store and pages together
│   ├── home/  moments/  posts/  gallery/
│   └── profile/  settings/  update/
└── l10n/                   # Every user-facing string, in English and Chinese
```

**Two copies, one direction of travel.** GitHub is the source of truth; Gitee is
an optional read mirror. Reads go through whichever host the user picked (`auto`
races both at startup) and fall back to GitHub for anything the mirror does not
have. **Writes always go to GitHub**, so sync only ever flows one way.

**One save, one commit.** A post, its new pictures, the pictures it no longer
shows and the old file of a renamed post all change in a single atomic commit.
If somebody else pushes in the meantime, the change is worked out again on top
of theirs.

**Stores hold the content, pages show it.** `PostStore`, `MomentStore` and
`GalleryStore` each load their list once and are told the outcome of every
write, so all pages agree and nothing has to be fetched again.

**The editor is a text field.** A post stays one Markdown string throughout.
Pictures are single characters in it, drawn as the picture; other syntax is
styled in place and hidden except on the line being edited.

**Startup is not gated on the network.** The first frame needs local settings
only.

## ⚙️ Configuration

| Setting | Where |
|---------|-------|
| GitHub token, username, repo, branch | Settings → Data Sources. Stored in SharedPreferences, never committed. |
| Gitee mirror (optional) | Settings → Data Sources. *Auto* races both hosts and keeps the one that answers first. |
| Mirror sync status | Settings → Data Sources → Mirror Sync Status compares the newest commit on both hosts. |
| Theme | Settings → Appearance |
| Automatic update checks | Settings → About |
| Debug date override | Settings → Development (used to test "On This Day" and countdowns) |

## 🔒 Privacy

QingSpace has no backend of its own. Your token is stored locally and is only
ever sent to the host it belongs to. The update check talks to
`api.github.com/repos/Taboo725/QingSpace/releases/latest` **unauthenticated** —
your token is never attached to it.

## 🤝 Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).
Please open an issue first to discuss significant changes.

## 📄 License

[MIT](LICENSE). Bundled third-party assets are listed in [NOTICE](NOTICE) — Source Han Serif CN is under the SIL Open Font License 1.1.
