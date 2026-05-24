import QtQuick

Item {
    id: root

    property int size: 128
    property string stateName: "idle"
    property string petKind: "bunny"
    property bool hovered: false
    property bool blinkClosed: false
    property real lookX: 0
    property real lookY: 0
    property string mood: "calm"
    property real sleepZValue: 0
    property real sleepFadeValue: 0
    property bool sleepZVisible: false
    property real popScale: 1

    readonly property int u: Math.max(6, Math.round(size / 16))
    readonly property bool isBunny: petKind === "bunny"
    readonly property bool isCat: petKind === "cat"
    readonly property bool isChick: petKind === "chick"
    readonly property bool isGhost: petKind === "ghost"
    readonly property bool isDog: petKind === "dog"
    readonly property bool isFox: petKind === "fox"
    readonly property bool isFrog: petKind === "frog"
    readonly property bool isPanda: petKind === "panda"
    readonly property bool isRobot: petKind === "robot"
    readonly property bool isSlime: petKind === "slime"
    readonly property bool isCrab: petKind === "crab"
    readonly property bool isDemon: petKind === "demon"
    readonly property bool idleMotionActive: stateName !== "walking" && stateName !== "sleeping" && stateName !== "idle"

    readonly property color skinColor: {
        if (isCat) return "#86b7c8"
        if (isChick) return "#f0cc68"
        if (isGhost) return "#d2cbe0"
        if (isDog) return "#b88d63"
        if (isFox) return "#d9823f"
        if (isFrog) return "#82b977"
        if (isPanda) return "#eee6d8"
        if (isRobot) return "#9aa1a4"
        if (isSlime) return "#78b99a"
        if (isCrab) return "#d76961"
        if (isDemon) return "#a83d4b"
        return "#e8a9bd"
    }
    readonly property color happyColor: Qt.lighter(skinColor, 1.08)
    readonly property color activeColor: stateName === "sleeping" ? Qt.darker(skinColor, 1.18) : ((stateName === "happy" || stateName === "eating" || mood === "excited") ? happyColor : skinColor)
    readonly property color lineColor: "#24161d"
    readonly property color eyeColor: "#161015"
    readonly property color shadeColor: Qt.darker(activeColor, isRobot ? 1.18 : 1.12)
    readonly property real tinyRound: Math.max(2, 0.55 * u)
    readonly property real softRound: Math.max(3, 1.15 * u)
    readonly property real bodyRound: Math.max(6, 2.35 * u)
    readonly property color accentColor: {
        if (isBunny) return "#c96f8b"
        if (isCat) return "#4e7e92"
        if (isChick) return "#d9823f"
        if (isGhost) return "#9f91ba"
        if (isDog) return "#6f4a32"
        if (isFox) return "#f2d18d"
        if (isFrog) return "#456d47"
        if (isPanda) return "#242025"
        if (isRobot) return "#556069"
        if (isSlime) return "#4e8f75"
        if (isCrab) return "#8e332f"
        return "#4a193b"
    }
    readonly property color cheekColor: isDemon ? "#e1846f" : "#d88492"

    width: size
    height: size
    scale: popScale * (hovered ? 1.06 : 1.0)
    antialiasing: false

    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

    transform: Translate { y: root.stateName === "walking" ? bob.value : breathe.value }

    QtObject { id: breathe; property real value: -2 }
    QtObject { id: bob; property real value: 0 }
    QtObject { id: pulse; property real value: 1 }

    NumberAnimation on rotation {
        running: root.stateName === "happy"
        from: -3
        to: 3
        duration: 130
        loops: Animation.Infinite
        easing.type: Easing.InOutQuad
    }

    // pixel appendages behind body
    Rectangle { visible: root.isBunny; x: 4 * u; y: 1 * u; width: 2 * u; height: 5 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isBunny; x: 10 * u; y: 1 * u; width: 2 * u; height: 5 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isBunny; x: 4.7 * u; y: 1.8 * u; width: 0.7 * u; height: 3.2 * u; color: accentColor; opacity: 0.75; radius: tinyRound; antialiasing: true }
    Rectangle { visible: root.isBunny; x: 10.7 * u; y: 2.1 * u; width: 0.7 * u; height: 2.8 * u; color: accentColor; opacity: 0.68; radius: tinyRound; antialiasing: true }

    Rectangle { visible: root.isCat || root.isFox; x: 3 * u; y: 3 * u; width: 3 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; rotation: -7; antialiasing: true }
    Rectangle { visible: root.isCat || root.isFox; x: 10 * u; y: 3 * u; width: 3 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; rotation: 7; antialiasing: true }
    Rectangle { visible: root.isCat || root.isFox; x: 3.7 * u; y: 4 * u; width: 1 * u; height: 1 * u; color: accentColor; radius: tinyRound; rotation: 45; antialiasing: true }
    Rectangle { visible: root.isCat || root.isFox; x: 11.1 * u; y: 4.1 * u; width: 1 * u; height: 1 * u; color: accentColor; radius: tinyRound; rotation: 45; antialiasing: true }

    Rectangle { visible: root.isCat || root.isDog || root.isFox; x: 11.3 * u; y: 8.8 * u; width: 2.9 * u; height: 1.5 * u; color: root.isFox ? accentColor : shadeColor; border.color: lineColor; border.width: 2; radius: softRound; rotation: root.isDog ? 12 : -12; antialiasing: true }
    Rectangle { visible: root.isFox; x: 13.1 * u; y: 8.5 * u; width: 1.2 * u; height: 1.4 * u; color: "#f2d18d"; border.color: lineColor; border.width: 2; radius: tinyRound; rotation: -12; antialiasing: true }

    Rectangle { visible: root.isDog; x: 2 * u; y: 5 * u; width: 3 * u; height: 5 * u; color: Qt.darker(activeColor, 1.25); border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isDog; x: 11 * u; y: 5 * u; width: 3 * u; height: 5 * u; color: Qt.darker(activeColor, 1.25); border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isDog; x: 2.8 * u; y: 6 * u; width: 0.8 * u; height: 2.8 * u; color: accentColor; opacity: 0.6; radius: tinyRound; antialiasing: true }

    Rectangle { visible: root.isChick; x: 7 * u; y: 2 * u; width: 2 * u; height: 3 * u; color: "#ffb703"; border.color: lineColor; border.width: 2; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isRobot; x: 7 * u; y: 2 * u; width: 2 * u; height: 3 * u; color: "#64748b"; border.color: lineColor; border.width: 2; radius: 0; antialiasing: false }
    Rectangle { visible: root.isRobot; x: 7.5 * u; y: 1 * u; width: u; height: u; color: "#ef4444"; border.color: lineColor; border.width: 2; radius: 0; antialiasing: false }

    Rectangle { visible: root.isCrab; x: 1 * u; y: 7 * u; width: 3 * u; height: 2 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isCrab; x: 12 * u; y: 7 * u; width: 3 * u; height: 2 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }

    Rectangle { visible: root.isDemon; x: 4 * u; y: 1 * u; width: 1.8 * u; height: 3.4 * u; color: "#f5e7c5"; border.color: lineColor; border.width: 2; radius: 0; rotation: -18; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 10.2 * u; y: 1 * u; width: 1.8 * u; height: 3.4 * u; color: "#f5e7c5"; border.color: lineColor; border.width: 2; radius: 0; rotation: 18; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 1 * u; y: 5.5 * u; width: 3 * u; height: 5 * u; color: "#4a193b"; border.color: lineColor; border.width: 3; radius: 0; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 12 * u; y: 5.5 * u; width: 3 * u; height: 5 * u; color: "#4a193b"; border.color: lineColor; border.width: 3; radius: 0; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 1.5 * u; y: 9 * u; width: 2.2 * u; height: 2.2 * u; color: lineColor; radius: 0; rotation: 45; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 12.3 * u; y: 9 * u; width: 2.2 * u; height: 2.2 * u; color: lineColor; radius: 0; rotation: 45; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 11.4 * u; y: 11.7 * u; width: 4 * u; height: 1.1 * u; color: "#7f1d1d"; border.color: lineColor; border.width: 2; radius: 0; rotation: 18; antialiasing: false }
    Rectangle { visible: root.isDemon; x: 14.3 * u; y: 10.5 * u; width: 1.6 * u; height: 1.6 * u; color: "#f59e0b"; border.color: lineColor; border.width: 2; radius: 0; rotation: 45; antialiasing: false }

    // torso / lower body
    Rectangle {
        id: torso
        visible: !root.isGhost && !root.isSlime
        x: 4 * u
        y: 11 * u
        width: 8 * u
        height: 4 * u
        radius: softRound
        color: shadeColor
        border.color: lineColor
        border.width: 3
        antialiasing: true
    }

    Rectangle { visible: !root.isGhost && !root.isSlime; x: 2 * u; y: 10.5 * u; width: 2 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: !root.isGhost && !root.isSlime; x: 12 * u; y: 10.5 * u; width: 2 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: !root.isGhost && !root.isSlime; x: 5 * u; y: 14 * u; width: 2 * u; height: 2 * u; color: lineColor; radius: softRound; antialiasing: true }
    Rectangle { visible: !root.isGhost && !root.isSlime; x: 9 * u; y: 14 * u; width: 2 * u; height: 2 * u; color: lineColor; radius: softRound; antialiasing: true }

    Rectangle {
        id: body
        x: 2.7 * u
        y: (root.isGhost || root.isSlime) ? 4 * u : 3.35 * u
        width: 10.6 * u
        height: (root.isGhost || root.isSlime) ? 9 * u : 8.35 * u
        radius: bodyRound
        color: activeColor
        border.color: lineColor
        border.width: 4
        antialiasing: true

        Behavior on color { ColorAnimation { duration: 160 } }

        Rectangle { x: 1 * u; y: 1 * u; width: 3.2 * u; height: 1.2 * u; color: "#2dfff6e8"; antialiasing: false }
        Rectangle { x: 8.2 * u; y: 1.4 * u; width: 1.1 * u; height: 0.9 * u; color: accentColor; opacity: root.isPanda ? 0 : 0.72; border.color: lineColor; border.width: 1; radius: 0; antialiasing: false }
        Rectangle { x: 0.2 * u; y: 6.2 * u; width: 9.6 * u; height: 1.4 * u; color: shadeColor; opacity: 0.28; radius: 0; antialiasing: false }
        Rectangle { x: 8.8 * u; y: 0.9 * u; width: 0.8 * u; height: 5.9 * u; color: shadeColor; opacity: 0.2; radius: 0; antialiasing: false }

        // panda patches / robot face panel
        Rectangle { visible: root.isPanda; x: 1.2 * u; y: 2.5 * u; width: 3 * u; height: 3 * u; color: eyeColor; radius: softRound; antialiasing: true }
        Rectangle { visible: root.isPanda; x: 5.8 * u; y: 2.5 * u; width: 3 * u; height: 3 * u; color: eyeColor; radius: softRound; antialiasing: true }
        Rectangle { visible: root.isRobot; x: 1 * u; y: 2 * u; width: 8 * u; height: 4 * u; color: "#111827"; border.color: "#475569"; border.width: 2; radius: tinyRound; antialiasing: true }

        // eyes
        Rectangle { x: 2.1 * u + root.lookX; y: (root.blinkClosed || root.stateName === "sleeping") ? 3.6 * u : 3 * u + root.lookY; width: 1.7 * u; height: (root.blinkClosed || root.stateName === "sleeping") ? 0.55 * u : 1.8 * u; color: root.isPanda ? "white" : (root.isRobot ? "#6fc4d4" : (root.isDemon ? "#e5b15f" : eyeColor)); radius: tinyRound; antialiasing: true; Behavior on x { NumberAnimation { duration: 90 } } Behavior on y { NumberAnimation { duration: 90 } } }
        Rectangle { x: 6.25 * u + root.lookX; y: (root.blinkClosed || root.stateName === "sleeping") ? 3.8 * u : 3.15 * u + root.lookY; width: 1.7 * u; height: (root.blinkClosed || root.stateName === "sleeping") ? 0.55 * u : 1.8 * u; color: root.isPanda ? "white" : (root.isRobot ? "#6fc4d4" : (root.isDemon ? "#e5b15f" : eyeColor)); radius: tinyRound; antialiasing: true; Behavior on x { NumberAnimation { duration: 90 } } Behavior on y { NumberAnimation { duration: 90 } } }
        Rectangle { x: 2.45 * u + root.lookX; y: 3.25 * u + root.lookY; width: 0.45 * u; height: 0.45 * u; color: "#fff8ee"; visible: !root.isRobot && !root.blinkClosed && root.stateName !== "sleeping"; radius: 0; antialiasing: false; Behavior on x { NumberAnimation { duration: 90 } } Behavior on y { NumberAnimation { duration: 90 } } }
        Rectangle { x: 6.55 * u + root.lookX; y: 3.35 * u + root.lookY; width: 0.45 * u; height: 0.45 * u; color: "#fff8ee"; visible: !root.isRobot && !root.blinkClosed && root.stateName !== "sleeping"; radius: 0; antialiasing: false; Behavior on x { NumberAnimation { duration: 90 } } Behavior on y { NumberAnimation { duration: 90 } } }
        Rectangle { visible: !root.isRobot && !root.isDemon && root.stateName !== "sleeping"; x: 1.2 * u; y: 5.25 * u; width: 1.1 * u; height: 0.7 * u; color: cheekColor; opacity: root.mood === "excited" ? 0.78 : 0.42; radius: tinyRound; antialiasing: true }
        Rectangle { visible: !root.isRobot && !root.isDemon && root.stateName !== "sleeping"; x: 7.9 * u; y: 5.45 * u; width: 1.1 * u; height: 0.7 * u; color: cheekColor; opacity: root.mood === "excited" ? 0.68 : 0.36; radius: tinyRound; antialiasing: true }

        Rectangle { visible: root.isFox; x: 4 * u; y: 5 * u; width: 2 * u; height: 2 * u; color: "#fff3d1"; border.color: lineColor; border.width: 2; radius: softRound; antialiasing: true }
        Rectangle { visible: root.isChick; x: 4 * u; y: 5 * u; width: 2 * u; height: 2 * u; color: "#fb8500"; border.color: lineColor; border.width: 2; radius: softRound; antialiasing: true }
        Rectangle { visible: root.isDemon; x: 3.6 * u; y: 5.4 * u; width: 0.8 * u; height: 1.2 * u; color: "#f8fafc"; radius: 0; antialiasing: false }
        Rectangle { visible: root.isDemon; x: 5.6 * u; y: 5.4 * u; width: 0.8 * u; height: 1.2 * u; color: "#f8fafc"; radius: 0; antialiasing: false }
        Rectangle { visible: root.isFrog; x: 4 * u; y: 5.4 * u; width: 2 * u; height: 0.8 * u; color: eyeColor; radius: tinyRound; antialiasing: true }
        Rectangle { visible: root.isRobot; x: 3.5 * u; y: 5.5 * u; width: 3 * u; height: 0.8 * u; color: "#38bdf8"; radius: tinyRound; antialiasing: true }

        Text {
            visible: root.stateName === "thinking" || root.stateName === "eating"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 5.4 * u
            text: root.stateName === "eating" ? "▣" : "?"
            color: eyeColor
            font.pixelSize: 3 * u
            font.bold: true
        }

        Rectangle {
            visible: root.stateName !== "thinking" && root.stateName !== "eating" && root.stateName !== "sleeping" && !root.isChick && !root.isFrog && !root.isRobot
            x: 4.3 * u
            y: 6.05 * u
            width: 1.35 * u
            height: (root.stateName === "happy" || root.mood === "excited") ? 1.2 * u : 0.6 * u
            color: eyeColor
            radius: tinyRound
            antialiasing: true
        }

        Text {
            visible: root.stateName === "sleeping"
            x: 3.5 * u
            y: 5.4 * u
            text: "⌣"
            color: eyeColor
            font.pixelSize: 3 * u
            font.bold: true
        }
    }

    // ghost/slime wavy lower body
    Repeater {
        model: (root.isGhost || root.isSlime) ? 4 : 0
        Rectangle {
            x: (3 + index * 2.5) * root.u
            y: 12 * root.u
            width: 2 * root.u
            height: 2 * root.u
            color: root.activeColor
            border.color: root.lineColor
            border.width: 2
            radius: softRound
            antialiasing: true
        }
    }

    Rectangle { visible: root.isGhost || root.isSlime; x: 2 * u; y: 8.5 * u; width: 2 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 2; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isGhost || root.isSlime; x: 12 * u; y: 8.5 * u; width: 2 * u; height: 3 * u; color: activeColor; border.color: lineColor; border.width: 2; radius: softRound; antialiasing: true }

    // frog eyes on top
    Rectangle { visible: root.isFrog; x: 4 * u; y: 3 * u; width: 2 * u; height: 2 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }
    Rectangle { visible: root.isFrog; x: 10 * u; y: 3 * u; width: 2 * u; height: 2 * u; color: activeColor; border.color: lineColor; border.width: 3; radius: softRound; antialiasing: true }

    Repeater {
        model: root.stateName === "walking" ? 2 : 0
        Rectangle {
            x: (index === 0 ? 5 : 9) * root.u
            y: 14 * root.u + (index === 0 ? foot.value : -foot.value)
            width: 2 * root.u
            height: 1.2 * root.u
            color: root.lineColor
            radius: softRound
            antialiasing: true
        }
    }

    Rectangle {
        visible: root.stateName === "thinking"
        x: 11 * u
        y: 1.5 * u
        width: 2 * u * pulse.value
        height: 2 * u * pulse.value
        radius: softRound
        color: "#bba7ff"
        border.color: lineColor
        border.width: 2
        antialiasing: true
    }

    Rectangle {
        visible: root.stateName === "eating"
        x: 11 * u
        y: 1.5 * u
        width: 2 * u
        height: 2 * u
        radius: softRound
        color: "#ffd166"
        border.color: lineColor
        border.width: 2
        antialiasing: true
        rotation: 45
    }

    Text {
        visible: root.stateName === "sleeping" && root.sleepZVisible
        x: 10.5 * u
        y: 1 * u - root.sleepZValue
        text: "Z"
        color: "#d8c7ff"
        font.pixelSize: 2.5 * u
        font.bold: true
        opacity: root.sleepFadeValue
    }

    QtObject { id: foot; property real value: 0 }

    Timer {
        interval: 2600 + Math.round(Math.random() * 1600)
        running: root.stateName !== "thinking" && root.stateName !== "eating" && root.stateName !== "sleeping"
        repeat: true
        onTriggered: blinkAnim.restart()
    }

    SequentialAnimation {
        id: blinkAnim
        PropertyAction { target: root; property: "blinkClosed"; value: true }
        PauseAnimation { duration: 90 }
        PropertyAction { target: root; property: "blinkClosed"; value: false }
    }

    SequentialAnimation {
        running: root.idleMotionActive
        loops: Animation.Infinite
        NumberAnimation { target: breathe; property: "value"; from: -2; to: 3; duration: 1500; easing.type: Easing.InOutSine }
        NumberAnimation { target: breathe; property: "value"; from: 3; to: -2; duration: 1500; easing.type: Easing.InOutSine }
        onStopped: breathe.value = -2
    }

    SequentialAnimation {
        running: root.stateName === "walking"
        loops: Animation.Infinite
        NumberAnimation { target: bob; property: "value"; from: -6; to: 4; duration: 150; easing.type: Easing.InOutSine }
        NumberAnimation { target: bob; property: "value"; from: 4; to: -6; duration: 150; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
        running: root.stateName === "walking"
        loops: Animation.Infinite
        NumberAnimation { target: foot; property: "value"; from: -1.5 * root.u; to: 1.5 * root.u; duration: 150; easing.type: Easing.InOutSine }
        NumberAnimation { target: foot; property: "value"; from: 1.5 * root.u; to: -1.5 * root.u; duration: 150; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
        running: root.stateName === "thinking"
        loops: Animation.Infinite
        NumberAnimation { target: pulse; property: "value"; from: 0.8; to: 1.25; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: pulse; property: "value"; from: 1.25; to: 0.8; duration: 420; easing.type: Easing.InOutSine }
    }

    Timer {
        interval: 3600
        running: root.stateName === "sleeping"
        repeat: true
        triggeredOnStart: true
        onTriggered: sleepZAnim.restart()
    }

    SequentialAnimation {
        id: sleepZAnim
        PropertyAction { target: root; property: "sleepZVisible"; value: true }
        ParallelAnimation {
            NumberAnimation { target: root; property: "sleepZValue"; from: 0; to: 2 * root.u; duration: 950; easing.type: Easing.OutSine }
            NumberAnimation { target: root; property: "sleepFadeValue"; from: 0.8; to: 0; duration: 950; easing.type: Easing.OutSine }
        }
        PropertyAction { target: root; property: "sleepZVisible"; value: false }
        PropertyAction { target: root; property: "sleepZValue"; value: 0 }
    }
}
