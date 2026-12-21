import QtQuick
import calamares.slideshow

Presentation {
    id: presentation

    Timer {
        interval: 8000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: "#162033"
            Column {
                anchors.centerIn: parent
                spacing: 14
                Image {
                    source: "logo.svg"
                    width: 96; height: 96
                    anchors.horizontalCenter: parent.horizontalCenter
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    text: "Installing Starling"
                    color: "#2fb5a0"
                    font.pixelSize: 28
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "Arch Linux · Btrfs + Snapper · Limine · niri + Dux Shell"
                    color: "#93b6f7"
                    font.pixelSize: 15
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    Slide {
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: "#162033"
            Column {
                anchors.centerIn: parent
                spacing: 12
                Text {
                    text: "Rollback-First Updates"
                    color: "#2fb5a0"
                    font.pixelSize: 26
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "Every update takes an automatic Btrfs Snapper snapshot.\nPress any key at boot to jump into any previous snapshot via Limine."
                    color: "#e6ecf8"
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    Slide {
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: "#162033"
            Column {
                anchors.centerIn: parent
                spacing: 12
                Text {
                    text: "Guided Setup After Reboot"
                    color: "#2fb5a0"
                    font.pixelSize: 26
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "starling secureboot · starling tpm · starling biometrics · starling theme\nPress Super+Space anytime to open the Starling menu."
                    color: "#e6ecf8"
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}
