pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var data: ({})

    // rule name -> type ("bool" | "number" | "string")
    readonly property var types: ({
	"transparency": "bool",
	"mouseHover": "bool"
    })

    // fallback values when a rule isn't in the json yet
    readonly property var defaults: ({
	"transparency": true,
	"mouseHover": true
    })

    // read a rule (bindings re-evaluate whenever `data` changes)
    function get(key) {
        return data[key] !== undefined ? data[key] : defaults[key]
    }

    // write a rule and save
    function set(key, value) {
        var next = Object.assign({}, data)
        next[key] = value
        data = next
        file.setText(JSON.stringify(data, null, 2) + "\n")
    }

    // convenient typed accessors
    readonly property bool transparency: get("transparency")
    readonly property bool mouseHover: get("mouseHover")

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/settings.json"
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            try {
                var parsed = JSON.parse(text())
                root.data = (parsed && typeof parsed === "object") ? parsed : {}
            } catch (e) {
                root.data = {}
            }
        }
        onLoadFailed: root.data = ({})
    }
}
