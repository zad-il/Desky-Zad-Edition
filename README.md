<div align="center">

<img src="assets/icons/icon.png" alt="Desky — Zad Edition" width="80" />

# Desky — Zad Edition

*A lightweight, minimalist, Windows-only fork of [Desky](https://github.com/huneyoliv/desky) built for distraction-free YPT studying.*

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square&logo=windows&logoColor=white)
![Installer Only](https://img.shields.io/badge/Distribution-Installer%20Only-2EA043?style=flat-square)
![Minimized RAM <20 MB](https://img.shields.io/badge/Minimized%20RAM-%3C20%20MB-0E7490?style=flat-square)
![12 WCAG AA Themes](https://img.shields.io/badge/Themes-12%20WCAG%20AA-6D4CA7?style=flat-square)
![English UI](https://img.shields.io/badge/UI-English-4B655B?style=flat-square)

<p>
  <a href="#features">Features</a> ·
  <a href="#what-was-removed">What Was Removed</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#download">Download</a> ·
  <a href="#credits">Credits</a>
</p>

</div>

---

<a id="credits"></a>

## Credits & Attribution

> Huge thanks to [**@huneyoliv**](https://github.com/huneyoliv) for creating the original [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky).
>
> All core architecture, Yeolpumta (YPT) API integration, sync logic, theme engine, and desktop foundation belong to **@huneyoliv**. **Desky — Zad Edition** (`zad-il/Desky-Zad-Edition`) trims and refines it into a focused, low-memory Windows daily build.

---

## At a Glance

| Aspect | Original Desky | Desky — Zad Edition |
| :--- | :--- | :--- |
| **Windows Footprint** | ~98 MB | **~13 MB range** |
| **Active RAM** | Higher baseline | **~90–100 MB** *(even in groups)* |
| **Minimized RAM** | Un-trimmed | **< 20 MB** |
| **Platforms** | Windows · macOS · Linux | **Windows x64 only** |
| **Themes** | 9 presets (incl. `#000000` / `#FFFFFF`) | **12 WCAG 2.1 AA themes** *(Dark / Dim / Light)* |
| **Fonts** | Bundled font assets | **12 native Windows fonts** *(0 KB assets)* |
| **Subject Colors** | Limited preset list | **48 curated theme-safe colors** |
| **Distribution** | Multi-platform packages | **Single Windows Installer (`.exe`)** |

---

<a id="features"></a>

## Key Features & Improvements

- **Unified Single-Row Top Bar:** Window controls (`—`, `□`, `×`) are merged directly into the navigation bar alongside the 4 streamlined views (**Timer**, **My groups**, **Calendar**, **Profile**), with a draggable center area, zero secondary sub-tab bars, and zero redundant page `AppBar` headers. Opens at a compact **`820×560`** default window size (`440×460` minimum).
- **Smarter Timer & Subjects:** Active subjects automatically sort descending by today's study time (including live unsynced running session time, with stable tie-breaking by `order` and list position). Subject creation/editing offers an expanded **48-color**, YPT-compatible, theme-safe spectrum that safely preserves custom colors set on mobile. **My groups** automatically refreshes when opened.
- **12 Native Windows Fonts (0 KB Overhead):** Switch fonts live in **Profile** — *System Default (Segoe UI)*, *Bahnschrift*, *Calibri*, *Candara*, *Trebuchet MS*, *Tahoma*, *Verdana*, *Consolas*, *Courier New*, *Georgia*, *Cambria*, and *Palatino Linotype* — with `tabularFigures` preserved on timer numerals.
- **Streamlined Auth & Profile:** Clean centered login screen, inline study preferences (**Font**, **Study Day Start**, **Show break time**) directly inside **Profile**, and **Log out** placed above **Delete My Account** in the **Danger Zone**.
- **Stability & Bug Fixes:** Fixed group and member Studicon / custom avatar CDN rendering, narrow-width layout safety down to `440×460`, Forgot Password and Change Password error handling, sign-up token rollback, `checkUsernameExists` error propagation, offline sync and settings async race conditions, dialog controller disposal, and remaining non-English strings.

<a id="themes"></a>

### 12 Redesigned WCAG 2.1 AA Themes

Harsh pure-black (`#000000`) and blinding pure-white (`#FFFFFF`) backgrounds have been replaced with 3 balanced, low-glare elevation tiers where every text level (`textPrimary`, `textSecondary`, `textMuted`) and light-theme button contrast passes **WCAG 2.1 AA (≥ 4.5:1)**:

| Tier | Themes |
| :--- | :--- |
| **4 Soft Dark** | `Soft Lilac (Default)` · `Midnight Navy` · `Forest Emerald` · `Sunset Amber` |
| **4 Dim (Mid-Tone)** | `Nordic Frost` · `Dusk Rose` · `Warm Graphite` · `Synth Twilight` |
| **4 Soft Light** | `Daylight Lilac` · `Porcelain Sky` · `Warm Parchment` · `Sage Linen` |

---

<a id="what-was-removed"></a>

## What Was Removed

To keep the app fast, quiet, and minimal, the following upstream features, platforms, and dependencies were removed:

- **Timer & Focus bloat:** **Pomodoro mode**, Strict Focus mode, Mini-Player / Floating overlay, and the unused OBS window channel.
- **Study tracking extras:** Timeline view, Manual Study Log, Planner / To-Do / Timetable, Flashcards / Decks, Timelapse, and Stats / 24h Map.
- **Social & Store bloat:** Store & Avatar/Studicon Picker, Explore / Browse Groups tab, Group Chat, Leader Panel, Notifications, In-App Updates, Theme Studio, Discord RPC, and Global Rankings.
- **Platform, Media & Localization bloat:** macOS & Linux builds, bundled font files, 10 unused non-English fallback maps, dead assets, Microsoft Store MSIX / portable archive release steps, and 25+ heavy/unused packages removed from `pubspec.yaml` (`media_kit`, `syncfusion` PDF viewer, `fl_chart`, `audioplayers`, `just_audio`, `lottie`, `flutter_svg`, `flutter_markdown`, `wakelock_plus`, `file_picker`, `cryptography`, `archive`, `ffi`, etc.).

Only 6 focused feature modules remain in `lib/features/`: `auth`, `groups`, `profile`, `ranks` *(Calendar-only)*, `settings`, and `timer`.

---

<a id="performance"></a>

## Memory & Performance

Desky — Zad Edition maintains a lean real-world Windows memory profile: **< 20 MB RAM when minimized** and **~90–100 MB active** (including while browsing study groups).

- **Win32 working-set trim on minimize:** Calls `SetProcessWorkingSetSize` on `WM_SIZE` (`SIZE_MINIMIZED`) in `windows/runner/flutter_window.cpp` and clears Flutter's `ImageCache` on minimize/hidden/paused states in `lib/main.dart`.
- **Tight image & avatar bounds:** Caps `imageCache` at **16 MB / 80 images** and clamps avatar decode dimensions to **192 px** (`memCacheWidth`/`memCacheHeight` and `cacheWidth`/`cacheHeight`).
- **Scoped Riverpod rebuilds:** Uses `.select(...)` selectors across Timer, Profile, and Groups so 1-second timer ticks do not trigger unnecessary full-screen rebuilds.
- **Shared networking pool:** Reuses a single `ApiClient.shared` / `Dio` connection pool and interceptor chain across repositories.

---

<a id="download"></a>

## Download & Installation

Download the single **Windows x64 Installer (`Desky-Windows-Installer-x64.exe`)** from the latest release and run it to install:

- [**Download Latest Release (`Desky-Windows-Installer-x64.exe`)**](https://github.com/zad-il/Desky-Zad-Edition/releases/latest)

Releases are built and published automatically from version tags (`v*.*.*`) via [`.github/workflows/release.yml`](.github/workflows/release.yml) after passing `flutter analyze` and the full `flutter test` suite.

<details>
<summary><strong>Note on Authentication & Google Sign-In</strong></summary>

Email/password login, account sign-up, and existing local Windows sessions work out of the box.

To enable **Continue with Google** in self-built binaries:
1. **GitHub Actions:** Configure `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` as Repository Secrets (passed via `--dart-define` during the Windows release build; builds succeed cleanly even when unset).
2. **Local override:** Place a `.env` file next to `desky.exe`:

```env
GOOGLE_CLIENT_ID=your_google_client_id
GOOGLE_CLIENT_SECRET=your_google_client_secret
```

</details>

---

## Disclaimer & License

> **Desky** is an independent, open-source third-party client and is not affiliated with, endorsed by, sponsored by, or associated with **Pallo Inc.** or **Yeolpumta (YPT)**. All trademarks belong to their respective owners.

This repository is distributed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) for details *(upstream's original README cited MIT, whereas the `LICENSE` file shipped in the repository is GPL-3.0)*.
