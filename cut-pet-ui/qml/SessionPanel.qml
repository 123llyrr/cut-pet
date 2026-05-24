import QtQuick 2.15

Rectangle {
    id: root

    property bool opened: false
    property var sessions: []
    property string activeSessionId: ""
    property var backendLabels: ({})
    property bool busy: false
    property int panelWidth: 260
    property var theme: ({})

    signal newSessionRequested()
    signal selectSessionRequested(string id)
    signal closeRequested()

    function c(name, fallback) {
        const value = theme[name]
        return value === undefined ? fallback : value
    }

    function sessionTime(session) {
        if (!session || !session.updatedAt)
            return ""
        return String(session.updatedAt).slice(5, 16).replace("T", " ")
    }

    function backendLabel(session) {
        if (!session || !session.backendId)
            return "Super Claude"
        return backendLabels[session.backendId] || session.backendLabel || session.backendId
    }

    visible: opened || opacity > 0
    enabled: opened
    width: panelWidth
    height: Math.min(280, 52 + sessions.length * 42)
    radius: 14
    color: c("panel", "#f21b151d")
    border.color: c("panelBorder", "#55ffffff")
    border.width: 1
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.96
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
    Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

    Column {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Row {
            width: parent.width
            height: 28
            spacing: 8

            Text {
                width: parent.width - 90
                anchors.verticalCenter: parent.verticalCenter
                text: "会话"
                color: c("text", "#f8eaf0")
                font.pixelSize: 14
                font.bold: true
            }

            Rectangle {
                id: newButton
                width: 58
                height: 26
                radius: 13
                color: root.busy ? c("buttonIdle", "#40333a") : (newMouse.containsMouse ? c("accentSoft", "#ffa4cc") : c("accent", "#ff8bbb"))
                border.color: root.busy ? c("surfaceBorder", "#33ffffff") : (newMouse.containsMouse ? c("accentSoft", "#ffe0ec") : c("accent", "#ffbad1"))

                Behavior on color { ColorAnimation { duration: 110 } }
                Behavior on border.color { ColorAnimation { duration: 110 } }

                Text {
                    anchors.centerIn: parent
                    text: "新建"
                    color: root.busy ? c("muted", "#8d7a84") : c("accentText", "#211017")
                    font.pixelSize: 12
                    font.bold: true
                }

                MouseArea {
                    id: newMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !root.busy
                    onClicked: root.newSessionRequested()
                }
            }

            Rectangle {
                id: closeButton
                width: 26
                height: 26
                radius: 13
                color: closeMouse.containsMouse ? c("buttonHover", "#4a3642") : c("buttonIdle", "#3a2933")
                border.color: closeMouse.containsMouse ? c("buttonHoverBorder", "#88ffffff") : c("buttonBorder", "#55ffffff")

                Behavior on color { ColorAnimation { duration: 110 } }
                Behavior on border.color { ColorAnimation { duration: 110 } }

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: c("italic", "#ffd3e5")
                    font.pixelSize: 16
                    font.bold: true
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        Flickable {
            width: parent.width
            height: parent.height - 36
            contentWidth: width
            contentHeight: sessionList.height
            clip: true
            boundsBehavior: Flickable.DragOverBounds
            flickDeceleration: 3500
            maximumFlickVelocity: 1800

            Column {
                id: sessionList
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.sessions

                    Rectangle {
                        id: sessionCell
                        width: sessionList.width
                        height: 36
                        radius: 10
                        color: modelData.id === root.activeSessionId ? c("aiBg", "#3f2d37") : (sessionMouse.containsMouse ? c("buttonHover", "#30252d") : c("buttonIdle", "#251b22"))
                        border.color: modelData.id === root.activeSessionId ? c("accent", "#ff8bbb") : (sessionMouse.containsMouse ? c("buttonHoverBorder", "#66ffffff") : c("buttonBorder", "#33ffffff"))

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 2

                            Text {
                                width: parent.width
                                text: modelData.title || "新会话"
                                color: c("text", "#ffe8f0")
                                font.pixelSize: 12
                                font.bold: modelData.id === root.activeSessionId
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: root.backendLabel(modelData) + " · " + (modelData.messages ? modelData.messages.length : 0) + " 条 · " + root.sessionTime(modelData)
                                color: c("subtle", "#a8919d")
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: sessionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.busy
                            onClicked: root.selectSessionRequested(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
