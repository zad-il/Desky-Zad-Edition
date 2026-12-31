<div align="center">

<img src="assets/icons/icon.png" alt="Desky — Zad Edition" width="84" />

# Desky — Zad Edition

*A lightweight, minimalist, Windows-only fork of [Desky](https://github.com/huneyoliv/desky), built for reliable, distraction-free Yeolpumta (YPT) studying.*

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square&logo=windows&logoColor=white)
![Minimized RAM](https://img.shields.io/badge/Minimized%20RAM-%3C20%20MB-0E7490?style=flat-square)
![Themes](https://img.shields.io/badge/Themes-12%20%2B%20System-6D4CA7?style=flat-square)
![Fonts](https://img.shields.io/badge/Fonts-12%20Native-D29922?style=flat-square)
![English UI](https://img.shields.io/badge/UI-English-4B655B?style=flat-square)
![License GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2EA043?style=flat-square)

<p>
  <a href="#installation">Installation</a> ·
  <a href="#whats-inside">What's Inside</a> ·
  <a href="#key-features">Key Features</a> ·
  <a href="#themes--palette">Themes & Palette</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#what-was-removed">Removed</a> ·
  <a href="#credits">Credits</a>
</p>

</div>

---

<a id="installation"></a>

## Installation

Built exclusively for **Windows x64**.

1. Open [GitHub Releases](https://github.com/zad-il/Desky-Zad-Edition/releases).
2. Download and run the latest Windows x64 installer.

Requires Windows x64 and an internet connection for authentication, groups, and syncing. Study sessions recorded offline are saved locally and synced automatically once you reconnect.

---

<a id="whats-inside"></a>

## What's Inside

One single-row top bar combining window controls (`—`, `□`, `×`) with **4 focused views** and zero secondary sub-tabs (`820×560` default, compact-safe down to `440×460`):

| View | Purpose |
| :--- | :--- |
| **Timer** | Minimal focus timer, auto-sorted subjects (by today's study time + live/pending time), and actionable offline sync queue. |
| **My Groups** | Joined YPT groups with drag-to-reorder, live member timers, weekly/daily/monthly rankings, and Studicon/avatar rendering. |
| **Calendar** | Monthly study-time calendar synced with your effective country timezone and study-day reset boundary. |
| **Profile** | Account overview, 12 themes (+ OS System mode), 12 native Windows fonts, inline study preferences, and Danger Zone controls. |

---

<a id="key-features"></a>

## Key Features & Reliability

- **Real YPT Offline Sync:** Pure offline sessions sync via YPT's retroactive `POST /study/add` endpoint, while mid-session disconnects replay `/study/stop` with server-side deduplication. Pending sessions immediately count toward Today Total and Subject totals, expose real server error codes with **Retry / Discard** actions, and are isolated per user account.
- **Unified Connection & Offline Mode:** Automatic `Online / Offline / Session Expired` detection (`GET /time/` + `401/403` handling) displays a slim status bar, pauses background polling when offline, gates online-only tabs (`My Groups`, `Group Detail`, `Calendar`) behind a clean retry screen, and preserves saved sessions if your token expires.
- **Live Mobile Sync & Non-Destructive Refreshes:** Uses `POST /user/v2/reload/info` to detect active and completed mobile YPT sessions (`sm + ad` totals) on reconnect or window resume. Transient network errors preserve previously loaded group/calendar data instead of blanking screens, and past Calendar quarters are cached in memory.
- **Strict Country, Timezone & Study-Day Rules:** Your selected country, GMT offset (including half-hour offsets such as `GMT+03:30`), and manual **Study Day Start** persist across restarts and apply consistently across Timer, Groups, Rankings, Calendar, and offline sync dates.
- **12 Native Windows Fonts:** Instant switching in Profile with zero bundled font files (`Segoe UI`, `Bahnschrift`, `Calibri`, `Candara`, `Trebuchet MS`, `Tahoma`, `Verdana`, `Consolas`, `Courier New`, `Georgia`, `Cambria`, `Palatino Linotype`) while keeping `tabularFigures` alignment on timer digits.
- **Polish & Bug Fixes:** Fixed Light-theme dialog contrast, wired the **Show break time** toggle cleanly (keeping elapsed study time visible while paused), prevented cross-account cache leakage on logout/switch, sped up offline cold starts, fixed subject edit validation, and eliminated `440×460` layout overflows.

---

<a id="themes--palette"></a>

## Themes & Subject Palette

- **12 Low-Glare Themes + OS System Mode:** Replaces harsh `#000000` / `#FFFFFF` backgrounds with three readable tiers:
  - **Soft Dark:** Soft Lilac *(default)*, Midnight Navy, Forest Emerald, Sunset Amber
  - **Dim:** Nordic Frost, Dusk Rose, Warm Graphite, Synth Twilight
  - **Soft Light:** Daylight Lilac, Porcelain Sky, Warm Parchment, Sage Linen
- **24 High-Distinction Subject Colors:** Curated, perceptually separated (`CIELAB`), theme-safe YPT colors with no near-duplicates—staying distinct and legible across all 12 themes while preserving custom colors set on mobile.

---

<a id="performance"></a>

## Performance & Memory

Memory usage is heavily optimized for long background study sessions—dropping **below 20 MB RAM when minimized** via:

- **Win32 Working-Set Trim** (`SetProcessWorkingSetSize`) on minimize.
- **Image Cache Controls:** Capped at `16 MB / 80 images`, `192 px` avatar decode bounds, and flushed on minimize/hidden states.
- **Scoped State Rebuilds & Shared HTTP Pool:** Granular Riverpod `.select(...)` listeners and a single shared `Dio` client.

---

<a id="what-was-removed"></a>

## What Was Removed

To stay lean and distraction-free, the following upstream components were removed:

- **Features:** Pomodoro, Strict Focus, Mini-Player, OBS channel, Timeline, Manual Study Log, Planner/To-Do/Timetable, Flashcards, Timelapse, Stats/24h Map, Store/Avatar Picker, Explore Groups, Group Chat, Leader Panel, Notifications, In-App Updates, Theme Studio, Discord RPC, and Global Rankings.
- **Overhead:** macOS/Linux targets, bundled fonts, unused localization maps/assets, and 25+ heavy dependencies (`media_kit`, `syncfusion`, `fl_chart`, `audioplayers`, `just_audio`, `lottie`, `flutter_svg`, etc.).

Only **6 core modules** remain in `lib/features/`: `auth`, `groups`, `profile`, `ranks` *(Calendar)*, `settings`, and `timer`.

---

## Build from Source

**Requirements:** Windows x64, Flutter SDK, Visual Studio (*Desktop development with C++*), and Git.

```bash
flutter pub get
flutter analyze
flutter test
flutter build windows --release
```

Output path: `build/windows/x64/runner/Release/`

> **Google Sign-In note:** Never embed a confidential OAuth client secret in a distributed desktop binary or `.env` file alongside `desky.exe`. Use a native PKCE flow or server-mediated exchange for production builds.

---

<a id="credits"></a>

## Credits & License

Huge thanks to [**@huneyoliv**](https://github.com/huneyoliv) for creating the original [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky), which provides the foundation for this fork.

> **Disclaimer:** **Desky — Zad Edition** is an independent, open-source third-party client and is not affiliated with or endorsed by **Pallo Inc.** or **Yeolpumta (YPT)**.

Licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).
