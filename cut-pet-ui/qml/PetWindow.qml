import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

PanelWindow {
    id: petWindow

    Config {
        id: config
    }

    PetRegistry {
        id: petRegistry
        onInstallFinished: (ok, id, message) => {
            if (ok && id.length > 0)
                petWindow.switchPetKind(id)
        }
    }

    property int petSize: 128
    property real petX: 220
    property real petY: 220
    property bool dragging: false
    property bool eating: false
    property bool chasingFile: false
    property bool screenshotting: false
    property bool screenshotSelectorActive: false
    property bool screenshotCaptureActive: false
    property bool screenshotChatWasOpen: false
    property bool eggTrayMode: false
    property bool petPressMoved: false
    property real petSwitchScale: 1
    property real mouseX: petX + petSize / 2
    property real mouseY: petY + petSize / 2
    property real lookX: 0
    property real lookY: 0
    property string mood: "calm"
    property string screenshotDir: config.screenshotDir
    property string screenshotPath: screenshotDir + "/last-screenshot.png"
    property string screenshotScriptPath: config.screenshotScriptPath
    property string screenshotRegion: ""
    property string petKind: "bunny"
    property string statePath: config.statePath
    property string cursorHelperPath: config.cursorHelperPath
    property bool stateLoaded: false
    property bool cursorTrackingEnabled: true
    property bool screenshotProcessTimedOut: false
    property real dragOffsetX: 0
    property real dragOffsetY: 0
    property real lastDodgeAt: 0
    readonly property real dragStartThreshold: Math.max(6, petSize * 0.06)
    readonly property int eggSize: Math.max(42, Math.round(petSize * 0.42))
    readonly property real eggX: Math.max(16, width - eggSize - 22)
    readonly property real eggY: Math.max(16, height - eggSize - 56)
    readonly property var petKinds: petRegistry.petKinds

    function validPetKind(kind) {
        return petRegistry.hasPet(kind)
    }

    function isCodexPetKind(kind) {
        return petRegistry.isCodexPetKind(kind)
    }

    function codexSpritesheetSource(kind) {
        return petRegistry.spritesheetSource(kind)
    }

    function boundedNumber(value, min, max, fallback) {
        const number = Number(value)
        if (!isFinite(number))
            return fallback
        return Math.max(min, Math.min(max, number))
    }

    function updateLookAtGlobal(x, y) {
        const sx = screen ? screen.x : 0
        const sy = screen ? screen.y : 0
        updateLookAt(x - sx, y - sy)
    }

    function updateLookAtText(text) {
        const match = text.match(/(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)/)
        if (match) {
            updateLookAtGlobal(Number(match[1]), Number(match[2]))
            return
        }

        try {
            const point = JSON.parse(text)
            if (isFinite(point.x) && isFinite(point.y))
                updateLookAtGlobal(Number(point.x), Number(point.y))
        } catch (error) {
        }
    }

    function saveState() {
        if (!stateLoaded)
            return

        stateFile.setText(JSON.stringify({
            petKind: petKind,
            petX: Math.round(petX),
            petY: Math.round(petY),
            petSize: petSize,
            mood: mood
        }, null, 2))
    }

    function loadState() {
        let raw = ""
        try {
            raw = stateFile.text()
        } catch (error) {
            stateLoaded = true
            return
        }

        if (!raw || raw.trim().length === 0) {
            stateLoaded = true
            return
        }

        try {
            const state = JSON.parse(raw)
            if (validPetKind(state.petKind))
                petKind = state.petKind
            if (state.petSize !== undefined)
                petSize = Math.round(boundedNumber(state.petSize, 64, 256, petSize))
            if (state.petX !== undefined)
                petX = clampPetX(state.petX)
            if (state.petY !== undefined)
                petY = clampPetY(state.petY)
            if (state.mood)
                mood = state.mood
        } catch (error) {
            console.warn("cut-pet: failed to parse state", error)
        }
        stateLoaded = true
    }

    function clampPetX(value) {
        return boundedNumber(value, 0, Math.max(0, petWindow.width - petWindow.petSize), petWindow.petX)
    }

    function clampPetY(value) {
        return boundedNumber(value, 0, Math.max(0, petWindow.height - petWindow.petSize), petWindow.petY)
    }

    function updateLookAt(x, y) {
        mouseX = x
        mouseY = y
        const cx = petX + petSize / 2
        const cy = petY + petSize / 2
        const dx = x - cx
        const dy = y - cy
        const dist = Math.sqrt(dx * dx + dy * dy)
        if (dist < 1 || pet.stateName === "sleeping") {
            lookX = 0
            lookY = 0
            mood = pet.stateName === "sleeping" ? "sleepy" : "calm"
            return
        }

        lookX = Math.max(-0.8 * pet.u, Math.min(0.8 * pet.u, dx / dist * pet.u * 0.75))
        lookY = Math.max(-0.45 * pet.u, Math.min(0.45 * pet.u, dy / dist * pet.u * 0.45))
        mood = dist > petSize * 2.2 ? "calm" : (dist < petSize * 0.95 ? "excited" : "curious")
        maybeDodgeCursor(dist, dx, dy)
    }

    function safeSetState(next) {
        pet.stateName = next
        cursorTrackingEnabled = next !== "sleeping"
        if (next !== "sleeping")
            mood = next === "happy" ? "excited" : "calm"
    }

    function newScreenshotPath() {
        const stamp = new Date().toISOString().replace(/[:.]/g, "-")
        return screenshotDir + "/screenshot-" + stamp + ".png"
    }

    function setChatStatus(text) {
        chatOverlay.statusText = text
        chatOverlay.rawAnswerText = text
        chatOverlay.answerText = text
        chatOverlay.visibleAnswerText = text
    }

    function failScreenshot(detail) {
        screenshotting = false
        screenshotSelectorActive = false
        screenshotCaptureActive = false
        screenshotRegion = ""
        eggTrayMode = false
        chatOverlay.opened = screenshotChatWasOpen
        setChatStatus("截图取消或失败：" + detail)
        safeSetState("idle")
    }

    function acceptScreenshotRegion(region) {
        if (!screenshotting)
            return

        screenshotRegion = region
        screenshotSelectorActive = false
        screenshotCaptureActive = true
        screenshotCaptureTimer.restart()
    }

    function requestScreenshot() {
        if (screenshotting || chatOverlay.busy)
            return
        screenshotting = true
        screenshotSelectorActive = false
        screenshotCaptureActive = false
        screenshotRegion = ""
        screenshotChatWasOpen = chatOverlay.opened
        screenshotPath = newScreenshotPath()
        safeSetState("thinking")
        chatOverlay.sessionPanelOpen = false
        setChatStatus("正在选择截图区域...")
        chatOverlay.opened = false
        eggTrayMode = true
        screenshotStartTimer.restart()
    }

    function chaseFileAt(x, y) {
        petWindow.chasingFile = true
        safeSetState("walking")
        moveAnimation.stop()
        chaseAnimation.targetX = clampPetX(x - petWindow.petSize / 2)
        chaseAnimation.targetY = clampPetY(y - petWindow.petSize / 2)
        chaseAnimation.restart()
    }

    function switchPetKind(kind) {
        const nextKind = String(kind || "").trim()
        if (!validPetKind(nextKind))
            return

        petKind = nextKind
        petSwitchAnim.restart()
        safeSetState("happy")
        happyDoneTimer.restart()
    }

    function nextPetKind() {
        const index = petKinds.indexOf(petKind)
        switchPetKind(petKinds[(index + 1) % petKinds.length])
    }

    function canAutoMove() {
        return !dragging && !chasingFile && !eating && !screenshotting && !chatOverlay.opened && pet.stateName !== "thinking" && pet.stateName !== "eating"
    }

    function petEnergy() {
        if (petKind === "hornet") return 1.35
        if (petKind === "jige-kunkun" || petKind === "cat" || petKind === "fox") return 1.15
        if (petKind === "orapebble" || petKind === "ghost" || petKind === "slime") return 0.75
        if (petKind === "shiliu" || petKind === "panda") return 0.85
        return 1.0
    }

    function maybeDodgeCursor(dist, dx, dy) {
        const now = Date.now()
        if (dist > petSize * 0.58 || now - lastDodgeAt < 1800 || !canAutoMove())
            return
        lastDodgeAt = now
        const length = Math.max(1, dist)
        const push = petSize * (0.55 + Math.random() * 0.35)
        moveAnimation.stop()
        moveAnimation.targetX = clampPetX(petX - dx / length * push + (Math.random() - 0.5) * petSize * 0.25)
        moveAnimation.targetY = clampPetY(petY - dy / length * push + (Math.random() - 0.5) * petSize * 0.2)
        safeSetState("walking")
        moveAnimation.start()
    }

    function nextWanderInterval() {
        return Math.round((9000 + Math.random() * 7000) / petEnergy())
    }

    function nextFidgetInterval() {
        return Math.round((12000 + Math.random() * 14000) / petEnergy())
    }

    FileView {
        id: stateFile
        path: petWindow.statePath
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Component.onCompleted: {
        loadState()
        idleSleepTimer.restart()
    }
    Component.onDestruction: saveState()

    onPetKindChanged: saveState()
    onPetXChanged: saveTimer.restart()
    onPetYChanged: saveTimer.restart()
    onPetSizeChanged: saveState()
    onMoodChanged: saveTimer.restart()

    Timer {
        id: saveTimer
        interval: 350
        repeat: false
        onTriggered: petWindow.saveState()
    }

    SequentialAnimation {
        id: petSwitchAnim
        NumberAnimation { target: petWindow; property: "petSwitchScale"; from: 0.82; to: 1.16; duration: 120; easing.type: Easing.OutBack }
        NumberAnimation { target: petWindow; property: "petSwitchScale"; to: 1.0; duration: 110; easing.type: Easing.OutCubic }
    }

    visible: !(screenshotSelectorActive || screenshotCaptureActive)
    color: "transparent"
    implicitWidth: screen ? screen.width : 1920
    implicitHeight: screen ? screen.height : 1080

    WlrLayershell.namespace: "cut-pet"
    WlrLayershell.layer: screenshotting ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: screenshotting ? WlrKeyboardFocus.None : (chatOverlay.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    WlrLayershell.exclusiveZone: -1

    // 只让 pet + 聊天浮层区域吃鼠标事件，避免全屏透明 layer 卡住桌面。
    mask: Region {
        Region {
            x: Math.round(petWindow.eggTrayMode ? petWindow.eggX : petWindow.petX)
            y: Math.round(petWindow.eggTrayMode ? petWindow.eggY : petWindow.petY)
            width: (petWindow.screenshotting || petWindow.screenshotSelectorActive || petWindow.screenshotCaptureActive) ? 0 : (petWindow.eggTrayMode ? petWindow.eggSize : petWindow.petSize)
            height: (petWindow.screenshotting || petWindow.screenshotSelectorActive || petWindow.screenshotCaptureActive) ? 0 : (petWindow.eggTrayMode ? petWindow.eggSize : petWindow.petSize)
            radius: petWindow.eggTrayMode ? petWindow.eggSize / 2 : petWindow.petSize / 2
        }
        Region {
            x: Math.round(chatOverlay.x)
            y: Math.round(chatOverlay.y)
            width: (!petWindow.eggTrayMode && chatOverlay.opened) ? chatOverlay.width : 0
            height: (!petWindow.eggTrayMode && chatOverlay.opened) ? chatOverlay.height : 0
            radius: 22
        }
    }

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        DropArea {
            id: fileChaseArea
            anchors.fill: parent
            keys: ["text/uri-list"]

            onEntered: drag => {
                if (drag.hasUrls)
                    petWindow.chaseFileAt(drag.x, drag.y)
            }

            onPositionChanged: drag => {
                if (drag.hasUrls)
                    petWindow.chaseFileAt(drag.x, drag.y)
            }

            onExited: {
                petWindow.chasingFile = false
                if (pet.stateName === "walking")
                    petWindow.safeSetState("idle")
            }

            onDropped: drop => {
                petWindow.chasingFile = false
                if (drop.hasUrls) {
                    petWindow.petX = petWindow.clampPetX(drop.x - petWindow.petSize / 2)
                    petWindow.petY = petWindow.clampPetY(drop.y - petWindow.petSize / 2)
                    petWindow.eating = true
                    petWindow.safeSetState("eating")
                    foodFly.x = drop.x - foodFly.width / 2
                    foodFly.y = drop.y - foodFly.height / 2
                    foodFly.opacity = 1
                    foodFlyAnim.restart()
                    chatOverlay.addFiles(drop.urls)
                    eatDoneTimer.restart()
                }
            }
        }

        MouseArea {
            id: trackingMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPositionChanged: mouse => petWindow.updateLookAt(mouse.x, mouse.y)
        }

        Process {
            id: cursorProbe
            command: ["python3", petWindow.cursorHelperPath, "0.16"]
            running: petWindow.cursorTrackingEnabled
            stdout: SplitParser {
                onRead: line => petWindow.updateLookAtText(line)
            }
        }

        Rectangle {
            id: foodFly
            width: 18
            height: 18
            radius: 0
            color: "#ffd166"
            border.color: "#21161c"
            border.width: 2
            opacity: 0
            rotation: 45
            antialiasing: false
        }

        ParallelAnimation {
            id: foodFlyAnim
            NumberAnimation { target: foodFly; property: "x"; to: petWindow.petX + petWindow.petSize / 2 - foodFly.width / 2; duration: 360; easing.type: Easing.InCubic }
            NumberAnimation { target: foodFly; property: "y"; to: petWindow.petY + petWindow.petSize * 0.55 - foodFly.height / 2; duration: 360; easing.type: Easing.InCubic }
            NumberAnimation { target: foodFly; property: "scale"; from: 1.2; to: 0.15; duration: 360; easing.type: Easing.InCubic }
            NumberAnimation { target: foodFly; property: "opacity"; from: 1; to: 0; duration: 360 }
        }

        MouseArea {
            id: petMouse
            x: petWindow.petX
            y: petWindow.petY
            width: petWindow.petSize
            height: petWindow.petSize
            visible: !petWindow.eggTrayMode
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onPressed: mouse => {
                petWindow.dragging = true
                petWindow.petPressMoved = false
                petWindow.dragOffsetX = mouse.x
                petWindow.dragOffsetY = mouse.y
                idleSleepTimer.restart()
                petWindow.safeSetState("happy")
            }

            onPositionChanged: mouse => {
                if (!petWindow.dragging)
                    return

                const dx = mouse.x - petWindow.dragOffsetX
                const dy = mouse.y - petWindow.dragOffsetY
                if (Math.sqrt(dx * dx + dy * dy) <= petWindow.dragStartThreshold && !petWindow.petPressMoved)
                    return

                if (!petWindow.petPressMoved)
                    petWindow.petPressMoved = true

                petWindow.petX = petWindow.clampPetX(petMouse.x + mouse.x - petWindow.dragOffsetX)
                petWindow.petY = petWindow.clampPetY(petMouse.y + mouse.y - petWindow.dragOffsetY)
            }

            onReleased: {
                petWindow.dragging = false
                petWindow.safeSetState("idle")
            }

            onClicked: {
                if (!petWindow.petPressMoved) {
                    idleSleepTimer.restart()
                    chatOverlay.opened = !chatOverlay.opened
                    petWindow.safeSetState(chatOverlay.opened ? "happy" : "idle")
                    if (chatOverlay.opened)
                        happyDoneTimer.restart()
                }
            }

            Item {
                id: pet
                anchors.centerIn: parent
                width: petWindow.petSize
                height: petWindow.petSize
                property string stateName: "idle"
                readonly property int u: Math.max(6, Math.round(petWindow.petSize / 16))
                readonly property bool codexPet: petWindow.isCodexPetKind(petWindow.petKind)

                PetSprite {
                    anchors.fill: parent
                    visible: !pet.codexPet
                    size: petWindow.petSize
                    stateName: pet.stateName
                    petKind: petWindow.petKind
                    hovered: petMouse.containsMouse || petWindow.eating || petWindow.mood === "curious" || petWindow.mood === "excited"
                    lookX: petWindow.lookX
                    lookY: petWindow.lookY
                    mood: petWindow.mood
                    popScale: petWindow.petSwitchScale
                }

                Component {
                    id: codexPetComponent

                    CodexPetSprite {
                        size: petWindow.petSize
                        stateName: pet.stateName
                        petKind: petWindow.petKind
                        spritesheetSource: petWindow.codexSpritesheetSource(petWindow.petKind)
                        hovered: petMouse.containsMouse || petWindow.eating || petWindow.mood === "curious" || petWindow.mood === "excited"
                        load: true
                        popScale: petWindow.petSwitchScale
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: pet.codexPet
                    sourceComponent: pet.codexPet ? codexPetComponent : null
                }
            }
        }

        MouseArea {
            id: eggTray
            x: petWindow.eggX
            y: petWindow.eggY
            width: petWindow.eggSize
            height: petWindow.eggSize
            visible: petWindow.eggTrayMode
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onClicked: {
                if (petWindow.screenshotting)
                    return

                petWindow.eggTrayMode = false
                chatOverlay.opened = true
                idleSleepTimer.restart()
                petWindow.safeSetState("idle")
            }

            Item {
                anchors.fill: parent
                scale: eggTray.containsMouse ? 1.08 : 1.0

                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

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
        }

        ChatOverlay {
            id: chatOverlay
            petX: petWindow.petX
            petY: petWindow.petY
            petSize: petWindow.petSize
            petKind: petWindow.petKind
            petKinds: petRegistry.petKinds
            petIcons: petRegistry.petIcons
            petLabels: petRegistry.petLabels
            petPreviewSources: petRegistry.petPreviewSources
            petInstallBusy: petRegistry.installBusy
            petInstallStatus: petRegistry.installStatus
            onSwitchPetRequested: kind => petWindow.switchPetKind(kind)
            onInstallCodexPetRequested: input => petRegistry.installCodexPet(input)
            onScreenshotRequested: petWindow.requestScreenshot()
            onAskingChanged: asking => {
                idleSleepTimer.restart()
                petWindow.safeSetState(asking ? "thinking" : "idle")
            }
        }
    }

    Timer {
        id: eatDoneTimer
        interval: 900
        repeat: false
        onTriggered: {
            petWindow.eating = false
            petWindow.safeSetState("happy")
            happyDoneTimer.restart()
        }
    }

    Timer {
        id: happyDoneTimer
        interval: 650
        repeat: false
        onTriggered: {
            if (!petWindow.eating && !petWindow.chasingFile && pet.stateName === "happy")
                petWindow.safeSetState("idle")
        }
    }

    Timer {
        id: idleSleepTimer
        interval: 300000
        repeat: false
        onTriggered: {
            if (!chatOverlay.opened && !petWindow.dragging && !petWindow.chasingFile && !petWindow.eating && pet.stateName === "idle")
                petWindow.safeSetState("sleeping")
        }
    }

    Timer {
        id: wanderTimer
        interval: petWindow.nextWanderInterval()
        running: !petWindow.dragging
        repeat: true
        onTriggered: {
            wanderTimer.interval = petWindow.nextWanderInterval()

            if (chatOverlay.opened || petWindow.chasingFile || petWindow.mood !== "calm" || pet.stateName === "thinking" || pet.stateName === "eating")
                return

            if (pet.stateName === "sleeping" && Math.random() < 0.65)
                return

            petWindow.safeSetState("walking")
            const margin = petWindow.petSize * 1.1
            var dx = Math.round((Math.random() - 0.5) * 360)
            var dy = Math.round((Math.random() - 0.5) * 200)
            var targetX = petWindow.petX + dx
            var targetY = petWindow.petY + dy

            if (targetX < margin || targetX > petWindow.width - petWindow.petSize - margin)
                targetX = petWindow.width / 2 + (Math.random() - 0.5) * petWindow.width * 0.45
            if (targetY < margin || targetY > petWindow.height - petWindow.petSize - margin)
                targetY = petWindow.height / 2 + (Math.random() - 0.5) * petWindow.height * 0.45

            if (petWindow.petX < petWindow.petSize * 0.45) targetX = petWindow.petX + petWindow.petSize * 1.1
            if (petWindow.petX > petWindow.width - petWindow.petSize * 1.45) targetX = petWindow.petX - petWindow.petSize * 1.1
            if (petWindow.petY < petWindow.petSize * 0.45) targetY = petWindow.petY + petWindow.petSize * 0.8
            if (petWindow.petY > petWindow.height - petWindow.petSize * 1.45) targetY = petWindow.petY - petWindow.petSize * 0.8

            moveAnimation.targetX = petWindow.clampPetX(targetX)
            moveAnimation.targetY = petWindow.clampPetY(targetY)
            moveAnimation.start()
        }
    }

    Timer {
        id: fidgetTimer
        interval: petWindow.nextFidgetInterval()
        running: true
        repeat: true
        onTriggered: {
            fidgetTimer.interval = petWindow.nextFidgetInterval()
            if (petWindow.canAutoMove() && pet.stateName === "idle" && Math.random() < 0.7) {
                petWindow.safeSetState("happy")
                happyDoneTimer.restart()
            }
        }
    }

    Timer {
        id: screenshotStartTimer
        interval: 240
        repeat: false
        onTriggered: petWindow.screenshotSelectorActive = true
    }

    Timer {
        id: screenshotCaptureTimer
        interval: 320
        repeat: false
        onTriggered: {
            petWindow.screenshotProcessTimedOut = false
            screenshotTimeoutTimer.restart()
            screenshotProcess.exec(["bash", petWindow.screenshotScriptPath, petWindow.screenshotPath])
        }
    }

    Timer {
        id: screenshotTimeoutTimer
        interval: config.screenshotTimeoutMs
        repeat: false
        onTriggered: {
            if (!petWindow.screenshotCaptureActive)
                return

            petWindow.screenshotProcessTimedOut = true
            if (screenshotProcess.running)
                screenshotProcess.signal(15)
            screenshotKillTimer.restart()
            petWindow.failScreenshot("截图超时。")
        }
    }

    Timer {
        id: screenshotKillTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (screenshotProcess.running)
                screenshotProcess.signal(9)
        }
    }

    ParallelAnimation {
        id: moveAnimation
        property real targetX: petWindow.petX
        property real targetY: petWindow.petY

        NumberAnimation {
            target: petWindow
            property: "petX"
            to: moveAnimation.targetX
            duration: 950
            easing.type: Easing.InOutCubic
        }

        NumberAnimation {
            target: petWindow
            property: "petY"
            to: moveAnimation.targetY
            duration: 950
            easing.type: Easing.InOutCubic
        }

        onFinished: {
            if (pet.stateName === "walking")
                petWindow.safeSetState("idle")
        }
    }

    Process {
        id: screenshotProcess
        environment: ({
            "CUT_PET_SCREENSHOT_REGION": petWindow.screenshotRegion
        })
        stdout: StdioCollector {
            id: screenshotOutput
            waitForEnd: true
        }
        stderr: StdioCollector {
            id: screenshotError
            waitForEnd: true
        }
        onExited: (exitCode, exitStatus) => {
            screenshotTimeoutTimer.stop()
            screenshotKillTimer.stop()
            if (petWindow.screenshotProcessTimedOut) {
                petWindow.screenshotProcessTimedOut = false
                return
            }

            petWindow.screenshotting = false
            petWindow.screenshotSelectorActive = false
            petWindow.screenshotCaptureActive = false
            petWindow.screenshotRegion = ""
            petWindow.eggTrayMode = false
            if (exitCode === 0) {
                const output = screenshotOutput.text.trim()
                const capturedPath = output.length > 0 ? output.split("\n").pop() : petWindow.screenshotPath
                const sentToAi = chatOverlay.askScreenshotPath(capturedPath)
                if (!sentToAi)
                    chatOverlay.addFilePaths([capturedPath])
                petWindow.eating = !sentToAi
                petWindow.safeSetState(sentToAi ? "thinking" : "eating")
                foodFly.x = petWindow.petX + petWindow.petSize * 0.8
                foodFly.y = petWindow.petY - 8
                foodFly.opacity = 1
                foodFlyAnim.restart()
                if (!sentToAi)
                    eatDoneTimer.restart()
            } else {
                const detail = screenshotError.text.trim()
                petWindow.failScreenshot(detail.length > 0 ? detail : ("退出码 " + exitCode))
            }
        }
    }

    ParallelAnimation {
        id: chaseAnimation
        property real targetX: petWindow.petX
        property real targetY: petWindow.petY

        NumberAnimation {
            target: petWindow
            property: "petX"
            to: chaseAnimation.targetX
            duration: 260
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: petWindow
            property: "petY"
            to: chaseAnimation.targetY
            duration: 260
            easing.type: Easing.OutCubic
        }

        onFinished: {
            if (petWindow.chasingFile)
                petWindow.safeSetState("eating")
        }
    }
}
