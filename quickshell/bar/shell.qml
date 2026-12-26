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
import "./clipboard"
import "./OSD"
import "./notifications"

ShellRoot {

    Bar {}

    Variants {
	model: Quickshell.screens
	VolumeOSD {}
    }

    Variants {
	model: Quickshell.screens
	BrightnessOSD {}
    }

    Variants {
        model: Quickshell.screens
        PowerMenu {
            property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens
        AppLauncher {
            property var modelData
            screen: modelData
        }
    }

    Variants {
	model: Quickshell.screens
	Tray {}
    }

    Variants {
	model: Quickshell.screens
	NotificationCenter {}
    }

    Variants {
	model: Quickshell.screens
	Clipboard {}
    }

    Variants {
	model: Quickshell.screens
	LockScreen {} 
    }
    
    Variants {
	model: Quickshell.screens
	WallpaperSwitcher {}
    }
    
    Variants {
	model: Quickshell.screens
	LiveWallpaperSwitcher {}
    }

    Component.onCompleted: {
        Qt.application.organizationName = "SickRice"
        Qt.application.organizationDomain = "quickshell.desktop"
    }
}
