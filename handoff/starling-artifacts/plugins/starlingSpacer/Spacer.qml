import QtQuick
import qs.Modules.Plugins

// A deliberately empty, zero-width bar widget. It renders nothing but still
// counts as a participating center-section widget, which lets the shell's
// "index" centering keep an odd widget count with the clock at the true middle.
PluginComponent {
    id: root

    horizontalBarPill: Component {
        Item {
            implicitWidth: 0
            implicitHeight: root.widgetThickness
        }
    }

    verticalBarPill: Component {
        Item {
            implicitWidth: root.widgetThickness
            implicitHeight: 0
        }
    }
}
