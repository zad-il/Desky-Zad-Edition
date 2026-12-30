 <div align="center">

<img src="assets/icons/icon.png" alt="Desky — Zad Edition" width="84" />

# Desky — Zad Edition

*A lightweight, minimalist, Windows-only fork of [Desky](https://github.com/huneyoliv/desky), built for distraction-free Yeolpumta (YPT) studying.*

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square&logo=windows&logoColor=white)
![Minimized RAM](https://img.shields.io/badge/Minimized%20RAM-%3C20%20MB-0E7490?style=flat-square)
![Themes](https://img.shields.io/badge/Themes-12-6D4CA7?style=flat-square)
![Fonts](https://img.shields.io/badge/Fonts-12%20Native%20(0%20Bundled)-D29922?style=flat-square)
![English UI](https://img.shields.io/badge/UI-English-4B655B?style=flat-square)
![License GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2EA043?style=flat-square)

<p>
  <a href="#installation">Installation</a> ·
  <a href="#whats-inside">What's Inside</a> ·
  <a href="#features">Features</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#what-was-removed">Removed Features</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#credits">Credits</a>
</p>

</div>

---

<a id="installation"></a>

## Installation

Desky — Zad Edition is currently built for **Windows x64 only**.

1. Visit the [GitHub Releases](https://github.com/zad-il/Desky-Zad-Edition/releases) page.
2. Download the latest available Windows x64 release.
3. Run the application.

For users who prefer building from source, see [Build from Source](#build-from-source).

### Requirements

- Windows x64.
- Internet connection for authentication, YPT API requests, group data, and synchronization.
- Offline study sessions can be queued locally and synchronized when connectivity returns.

---

<a id="credits"></a>

## Credits & Attribution

Huge thanks to [**@huneyoliv**](https://github.com/huneyoliv) for creating the original [**Desky (`huneyoliv/desky`)**](https://github.com/huneyoliv/desky).

The original project provides the foundation for the architecture, Yeolpumta (YPT) API integration, synchronization logic, theme engine, and desktop application.

**Desky — Zad Edition** (`zad-il/Desky-Zad-Edition`) is a derivative fork that removes unnecessary features, streamlines the interface, and focuses on a lightweight, distraction-free Windows studying experience.

All upstream license and copyright notices are retained in accordance with the project's licensing terms.

---

## At a Glance

| Aspect | Original Desky | Desky — Zad Edition |
| :--- | :--- | :--- |
| **Active RAM** | ~100–125 MB | **~50–70 MB** |
| **Heavy-Use RAM** | ~130–150+ MB | **Up to ~100 MB** |
| **Minimized RAM** | ~100–150 MB | **< 20 MB** |
| **Platforms** | Windows · macOS · Linux | **Windows x64 only** |
| **Themes** | 9 presets | **12 redesigned themes** |
| **Fonts** | Bundled font files | **12 native Windows fonts** |
| **Subject Colors** | Limited preset list | **48 curated theme-safe colors** |
| **Interface** | Multiple views and sub-tabs | **4 views, single top bar** |

*Memory figures are approximate observations, not guaranteed limits. Actual usage depends on the system, application state, and measurement conditions.*

---

<a id="whats-inside"></a>

## What's Inside

Everything is consolidated into a single top bar with **4 main views** and **zero secondary sub-tab bars**.

| View | Role |
| :--- | :--- |
| **Timer** | Minimal focus timer, subject selector automatically sorted by today's study time, live elapsed tracking, and offline session queue. |
| **My Groups** | Joined YPT study groups with drag-to-reorder, automatic refresh on entry, live member timers, and Studicon/avatar rendering. |
| **Calendar** | Monthly study-time calendar synchronized with the effective country-specific study-day reset boundary. |
| **Profile** | Account overview, 12-theme picker, live 12-font selector, inline study preferences, and Danger Zone controls. |

---

<a id="features"></a>

## Key Features & Improvements

- **Unified Single-Row Top Bar:** Window controls (`—`, `□`, `×`) are integrated directly into the navigation bar alongside the four views. Includes a draggable center area, no secondary sub-tab bars, and no redundant page `AppBar` headers. Launches at a compact **`820×560`** default size with a **`440×460`** minimum.

- **Smarter Timer & Subjects:** Active subjects automatically sort in descending order by today's study time, including live unsynchronized session time, with stable tie-breaking. Subject creation and editing include **48 curated, theme-safe, YPT-compatible colors**, while preserving custom colors configured through mobile.

- **12 Native Windows Fonts:** Switch fonts instantly from **Profile**, without bundling additional font files. Available options:
  - System Default (Segoe UI)
  - Bahnschrift
  - Calibri
  - Candara
  - Trebuchet MS
  - Tahoma
  - Verdana
  - Consolas
  - Courier New
  - Georgia
  - Cambria
  - Palatino Linotype

  Timer digits retain `tabularFigures` for consistent alignment. Font availability depends on the fonts installed on the Windows system.

- **Streamlined Authentication & Profile:** Centered login screen, inline study preferences (**Font**, **Study Day Start**, and **Show Break Time**) directly inside Profile, and **Log out** positioned above **Delete My Account** inside the Danger Zone.

- **Stability & Bug Fixes:** Improved group/member Studicon and custom avatar CDN rendering, narrow-width layout safety down to `440×460`, password reset/change error handling, sign-up token rollback, offline synchronization, settings-related asynchronous race conditions, dialog controller disposal, and remaining non-English UI strings.

---

<a id="themes"></a>

## 12 Redesigned Low-Glare Themes

Harsh pure-black (`#000000`) and blinding pure-white (`#FFFFFF`) backgrounds have been replaced with **three comfortable background tiers**: Soft Dark, Dim, and Soft Light.

Each theme combines a carefully selected background and accent color to provide a consistent visual experience.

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

Contrast depends on the actual foreground/background combinations and UI states. The palette is designed for readability, but WCAG compliance should be established through contrast testing of the rendered interface.

---

<a id="what-was-removed"></a>

## What Was Removed

To keep the application lightweight and focused, the following upstream features, platforms, and dependencies were removed.

### Timer & Focus
- Pomodoro mode.
- Strict Focus mode.
- Mini-Player / Floating overlay.
- Unused OBS window channel.

### Study Tracking
- Timeline view.
- Manual Study Log.
- Planner / To-Do / Timetable.
- Flashcards / Decks.
- Timelapse.
- Stats / 24h Map.

### Social & Store
- Store & Avatar/Studicon Picker.
- Explore / Browse Groups tab.
- Group Chat.
- Leader Panel.
- Notifications.
- In-App Updates.
- Theme Studio.
- Discord RPC.
- Global Rankings.

### Platform, Media & Localization
- macOS and Linux builds.
- Bundled font files.
- 10 unused non-English fallback maps.
- Dead and unused assets.
- MSIX / portable archive release steps.
- 25+ heavy or unused packages, including:
  - `media_kit`
  - `syncfusion` PDF viewer
  - `fl_chart`
  - `audioplayers`
  - `just_audio`
  - `lottie`
  - `flutter_svg`
  - `flutter_markdown`
  - `wakelock_plus`
  - `file_picker`
  - `cryptography`
  - `archive`
  - `ffi`

Only **6 focused feature modules** remain in `lib/features/`:

`auth`, `groups`, `profile`, `ranks` (Calendar-only), `settings`, and `timer`.

---

<a id="performance"></a>

## Memory & Performance

One of the primary goals of Desky — Zad Edition is reducing memory usage, particularly while the application is minimized.

### Observed RAM Usage

| Usage Scenario | Original Desky | Zad Edition |
| :--- | :---: | :---: |
| **Active (Timer & everyday use)** | ~100–125 MB | **~50–70 MB** |
| **Heavy use (Busy groups and additional activity)** | ~130–150+ MB | **Up to ~100 MB** |
| **Minimized (Running in background)** | ~100–150 MB | **Below 20 MB** |

The Zad Edition's minimized memory usage can drop below **20 MB** in local testing, while normal visible usage generally stays around **50–70 MB**.

These are approximate real-world observations, not fixed limits or guarantees. Results may vary depending on Windows version, hardware, application state, group activity, image loading, and measurement method. Comparisons are most meaningful when both builds are measured on the same machine under equivalent conditions.

### How It Stays Lean

- **Win32 Working-Set Trim on Minimize:** Requests Windows to trim the process working set when the window receives `WM_SIZE` with `SIZE_MINIMIZED`, implemented in `windows/runner/flutter_window.cpp`. This can reduce the RAM reported by Windows without necessarily releasing all memory allocated by the process.

- **Flutter Image Cache Management:** Flushes Flutter's `ImageCache` during minimize, hidden, and paused application states in `lib/main.dart`.

- **Tight Image & Avatar Decode Bounds:** Caps the image cache at **16 MB / 80 images** and limits avatar decoding to **192 px** through `memCacheWidth`, `memCacheHeight`, `cacheWidth`, and `cacheHeight`.

- **Scoped Riverpod Rebuilds:** Uses `.select(...)` selectors across Timer and Profile so one-second timer updates refresh only the necessary time labels rather than rebuilding entire screens.

- **Shared Networking Pool:** Reuses a single `ApiClient.shared` / `Dio` connection pool and interceptor chain across repositories.

---

## Build from Source

### Requirements

- Windows x64.
- Flutter SDK compatible with the project's dependencies.
- Visual Studio with the **Desktop development with C++** workload.
- Git.

### Build Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build windows --release
```

The release build will be generated in:

```text
build/windows/x64/runner/Release/
```

---

<details>
<summary><strong>Authentication & Google Sign-In Notes</strong></summary>

### Standard Authentication

Email/password login, account registration, and existing local Windows sessions are supported.

### Google Sign-In

Google Sign-In requires appropriate OAuth configuration for the build.

**Security note:** A confidential OAuth client secret must not be embedded in a distributed Windows desktop executable or placed in a `.env` file alongside `desky.exe`. Desktop application binaries can be inspected, so embedded secrets cannot be kept confidential.

For a production desktop application, use an appropriate native-app OAuth flow, such as **Authorization Code with PKCE**, or a server-mediated authentication exchange. Keep confidential credentials on the server.

Review the current OAuth implementation before distributing builds that use `GOOGLE_CLIENT_SECRET` through `--dart-define`.

</details>

---

## Disclaimer & License

> **Desky — Zad Edition** is an independent, open-source third-party client. It is not affiliated with, endorsed by, sponsored by, or associated with **Pallo Inc.** or **Yeolpumta (YPT)**. All trademarks belong to their respective owners.

This project is distributed under the **GNU General Public License v3.0 (GPL-3.0)**.

See [LICENSE](LICENSE) for the full license text.

