import QtQuick
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    readonly property bool isVertical: root.axis?.isVertical ?? false
    readonly property real labelSize: Math.max(13, Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText) + 1)

    WorkspaceSwitcherModel {
        id: wsModel
        screen: root.parentScreen
        screenName: root.parentScreen?.name ?? ""
        showPadding: true
        paddingCount: 5
    }

    function applyChrome() {
        var kids = root.children;
        for (var i = 0; i < kids.length; i++) {
            var c = kids[i];
            if (c && ("widgetBackground" in c)) {
                c.widgetBackground = false;
                if ("enableCursor" in c)
                    c.enableCursor = false;
            }
        }
    }

    function labelFor(entry, idx) {
        var rec = wsModel.recordOf(entry);
        if (!rec || rec.placeholder)
            return String(idx + 1);
        if (rec.idx !== undefined && rec.idx !== null)
            return String(rec.idx);
        if (rec.id !== undefined && rec.id !== null)
            return String(rec.id);
        if (rec.name)
            return String(rec.name);
        return String(idx + 1);
    }

    Component.onCompleted: applyChrome()
    Timer { interval: 300; running: true; repeat: false; onTriggered: root.applyChrome() }

    component NumberSlot: Item {
        id: slot
        required property var modelData
        required property int index

        readonly property bool active: wsModel.isActive(modelData)
        readonly property bool occupied: wsModel.isOccupied(modelData)
        readonly property bool placeholder: wsModel.isPlaceholder(modelData)

        width: root.isVertical ? root.widgetThickness : Math.max(20, root.labelSize + 8)
        height: root.isVertical ? Math.max(20, root.labelSize + 6) : root.widgetThickness

        StyledText {
            anchors.centerIn: parent
            text: root.labelFor(slot.modelData, slot.index)
            font.pixelSize: root.labelSize
            font.weight: slot.active ? Font.Bold : Font.Medium
            color: {
                if (slot.active)
                    return Theme.primary;
                if (slotArea.containsMouse)
                    return Theme.surfaceText;
                if (slot.occupied)
                    return Theme.surfaceText;
                return slot.placeholder ? Theme.surfaceTextAlpha : Theme.surfaceTextMedium;
            }

            Behavior on color {
                ColorAnimation { duration: 120 }
            }
        }

        MouseArea {
            id: slotArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    wsModel.secondaryAction(slot.modelData);
                else
                    wsModel.switchTo(slot.modelData);
            }
            onWheel: wheel => wsModel.handleWheel(wheel)
        }
    }

    horizontalBarPill: Component {
        Row {
            spacing: 2
            Repeater {
                model: wsModel.workspaceList
                delegate: NumberSlot {}
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: 2
            Repeater {
                model: wsModel.workspaceList
                delegate: NumberSlot {}
            }
        }
    }
}
