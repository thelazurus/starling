import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modals.Common

// The theme picker: every theme drawn as a small desktop in its own colours
Item {
    id: root

    property var themes: []
    property string current: ""

    function show() {
        Proc.runCommand("starling.themes", ["starling", "theme", "json"], (out, code) => {
            if (code !== 0)
                return;
            const d = JSON.parse(out);
            root.current = d.current;
            root.themes = [
                {
                    id: "auto",
                    name: "From wallpaper"
                }
            ].concat(d.themes);
            modal.open();
        });
    }
    function use(theme) {
        if (!theme)
            return;
        modal.close();
        Quickshell.execDetached(["starling", "theme", theme.id]);
    }
    readonly property bool opened: modal.shouldBeVisible
    function hide() {
        modal.close();
    }

    DModal {
        id: modal
        layerNamespace: "dms:starling-themes"
        modalWidth: 820
        modalHeight: 620
        animationType: "fade"

        content: Component {
            FocusScope {
                anchors.fill: parent
                focus: true

                function reset() {
                    grid.currentIndex = Math.max(0, root.themes.findIndex(t => t.id === root.current));
                    grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
                    grid.forceActiveFocus();
                }
                Component.onCompleted: Qt.callLater(reset)
                Connections {
                    target: modal
                    function onOpened() {
                        reset();
                    }
                }

                StyledText {
                    id: title
                    x: Theme.spacingL
                    y: Theme.spacingL
                    text: "Theme"
                    font.pixelSize: Theme.fontSizeXLarge
                    color: Theme.surfaceText
                }
                DGridView {
                    id: grid
                    anchors.top: title.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingM
                    clip: true
                    focus: true
                    model: root.themes
                    cellWidth: Math.floor(width / 4)
                    cellHeight: 150
                    keyNavigationEnabled: true
                    Keys.onReturnPressed: root.use(root.themes[currentIndex])
                    Keys.onEnterPressed: root.use(root.themes[currentIndex])
                    Keys.onEscapePressed: modal.close()

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool picked: GridView.isCurrentItem
                        readonly property bool auto: modelData.id === "auto"
                        readonly property color bg: auto ? Theme.surface : modelData.bg
                        readonly property color fg: auto ? Theme.surfaceText : modelData.fg
                        readonly property color accent: auto ? Theme.primary : modelData.primary
                        width: grid.cellWidth
                        height: grid.cellHeight
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.name

                        Rectangle {
                            id: screen
                            x: Theme.spacingS
                            y: Theme.spacingS
                            width: parent.width - Theme.spacingS * 2
                            height: 104
                            radius: 8
                            color: Qt.tint(cell.bg, Qt.alpha(cell.accent, 0.22))
                            border.width: cell.picked ? 3 : 1
                            border.color: cell.picked ? Theme.primary : Theme.outlineVariant

                            Rectangle {
                                x: 6
                                y: 6
                                width: parent.width - 12
                                height: 12
                                radius: 3
                                color: cell.bg
                                Rectangle {
                                    x: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16
                                    height: 6
                                    radius: 3
                                    color: cell.accent
                                }
                            }
                            Rectangle {
                                x: 14
                                y: 26
                                width: parent.width - 28
                                height: 68
                                radius: 5
                                color: cell.bg
                                border.width: 1
                                border.color: cell.accent
                                DIcon {
                                    visible: cell.auto
                                    anchors.centerIn: parent
                                    name: "wallpaper"
                                    size: 28
                                    color: cell.accent
                                }
                                Column {
                                    visible: !cell.auto
                                    x: 10
                                    y: 10
                                    spacing: 7
                                    Rectangle {
                                        width: 70
                                        height: 5
                                        radius: 2
                                        color: cell.fg
                                    }
                                    Rectangle {
                                        width: 44
                                        height: 5
                                        radius: 2
                                        color: Qt.alpha(cell.fg, 0.5)
                                    }
                                    Row {
                                        spacing: 5
                                        Repeater {
                                            model: cell.modelData.colors ?? []
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 13
                                                height: 13
                                                radius: 7
                                                color: modelData
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        StyledText {
                            anchors.top: screen.bottom
                            anchors.topMargin: 6
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: cell.modelData.name + (cell.modelData.id === root.current ? "  ✓" : "")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: cell.picked ? Font.Medium : Font.Normal
                            color: cell.picked ? Theme.primary : Theme.surfaceText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.use(cell.modelData)
                        }
                    }
                }
            }
        }
    }
}
