import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.ControlCenter
import qs.Modules.OSD
import qs.Modules.Plugins
import qs.Widgets

PluginComponent {
    id: root

    readonly property var targetScreens: {
        const screens = SettingsData.getFilteredScreens("osd");
        if (!SettingsData.dankIslandEnabled)
            return screens;
        return screens.filter(screen => !SettingsData.dankIslandHandlesSystemOsd(screen));
    }

    function contrastOn(c) {
        const lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return lum > 0.45 ? "#11131c" : "#ffffff";
    }

    Variants {
        model: root.targetScreens

        delegate: DOSD {
            id: osdItem

            osdKind: "volume"

            readonly property var audio: AudioService.sink?.audio ?? null
            readonly property bool available: !!audio
            readonly property bool muted: audio?.muted ?? false
            readonly property int volumePercent: available ? Math.round(AudioService.getNodeVolume(AudioService.sink) * 100) : 0
            readonly property int maxVolume: Math.max(AudioService.sinkMaxVolume, volumePercent, 100)

            readonly property bool isWarningLevel: !muted && volumePercent > 100 && volumePercent <= 125
            readonly property bool isErrorLevel: !muted && volumePercent > 125
            readonly property bool isOverdrive: !muted && volumePercent > 100

            readonly property color accentColor: isErrorLevel ? Theme.error : (isWarningLevel ? Theme.warning : Theme.primary)
            readonly property color iconGlyphColor: isErrorLevel ? Theme.onError : (isWarningLevel ? root.contrastOn(Theme.warning) : Theme.onPrimary)
            readonly property color valueTextColor: isOverdrive ? accentColor : Theme.onSurface

            readonly property string iconName: AudioService.sinkVolumeIconName
            readonly property string endIconName: AudioService.sinkIcon(AudioService.sink)
            readonly property string endIconLabel: I18n.tr("Audio Output")
            readonly property string iconLabel: muted ? I18n.tr("Unmute", "verb, button to unmute audio or a muted app") : I18n.tr("Mute")
            readonly property bool hasEndIcon: endIconName.length > 0
            // Always reserve space for percentage readout + audio output icon.
            readonly property real osdValueReserve: (hasEndIcon ? Theme.buttonHeightM : 0) + Theme.buttonHeightM + (hasEndIcon ? Theme.spacingS : 0)

            osdWidth: isVerticalLayout ? Theme.osdHeight : Math.min(Theme.osdLevelWidth + osdValueReserve, screenWidth - Theme.spacingM * 2)
            osdHeight: isVerticalLayout ? Math.min(Theme.osdLevelVerticalHeight, screenHeight - Theme.spacingM * 2) : Theme.buttonHeightS + Theme.spacingS * 2
            autoHideInterval: 3000
            sheetWidth: CcMetrics.sheetWidthFor(CcMetrics.osdSheetColumns)
            enableMouseInteraction: true

            sheet: Component {
                VolumeOsdSheet {
                    osd: osdItem
                }
            }

            function showEndIconTooltip(item) {
                endIconTooltip.active = true;
                const tip = endIconTooltip.item;
                if (!tip)
                    return;
                const pos = item.mapToItem(null, 0, 0);
                const left = pos.x + (surface?.bandX ?? 0);
                const top = pos.y + (surface?.bandY ?? 0);
                const gap = Theme.spacingS;
                tip.text = endIconLabel;
                switch (alignY) {
                case 1:
                    tip.show(endIconLabel, left + item.width / 2, top - gap - tip.tooltipHeight, screen);
                    return;
                case -1:
                    tip.show(endIconLabel, left + item.width / 2, top + item.height + gap, screen);
                    return;
                }
                if (alignX === 1)
                    tip.show(endIconLabel, left - gap, top + item.height / 2, screen, false, true);
                else
                    tip.show(endIconLabel, left + item.width + gap, top + item.height / 2, screen, true, false);
            }

            function hideEndIconTooltip() {
                endIconTooltip.item?.hide();
                endIconTooltip.active = false;
            }

            onAttachedChanged: {
                if (!attached)
                    hideEndIconTooltip();
            }

            function requestLevel(level) {
                if (!available)
                    return;
                SessionData.suppressOSDTemporarily();
                AudioService.setNodeVolume(AudioService.sink, level / 100);
                resetHideTimer();
            }

            Connections {
                target: osdItem.audio

                function onVolumeChanged() {
                    osdItem.show();
                }

                function onMutedChanged() {
                    osdItem.show();
                }
            }

            readonly property var audioSink: AudioService.sink
            onAudioSinkChanged: {
                if (shouldBeVisible)
                    show();
            }

            Loader {
                id: endIconTooltip
                active: false
                sourceComponent: DTooltip {}
            }

            content: Item {
                id: row

                readonly property bool vertical: osdItem.isVerticalLayout
                readonly property bool mirrored: !vertical && I18n.isRtl
                readonly property real effectiveHorizontalPadding: Theme.spacingS
                readonly property real crossExtent: vertical ? width : height
                readonly property real iconExtent: Math.min(vertical ? levelSlider.trackHeight : Theme.buttonHeightS, crossExtent - effectiveHorizontalPadding * 2)
                readonly property real endPadding: osdItem.hasEndIcon ? Math.max(effectiveHorizontalPadding, (crossExtent - iconExtent) / 2) : effectiveHorizontalPadding
                readonly property real itemSpacing: vertical && osdItem.hasEndIcon ? Theme.spacingM : Theme.spacingS
                readonly property real labelExtent: vertical ? valueLabel.implicitHeight : valueLabel.reservedWidth
                readonly property real endIconExtent: osdItem.hasEndIcon ? iconExtent : 0
                readonly property real valueExtent: (labelExtent + itemSpacing) + (osdItem.hasEndIcon ? endIconExtent + itemSpacing : 0)
                readonly property bool containsMouse: levelSlider.containsMouse || icon.hovered || endIcon.hovered

                onContainsMouseChanged: osdItem.setChildHovered(containsMouse)

                height: Theme.osdHeight
                LayoutMirroring.enabled: !vertical && I18n.isRtl
                LayoutMirroring.childrenInherit: true

                OsdIcon {
                    id: icon

                    x: row.vertical ? (parent.width - width) / 2 : row.mirrored ? parent.width - width - row.endPadding : row.endPadding
                    y: row.vertical ? row.endPadding : (parent.height - height) / 2
                    width: row.iconExtent
                    height: width
                    iconName: osdItem.iconName
                    iconColor: osdItem.iconGlyphColor
                    backgroundColor: osdItem.accentColor
                    tonal: true
                    label: osdItem.iconLabel
                    interactive: true
                    available: osdItem.available
                    onClicked: AudioService.toggleMute()

                    Behavior on backgroundColor { ColorAnimation { duration: 150 } }
                    Behavior on iconColor { ColorAnimation { duration: 150 } }
                }

                Item {
                    id: sliderSlot

                    x: row.vertical ? row.effectiveHorizontalPadding : row.mirrored ? row.endPadding + row.valueExtent : row.endPadding + icon.width + row.itemSpacing
                    y: row.vertical ? icon.y + icon.height + row.itemSpacing : 0
                    width: Math.max(0, row.vertical ? parent.width - row.effectiveHorizontalPadding * 2 : parent.width - row.endPadding * 2 - icon.width - row.itemSpacing - row.valueExtent)
                    height: Math.max(0, row.vertical ? parent.height - y - row.endPadding - row.valueExtent : parent.height)

                    DSlider {
                        id: levelSlider

                        anchors.centerIn: parent
                        width: row.vertical ? parent.height : parent.width
                        rotation: row.vertical ? -90 : 0
                        LayoutMirroring.enabled: !row.vertical && I18n.isRtl
                        size: row.vertical ? "m" : "s"
                        insetIcon: row.vertical ? "music_note" : ""
                        insetIconPosition: row.vertical ? "end" : "start"
                        insetIconRotation: row.vertical ? 90 : 0
                        minimum: 0
                        maximum: Math.max(1, osdItem.maxVolume)
                        enabled: osdItem.available
                        showValue: false
                        unit: "%"
                        fillColor: osdItem.accentColor
                        valueOverride: osdItem.volumePercent
                        onSliderValueChanged: newValue => osdItem.requestLevel(newValue)

                        Behavior on fillColor { ColorAnimation { duration: 150 } }

                        Binding on value {
                            value: osdItem.volumePercent
                            restoreMode: Binding.RestoreNone
                            when: !levelSlider.isDragging
                        }
                    }
                }

                Item {
                    id: valueContainer

                    readonly property real contentExtent: row.labelExtent + row.endIconExtent + (osdItem.hasEndIcon ? row.itemSpacing : 0)

                    x: row.vertical ? (parent.width - width) / 2 : row.mirrored ? row.endPadding : parent.width - width - row.endPadding
                    y: row.vertical ? parent.height - height - row.endPadding : (parent.height - height) / 2
                    width: row.vertical ? parent.width - row.effectiveHorizontalPadding * 2 : contentExtent
                    height: row.vertical ? contentExtent : Math.max(osdItem.hasEndIcon ? row.iconExtent : 0, valueLabel.implicitHeight)

                    NumericText {
                        id: valueLabel

                        x: !row.vertical && row.mirrored && osdItem.hasEndIcon ? row.iconExtent + row.itemSpacing : 0
                        y: 0
                        width: row.vertical ? parent.width : valueLabel.reservedWidth
                        height: row.vertical ? valueLabel.implicitHeight : parent.height
                        text: Math.round(osdItem.volumePercent) + "%"
                        reserveText: Math.round(Math.max(osdItem.maxVolume, 100)) + "%"
                        color: osdItem.valueTextColor
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: osdItem.isOverdrive ? Theme.fontWeightBold : Theme.fontWeightMedium
                        horizontalAlignment: row.vertical || osdItem.hasEndIcon ? Text.AlignHCenter : Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight

                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    OsdIcon {
                        id: endIcon

                        x: row.vertical ? (parent.width - width) / 2 : row.mirrored ? 0 : parent.width - width
                        y: row.vertical ? parent.height - height : (parent.height - height) / 2
                        width: row.iconExtent
                        height: row.iconExtent
                        iconName: osdItem.endIconName
                        iconColor: osdItem.accentColor
                        tonal: false
                        label: osdItem.endIconLabel
                        interactive: osdItem.hasSheet
                        available: osdItem.available
                        visible: osdItem.hasEndIcon
                        onClicked: {
                            osdItem.hideEndIconTooltip();
                            osdItem.expand();
                        }
                        onHoveredChanged: {
                            if (hovered && osdItem.hasSheet)
                                osdItem.showEndIconTooltip(endIcon);
                            else
                                osdItem.hideEndIconTooltip();
                        }

                        Behavior on iconColor { ColorAnimation { duration: 150 } }
                    }
                }
            }
        }
    }
}
