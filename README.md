# VIM Desktop

A Hyprland + Quickshell config built around Neovim like aesthetic 

## Features

- **Hyprland:** window management, workspaces, animations, window rules, decoration, monitor settings, and configurable keybindings.
- **Quickshell:** status bar with VIM modes, application launcher, power menu, clipboard history UI, notification center and toasts, lock screen, volume and brightness OSDs, and wallpaper switchers.

## Repository Layout

```text
hypr/
  hyprland.lua          Main Hyprland Lua configuration
  hypridle.conf         Idle behavior
  hyprlock.conf         Lock screen configuration(just a backup lockscreen)
  hyprpaper.conf        Static wallpaper configuration
  modules/              Hyprland settings, rules, and keybindings
  scripts/              Desktop helper scripts
  assistant/            Optional voice-assistant scripts and prompts
wallust/
  templates/            Tamplates for dynatmic theming
  wallust.toml
quickshell/
  shell.qml             Quickshell entry point
  bar/                  Bar, clock, workspaces, media, and system status
  app_launcher/         Application launcher
  notifications/        Notification center and toast UI
  wallpaper_switcher/   Static wallpaper picker
  live_wallpaper_switcher/ Live wallpaper picker
  ...                   Clipboard, lock screen, OSD, and power menu
```

## Requirements

This configuration targets a Linux system running a compatible version of **Hyprland**, **Quickshell**

The configured commands also expect a number of desktop applications and services. The main autostart and keybinding integrations include:

- `wallust` for dynamic theming
- `kitty`, `thunar`, `brave`, and `obsidian` for the configured application shortcuts (change these to match your installed applications).
- `hyprpaper`, `hypridle`, `hyprpm`, `awww`, `mpvpaper`, and `mpd-mpris` for wallpaper, idle, plugin, and media integration.
- `wl-clipboard` (`wl-paste`) and `cliphist` for clipboard history.
- `nm-applet`, `nmtui`, `kanshi`, and `undiskie` for network, display-profile, and removable-media integration.
- `playerctl`, `wpctl`, and `brightnessctl` for media, audio, and brightness controls.
- `hyprshot` and `hyprpicker` for screenshots and color picking.

Some components are optional and only needed for their matching shortcuts or workflows. For example, `glava`, `cava`, `yazi`, `fastfetch`, `bluetui`, and the voice-assistant dependencies are not needed for the core shell. Install packages using your distribution's package manager; package names and availability vary by distribution. check this repository for [voice assistant](https://github.com/kartik317/Hyprland_voice_assistant)

## Installation 
1. Back up any existing `~/.config/hypr`, `~/.config/wallust` and `~/.config/quickshell` directories.
2. Place this repository's `hypr/`, `wallust/` and `quickshell/` directories at those config paths.
or create simlinks

   ```sh
   ln -s ~/path_where_you_cloned/VIM_Desktop/hypr ~/.config/hypr
   ln -s ~/path_where_you_cloned/VIM_Desktop/wallust ~/.config/wallust
   ln -s ~/path_where_you_cloned/VIM_Desktop/quickshell ~/.config/quickshell
   ```

Review `hypr/modules/autostart.lua` and `hypr/modules/keybinds.lua` before logging in. They include user-specific application names and assume configuration paths under `~/.config/hypr`. The wallpaper restore script reads the selected wallpaper from `~/.cache/current_wallpaper`; live wallpaper support additionally uses `mpvpaper`.
Edit the wallpaper path in `quickshell/wallpaper_switcher/WallpaperState.qml` and in `quickshell/live_wallpaper_switcher/LiveWallpaperState.qml`

## Default Keybindings

The main modifier is **Super**. These are the most useful defaults from `hypr/modules/keybinds.lua`:

| Shortcut | Action |
| --- | --- |
| `Super + K` | Open Kitty running Fastfetch |
| `Super + E` | Open Thunar |
| `Super + Y` | Open Yazi in Kitty |
| `Super + B` | Open Brave |
| `Super + O` | Open Obsidian |
| `Super + Space` | Toggle Quickshell |
| `Super + N` | Toggle notifications |
| `Super + 1` ... `Super + 0` | Switch workspaces 1 through 10 |
| `Super + Shift + 1` ... `Super + Shift + 0` | Move the active window to workspaces 1 through 10 |
| `Super + Arrow` | Move focus between windows |
| `Super + Shift + P` | Toggle media playback |
| `Print` | Screenshot the focused window |
| `Shift + Print` | Screenshot a selected region |
| `Super + C` | Close the focused window |

The bar also has normal, insert, and command modes, with mode keys bound to `Super + Escape`, `Super + I`, and `Super + ;` respectively. See `hypr/modules/keybinds.lua` for the complete list, including audio, brightness, window movement, and optional assistant bindings.

## Customization

- Edit `hypr/modules/` to adjust Hyprland behavior, appearance, rules, monitors, and shortcuts.
- Edit `quickshell/theme/Colors.qml` to customize shell colors (Colors.qml is generated via wallust to match the wallpaper colors to disable that behavior remove `wallust run "${path}"` from WallpaperState.qml and LiveWallpaperState in function applyWallpaper inside cost script).
- Review `hypr/modules/autostart.lua` to enable, remove, or replace background services.

There is no installer or package manifest in this repository. Check each external command used by your chosen features, and adapt paths and application names to your system before starting the session.