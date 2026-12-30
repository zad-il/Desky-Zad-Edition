<div align="center">

<img src="assets/icons/icon.png" alt="Desky — Zad Edition" width="84" />

# Desky — Zad Edition

*A lightweight, minimalist, Windows-only fork of [Desky](https://github.com/huneyoliv/desky) built for distraction-free YPT studying.*

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square&logo=windows&logoColor=white)
![Minimized RAM](https://img.shields.io/badge/Minimized%20RAM-%3C20%20MB-0E7490?style=flat-square)
![12 WCAG AA Themes](https://img.shields.io/badge/Themes-12%20WCAG%20AA-6D4CA7?style=flat-square)
![12 Native Fonts](https://img.shields.io/badge/Fonts-12%20Native%20(0%20KB)-D29922?style=flat-square)
![English UI](https://img.shields.io/badge/UI-English-4B655B?style=flat-square)
![License GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2EA043?style=flat-square)

<p>
  <a href="#whats-inside">What's Inside</a> ·
  <a href="#features">Features</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#what-was-removed">What Was Removed</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#credits">Credits</a>
</p>

</div>

---

<a id="credits"></a>

## Credits & Attribution

> Huge thanks to [**@huneyoliv**](https://github.com/huneyoliv) for creating the original [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky).
>
> All core architecture, Yeolpumta (YPT) API integration, sync logic, theme engine, and desktop foundation belong to **@huneyoliv**. **Desky — Zad Edition** (`zad-il/Desky-Zad-Edition`) trims and refines it into a focused, low-memory Windows daily driver.

---

## At a Glance

| Aspect | Original Desky | Desky — Zad Edition |
| :--- | :--- | :--- |
| **Windows Footprint** | ~98 MB | **~13 MB range** |
| **Active RAM (Normal Use)** | ~100–125 MB | **~75–95 MB** |
| **Active RAM (Busy Groups)** | ~130–150+ MB | **~90–110 MB** |
| **Minimized RAM** | ~100–150 MB | **< 20–55 MB** *(Win32 trimmed)* |
| **Platforms** | Windows · macOS · Linux | **Windows x64 only** |
| **Themes** | 9 presets (incl. `#000000` / `#FFFFFF`) | **12 WCAG 2.1 AA themes** *(Dark · Dim · Light)* |
| **Fonts** | Bundled font files | **12 native Windows fonts** *(0 KB assets)* |
| **Subject Colors** | Limited preset list | **48 curated theme-safe colors** |

---

<a id="whats-inside"></a>

## What's Inside

Everything is consolidated into a single top bar with **4 views** and **zero secondary sub-tab bars**:

| View | Role |
| :--- | :--- |
| **Timer** | Clean focus timer, subject selector auto-sorted by today's study time, live elapsed tracking, and offline session queue |
| **My groups** | Joined YPT study groups with drag-to-reorder, automatic refresh on entry, live member timers, and Studicon/avatar rendering |
| **Calendar** | Monthly study-time calendar synced with your effective country study-day reset boundary |
| **Profile** | Account overview, 12-theme picker, live 12-font selector, inline study preferences, and Danger Zone controls |

---

<a id="features"></a>

## Key Features & Improvements

- **Unified Single-Row Top Bar:** Window controls (`—`, `□`, `×`) sit directly inside the navigation bar alongside the 4 views, with a draggable center area, zero sub-tab bars, and zero redundant page `AppBar` headers. Launches at a compact **`820×560`** default size (`440×460` minimum).
- **Smarter Timer & Subjects:** Active subjects automatically sort descending by today's study time (including live unsynced session time, with stable tie-breaking). Subject creation/editing includes **48 curated, theme-safe, YPT-compatible colors** while preserving any custom colors set on mobile.
- **12 Native Windows Fonts (0 KB Overhead):** Switch fonts live inside **Profile** — *System Default (Segoe UI)*, *Bahnschrift*, *Calibri*, *Candara*, *Trebuchet MS*, *Tahoma*, *Verdana*, *Consolas*, *Courier New*, *Georgia*, *Cambria*, and *Palatino Linotype* — with `tabularFigures` preserved on timer digits.
- **Streamlined Auth & Profile:** Centered login screen, inline study preferences (**Font**, **Study Day Start**, **Show break time**) directly inside **Profile**, and **Log out** placed above **Delete My Account** in the **Danger Zone**.
- **Stability & Bug Fixes:** Fixed group/member Studicon and custom avatar CDN rendering, narrow-width layout safety down to `440×460`, password reset/change error handling, sign-up token rollback, offline sync and settings async race conditions, dialog controller disposal, and remaining non-English strings.

---

<a id="themes"></a>

## 12 Redesigned WCAG 2.1 AA Themes

Harsh pure-black (`#000000`) and blinding pure-white (`#FFFFFF`) backgrounds were replaced with **3 low-glare elevation tiers**. Every text level (`textPrimary`, `textSecondary`, `textMuted`) and light-theme button contrast is verified against **WCAG 2.1 AA (≥ 4.5:1)**:

| Tier | Theme | Background | Accent | Mood |
| :--- | :--- | :---: | :---: | :--- |
| **Soft Dark** | **Soft Lilac (Default)** | `#13111C` | `#A78BFA` | Default twilight obsidian |
| **Soft Dark** | **Midnight Navy** | `#0E1522` | `#5AB8F0` | Deep ocean slate |
| **Soft Dark** | **Forest Emerald** | `#0E1814` | `#4EC997` | Calm pine charcoal |
| **Soft Dark** | **Sunset Amber** | `#17120E` | `#EBA852` | Cozy espresso amber |
| **Dim** | **Nordic Frost** | `#242933` | `#88C0D0` | Nord Polar Night slate |
| **Dim** | **Dusk Rose** | `#28212E` | `#EA98BA` | Soft plum twilight |
| **Dim** | **Warm Graphite** | `#252423` | `#DF956D` | Neutral warm studio gray |
| **Dim** | **Synth Twilight** | `#231F30` | `#D890EC` | Muted orchid dim |
| **Soft Light** | **Daylight Lilac** | `#F3F0F8` | `#6A4BA3` | Soft lavender paper |
| **Soft Light** | **Porcelain Sky** | `#EFF4F9` | `#0F6396` | Cool porcelain mist |
| **Soft Light** | **Warm Parchment** | `#F4EFE6` | `#9E472A` | Sepia reading paper |
| **Soft Light** | **Sage Linen** | `#EFF4F0` | `#1F6B54` | Calm botanical linen |

---

<a id="what-was-removed"></a>

## What Was Removed

To keep the binary lean and eliminate distractions, the following upstream features, platforms, and dependencies were stripped out:

- **Timer & Focus bloat:** **Pomodoro mode**, Strict Focus mode, Mini-Player / Floating overlay, and the unused OBS window channel.
- **Study tracking extras:** Timeline view, Manual Study Log, Planner / To-Do / Timetable, Flashcards / Decks, Timelapse, and Stats / 24h Map.
- **Social & Store bloat:** Store & Avatar/Studicon Picker, Explore / Browse Groups tab, Group Chat, Leader Panel, Notifications, In-App Updates, Theme Studio, Discord RPC, and Global Rankings.
- **Platform, Media & Localization bloat:** macOS & Linux builds, bundled font files, 10 unused non-English fallback maps, dead assets, MSIX / portable archive release steps, and 25+ heavy/unused packages (`media_kit`, `syncfusion` PDF viewer, `fl_chart`, `audioplayers`, `just_audio`, `lottie`, `flutter_svg`, `flutter_markdown`, `wakelock_plus`, `file_picker`, `cryptography`, `archive`, `ffi`, etc.).

Only 6 focused feature modules remain in `lib/features/`: `auth`, `groups`, `profile`, `ranks` *(Calendar-only)*, `settings`, and `timer`.

---

<a id="performance"></a>

## Memory & Performance

| Usage Scenario | Before Optimization | After Optimization | Real-World Reduction |
| :--- | :---: | :---: | :---: |
| **Active (Timer & everyday use)** | ~100–125 MB | **~75–95 MB** | **~15–30 MB saved** |
| **Active (After browsing busy groups)** | ~130–150+ MB | **~90–110 MB** | **~25–45 MB saved** |
| **Minimized (Timer running in background)** | ~100–150 MB | **~25–55 MB** *(drops **< 20 MB** on Windows)* | **~50–90+ MB saved** |

**How it stays lean:**
- **Win32 working-set trim on minimize:** Calls `SetProcessWorkingSetSize` on `WM_SIZE` (`SIZE_MINIMIZED`) in `windows/runner/flutter_window.cpp` and flushes Flutter's `ImageCache` on minimize/hidden/paused states in `lib/main.dart`.
- **Tight image & avatar decode bounds:** Caps `imageCache` at **16 MB / 80 images** and clamps avatar decoding to **192 px** (`memCacheWidth`/`memCacheHeight` and `cacheWidth`/`cacheHeight`).
- **Scoped Riverpod rebuilds:** Uses `.select(...)` selectors across Timer and Profile so 1-second ticks only update time labels instead of rebuilding whole screens.
- **Shared networking pool:** Reuses a single `ApiClient.shared` / `Dio` connection pool and interceptor chain across all repositories.

---

<details>
<summary><strong>Build from Source & Authentication Notes</strong></summary>

### Local Windows Build & Checks

```bash
flutter pub get
flutter analyze
flutter test
flutter build windows --release
```

### Authentication & Google Sign-In

Email/password login, account sign-up, and existing local Windows sessions work out of the box.

To enable **Continue with Google** in self-built binaries:
1. **GitHub Actions:** Add `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` under **Settings → Secrets and variables → Actions** (passed via `--dart-define` during release builds).
2. **Local override:** Place a `.env` file next to `desky.exe`:

```env
GOOGLE_CLIENT_ID=your_google_client_id
GOOGLE_CLIENT_SECRET=your_google_client_secret
```

</details>

---

## Disclaimer & License

> **Desky** is an independent, open-source third-party client and is not affiliated with, endorsed by, sponsored by, or associated with **Pallo Inc.** or **Yeolpumta (YPT)**. All trademarks belong to their respective owners.

Distributed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) for full details.
