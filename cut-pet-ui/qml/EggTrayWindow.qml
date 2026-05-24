import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: eggWindow

    property int eggSize: 54

    color: "transparent"
    implicitWidth: eggSize + 16
    implicitHeight: eggSize + 16

    anchors {
        right: true
        bottom: true
    }

    margins {
        right: 22
        bottom: 56
    }

    WlrLayershell.namespace: "cut-pet-egg"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    // Standalone egg layer for future tray-like states. Keep it non-interactive.
    mask: Region {}

    Item {
        id: egg
        width: eggWindow.eggSize
        height: eggWindow.eggSize
        anchors.centerIn: parent
        scale: 1 + pulse.value * 0.05

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "#f8f0cf"
            border.color: "#21161c"
            border.width: 3
            antialiasing: true
        }

        Rectangle {
            x: parent.width * 0.2
            y: parent.height * 0.22
            width: parent.width * 0.24
            height: parent.height * 0.22
            radius: width / 2
            color: "#7bd88f"
            border.color: "#21161c"
            border.width: 2
            antialiasing: true
            rotation: -18
        }

        Rectangle {
            x: parent.width * 0.58
            y: parent.height * 0.3
            width: parent.width * 0.2
            height: parent.height * 0.18
            radius: width / 2
            color: "#7bd88f"
            border.color: "#21161c"
            border.width: 2
            antialiasing: true
            rotation: 14
        }

        Rectangle {
            x: parent.width * 0.34
            y: parent.height * 0.62
            width: parent.width * 0.26
            height: parent.height * 0.18
            radius: width / 2
            color: "#ff8bbb"
            border.color: "#21161c"
            border.width: 2
            antialiasing: true
            rotation: 9
        }
    }

    NumberAnimation {
        id: pulse
        target: pulse
        property: "value"
        from: 0
        to: 1
        duration: 900
        loops: Animation.Infinite
        easing.type: Easing.InOutSine
        running: eggWindow.visible

        property real value: 0
    }
}
