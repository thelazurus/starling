import QtQuick
import "../Commons"
import "../Commons" as Commons

// Simple text button matching the Omarchy UI kit (used by Elsewhen's CitySearch).
BorderSurface {
  id: root

  property string text: ""
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property string fontFamily: Style.font.family
  property real fontSize: Style.font.body
  property bool bordered: false
  property bool hasCursor: false
  property real horizontalPadding: Style.spacing.controlPaddingX
  property real verticalPadding: Style.spacing.inputPaddingY

  signal clicked()

  readonly property bool _hot: (mouse.containsMouse || hasCursor) && enabled
  readonly property var _borderSpec: _hot
    ? Border.controlSpec("hover-cursor", foreground, accent)
    : (bordered ? Border.controlSpec("normal", foreground, accent) : Border.none())

  implicitWidth: label.implicitWidth + horizontalPadding * 2 + Border.left(_borderSpec) + Border.right(_borderSpec)
  implicitHeight: label.implicitHeight + verticalPadding * 2 + Border.top(_borderSpec) + Border.bottom(_borderSpec)
  radius: Style.cornerRadius
  color: Style.controlFill(false, _hot, foreground, accent)
  borderSpec: _borderSpec

  Behavior on color { ColorAnimation { duration: Style.duration(60) } }

  Text {
    id: label
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.text
    color: root.enabled ? root.foreground : Qt.darker(root.foreground, 2.0)
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    enabled: root.enabled
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.clicked()
  }
}
