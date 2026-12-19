pragma Singleton
import QtQuick
import qs.Common as Dux

// The colours the ported panel asks for, from Dux's current theme
QtObject {
  id: root

  readonly property color foreground: Dux.Theme.surfaceText
  readonly property color background: Dux.Theme.surface
  readonly property color accent: Dux.Theme.primary
  readonly property color urgent: Dux.Theme.error
  readonly property color warning: Dux.Theme.warning
  readonly property color muted: Dux.Theme.outline
  readonly property var shellValues: ({})

  function pick(key, fallback) { return fallback }
  function pickAlpha(key, fallback) { return fallback }
  function composed(colorKey, alphaKey, fallback, alpha) { return Qt.alpha(fallback, alpha) }
  function flatColor(value, fallback) { return fallback }

  readonly property QtObject popups: QtObject {
    readonly property color background: root.background
    readonly property color text: root.foreground
    readonly property color border: root.accent
  }
  readonly property QtObject tooltip: QtObject {
    readonly property color background: root.background
    readonly property color text: root.foreground
    readonly property color border: Qt.alpha(root.foreground, 0.4)
  }
  readonly property QtObject bar: QtObject {
    readonly property color background: root.background
    readonly property color text: root.foreground
    readonly property color active: root.urgent
  }
}
