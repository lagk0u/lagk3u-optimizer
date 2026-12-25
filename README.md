<p align="center">
  <img src="docs/banner.png" alt="lagk3u optimizer - made in Greece" width="100%">
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/lagk0u/lagk3u-optimizer?color=FF5E7E&label=download&style=for-the-badge" alt="download"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-FF5E7E?style=for-the-badge" alt="Windows 10 | 11">
  <img src="https://img.shields.io/badge/made%20in-Greece%20%F0%9F%87%AC%F0%9F%87%B7-0D5EAF?style=for-the-badge" alt="made in Greece">
  <img src="https://img.shields.io/badge/license-MIT-FF5E7E?style=for-the-badge" alt="MIT">
</p>

<h1 align="center">lagk3u optimizer</h1>
<p align="center"><b>A clean, minimal Windows 10 / 11 optimizer. Every tweak is real, documented, backed up and undoable.</b><br>
Φτιαγμένο στην Ελλάδα 🇬🇷 · English + Ελληνικά</p>

<p align="center"><img src="docs/shot-intro.png" alt="intro" width="80%"></p>

## Download
**Quick install:** open PowerShell and paste this:
```powershell
irm https://raw.githubusercontent.com/lagk0u/lagk3u-optimizer/main/install.ps1 | iex
```
It downloads the latest release, checks its SHA-256, installs it in `%LOCALAPPDATA%\lagk3u-optimizer` and starts it. You only need this once per PC: after that the app finds new versions itself and asks before updating.

**Or by hand:**
1. Get the zip from the **[latest release](../../releases/latest)**.
2. Extract it (right click → *Extract All*).
3. Double-click **`lagk3u optimizer.cmd`** and allow administrator rights.

If Windows says *"Windows protected your PC"*: **More info → Run anyway** (shown for every program without a paid certificate).
The app updates itself: when a new version is out it asks you first.

## EASY mode: one button
Health score, live temperatures and one **Optimize** button. You see the list of changes before anything happens.

<p align="center"><img src="docs/shot-easy.png" alt="EASY mode" width="90%"></p>

## ADVANCED mode: every tweak is a switch
Each card says what it does, the trade-off (in amber) and exactly which settings it changes.

<p align="center"><img src="docs/shot-gaming.png" alt="Gaming tweaks" width="90%"></p>

| Presets | NVIDIA 3D settings |
|---|---|
| <img src="docs/shot-presets.png" alt="Presets"> | <img src="docs/shot-nvidia.png" alt="NVIDIA"> |
| **Network (Wi-Fi + Ethernet)** | **Before / after benchmark** |
| <img src="docs/shot-network.png" alt="Network"> | <img src="docs/shot-dashboard.png" alt="Dashboard"> |

### 🇬🇷 Ελληνικά
<p align="center"><img src="docs/shot-easy-el.png" alt="Ελληνικό περιβάλλον" width="90%"></p>

## What's inside
- **Presets**: SAFE (no side effects), GAMING (lower latency), EXTREME (aggressive, with warnings).
- Gaming, latency, laptop, mouse, NVIDIA 3D settings, Wi-Fi / Ethernet, privacy, services, debloat, deep clean, repair, Windows Update, startup apps, taskbar.
- Before / after benchmark with a Task Manager screenshot, live temperatures, driver update check, HTML report.
- **GUARD**: re-applies your tweaks if a Windows update undoes them.
- **Auto-update** from this page, SHA-256 checked, always asks first.

## Safety
- Every change is **backed up first** and can be **undone**: switch it off, *Undo preset*, or *Undo everything*. Backups + log: `C:\ProgramData\lagk3u`.
- Plain text source (PowerShell, XAML, C#): nothing hidden, read any file with Notepad.
- Works on any PC and language; custom Windows builds (Atlas, ReviOS, …) are detected.

## License
MIT · made in Greece 🇬🇷 by **lagk3u** · built with Claude Code
