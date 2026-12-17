# Windows

Desktop PC for games and for working with the lab. One USB stick installs Windows; one file describes the rest.

## Files

| | |
|---|---|
| `configuration.winget` | **The base.** Apps and Windows settings ([WinGet Configuration](https://learn.microsoft.com/windows/package-manager/configuration/)) |
| `config/` | Config files. Linked into place, so editing them here changes the PC |
| `setup.ps1` | Applies everything. Safe to run again: that is how you update |
| `START-HERE.cmd` | Double-click to run `setup.ps1` |
| `autounattend.xml` | Answers Windows Setup: disk, no bloat, privacy, local account |
| `make-usb.sh` | Writes the ISO and the setup files to a USB stick |
| `machines/*.env` | PC name and user name, one file per PC |
| `look/` | Wallpaper (second screen) and pure black (OLED) |

## New PC

1. Download the Windows 11 ISO (English International) from microsoft.com.
2. Write the stick (it gets erased; find it with `lsblk`):
   ```bash
   make windows-usb ISO=~/Downloads/Win11.iso DISK=/dev/sdX MACHINE=main-pc
   ```
3. Boot from the stick. Setup installs without questions.
4. Run Windows Update and install the AMD driver from amd.com, restart.
5. Double-click `START-HERE.cmd` on the stick. It clones this repo to `~\Projects\labilabi`.
6. Set a password, enter the product key (Settings > System > Activation), sign in to Tailscale.

## Update

Change a file here, push, then on the PC run `~\Projects\labilabi\windows\START-HERE.cmd`. It pulls, applies `configuration.winget`, updates every app and re-links `config/`.

`winget configure test -f configuration.winget` shows anything that drifted.

## What is where

| File in `config/` | How |
|---|---|
| `starship.toml`, `glazewm.yaml`, `powershell-profile.ps1`, `flowlauncher-theme.xaml` | Linked: edit here |
| `terminal-settings.json`, `flowlauncher-settings.json` | Copied once: the app owns them, change them in the app |
| `firefox-policies.json` | Copied each run: no telemetry, no sponsored content, uBlock Origin |

VS Code is not configured here: Settings Sync brings its settings and extensions.

## Desktop

- **GlazeWM** tiles windows like on Linux. Games (CS2, Dota 2, Deadlock, FACEIT, any Unity/Unreal/SDL game) are ignored.
- **Flow Launcher** on Alt+Space. Its hotkey is ignored while a game is fullscreen.
- The normal Windows taskbar. Set it to auto-hide once (Settings > Personalization > Taskbar) to protect the OLED.

Both run as normal user apps: no drivers, nothing injected into games or Explorer, so FACEIT and Windows updates leave them alone.

Not used, on purpose:
- Explorer patchers (Windhawk, ExplorerPatcher, StartAllBack): they break after Windows updates.
- Big debloat scripts and "gaming tweaks": they disable services and break updates. Game Mode and GPU scheduling are already on by default.
- Tools with the WinRing0 or PawnIO driver (FanControl and others): FACEIT blocks them.
- Animated wallpapers, vendor RGB suites: they keep the GPU and CPU busy.
- YASB: 2.x only gets fixes and 3.x is not stable yet. Add it back once it is.

## After a big Windows update

Inbox apps (Copilot, Outlook, Xbox…) can come back. Run `START-HERE.cmd` again and it removes them. The settings use policies, so updates keep them.

## Secrets

None in here, keep it that way. The key in `autounattend.xml` is Microsoft's public generic install key. The account starts with no password, and the SSH key is made on the PC.
