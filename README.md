# lagk3u optimizer

A Windows 10 / 11 optimizer with a Matrix-style interface, written in plain PowerShell (no installer, no hidden binaries).

**Download:** [latest release](../../releases/latest) → extract the zip → double-click `lagk3u optimizer.cmd` → allow administrator rights.
If Windows says "Windows protected your PC": *More info* → *Run anyway* (shown for every program without a paid certificate).

## What it does
- **EASY mode**: health score and one **OPTIMIZE** button. **ADVANCED mode**: every tweak as its own switch.
- **Presets**: SAFE (no side effects), GAMING (lower latency), EXTREME (aggressive, with warnings).
- Gaming, latency, laptop, mouse, NVIDIA 3D settings, Wi-Fi / Ethernet, privacy, services, debloat, deep clean, repair, Windows Update and startup apps.
- Before / after benchmark with a Task Manager screenshot, live temperatures, driver update check, HTML report.
- **GUARD**: re-applies your tweaks if a Windows update undoes them.
- English and Greek.

## Safety
- Every change is **backed up first** and can be **undone** (switch it off, UNDO PRESET, or UNDO EVERYTHING). Backups and log: `C:\ProgramData\lagk3u`.
- Every tweak lists exactly which registry values / settings it changes.
- **Updates**: at start the app asks GitHub for a newer release, shows what changed and asks before updating. The download is checked with SHA-256. Switch it off in SYSTEM → UPDATES.

## License
MIT. Built with Claude Code.
