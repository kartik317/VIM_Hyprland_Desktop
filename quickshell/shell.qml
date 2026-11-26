import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import Quickshell.Io
import "./bar"
import "./wallpaper_switcher"
import "./live_wallpaper_switcher"
import "./lock_screen"
import "./power_menu"
import "./app_launcher"
import "./OSD"
import "./wallpaper_clock"
//import "./voice_assistant"
import "./clipboard"
import "./system_tray"
import "./notifications"

ShellRoot {
    // ── Bar ────────────────────────────────────────────────────────────────
        Bar {}
    // ── Volume OSD ────────────────────
    Variants {
        model: Quickshell.screens
        VolumeOSD {
            property var modelData
            screen: modelData
        }
    }
   //  ── Brightness OSD
    Variants {
        model: Quickshell.screens
        BrightnessOSD {
            property var modelData
            screen: modelData
        }
    }
    // ── Power menu overlay ─────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        PowerMenu {
            property var modelData
            screen: modelData
        }
    }
    // ── App launcher ────────────────────────
    Variants {
        model: Quickshell.screens
        AppLauncher {
            property var modelData
            screen: modelData
        }
    }


    TrayPanel {}

    Clipboard {}

    LockScreen {} 

    //NovaPanel {}

    WallpaperSwitcher {}

    LiveWallpaperSwitcher {}

    NotificationCenter {}

    Component.onCompleted: {
        Qt.application.organizationName = "SickRice"
        Qt.application.organizationDomain = "quickshell.desktop"
    }
}

