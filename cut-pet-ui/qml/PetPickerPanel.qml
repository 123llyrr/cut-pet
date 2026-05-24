import QtQuick 2.15

Rectangle {
    id: root

    property bool opened: false
    property string currentKind: "bunny"
    property var petKinds: []
    property var petIcons: ({})
    property var petLabels: ({})
    property var petPreviewSources: ({})
    property bool installBusy: false
    property string installStatus: ""
    property int gridWidth: 260
    property int rowHeight: 56
    property var theme: ({})
    readonly property int gridColumns: 3
    readonly property int gridRows: Math.ceil(petKinds.length / gridColumns)
    readonly property int gridContentHeight: gridRows * (rowHeight - 8) + Math.max(0, gridRows - 1) * 6
    readonly property int gridViewHeight: Math.min(gridContentHeight, 4 * (rowHeight - 8) + 3 * 6)
    readonly property int installSectionHeight: 88

    signal selectPetRequested(string kind)
    signal installCodexPetRequested(string input)
    signal closeRequested()

    function c(name, fallback) {
        const value = theme[name]
        return value === undefined ? fallback : value
    }

    function iconFor(kind) {
        return petIcons[kind] || "🐰"
    }

    function labelFor(kind) {
        return petLabels[kind] || kind
    }

    function previewFor(kind) {
        return petPreviewSources[kind] || ""
    }

    function requestSelect(kind) {
        if (petKinds.indexOf(String(kind || "")) < 0)
            return
        selectPetRequested(kind)
    }

    function requestClose() {
        closeRequested()
    }

    function requestInstall() {
        const value = installInput.text.trim()
        if (value.length === 0 || installBusy)
            return
        installCodexPetRequested(value)
    }

    visible: opened || opacity > 0
    enabled: opened
    width: Math.min(gridWidth + 22, parent ? parent.width - 24 : gridWidth + 22)
    height: Math.max(250, 76 + gridViewHeight + installSectionHeight)
    radius: 14
    color: c("panel", "#f21b151d")
    border.color: c("panelBorder", "#55ffffff")
    border.width: 1
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.96
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

    Column {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Row {
            width: parent.width
            height: 28
            spacing: 8

            Text {
                width: parent.width - 34
                anchors.verticalCenter: parent.verticalCenter
                text: "选择宠物"
                color: c("text", "#f8eaf0")
                font.pixelSize: 14
                font.bold: true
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
                    onClicked: root.requestClose()
                }
            }
        }

        Flickable {
            width: parent.width
            height: root.gridViewHeight
            contentWidth: width
            contentHeight: petGrid.height
            clip: true
            boundsBehavior: Flickable.DragOverBounds
            flickDeceleration: 3500
            maximumFlickVelocity: 1800

            Grid {
                id: petGrid
                columns: root.gridColumns
                spacing: 6
                anchors.horizontalCenter: parent.horizontalCenter

                Repeater {
                    model: root.petKinds

                    Rectangle {
                        id: petCell
                        property string previewSource: root.previewFor(modelData)
                        width: 76
                        height: root.rowHeight - 8
                        radius: 12
                        color: modelData === root.currentKind ? c("accent", "#ff8bbb") : (cellMouse.containsMouse ? c("buttonHover", "#332838") : c("smallPanel", "#2b2230"))
                        border.color: modelData === root.currentKind ? c("accentSoft", "#ffbad1") : (cellMouse.containsMouse ? c("buttonHoverBorder", "#66ffffff") : c("buttonBorder", "#33ffffff"))
                        scale: cellMouse.containsMouse ? 1.04 : 1.0

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 28
                                height: 26

                                Image {
                                    anchors.fill: parent
                                    visible: petCell.previewSource.length > 0
                                    source: petCell.previewSource
                                    fillMode: Image.PreserveAspectFit
                                    smooth: false
                                    mipmap: false
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: petCell.previewSource.length === 0
                                    text: root.iconFor(modelData)
                                    font.pixelSize: 22
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.labelFor(modelData)
                                color: modelData === root.currentKind ? c("accentText", "#211017") : c("subtle", "#a8919d")
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.requestSelect(modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: root.installSectionHeight
            radius: 12
            color: c("smallPanel", "#251b22")
            border.color: c("surfaceBorder", "#44ffffff")
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 7

                Text { text: "添加 Codex Pet"; color: c("text", "#f8eaf0"); font.pixelSize: 12; font.bold: true }

                Row {
                    width: parent.width
                    height: 28
                    spacing: 6

                    Rectangle {
                        width: parent.width - 66
                        height: parent.height
                        radius: 8
                        color: c("inputBg", "#171217")
                        border.color: installInput.activeFocus ? c("inputFocus", "#aaff8bbb") : c("inputBorder", "#44ffffff")
                        border.width: 1

                        TextInput {
                            id: installInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: c("text", "#f8eaf0")
                            selectionColor: c("selection", "#ff8bbb")
                            selectedTextColor: c("selectionText", "#211017")
                            font.pixelSize: 11
                            enabled: !root.installBusy
                            Keys.onReturnPressed: root.requestInstall()
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            text: "codex-pets.net/#/pets/..."
                            color: c("muted", "#75646d")
                            font.pixelSize: 10
                            visible: installInput.text.length === 0 && !installInput.activeFocus
                        }
                    }

                    Rectangle {
                        width: 60
                        height: parent.height
                        radius: 8
                        color: root.installBusy ? c("buttonIdle", "#40333a") : (installMouse.containsMouse ? c("accentSoft", "#ffa4cc") : c("accent", "#ff8bbb"))
                        border.color: root.installBusy ? c("surfaceBorder", "#33ffffff") : (installMouse.containsMouse ? c("accentSoft", "#ffe0ec") : c("accent", "#ffbad1"))
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 110 } }
                        Behavior on border.color { ColorAnimation { duration: 110 } }

                        Text { anchors.centerIn: parent; text: root.installBusy ? "添加中" : "添加"; color: root.installBusy ? c("muted", "#8d7a84") : c("accentText", "#211017"); font.pixelSize: 11; font.bold: true }

                        MouseArea { id: installMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.installBusy; onClicked: root.requestInstall() }
                    }
                }

                Text { width: parent.width; text: root.installStatus; color: root.installStatus.indexOf("失败") >= 0 ? c("dangerBorder", "#ff9c9c") : c("subtle", "#a8919d"); font.pixelSize: 10; elide: Text.ElideRight }
            }
        }
    }
}
