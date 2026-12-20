import QtQuick
import "../theme"

// Mirrored-from-center bar visualizer. Feed it `values` (0..100 each).
// Resamples to however many bars fit the width it's given.
Item {
    id: viz

    property var values: []
    property int barWidth: 3
    property int barGap: 2
    property color barColor: Colors.colCyan

    readonly property int barCount: Math.max(0, Math.floor((width + barGap) / (barWidth + barGap)))
    readonly property real usedWidth: barCount * (barWidth + barGap) - barGap

    clip: true

    Item {
        x: Math.round((viz.width - viz.usedWidth) / 2)   // center the bars in the leftover space
        width: viz.usedWidth
        height: viz.height

        Repeater {
            model: viz.barCount

            Rectangle {
                required property int index

                readonly property real level: viz.values.length > 0
                    ? Math.min(1, (viz.values[Math.floor(index * viz.values.length / viz.barCount)] || 0) / 100)
                    : 0

                x: index * (viz.barWidth + viz.barGap)
                width: viz.barWidth
                height: Math.max(1, Math.round(level * (viz.height - 4)))   // snappy, no animation
                y: Math.round((viz.height - height) / 2)
                color: viz.barColor
            }
        }
    }
}
