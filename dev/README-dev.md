# lagk3u optimizer - developer notes

- Program: `..\lagk3u optimizer.cmd` -> `..\src\lagk3u.ps1` (WPF). Engine + backups: `src\core\Engine.ps1`, tweak definitions: `src\tweaks\*.ps1`, C# helpers: `src\native\*.cs` (compiled once to `C:\ProgramData\lagk3u\bin`).
- Data, backups, settings, log: `C:\ProgramData\lagk3u` (backup.json, settings.json, preset.json, lagk3u.log).
- Greek UI: `src\lang\el.json` (exact strings + regex patterns).
- Tests (run as admin, they put the PC back as it was):
  - `tests\Test-Tweaks.ps1` round-trips every tweak (apply -> verify -> undo -> verify).
  - `tests\Test-WiFi.ps1` the Wi-Fi card tweaks, with automatic reconnect.
  - `tests\Build-Icon.ps1` rebuilds `src\assets\lagk3u.ico`.
- Design notes and decisions: `research.md`.
- Not public: do not upload anywhere until the owner decides.
