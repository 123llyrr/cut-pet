import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: selector

    property int eggSize: 54
    property real startX: 0
    property real startY: 0
    property real currentX: 0
    property real currentY: 0
    property bool selecting: false
    property bool capturePending: false
    property string pendingRegion: ""

    readonly property real rectX: Math.min(startX, currentX)
    readonly property real rectY: Math.min(startY, currentY)
    readonly property real rectWidth: Math.abs(currentX - startX)
    readonly property real rectHeight: Math.abs(currentY - startY)

    signal accepted(string region)
    signal cancelled(string detail)

    function clampX(value) {
        return Math.max(0, Math.min(selector.width, value))
    }

    function clampY(value) {
        return Math.max(0, Math.min(selector.height, value))
    }

    function resetSelection() {
        acceptTimer.stop()
        selecting = false
        capturePending = false
        pendingRegion = ""
        startX = 0
        startY = 0
        currentX = 0
        currentY = 0
    }

    function beginSelection(x, y) {
        startX = clampX(x)
        startY = clampY(y)
        currentX = startX
        currentY = startY
        selecting = true
    }

    function updateSelection(x, y) {
        currentX = clampX(x)
        currentY = clampY(y)
    }

    function selectedRegion() {
        const sx = screen ? screen.x : 0
        const sy = screen ? screen.y : 0
        const x = Math.round(sx + rectX)
        const y = Math.round(sy + rectY)
        const w = Math.round(rectWidth)
        const h = Math.round(rectHeight)
        return x + "," + y + " " + w + "x" + h
    }

    onVisibleChanged: {
        if (visible) {
            resetSelection()
            keyScope.forceActiveFocus()
        }
    }

    color: "transparent"
    implicitWidth: screen ? screen.width : 1920
    implicitHeight: screen ? screen.height : 1080

    WlrLayershell.namespace: "cut-pet-screenshot-selector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    mask: Region {
        Region {
            x: 0
            y: 0
            width: selector.width
            height: selector.height
        }
    }

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: selector.visible

        Keys.onEscapePressed: event => {
            event.accepted = true
            selector.cancelled("截图已取消。")
        }

        Rectangle {
            anchors.fill: parent
            visible: !selector.capturePending
            color: "#1b0f1f44"
        }

        MouseArea {
            id: selectMouse
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor
            enabled: !selector.capturePending
            hoverEnabled: true

            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) {
                    selector.cancelled("截图已取消。")
                    return
                }

                selector.beginSelection(mouse.x, mouse.y)
            }

            onPositionChanged: mouse => {
                if (selector.selecting)
                    selector.updateSelection(mouse.x, mouse.y)
            }

            onReleased: mouse => {
                if (mouse.button !== Qt.LeftButton || !selector.selecting)
                    return

                selector.updateSelection(mouse.x, mouse.y)
                if (selector.rectWidth < 6 || selector.rectHeight < 6) {
                    selector.resetSelection()
                    return
                }

                selector.pendingRegion = selector.selectedRegion()
                selector.selecting = false
                selector.capturePending = true
                acceptTimer.restart()
            }
        }

        Rectangle {
            x: selector.rectX
            y: selector.rectY
            width: selector.rectWidth
            height: selector.rectHeight
            visible: selector.selecting && !selector.capturePending
            color: "#ff2d7533"
            border.color: "#ff2d75"
            border.width: 3
            radius: 2
        }

        Rectangle {
            x: Math.min(selector.width - width - 10, selector.rectX + selector.rectWidth + 8)
            y: Math.max(10, selector.rectY - height - 8)
            width: Math.max(52, metrics.width + 18)
            height: 26
            visible: selector.selecting && !selector.capturePending && selector.rectWidth >= 16 && selector.rectHeight >= 16
            radius: 6
            color: "#21161c"
            border.color: "#55ffffff"
            border.width: 1

            Text {
                id: metrics
                anchors.centerIn: parent
                text: Math.round(selector.rectWidth) + "x" + Math.round(selector.rectHeight)
                color: "#f8eaf0"
                font.pixelSize: 12
            }
        }

        Item {
            id: egg
            width: selector.eggSize
            height: selector.eggSize
            visible: !selector.capturePending
            x: Math.max(12, selector.width - width - 22)
            y: Math.max(12, selector.height - height - 56)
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

        Rectangle {
            id: closeButton
            x: Math.max(12, selector.width - width - 18)
            y: 18
            width: 34
            height: 34
            radius: width / 2
            visible: !selector.capturePending
            color: closeMouse.containsMouse ? "#3a293f" : "#241b29"
            border.color: "#66ffffff"
            border.width: 1

            Rectangle {
                anchors.centerIn: parent
                width: 16
                height: 2
                radius: 1
                rotation: 45
                color: "#f8eaf0"
            }

            Rectangle {
                anchors.centerIn: parent
                width: 16
                height: 2
                radius: 1
                rotation: -45
                color: "#f8eaf0"
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: selector.cancelled("截图已取消。")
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
            running: selector.visible

            property real value: 0
        }

        Timer {
            id: acceptTimer
            interval: 260
            repeat: false
            onTriggered: {
                if (selector.capturePending && selector.pendingRegion.length > 0)
                    selector.accepted(selector.pendingRegion)
            }
        }
    }
}
