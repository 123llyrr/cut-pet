import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: root

    property bool opened: false
    property int panelWidth: 260
    property real chatWidth: 420
    property real chatHeight: 360
    property var backendProfiles: []
    property string activeBackendId: ""
    property string cfgAiBinary: ""
    property string cfgWorkingDirectory: ""
    property string cfgBackendArgs: ""
    property string statusText: ""
    property string cfgPermissionMode: ""
    property int cfgMaxMemory: 80
    property int cfgFontSize: 13
    property var theme: ({})

    signal backendSelected(string backendId)
    signal saveSettingsRequested()
    signal clearMemoryRequested()
    signal resetSettingsRequested()
    signal closeRequested()

    function c(name, fallback) {
        const value = theme[name]
        return value === undefined ? fallback : value
    }

    function activeProfile() {
        for (let i = 0; i < backendProfiles.length; i++)
            if (backendProfiles[i].id === activeBackendId) return backendProfiles[i]
        return backendProfiles.length > 0 ? backendProfiles[0] : ({ type: "generic-cli", label: "AI" })
    }

    visible: opened || opacity > 0
    enabled: opened
    width: panelWidth
    height: 430
    radius: 14
    color: c("panel", "#f21b151d")
    border.color: c("panelBorder", "#55ffffff")
    border.width: 1
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.96
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentWidth: width
        contentHeight: settingsContent.height
        clip: true
        boundsBehavior: Flickable.DragOverBounds
        flickDeceleration: 3500
        maximumFlickVelocity: 1800

        Column {
            id: settingsContent
            width: parent.width
            spacing: 16

            Text { text: "设置"; color: c("text", "#f8eaf0"); font.pixelSize: 16; font.bold: true }

            Column {
                width: parent.width
                spacing: 6
                Text { text: "AI 后端"; color: c("subtle", "#a8919d"); font.pixelSize: 11 }

                Grid {
                    width: parent.width
                    columns: 2
                    spacing: 6

                    Repeater {
                        model: root.backendProfiles

                        Rectangle {
                            width: (parent.width - 6) / 2
                            height: 30
                            radius: 9
                            color: modelData.id === root.activeBackendId ? c("accent", "#ff8bbb") : (backendMouse.containsMouse ? c("buttonHover", "#332838") : c("buttonIdle", "#251b22"))
                            border.color: modelData.id === root.activeBackendId ? c("accentSoft", "#ffdeeb") : (backendMouse.containsMouse ? c("buttonHoverBorder", "#66ffffff") : c("buttonBorder", "#33ffffff"))
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 110 } }
                            Behavior on border.color { ColorAnimation { duration: 110 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label || modelData.type || "AI"
                                color: modelData.id === root.activeBackendId ? c("accentText", "#211017") : c("text", "#ffe8f0")
                                font.pixelSize: 11
                                font.bold: modelData.id === root.activeBackendId
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: backendMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.backendSelected(modelData.id)
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    text: "当前：" + (activeProfile().label || "AI") + "。切换后会进入该后端自己的会话，不混用上下文。"
                    color: c("muted", "#88747f")
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }

            Column {
                width: parent.width
                spacing: 4
                Text { text: "自动后端配置"; color: c("subtle", "#a8919d"); font.pixelSize: 11 }
                Rectangle {
                    width: parent.width
                    height: 86
                    radius: 8
                    color: c("smallPanel", "#1f1b22")
                    border.color: c("surfaceBorder", "#33ffffff")

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 5

                        Text { width: parent.width; text: "命令：" + root.cfgAiBinary; color: c("text", "#f8eaf0"); font.pixelSize: 11; font.family: "monospace"; elide: Text.ElideMiddle }
                        Text { width: parent.width; text: "工作目录：" + root.cfgWorkingDirectory; color: c("bodyText", "#d8c6d0"); font.pixelSize: 11; font.family: "monospace"; elide: Text.ElideMiddle }
                        Text { width: parent.width; text: "参数：" + (root.cfgBackendArgs.length > 0 ? root.cfgBackendArgs : "快速内置 stream-json adapter"); color: c("subtle", "#a8919d"); font.pixelSize: 10; font.family: "monospace"; elide: Text.ElideRight }
                    }
                }
                Text { text: "切换后端时自动配置，不需要手动填写。Codex/OpenCode 会使用系统 PATH 中的命令。"; color: c("muted", "#88747f"); font.pixelSize: 10; wrapMode: Text.WordWrap }
            }

            Column {
                width: parent.width
                spacing: 4
                Text { text: "权限模式"; color: c("subtle", "#a8919d"); font.pixelSize: 11 }
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: 8
                    color: c("inputBg", "#1f1b22")
                    border.color: c("inputBorder", "#33ffffff")
                    TextInput {
                        anchors.fill: parent
                        anchors.margins: 8
                        text: root.cfgPermissionMode
                        color: c("text", "#f8eaf0")
                        font.pixelSize: 12
                        onTextChanged: root.cfgPermissionMode = text
                    }
                }
                Text { text: "仅 Super Claude 生效。可用值：auto, ask, edit, tool_use, refuse"; color: c("muted", "#88747f"); font.pixelSize: 10; wrapMode: Text.WordWrap }
            }

            Column {
                width: parent.width
                spacing: 4
                Text { text: "记忆消息数： " + root.cfgMaxMemory; color: c("subtle", "#a8919d"); font.pixelSize: 11 }
                Row {
                    width: parent.width
                    height: 24
                    spacing: 8
                    Slider {
                        from: 8
                        to: 200
                        stepSize: 8
                        value: root.cfgMaxMemory
                        width: parent.width - 40
                        onValueChanged: root.cfgMaxMemory = value
                    }
                    Text { width: 32; text: String(root.cfgMaxMemory); color: c("text", "#f8eaf0"); font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                }
            }

            Column {
                width: parent.width
                spacing: 4
                Text { text: "字体大小： " + root.cfgFontSize + "px"; color: c("subtle", "#a8919d"); font.pixelSize: 11 }
                Row {
                    width: parent.width
                    height: 24
                    spacing: 8
                    Slider {
                        from: 11
                        to: 18
                        stepSize: 1
                        value: root.cfgFontSize
                        width: parent.width - 40
                        onValueChanged: root.cfgFontSize = value
                    }
                    Text { width: 40; text: String(root.cfgFontSize) + "px"; color: c("text", "#f8eaf0"); font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                }
            }

            Column {
                width: parent.width
                spacing: 4
                Text { text: "面板宽度：" + Math.round(root.chatWidth) + "px  高度：" + Math.round(root.chatHeight) + "px"; color: c("subtle", "#a8919d"); font.pixelSize: 11 }
                Text { text: "右下角拖拽可调整大小"; color: c("muted", "#88747f"); font.pixelSize: 10 }
            }

            Rectangle {
                width: parent.width
                height: 34
                radius: 8
                color: c("accent", "#ff8bbb")
                border.color: c("accentSoft", "#ffdeeb")
                Text { anchors.centerIn: parent; text: "保存设置"; color: c("accentText", "#211017"); font.pixelSize: 12; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveSettingsRequested() }
            }

            Text {
                width: parent.width
                text: root.statusText
                visible: root.statusText.length > 0
                color: c("wave3", "#a9f3c6")
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            Rectangle {
                width: parent.width
                height: 34
                radius: 8
                color: c("smallPanel", "#2b1a22")
                border.color: c("danger", "#ff5555")
                Text { anchors.centerIn: parent; text: "清空所有会话记忆"; color: c("dangerBorder", "#ff8888"); font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clearMemoryRequested() }
            }

            Rectangle {
                width: parent.width
                height: 34
                radius: 8
                color: c("buttonIdle", "#26202a")
                border.color: c("buttonBorder", "#55ffffff")
                Text { anchors.centerIn: parent; text: "恢复默认设置"; color: c("italic", "#ffd3e5"); font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetSettingsRequested() }
            }

            Rectangle {
                width: parent.width
                height: 34
                radius: 8
                color: c("buttonIdle", "#3a2933")
                border.color: c("buttonBorder", "#55ffffff")
                Text { anchors.centerIn: parent; text: "关闭设置"; color: c("italic", "#ffd3e5"); font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.closeRequested() }
            }
        }
    }
}
