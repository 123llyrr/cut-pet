import QtQuick

Item {
    id: root

    property int size: 128
    property string stateName: "idle"
    property string petKind: "orapebble"
    property bool hovered: false
    property bool load: false
    property real popScale: 1

    readonly property int frameWidth: 192
    readonly property int frameHeight: 208
    property string spritesheetSource: Qt.resolvedUrl("../assets/codex/" + petKind + "/spritesheet.webp")
    readonly property string animationId: {
        if (stateName === "walking") return "running"
        if (stateName === "thinking") return "waiting"
        if (stateName === "happy" || stateName === "eating") return "waving"
        return "idle"
    }
    readonly property int animationRow: rowFor(animationId)
    readonly property int animationFrames: framesFor(animationId)
    readonly property int animationFps: fpsFor(animationId)
    readonly property bool imageReady: !load || (spriteLoader.item !== null && spriteLoader.item.status === Image.Ready)

    property int frame: 0

    function rowFor(id) {
        if (id === "running") return 7
        if (id === "waiting") return 6
        if (id === "waving") return 3
        return 0
    }

    function framesFor(id) {
        if (id === "running") return 6
        if (id === "waiting") return 6
        if (id === "waving") return 4
        return 6
    }

    function fpsFor(id) {
        if (id === "running") return 12
        if (id === "waiting") return 4
        if (id === "waving") return 5
        return 6
    }

    width: size
    height: size
    scale: popScale * (hovered ? 1.04 : 1.0)

    onAnimationIdChanged: frame = 0
    onAnimationFramesChanged: frame = Math.min(frame, Math.max(0, animationFrames - 1))

    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

    Component {
        id: spriteComponent

        Image {
            anchors.centerIn: parent
            width: root.size
            height: root.size
            source: root.spritesheetSource
            sourceClipRect: Qt.rect(root.frame * root.frameWidth, root.animationRow * root.frameHeight, root.frameWidth, root.frameHeight)
            fillMode: Image.PreserveAspectFit
            smooth: false
            mipmap: false
            cache: true
            opacity: root.stateName === "sleeping" ? 0.82 : 1
        }
    }

    Loader {
        id: spriteLoader
        anchors.fill: parent
        active: root.load
        sourceComponent: root.load ? spriteComponent : null
    }

    Text {
        visible: root.stateName === "sleeping"
        x: root.width * 0.72
        y: root.height * 0.05 - sleepZValue.value
        text: "Z"
        color: "#d8c7ff"
        font.pixelSize: Math.max(14, root.size * 0.16)
        font.bold: true
        opacity: sleepFadeValue.value
    }

    QtObject { id: sleepZValue; property real value: 0 }
    QtObject { id: sleepFadeValue; property real value: 0 }

    Timer {
        interval: Math.max(60, Math.round(1000 / root.animationFps))
        running: root.load && root.visible && root.animationFrames > 1 && root.stateName !== "sleeping"
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % root.animationFrames
    }

    Timer {
        interval: 3600
        running: root.load && root.visible && root.stateName === "sleeping"
        repeat: true
        triggeredOnStart: true
        onTriggered: sleepZAnim.restart()
    }

    SequentialAnimation {
        id: sleepZAnim
        ParallelAnimation {
            NumberAnimation { target: sleepZValue; property: "value"; from: 0; to: root.size * 0.12; duration: 950; easing.type: Easing.OutSine }
            NumberAnimation { target: sleepFadeValue; property: "value"; from: 0.8; to: 0; duration: 950; easing.type: Easing.OutSine }
        }
        PropertyAction { target: sleepZValue; property: "value"; value: 0 }
    }
}
