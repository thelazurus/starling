import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "file:///usr/share/starling/agents/shell/plugins/agents" as Port
import "file:///usr/share/starling/agents/shell/plugins/local-models" as Local

// The agents panel is Omarchy's own (see build/agents/port.py). This gives it a button in Dux's bar and stands in
// for the few things it asks of Omarchy's bar.
PluginComponent {
    id: root

    property var agentSettings: pluginData?.agents ?? ({})

    QtObject {
        id: host
        readonly property string position: root.axis?.edge ?? "top"
        readonly property bool vertical: position === "left" || position === "right"
        readonly property real barSize: root.barThickness
        readonly property color foreground: Theme.surfaceText
        readonly property color barForeground: Theme.widgetIconColor
        readonly property color background: Theme.surface
        readonly property color urgent: Theme.error
        readonly property string fontFamily: Theme.monoFontFamily
        property var activePopout: null
        property var clickTargets: []
        property var layoutConfig: null
        readonly property QtObject shell: QtObject {
            function updateEntryInline(name, next) {
                root.agentSettings = next;
                root.pluginService?.savePluginData("starling", "agents", next);
            }
            function firstPartyServiceFor(id) {
                return id === "starling.local-models" ? Local.Shared.models : null;
            }
        }
        function run(command) {
            Quickshell.execDetached(["/usr/libexec/starling-run", "bash", "-c", command]);
        }
        function requestPopout(key) {
            activePopout = key;
        }
        function releasePopout(key) {
            if (activePopout === key)
                activePopout = null;
        }
    }

    component Button: Item {
        id: button
        implicitWidth: root.iconSize
        implicitHeight: root.iconSize
        DIcon {
            anchors.centerIn: parent
            name: "smart_toy"
            size: root.iconSize
            color: panel.alarming ? Theme.error : Theme.widgetIconColor
        }
        Port.Panel {
            id: panel
            anchors.fill: parent
            bar: host
            settings: root.agentSettings
        }
        Component.onCompleted: root.panels = root.panels.concat([panel])
        Component.onDestruction: root.panels = root.panels.filter(p => p !== panel)
    }
    property var panels: []
    pillClickAction: () => panels[0]?.toggle()
    pillRightClickAction: () => panels[0]?.launchAgent()

    horizontalBarPill: Component {
        Button {}
    }
    verticalBarPill: Component {
        Button {}
    }
}
