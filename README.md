<div align="center">

<img src="assets/icons/icon.png" alt="Desky Logo" width="96" height="96" />

# ⚡ Desky — Zad Edition

**A lightweight, stripped-down, Windows-only personal fork of [Desky](https://github.com/huneyoliv/desky).**

![Platform: Windows x64](https://img.shields.io/badge/Platform-Windows%20x64-0078D4?style=flat-square&logo=windows&logoColor=white)
![Build Size: ~13.5 MB](https://img.shields.io/badge/Build%20Size-~13.5%20MB-2EA043?style=flat-square)
![UI: English Only](https://img.shields.io/badge/UI-English%20Only-6E7681?style=flat-square)

</div>

---

## 🙏 Credits & Appreciation

A huge thank you to [**@huneyoliv**](https://github.com/huneyoliv) — the original creator of [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky).

All core architecture, Yeolpumta (YPT) API integration, sync engine, and original design belong to **@huneyoliv**. **Desky — Zad Edition** (`zad-il/Desky-Zad-Edition`) is simply a minimal personal fork tailored for a smaller footprint and a quieter, Windows-only desktop experience.

---

## 📊 At a Glance

| Aspect | Original Desky | Desky — Zad Edition |
| :--- | :--- | :--- |
| **Windows Build Size** | `~98 MB` | **`~13.5 MB`** (~86% smaller) |
| **Supported Platforms** | Windows, macOS, Linux | **Windows only** |
| **Top Bar** | Separate title bar + tab bar | **Unified single top bar** |
| **Default Window Size** | Large desktop frame | **Compact `820×560`, min `440×460`** |
| **Fonts** | Bundled font assets | **Native Windows fonts, 0 KB overhead** |
| **Interface Language** | Multi-language | **English only** |

---

## ✨ What Changed in This Fork

### 🪶 Ultra-Lightweight Build (~98 MB → ~13.5 MB)
- Removed 20+ heavy or unused dependencies, bundled font files, and non-Windows platform code (`macOS` / `Linux`).
- Stripped out non-essential modules including the Store / Avatar Picker, Timeline, Manual Study Log, and Strict Focus mode (while keeping the standalone **Mini-Player**).

### 🪟 Unified Top Bar & Compact Window
- Merged the window controls and the 4 core navigation tabs (`Timer`, `My groups`, `Rankings`, `Profile`) into a single unified top bar with a draggable middle area.
- Reduced the default startup window size to a compact **`820×560`** (minimum **`440×460`**) without scaling down text or icon clarity.

### 🔤 Native Windows Font Picker (Zero Bundled Fonts)
- Added an inline **Font** selector in **Profile** using pre-installed Windows fonts: `System Default`, `Bahnschrift`, `Calibri`, `Verdana`, `Consolas`, and `Georgia`.
- Each option previews in its own typeface, and `tabularFigures` remain enabled on timer digits so numbers never jitter while ticking.

### 🎨 Streamlined & Minimalist UI
- Centered, clean **Login** screen with the decorative left branding panel removed.
- Moved key preferences inline inside **Profile** (`Font`, `Study Day Start`, `Show break time`).
- Placed **`Log out`** inside the **Danger Zone** card directly above **`Delete My Account`**, and completed an English-only UI cleanup.

### 🐛 Bug Fixes & Stability
- Fixed other users' Studicon and custom avatar rendering in **Groups** & **Rankings** via CDN fallbacks.
- Fixed **Mini-Player** vertical overflow at `360×240` and narrow-width action button fitting.
- Fixed **Forgot Password** and **Change Password** error handling so server/network failures are surfaced accurately instead of silently passing.
- Fixed **sign-up** token rollback when nickname setup fails, guarded offline sync and settings against async race conditions, and properly disposed dialog controllers.

---

## 🔐 Note on Google Sign-In

Email/password login and existing local Windows sessions work out of the box.

To enable **Continue with Google** in self-built binaries, provide `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` via GitHub Repository Secrets (passed automatically at build time) or place a `.env` file next to `desky.exe`:

```env
GOOGLE_CLIENT_ID=your_google_client_id
GOOGLE_CLIENT_SECRET=your_google_client_secret
```

---

## ⚖️ Disclaimer & License

> **Desky** is an independent, open-source third-party client and is not affiliated, endorsed, sponsored, or associated with **Pallo Inc.** or **Yeolpumta (YPT)**. All trademarks belong to their respective owners.

This repository includes the **GNU General Public License v3.0 (GPL-3.0)** in [LICENSE](LICENSE) *(note: upstream's original README listed MIT, whereas the `LICENSE` file shipped with the repository is GPL-3.0)*.
