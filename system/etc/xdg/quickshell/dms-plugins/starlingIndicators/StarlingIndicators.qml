import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // ---- live state (refreshed from starling-cluster-state) ----
    property bool stNight: false
    property bool stDnd: false
    property bool stAwake: false
    property bool stRecording: false
    property int reminderCount: 0

    // Inactive icons stay hidden until the cluster (or its invisible handle next
    // to the clock) is hovered.
    property bool revealInactive: false
    property bool zoneHovered: false

    // Display order matches Omarchy's: recording, reminder, night, dnd, stay-awake.
    readonly property var indicators: [
        { key: "rec", icon: "screen_record", tip: "Screen recording" },
        { key: "rem", icon: "alarm", tip: "Reminder" },
        { key: "night", icon: "nightlight", tip: "Night light" },
        { key: "dnd", icon: "do_not_disturb_on", tip: "Do not disturb" },
        { key: "awake", icon: "local_cafe", tip: "Stay awake" }
    ]

    readonly property real slotBox: root.iconSize + 12
    readonly property real fullWidth: indicators.length * slotBox
    // Compact invisible handle immediately adjacent to the clock when collapsed
    // with no active toggles.
    readonly property real handleSize: root.slotBox
    // Small bridge across BasePill's trailing padding toward the clock edge.
    readonly property real clockEdgeBridge: 6

    // Count of persistent active indicators. Keeping the pill's layout footprint
    // tied only to active icons keeps the centered clock completely stationary
    // while inactive icons emerge right-to-left out from the clock edge.
    readonly property int activeTotal:
        (stRecording ? 1 : 0) +
        (reminderCount > 0 ? 1 : 0) +
        (stNight ? 1 : 0) +
        (stDnd ? 1 : 0) +
        (stAwake ? 1 : 0)

    function isActive(key) {
        switch (key) {
        case "rec": return stRecording;
        case "rem": return reminderCount > 0;
        case "night": return stNight;
        case "dnd": return stDnd;
        case "awake": return stAwake;
        }
        return false;
    }

    function activeColor(key) {
        return key === "rec" ? Theme.error : Theme.primary;
    }

    function run(cmd) {
        Quickshell.execDetached(cmd);
    }

    function toggleAndRefresh(cmd) {
        run(cmd);
        quickPoll.restart();
    }

    function handleClick(key) {
        switch (key) {
        case "rec":
            toggleAndRefresh(["starling-capture-screenrecording"]);
            break;
        case "night":
            stNight = !stNight;
            toggleAndRefresh(["dms", "ipc", "call", "night", "toggle"]);
            break;
        case "dnd":
            stDnd = !stDnd;
            toggleAndRefresh(["dms", "ipc", "call", "notifications", "toggleDoNotDisturb"]);
            break;
        case "awake":
            stAwake = !stAwake;
            toggleAndRefresh(["dms", "ipc", "call", "inhibit", "toggle"]);
            break;
        case "rem":
            root.triggerPopout();
            break;
        }
    }

    onZoneHoveredChanged: {
        if (zoneHovered) {
            hideT.stop();
            revealInactive = true;
        } else {
            hideT.restart();
        }
    }

    function refreshState() {
        Proc.runCommand("starlingIndicators.state", ["starling-cluster-state"], function (out, code) {
            if (code !== 0) return;
            try {
                var d = JSON.parse(out);
                stNight = !!d.night;
                stDnd = !!d.dnd;
                stAwake = !!d.stayAwake;
                stRecording = !!d.recording;
                reminderCount = d.reminderCount | 0;
            } catch (e) {}
        });
    }

    // Plugin bar pills are wrapped in a BasePill whose background follows the
    // bar-wide setting; turn off background and outer hand cursor directly on
    // our pill so the invisible handle stays completely stealth until revealed.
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

    Component.onCompleted: { refreshState(); applyChrome(); }

    Timer { id: poll; interval: 2000; running: true; repeat: true; onTriggered: root.refreshState() }
    Timer { id: quickPoll; interval: 500; repeat: false; onTriggered: root.refreshState() }
    Timer { id: chromeT; interval: 300; running: true; repeat: false; onTriggered: root.applyChrome() }
    // Brief grace delay after leaving the cluster before collapsing.
    Timer {
        id: hideT
        interval: 200
        repeat: false
        onTriggered: {
            if (!root.zoneHovered)
                root.revealInactive = false;
        }
    }

    popoutWidth: 320
    popoutHeight: 300

    // One icon. Staggers out from right-to-left (clock side outward) on hover,
    // and tucks back in left-to-right on leave.
    component IconSlot: Item {
        id: slot
        required property var modelData
        required property int index

        readonly property bool act: root.isActive(modelData.key)
        property bool revealed: root.revealInactive
        readonly property bool shown: act || revealed

        // Right-to-left stagger on open (index 4 -> 0); left-to-right on close (0 -> 4).
        readonly property int openDelay: (root.indicators.length - 1 - index) * 26
        readonly property int closeDelay: index * 20

        Timer {
            id: staggerT
            repeat: false
            onTriggered: slot.revealed = root.revealInactive
        }

        Connections {
            target: root
            function onRevealInactiveChanged() {
                staggerT.stop();
                var d = root.revealInactive ? slot.openDelay : slot.closeDelay;
                if (d <= 0) {
                    slot.revealed = root.revealInactive;
                } else {
                    staggerT.interval = d;
                    staggerT.start();
                }
            }
        }

        width: root.isVertical ? root.slotBox : (shown ? root.slotBox : 0)
        height: root.isVertical ? (shown ? root.slotBox : 0) : root.slotBox
        clip: true

        Behavior on width {
            enabled: !root.isVertical
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            enabled: root.isVertical
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        DIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenterOffset: (!root.isVertical && !slot.shown) ? 6 : 0
            anchors.verticalCenterOffset: (root.isVertical && !slot.shown) ? 6 : 0
            name: slot.modelData.icon
            size: root.iconSize
            filled: slot.act
            color: slot.act ? root.activeColor(slot.modelData.key) : Theme.surfaceVariantText
            opacity: slot.act ? 1 : (slot.shown ? 0.55 : 0)

            Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        StyledText {
            visible: slot.modelData.key === "rem" && root.reminderCount > 0
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.top: parent.top
            anchors.topMargin: 2
            text: root.reminderCount
            font.pixelSize: Theme.fontSizeSmall
            color: root.activeColor("rem")
        }

        MouseArea {
            id: slotMouse
            anchors.fill: parent
            enabled: slot.shown
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.handleClick(slot.modelData.key)
        }
    }

    // ---------- horizontal (top/bottom bars) ----------
    horizontalBarPill: Component {
        Item {
            id: pill
            // Reserve space only for active icons so the clock never shifts on hover.
            implicitWidth: root.activeTotal * root.slotBox
            implicitHeight: root.widgetThickness
            Behavior on implicitWidth { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            // Anchored to the clock edge (right) so inactive icons emerge cleanly
            // from right to left out of the clock.
            Row {
                id: hrow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                Repeater { model: root.indicators; delegate: IconSlot {} }
            }

            // Tight invisible hover zone: 1-slot handle next to the clock when
            // collapsed, expanding to cover the revealed strip while open.
            // Because pill.right never shifts on hover, this never oscillates.
            Item {
                z: 1
                anchors.right: parent.right
                anchors.rightMargin: -root.clockEdgeBridge
                anchors.verticalCenter: parent.verticalCenter
                width: (root.revealInactive ? Math.max(hrow.width, root.fullWidth) : Math.max(hrow.width, root.handleSize)) + root.clockEdgeBridge
                height: parent.height
                HoverHandler {
                    onHoveredChanged: root.zoneHovered = hovered
                }
            }
        }
    }

    // ---------- vertical (left/right bars) ----------
    verticalBarPill: Component {
        Item {
            id: vpill
            implicitWidth: root.widgetThickness
            implicitHeight: root.activeTotal * root.slotBox
            Behavior on implicitHeight { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Column {
                id: vcol
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0
                Repeater { model: root.indicators; delegate: IconSlot {} }
            }

            Item {
                z: 1
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -root.clockEdgeBridge
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: (root.revealInactive ? Math.max(vcol.height, root.fullWidth) : Math.max(vcol.height, root.handleSize)) + root.clockEdgeBridge
                HoverHandler {
                    onHoveredChanged: root.zoneHovered = hovered
                }
            }
        }
    }

    // ---------- reminder quick-set popout ----------
    popoutContent: Component {
        PopoutComponent {
            headerText: "Reminder"
            detailsText: root.reminderCount > 0 ? (root.reminderCount + " pending") : "Notify me after a delay"

            Column {
                width: parent.width
                spacing: Theme.spacingM

                Row {
                    spacing: Theme.spacingS
                    Repeater {
                        model: [5, 15, 30, 60]
                        delegate: DButton {
                            required property var modelData
                            text: modelData + "m"
                            variant: "tonal"
                            onClicked: {
                                root.run(["starling-reminder", String(modelData), msgField.text]);
                                msgField.text = "";
                                root.closePopout();
                                quickPoll.restart();
                            }
                        }
                    }
                }

                DTextField {
                    id: msgField
                    width: parent.width
                    placeholderText: "Message (optional)"
                }

                Row {
                    spacing: Theme.spacingS
                    DTextField {
                        id: customMin
                        width: 90
                        placeholderText: "minutes"
                        validator: IntValidator { bottom: 1; top: 1440 }
                    }
                    DButton {
                        text: "Set"
                        variant: "filled"
                        onClicked: {
                            if (customMin.text.length > 0) {
                                root.run(["starling-reminder", customMin.text, msgField.text]);
                                customMin.text = "";
                                msgField.text = "";
                                root.closePopout();
                                quickPoll.restart();
                            }
                        }
                    }
                    DButton {
                        text: "Clear all"
                        variant: "text"
                        danger: true
                        visible: root.reminderCount > 0
                        onClicked: {
                            root.run(["starling-reminder", "clear"]);
                            root.closePopout();
                            quickPoll.restart();
                        }
                    }
                }
            }
        }
    }
}
