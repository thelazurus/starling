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

    // Inactive icons stay hidden until the cluster is hovered.
    property bool revealInactive: false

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

    function activeCount() {
        var n = 0;
        for (var i = 0; i < indicators.length; i++)
            if (isActive(indicators[i].key)) n++;
        return n;
    }

    // Width of the invisible hover target kept by the clock when the cluster is
    // fully collapsed, so there is always somewhere to hover to open it — no
    // visible handle, just like Omarchy.
    readonly property real hoverMin: 0

    function run(cmd) {
        Quickshell.execDetached(cmd);
    }

    function toggleAndRefresh(cmd) {
        run(cmd);
        quickPoll.restart();
    }

    function handleClick(key) {
        switch (key) {
        case "rec": toggleAndRefresh(["starling-capture-screenrecording"]); break;
        case "night": toggleAndRefresh(["dms", "ipc", "call", "night", "toggle"]); break;
        case "dnd": toggleAndRefresh(["dms", "ipc", "call", "notifications", "toggleDoNotDisturb"]); break;
        case "awake": toggleAndRefresh(["dms", "ipc", "call", "inhibit", "toggle"]); break;
        case "rem": root.triggerPopout(); break;
        }
    }

    function hold() { hideT.stop(); revealInactive = true; }
    function release() { hideT.restart(); }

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
    // bar-wide setting; there is no per-plugin flag, so turn the background off
    // directly on our own pill children to render the cluster chromeless.
    function applyChrome() {
        var kids = root.children;
        for (var i = 0; i < kids.length; i++) {
            var c = kids[i];
            if (c && ("widgetBackground" in c))
                c.widgetBackground = false;
        }
    }

    Component.onCompleted: { refreshState(); applyChrome(); }

    Timer { id: poll; interval: 2000; running: true; repeat: true; onTriggered: root.refreshState() }
    Timer { id: quickPoll; interval: 500; repeat: false; onTriggered: root.refreshState() }
    Timer { id: chromeT; interval: 300; running: true; repeat: false; onTriggered: root.applyChrome() }
    // Hold the reveal a beat after the pointer leaves, so moving toward an icon
    // (or a frame where the bar re-centres as it grows) never collapses it out
    // from under the cursor before it can be clicked.
    Timer { id: hideT; interval: 280; repeat: false; onTriggered: root.revealInactive = false }

    popoutWidth: 320
    popoutHeight: 300

    // One icon. Width collapses to 0 when hidden so the cluster's footprint
    // shrinks and the bar reclaims the space.
    component IconSlot: Item {
        id: slot
        required property var modelData
        readonly property bool act: root.isActive(modelData.key)
        readonly property bool shown: act || root.revealInactive
        width: shown ? root.slotBox : 0
        height: root.slotBox
        clip: true
        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        DIcon {
            anchors.centerIn: parent
            name: slot.modelData.icon
            size: root.iconSize
            filled: slot.act
            color: slot.act ? root.activeColor(slot.modelData.key) : Theme.surfaceVariantText
            opacity: slot.act ? 1 : (root.revealInactive ? 0.55 : 0)
            Behavior on opacity { NumberAnimation { duration: 130 } }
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
            anchors.fill: parent
            enabled: slot.shown
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.hold()
            onExited: root.release()
            onClicked: root.handleClick(slot.modelData.key)
        }
    }

    // ---------- horizontal (top/bottom bars) ----------
    horizontalBarPill: Component {
        Item {
            id: pill
            implicitWidth: Math.max(hrow.width, root.hoverMin)
            implicitHeight: root.widgetThickness
            Behavior on implicitWidth { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            // Active icons anchor to the right (clock side); hidden ones reveal
            // to the left, so the active block never jumps away from the clock.
            Row {
                id: hrow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                Repeater { model: root.indicators; delegate: IconSlot {} }
            }

            // Fixed, oversized catch zone: always the full expanded width plus a
            // margin, so hovering near the cluster (even where hidden icons will
            // appear) opens it, and it never shrinks under the pointer.
            Item {
                anchors.right: parent.right
                anchors.rightMargin: -root.slotBox
                anchors.verticalCenter: parent.verticalCenter
                width: root.fullWidth + root.slotBox * 2
                height: parent.height + 10
                HoverHandler {
                    onHoveredChanged: hovered ? root.hold() : root.release()
                }
            }
        }
    }

    // ---------- vertical (left/right bars) ----------
    verticalBarPill: Component {
        Item {
            id: vpill
            implicitWidth: root.widgetThickness
            implicitHeight: Math.max(vcol.height, root.hoverMin)
            Behavior on implicitHeight { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Column {
                id: vcol
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0
                Repeater { model: root.indicators; delegate: IconSlot {} }
            }

            Item {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -root.slotBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width + 10
                height: root.fullWidth + root.slotBox * 2
                HoverHandler {
                    onHoveredChanged: hovered ? root.hold() : root.release()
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
