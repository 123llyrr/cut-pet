import QtQuick
import Quickshell.Io

Item {
    id: root

    Config {
        id: config
    }

    property var installedCodexPets: []
    property string installStatus: ""
    readonly property bool installBusy: installProcess.running
    readonly property string manifestPath: config.configDir + "/codex-pets.json"
    readonly property string installedAssetDir: config.configDir + "/codex-pets"

    readonly property var builtInPets: [
        { id: "bunny", label: "兔兔", icon: "🐰", renderer: "qml" },
        { id: "cat", label: "猫猫", icon: "🐱", renderer: "qml" },
        { id: "chick", label: "小鸡", icon: "🐤", renderer: "qml" },
        { id: "ghost", label: "幽灵", icon: "👻", renderer: "qml" },
        { id: "dog", label: "狗狗", icon: "🐶", renderer: "qml" },
        { id: "fox", label: "狐狸", icon: "🦊", renderer: "qml" },
        { id: "frog", label: "青蛙", icon: "🐸", renderer: "qml" },
        { id: "panda", label: "熊猫", icon: "🐼", renderer: "qml" },
        { id: "robot", label: "机器人", icon: "🤖", renderer: "qml" },
        { id: "slime", label: "史莱姆", icon: "💧", renderer: "qml" },
        { id: "crab", label: "螃蟹", icon: "🦀", renderer: "qml" },
        { id: "demon", label: "小恶魔", icon: "😈", renderer: "qml" }
    ]

    readonly property var bundledCodexPets: [
        bundledCodexPet("orapebble", "OraPebble", "🪨"),
        bundledCodexPet("jige-kunkun", "鸡哥坤坤", "🏀"),
        bundledCodexPet("hornet", "Hornet", "🐝"),
        bundledCodexPet("shiliu", "Shiliu", "🐉")
    ]

    readonly property var pets: builtInPets.concat(bundledCodexPets).concat(installedCodexPets)
    readonly property var petKinds: pets.map(pet => pet.id)
    readonly property var petIcons: mapBy("icon")
    readonly property var petLabels: mapBy("label")
    readonly property var petPreviewSources: mapBy("previewSource")

    signal installFinished(bool ok, string id, string message)

    FileView {
        id: manifestFile
        path: root.manifestPath
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Process {
        id: installProcess
        stdout: StdioCollector { id: installStdout; waitForEnd: true }
        stderr: StdioCollector { id: installStderr; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            let id = ""
            let message = ""
            if (exitCode === 0) {
                try {
                    const result = JSON.parse(installStdout.text.trim())
                    id = String(result.id || "")
                    message = String(result.displayName || id || "Codex Pet") + " 已添加。"
                } catch (e) {
                    message = "Codex Pet 已添加。"
                }
                root.loadInstalledPets()
                root.installStatus = message
                root.installFinished(true, id, message)
            } else {
                message = installErrorText(exitCode)
                root.installStatus = message
                root.installFinished(false, "", message)
            }
        }
    }

    Component.onCompleted: loadInstalledPets()

    function bundledCodexPet(id, label, icon) {
        return {
            id: id,
            label: label,
            icon: icon,
            renderer: "codex",
            bundled: true,
            previewSource: Qt.resolvedUrl("../assets/codex/" + id + "/poster.webp"),
            spritesheetSource: Qt.resolvedUrl("../assets/codex/" + id + "/spritesheet.webp")
        }
    }

    function mapBy(field) {
        const map = ({})
        for (let i = 0; i < pets.length; i++) {
            const value = pets[i][field]
            if (value !== undefined && value !== null && String(value).length > 0)
                map[pets[i].id] = value
        }
        return map
    }

    function petFor(kind) {
        const id = String(kind || "")
        for (let i = 0; i < pets.length; i++)
            if (pets[i].id === id) return pets[i]
        return null
    }

    function hasPet(kind) {
        return petFor(kind) !== null
    }

    function isCodexPetKind(kind) {
        const pet = petFor(kind)
        return pet !== null && pet.renderer === "codex"
    }

    function spritesheetSource(kind) {
        const pet = petFor(kind)
        return pet && pet.spritesheetSource ? pet.spritesheetSource : ""
    }

    function iconForKind(kind) {
        const pet = petFor(kind)
        return pet && pet.icon ? pet.icon : "🐰"
    }

    function localFileUrl(path) {
        const value = String(path || "")
        if (value.startsWith("file://") || value.startsWith("qrc:")) return value
        return "file://" + value
    }

    function normalizeInstalledPet(pet) {
        const id = String(pet.id || "").trim()
        if (id.length === 0 || hasBundledPet(id)) return null
        return {
            id: id,
            label: String(pet.displayName || pet.label || id),
            icon: String(pet.icon || iconForKindByKind(pet.kind || "")),
            renderer: "codex",
            bundled: false,
            previewSource: localFileUrl(pet.posterPath || (installedAssetDir + "/" + id + "/poster.webp")),
            spritesheetSource: localFileUrl(pet.spritesheetPath || (installedAssetDir + "/" + id + "/spritesheet.webp"))
        }
    }

    function iconForKindByKind(kind) {
        const value = String(kind || "")
        if (value === "creature") return "🐾"
        if (value === "person") return "⭐"
        return "✨"
    }

    function hasBundledPet(id) {
        for (let i = 0; i < builtInPets.length; i++)
            if (builtInPets[i].id === id) return true
        for (let i = 0; i < bundledCodexPets.length; i++)
            if (bundledCodexPets[i].id === id) return true
        return false
    }

    function loadInstalledPets() {
        let raw = ""
        try { raw = manifestFile.text() } catch (e) { installedCodexPets = []; return }
        if (!raw || raw.trim().length === 0) { installedCodexPets = []; return }
        try {
            const manifest = JSON.parse(raw)
            const list = manifest.pets && manifest.pets.length !== undefined ? manifest.pets : []
            const normalized = []
            for (let i = 0; i < list.length; i++) {
                const pet = normalizeInstalledPet(list[i])
                if (pet !== null) normalized.push(pet)
            }
            installedCodexPets = normalized
        } catch (e) {
            installedCodexPets = []
            installStatus = "Codex 宠物清单损坏，已忽略。"
        }
    }

    function installCodexPet(input) {
        const value = String(input || "").trim()
        if (value.length === 0 || installProcess.running) return false
        installStatus = "正在添加 Codex Pet..."
        installProcess.exec(["python3", config.codexInstallScriptPath, value, config.configDir])
        return true
    }

    function installErrorText(exitCode) {
        const stderr = installStderr.text.trim()
        if (stderr.length > 0) return stderr
        return "Codex Pet 添加失败，退出码 " + exitCode
    }
}
