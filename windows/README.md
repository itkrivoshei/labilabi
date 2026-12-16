# Windows

Clean Windows 11 Pro install from one USB stick, then one script for apps, settings and the desktop look.

## Files

| | |
|---|---|
| `autounattend.xml` | Answers Windows Setup: language, disk, no bloat, privacy settings, local admin account |
| `pc-setup.ps1` | After first login: apps (winget), settings, desktop look. Safe to run again |
| `START-HERE.cmd` | Double-click to run `pc-setup.ps1` |
| `make-usb.sh` | Writes the ISO and these files to a USB stick (Linux/macOS) |
| `machines/*.env` | One per PC: PC name and user name |
| `look/` | GlazeWM, YASB, Flow Launcher, fastfetch, wallpaper |

## Set up or rebuild a PC

1. Download the Windows 11 ISO (English International) from microsoft.com. Keep it outside the repo.
2. Plug in the stick (it gets erased) and find it with `lsblk`.
3. From the repo root:
   ```bash
   make windows-usb ISO=~/Downloads/Win11.iso DISK=/dev/sdX MACHINE=main-pc
   ```
4. Boot the PC from the stick. Setup wipes the disk you pick and installs without questions.
5. After the first login, open the stick and double-click `START-HERE.cmd`.
6. Set a password for the account (it starts with none).

On Windows, write the ISO with Rufus and copy `autounattend.xml`, `START-HERE.cmd`, `pc-setup.ps1` and `look/` to the stick by hand. That copy keeps the name in the XML (MAIN-PC / Nikita).

## New PC

Copy `machines/main-pc.env` to `machines/<name>.env`, change the values, use `MACHINE=<name>`.

## Secrets

None in here, keep it that way. The key in `autounattend.xml` is Microsoft's public generic install key; `pc-setup.ps1` asks for the real one. The account starts with no password. SSH keys are made on the PC. Anything private (Wi-Fi password, product key) goes in `.homelab/` (gitignored), never in this folder.

## After Windows updates

Settings use supported policies where Windows has one, so feature updates keep them. Things that can drift and are worth a look after a big update (yearly):

- Removed inbox apps (Copilot, Outlook, Xbox…) can come back with a feature update. Uninstall them again or re-run `pc-setup.ps1`.
- The black lock screen uses the Personalization CSP key, which Microsoft only officially supports on Enterprise/Education. It works on Pro today but could stop.
- No VBScript anywhere: it is off by default from the 2027 Windows release.

## Desktop tools

All three run in normal user mode: no kernel drivers, nothing injected into games or Explorer, so FACEIT and Windows updates leave them alone.

| Tool | Why it stays |
|---|---|
| GlazeWM | Tiling like on Linux, small Rust app. Games (CS2, Dota 2, Deadlock, FACEIT, and any Unity/Unreal/SDL game) are ignored, so it never touches a game window. |
| YASB 2.0.9 | The only bar that can hide on one screen and stay visible on another: on the OLED it hides until the pointer touches the top edge, on the second screen it is always shown. Pinned to 2.x because YASB 3 is a rewrite without a stable release and cannot read this config; 2.x still gets critical fixes. Move to 3 once it is stable. CPU/GPU numbers come from Windows counters and AMD's own driver library. |
| Flow Launcher | Alt+Space launcher, ignores its hotkey while a game is fullscreen. |

Not used, on purpose:
- Windhawk, ExplorerPatcher, StartAllBack: they patch Explorer and often break after a Windows update.
- FanControl and other tools with the PawnIO or WinRing0 driver: FACEIT blocks them.
- Wallpaper Engine, Lively: animated wallpapers keep the GPU busy all the time.
- Zebar: GlazeWM's own bar, but it runs in a web view (more RAM) and has no documented per-screen auto-hide.
- Vendor RGB/"armoury" suites: heavy background services. Set lights once in the BIOS or the vendor app, then uninstall it.
