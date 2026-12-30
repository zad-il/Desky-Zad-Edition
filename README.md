<div align="center">

<img src="assets/icons/icon.png" alt="Desky — Zad Edition" width="84" />

# ⚡ Desky — Zad Edition

**All focus. Zero bloat.**

*A razor-sharp, single-view, Windows-only personal fork of [Desky](https://github.com/huneyoliv/desky).*

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=for-the-badge&logo=windows&logoColor=white)
![Build ~13.5 MB (-86%)](https://img.shields.io/badge/Build-~13.5%20MB%20(-86%25)-2EA043?style=for-the-badge)
![12 Native Fonts (0 KB)](https://img.shields.io/badge/12%20Native%20Fonts-0%20KB-D29922?style=for-the-badge)
![48 Subject Colors](https://img.shields.io/badge/Subject%20Colors-48-E85D88?style=for-the-badge)
![English Only](https://img.shields.io/badge/UI-English%20Only-8957E5?style=for-the-badge)

<p>
  <a href="#highlights">✨ Highlights</a> ·
  <a href="#layout">🪟 Layout</a> ·
  <a href="#under-the-hood">🧠 Under the Hood</a> ·
  <a href="#google-login">🔐 Google Login</a> ·
  <a href="#credits">🙏 Credits</a>
</p>

</div>

---

<a id="credits"></a>

## 🙏 Credits & Appreciation

> Huge thanks to [**@huneyoliv**](https://github.com/huneyoliv) for creating the original [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky).
>
> All core architecture, Yeolpumta (YPT) API integration, theme engine, sync logic, and desktop foundation belong to **@huneyoliv**. **Desky — Zad Edition** (`zad-il/Desky-Zad-Edition`) simply trims and tailors it into an ultra-minimal daily Windows build.

---

## 📊 Before & After

| Aspect | Original Desky | ⚡ Zad Edition |
| :--- | :--- | :--- |
| **Windows Footprint** | `~98 MB` | **`~13.5 MB`** *~86% lighter* |
| **Platforms** | Windows · macOS · Linux | **Windows x64 only** |
| **Navigation Chrome** | Title bar + Top tabs + Sub-tab bars + Page AppBars | **1 unified top bar · 0 sub-bars · 0 redundant headers** |
| **Startup Window** | Large desktop frame | **Compact `820×560`** *min `440×460`* |
| **Typography** | Bundled font assets | **12 Native Windows fonts** *0 KB overhead* |
| **Subject Tools** | Fixed order · Limited colors | **Auto-sorted by today's study time · 48 curated colors** |

---

<a id="layout"></a>

## 🪟 One Bar. Four Views.

```text
┌────────────────────────────────────────────────────────────────────────────┐
│  [ ⏱ Timer ]   👥 My groups   📅 Calendar   👤 Profile          —   □   ×  │
└────────────────────────────────────────────────────────────────────────────┘
```

<p align="center">
  <em>One frameless draggable strip holds every view and window control — no secondary tab bars, no redundant headers, no store, no rankings.</em>
</p>

---

<a id="highlights"></a>

## ✨ Highlights

- **⏱️ Smart Subject Sorting:** Active subjects automatically sort by today's study time (highest first, including live unsynced running session time, with stable tie-breaking by `order` and list position).
- **🎨 48-Color Theme-Safe Palette:** Curated spectrum of **48** distinct opaque ARGB colors spanning vivid, pastel, jewel, earthy, and neutral tones — 100% YPT-compatible and safely preserves custom mobile colors on edit.
- **🔤 12 Zero-Overhead Native Windows Fonts:** Live switcher inside **Profile** (`System Default / Segoe UI`, `Bahnschrift`, `Calibri`, `Candara`, `Trebuchet MS`, `Tahoma`, `Verdana`, `Consolas`, `Courier New`, `Georgia`, `Cambria`, `Palatino Linotype`) with crisp `tabularFigures` on timer digits.
- **🧹 Radical Minimalism:** Removed Store / Avatar Picker, Timeline, Manual Study Log, Strict Focus, Mini-Player, Explore / Study Groups tab, Global Rankings, Stats & 24h Map, secondary sub-tab bars, and redundant `My groups` / `Calendar` AppBars (with automatic group refresh on entry).
- **✨ Clean Centered Login & Streamlined Profile:** Removed the decorative login branding panel, placed inline study preferences (`Font`, `Study Day Start`, `Show break time`) cleanly inside **Profile**, and reorganized the **Danger Zone** (`Log out` directly above `Delete My Account`).

---

<a id="under-the-hood"></a>

## 🧠 Under the Hood

<details>
<summary><strong>🪶 Stripped Dependencies & Platform Bloat</strong></summary>

- Removed non-Windows platform directories (`macos/`, `linux/`) — only `windows/` remains (`android/`, `ios/`, and `web/` are absent).
- Removed the dead C++ `"dev.desky/window"` OBS overlay method channel from `windows/runner/flutter_window.{h,cpp}` and removed bundled font files from `assets/`.
- Removed heavy and unused packages from `pubspec.yaml`, including `media_kit`, `syncfusion_flutter_pdfviewer`, `fl_chart`, `audioplayers`, `just_audio`, `lottie`, `flutter_markdown`, `wakelock_plus`, `file_picker`, `cryptography`, `archive`, and `ffi`.
- Trimmed `lib/features/` down to just 6 focused modules: `auth`, `groups`, `profile`, `ranks` *(Calendar-only)*, `settings`, and `timer`.
- Removed unused upstream repo clutter (docs, multi-language screenshots, Theme Studio i18n tools, Arch packaging script, Pages workflow, and non-English READMEs).

</details>

<details>
<summary><strong>🐛 Stability & Bug Fixes</strong></summary>

- Fixed other users' Studicon and custom avatar CDN rendering with clean fallbacks in **My groups** and **Member Sheet**.
- Fixed narrow-width timer overflow down to **`440×460`** across wider native Windows fonts (`Verdana`, `Georgia`, etc.).
- Fixed **Forgot Password** and **Change Password** error handling so server/network failures surface accurately instead of silently succeeding.
- Fixed **sign-up** token rollback when nickname setup fails and stopped `checkUsernameExists` from swallowing network errors.
- Fixed the Profile font dropdown's stuck focus highlight, rounded bordered trigger/menu styling, padding, and scroll height (`menuMaxHeight: 320`).
- Guarded offline sync and settings notifiers against async race conditions, properly disposed dialog `TextEditingController`s, and cleaned remaining hardcoded Portuguese auth/UI strings to English.

</details>

<details>
<summary><strong>⚙️ Windows CI & Automated Releases</strong></summary>

- **CI ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)):** Runs `flutter analyze` and the full `flutter test` suite on `ubuntu-latest`, then builds a Windows `--release` bundle and uploads `desky-windows-release`.
- **Releases ([`.github/workflows/release.yml`](.github/workflows/release.yml)):** Runs the quality gate, compiles the English-only Inno Setup installer (`Desky-Windows-Installer-x64.exe`), archives the portable ZIP (`Desky-Windows-Release-x64.zip`), and publishes both cleanly on GitHub Releases (skipping MSIX/Store steps automatically on pre-release tags or when optional secrets are unset).

</details>

---

<a id="google-login"></a>

## 🔐 Google Sign-In Setup

Email/password login and existing local Windows sessions restore automatically out of the box.

To enable **Continue with Google** in self-built binaries:

1. **GitHub Actions builds:** Add `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` as **Repository Secrets** — both workflows pass them via `--dart-define` automatically (and build cleanly when unset).
2. **Local runtime override:** Place a `.env` file next to `desky.exe`:

```env
GOOGLE_CLIENT_ID=your_google_client_id
GOOGLE_CLIENT_SECRET=your_google_client_secret
```

---

## ⚖️ Disclaimer & License

> **Desky** is an independent, open-source third-party client and is not affiliated, endorsed, sponsored, or associated with **Pallo Inc.** or **Yeolpumta (YPT)**. All trademarks belong to their respective owners.

This repository ships the **GNU General Public License v3.0 (GPL-3.0)** in [LICENSE](LICENSE) *(note: upstream's original README listed MIT, whereas the `LICENSE` file included in the repository is GPL-3.0)*.
