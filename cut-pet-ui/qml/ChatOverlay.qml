import QtQuick
import QtQuick.Controls
import Quickshell.Io

Item {
    id: root

    Config {
        id: config
    }

    BackendRegistry {
        id: backendRegistry
        profiles: root.backendProfiles
        activeBackendId: root.activeBackendId
    }

    // ─── Window geometry ───────────────────────────────────────────────────
    property bool opened: false
    property real petX: 0
    property real petY: 0
    property real petSize: 128
    property real chatWidth: 420
    property real chatHeight: 360
    property real chatX: Math.max(16, Math.min(parent ? parent.width - chatWidth - 16 : 1920, petX + petSize + 12))
    property real chatY: Math.max(32, Math.min(parent ? parent.height - chatHeight - 32 : 1080, petY - 24))
    readonly property int chatMinWidth: 300
    readonly property int chatMinHeight: 280
    readonly property int chatMaxWidth: 1040
    readonly property int chatMaxHeight: 860

    // ─── Chat state ────────────────────────────────────────────────────────
    property string inputText: ""
    property string welcomeText: "你好，我是 cut-pet。\n\n拖文件到宠物身上，它会吃掉文件并把路径带给当前 AI 后端。输入消息后会用打字机效果逐字显示。"
    property string answerText: welcomeText
    property string rawAnswerText: ""
    property string visibleAnswerText: answerText
    property string statusText: ""
    property int stdoutConsumed: 0
    property string streamBuffer: ""
    property string currentUserPrompt: ""
    property bool pendingAssistantCommit: false
    property int replyAnimationFrame: 0
    property int messagesRevision: 0
    property var renderedHistoryCache: ({ revision: -1, fontSize: -1, html: "" })
    property var inputHistory: []
    property int inputHistoryIndex: -1
    property string inputHistoryDraft: ""
    property bool applyingInputHistory: false
    property int currentRequestTokens: 0
    property int turnInputTokens: 0
    property int turnOutputTokens: 0
    property bool tokenUsageActual: false
    property string detectedCodexModel: ""
    property string detectedCodexModelLabel: ""
    property string detectedCodexReasoning: ""
    property int detectedCodexContextTokens: 0
    property string detectedOpenCodeModel: ""
    property string detectedOpenCodeModelLabel: ""
    property int detectedOpenCodeContextTokens: 0
    property string detectedSuperClaudeModelLabel: ""
    property string memoryPath: config.memoryPath
    property string corruptMemoryPath: memoryPath + ".corrupt"
    property string settingsPath: config.configDir + "/ui-settings.json"
    property int maxMemoryMessages: 80
    readonly property int maxRenderedMessages: 60
    readonly property int maxInputHistory: 100
    property bool memoryLoaded: false
    property bool busy: false
    property var pendingFiles: []
    property var messages: []
    property var sessions: []
    property string activeSessionId: ""
    readonly property var visibleSessions: sessionsForBackend(activeBackendId)
    readonly property var backendLabels: backendLabelMap()
    property bool sessionPanelOpen: false
    property int maxSessions: 20
    property string petKind: "bunny"

    // ─── UI panels ─────────────────────────────────────────────────────────
    property bool settingsOpen: false
    property bool petPickerOpen: false
    property bool resizing: false
    property bool movingChat: false
    property real dragStartX: 0
    property real dragStartY: 0
    property real dragStartChatX: 0
    property real dragStartChatY: 0
    property real resizeStartX: 0
    property real resizeStartY: 0
    property real resizeStartW: 0
    property real resizeStartH: 0

    // ─── Settings ──────────────────────────────────────────────────────────
    property string cfgAiBinary: config.aiBinary
    property string cfgPermissionMode: config.aiPermissionMode
    property string cfgWorkingDirectory: config.aiWorkingDirectory
    property string cfgBackendArgs: ""
    property string settingsStatusText: ""
    property int cfgMaxMemory: maxMemoryMessages
    property int cfgFontSize: 13
    property var backendProfiles: backendRegistry.defaultProfiles()
    property string activeBackendId: backendRegistry.defaultBackendId
    property string activeThemeId: "velvet-noir"
    readonly property var themeOrder: ["velvet-noir", "aurora-glass", "obsidian-gold", "porcelain-mist", "graphite-blue"]
    readonly property var activeTheme: themePreset(activeThemeId)
    property var petKinds: []
    property var petIcons: ({})
    property var petLabels: ({})
    property var petPreviewSources: ({})
    property bool petInstallBusy: false
    property string petInstallStatus: ""

    // ─── Dimensions ────────────────────────────────────────────────────────
    readonly property int titleBarHeight: 42
    readonly property int inputMinHeight: 48
    readonly property int inputMaxHeight: 120
    readonly property int usageBarHeight: 34
    readonly property int resizeHandle: 18
    readonly property int settingsPanelWidth: 260
    readonly property int petPickerGridW: 260
    readonly property int petPickerRowH: 56
    readonly property color buttonIdleColor: activeTheme.buttonIdle
    readonly property color buttonHoverColor: activeTheme.buttonHover
    readonly property color buttonIdleBorder: activeTheme.buttonBorder
    readonly property color buttonHoverBorder: activeTheme.buttonHoverBorder
    readonly property color buttonIconColor: activeTheme.buttonIcon
    // ─── Signals ───────────────────────────────────────────────────────────
    signal askingChanged(bool asking)
    signal switchPetRequested(string kind)
    signal installCodexPetRequested(string input)
    signal screenshotRequested()

    // ─── Position (used by PetWindow for mask) ─────────────────────────────
    x: chatX
    y: chatY
    width: chatWidth
    height: chatHeight
    visible: opacity > 0
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.96

    onOpenedChanged: {
        if (!opened) {
            sessionPanelOpen = false
            settingsOpen = false
            petPickerOpen = false
        }
    }

    onMessagesChanged: messagesRevision += 1
    onActiveThemeIdChanged: renderedHistoryCache = ({ revision: -1, fontSize: -1, html: "" })

    // ─── FileView for persistence ─────────────────────────────────────────
    FileView { id: memoryFile; path: root.memoryPath; blockLoading: true; atomicWrites: true; printErrors: false }
    FileView { id: corruptMemoryFile; path: root.corruptMemoryPath; blockLoading: true; atomicWrites: true; printErrors: false }
    FileView { id: settingsFile; path: root.settingsPath; blockLoading: true; atomicWrites: true; printErrors: false }
    FileView { id: codexConfigFile; path: config.codexConfigPath; blockLoading: true; printErrors: false }
    FileView { id: codexModelsCacheFile; path: config.codexModelsCachePath; blockLoading: true; printErrors: false }
    FileView { id: opencodeConfigFile; path: config.opencodeConfigPath; blockLoading: true; printErrors: false }

    Component.onCompleted: {
        backendProfiles = backendRegistry.normalizeProfiles([], config.aiBinary, config.aiPermissionMode)
        loadSettings()
        ensureActiveBackend()
        syncBackendFields()
        refreshModelDetections()
        refreshBackendModelInfo()
        loadMemory()
    }

    // ─── Persistence helpers ───────────────────────────────────────────────
    function nowIso() { return new Date().toISOString() }

    function mergeTheme(base, extra) {
        const result = ({})
        for (const key in base) result[key] = base[key]
        for (const overrideKey in extra) result[overrideKey] = extra[overrideKey]
        return result
    }

    function themePreset(id) {
        const base = ({
            label: "Velvet Noir", icon: "V",
            panel: "#f018141b", panelBorder: "#78ffffff", titleBar: "#241a22", divider: "#44ffffff",
            surface: "#2a2028", surfaceBorder: "#5cffffff", smallPanel: "#2b2230",
            text: "#fff6fb", bodyText: "#f9e7ef", muted: "#b99dab", subtle: "#ddc1cf",
            buttonIdle: "#3a2933", buttonHover: "#4a3642", buttonBorder: "#66ffffff", buttonHoverBorder: "#aaffffff", buttonIcon: "#fff0f6",
            accent: "#ff8bbb", accentSoft: "#ffdeeb", accentText: "#211017", danger: "#ff5555", dangerBorder: "#ffb0b0",
            inputBg: "#171217", inputBorder: "#55ffffff", inputFocus: "#aaff8bbb", selection: "#ff8bbb", selectionText: "#211017",
            sendBg: "#ff8bbb", sendText: "#211017", stopBg: "#ff6b6b",
            userBg: "#122a36", userBorder: "#3aa7d8", userLabel: "#8fd3ff", userShadow: "#193d4f",
            aiBg: "#2a1b2b", aiBorder: "#8a4b6c", aiLabel: "#ffc0d7", aiShadow: "#3f2335", liveBorder: "#ff8bbb",
            inlineCodeBg: "#3a2933", inlineCodeText: "#ffe1ec", boldText: "#ffffff", strikeText: "#a78d99", link: "#ffc0d7", italic: "#ffd3e5",
            quoteBg: "#2c2028", quoteBorder: "#ff8bbb", quoteText: "#ffd3e5", hr: "#4b3542", tableHeader: "#ff8bbb", tableBorder: "#4b3542", tableCellBorder: "#2c2028",
            codeShell: "#111820", codeBg: "#0d141b", codeText: "#d8f3ff", codeBorder: "#34546a", codeLang: "#8fd3ff", codeButtonBg: "#3a2933", codeButtonBorder: "#55ffffff", codeButtonText: "#ffd3e5",
            syntaxComment: "#6f8a9f", syntaxString: "#c3e88d", syntaxNumber: "#f78c6c", syntaxKeyword: "#c792ea", syntaxFunction: "#82aaff", syntaxConstant: "#ffcb6b", syntaxSymbol: "#89ddff",
            wave1: "#ff8bbb", wave2: "#ffc0d7", wave3: "#a9f3c6", wave4: "#8fd3ff", waveIdle: "#5c4652"
        })
        const key = String(id || "")
        if (key === "aurora-glass") return mergeTheme(base, ({
            label: "Aurora Glass", icon: "A",
            panel: "#ec071318", panelBorder: "#557df9ff", titleBar: "#0c1f27", divider: "#335fe7ff",
            surface: "#102b33", surfaceBorder: "#4461d8e8", smallPanel: "#122e38",
            text: "#f3fdff", bodyText: "#e4fbff", muted: "#a7ccd3", subtle: "#c9eef4",
            buttonIdle: "#16333d", buttonHover: "#1f4652", buttonBorder: "#5c8aa0aa", buttonHoverBorder: "#a5f3ff", buttonIcon: "#e8fbff",
            accent: "#7df9ff", accentSoft: "#ccfbff", accentText: "#061d22", danger: "#ff6b8a", dangerBorder: "#ffc0cc",
            inputBg: "#07161a", inputFocus: "#aa7df9ff", selection: "#7df9ff", selectionText: "#061d22",
            sendBg: "#7df9ff", sendText: "#061d22", stopBg: "#ff6b8a",
            userBg: "#092f38", userBorder: "#7df9ff", userLabel: "#b7fbff", userShadow: "#0b4b55",
            aiBg: "#15253f", aiBorder: "#9d8cff", aiLabel: "#d6ccff", aiShadow: "#253069", liveBorder: "#7df9ff",
            inlineCodeBg: "#16333d", inlineCodeText: "#c9fbff", link: "#7df9ff", italic: "#b7fbff",
            quoteBg: "#102b33", quoteBorder: "#7df9ff", quoteText: "#b7fbff", tableHeader: "#7df9ff",
            codeShell: "#07161a", codeBg: "#051115", codeBorder: "#2a6b7a", codeLang: "#7df9ff", codeButtonBg: "#16333d", codeButtonText: "#c9fbff",
            syntaxKeyword: "#c4a7ff", syntaxFunction: "#7df9ff", syntaxString: "#b6f5c8", syntaxNumber: "#ffb86b", syntaxSymbol: "#8be9fd"
        }))
        if (key === "obsidian-gold") return mergeTheme(base, ({
            label: "Obsidian Gold", icon: "G",
            panel: "#f00d0b07", panelBorder: "#55d7b46a", titleBar: "#1d1710", divider: "#44d7b46a",
            surface: "#211a12", surfaceBorder: "#55a77b34", smallPanel: "#2b2115",
            text: "#fff9e8", bodyText: "#f9ebcf", muted: "#c8ad74", subtle: "#edd08c",
            buttonIdle: "#342817", buttonHover: "#46361f", buttonBorder: "#77d7b46a", buttonHoverBorder: "#ffe19a", buttonIcon: "#fff4d8",
            accent: "#d7b46a", accentSoft: "#ffe7a8", accentText: "#160f06", danger: "#d75f45", dangerBorder: "#ffb19c",
            inputBg: "#120e09", inputFocus: "#aad7b46a", selection: "#d7b46a", selectionText: "#160f06",
            sendBg: "#d7b46a", sendText: "#160f06", stopBg: "#d75f45",
            userBg: "#10252a", userBorder: "#5fb7c6", userLabel: "#8fd8e5", userShadow: "#173f48",
            aiBg: "#2b2115", aiBorder: "#d7b46a", aiLabel: "#ffe1a2", aiShadow: "#4a3515", liveBorder: "#ffe19a",
            inlineCodeBg: "#342817", inlineCodeText: "#ffe7a8", boldText: "#fff8e5", strikeText: "#a38e67", link: "#ffe19a", italic: "#ffe7a8",
            quoteBg: "#2b2115", quoteBorder: "#d7b46a", quoteText: "#ffe7a8", tableHeader: "#d7b46a",
            codeShell: "#130f0a", codeBg: "#0c0906", codeText: "#f5e4c3", codeBorder: "#6f5525", codeLang: "#d7b46a", codeButtonBg: "#342817", codeButtonText: "#ffe7a8",
            syntaxKeyword: "#d7b46a", syntaxFunction: "#8fd8e5", syntaxString: "#b8d889", syntaxNumber: "#ff9f68", syntaxSymbol: "#ffe19a"
        }))
        if (key === "porcelain-mist") return mergeTheme(base, ({
            label: "Porcelain Mist", icon: "P",
            panel: "#fbf7f0f2", panelBorder: "#9f8f80", titleBar: "#e4d8ca", divider: "#b7a797",
            surface: "#fffaf2", surfaceBorder: "#b9a897", smallPanel: "#eadfd3",
            text: "#211b17", bodyText: "#2a231e", muted: "#5f554d", subtle: "#5a514a",
            buttonIdle: "#e8dfd4", buttonHover: "#d9cabc", buttonBorder: "#c4b4a6", buttonHoverBorder: "#8b6f5a", buttonIcon: "#2f2a26",
            accent: "#7c5f4e", accentSoft: "#d4b9a5", accentText: "#fffaf2", danger: "#b95050", dangerBorder: "#d89494",
            inputBg: "#fffaf2", inputBorder: "#c4b4a6", inputFocus: "#aa7c5f4e", selection: "#7c5f4e", selectionText: "#fffaf2",
            sendBg: "#7c5f4e", sendText: "#fffaf2", stopBg: "#b95050",
            userBg: "#dfeef0", userBorder: "#4d8a95", userLabel: "#246878", userShadow: "#b9d2d5",
            aiBg: "#efe3dc", aiBorder: "#9d7560", aiLabel: "#7c5f4e", aiShadow: "#d7c7bd", liveBorder: "#7c5f4e",
            inlineCodeBg: "#e8dfd4", inlineCodeText: "#5d4637", boldText: "#201b18", strikeText: "#8f8176", link: "#4d6f95", italic: "#6f5040",
            quoteBg: "#efe6dc", quoteBorder: "#7c5f4e", quoteText: "#5d4637", hr: "#cfc4b8", tableHeader: "#7c5f4e", tableBorder: "#cfc4b8", tableCellBorder: "#e3d7cc",
            codeShell: "#ece5dc", codeBg: "#fbf7f1", codeText: "#2f2a26", codeBorder: "#c4b4a6", codeLang: "#4d6f95", codeButtonBg: "#e8dfd4", codeButtonText: "#5d4637",
            syntaxComment: "#8f8176", syntaxString: "#537a4b", syntaxNumber: "#b35f3d", syntaxKeyword: "#7c5f9e", syntaxFunction: "#286f83", syntaxConstant: "#8a6a25", syntaxSymbol: "#5d4637",
            wave1: "#7c5f4e", wave2: "#4d8a95", wave3: "#d4b9a5", wave4: "#8a6a25", waveIdle: "#c4b4a6"
        }))
        if (key === "graphite-blue") return mergeTheme(base, ({
            label: "Graphite Blue", icon: "B",
            panel: "#f00b1019", panelBorder: "#526f8cff", titleBar: "#111927", divider: "#34445f",
            surface: "#151f2f", surfaceBorder: "#425a78", smallPanel: "#182337",
            text: "#f2f7ff", bodyText: "#e3efff", muted: "#b8c8dc", subtle: "#cedbf0",
            buttonIdle: "#202d42", buttonHover: "#2c3d57", buttonBorder: "#5a6f88", buttonHoverBorder: "#9bbcff", buttonIcon: "#eaf2ff",
            accent: "#8fb3ff", accentSoft: "#d7e3ff", accentText: "#08111f", danger: "#ff6f61", dangerBorder: "#ffb5ad",
            inputBg: "#0a101a", inputFocus: "#aa8fb3ff", selection: "#8fb3ff", selectionText: "#08111f",
            sendBg: "#8fb3ff", sendText: "#08111f", stopBg: "#ff6f61",
            userBg: "#0f2c3d", userBorder: "#69c6f2", userLabel: "#9bdcff", userShadow: "#163d53",
            aiBg: "#202033", aiBorder: "#a38bff", aiLabel: "#d6ccff", aiShadow: "#33304f", liveBorder: "#8fb3ff",
            inlineCodeBg: "#202d42", inlineCodeText: "#d7e3ff", link: "#9bbcff", italic: "#c8d8ff",
            quoteBg: "#182337", quoteBorder: "#8fb3ff", quoteText: "#c8d8ff", tableHeader: "#8fb3ff",
            codeShell: "#0a101a", codeBg: "#070c14", codeText: "#dbe7f8", codeBorder: "#334966", codeLang: "#9bbcff", codeButtonBg: "#202d42", codeButtonText: "#d7e3ff",
            syntaxKeyword: "#b8a8ff", syntaxFunction: "#8fb3ff", syntaxString: "#9ee6a8", syntaxNumber: "#ffb86c", syntaxSymbol: "#9bdcff"
        }))
        return base
    }

    function themeColor(name) {
        const value = activeTheme[name]
        return value === undefined ? "#ffffff" : String(value)
    }

    function themeIndex(id) {
        const key = String(id || "")
        for (let i = 0; i < themeOrder.length; i++)
            if (themeOrder[i] === key) return i
        return -1
    }

    function cycleTheme() {
        const index = themeIndex(activeThemeId)
        activeThemeId = themeOrder[(index + 1 + themeOrder.length) % themeOrder.length]
        settingsStatusText = "主题已切换为 " + activeTheme.label
        saveSettings()
    }

    function safeFileText(fileView) {
        try { return fileView.text() } catch (e) { return "" }
    }

    function tomlStringValue(text, key) {
        const pattern = new RegExp("^\\s*" + key + "\\s*=\\s*([\"'])([^\"']+)\\1", "m")
        const match = String(text || "").match(pattern)
        return match ? match[2].trim() : ""
    }

    function stripJsonComments(text) {
        const value = String(text || "")
        let out = ""
        let inString = false
        let quote = ""
        let escaped = false
        for (let i = 0; i < value.length; i++) {
            const ch = value[i]
            const next = i + 1 < value.length ? value[i + 1] : ""
            if (inString) {
                out += ch
                if (escaped) escaped = false
                else if (ch === "\\") escaped = true
                else if (ch === quote) inString = false
                continue
            }
            if (ch === '"' || ch === "'") { inString = true; quote = ch; out += ch; continue }
            if (ch === "/" && next === "/") {
                while (i < value.length && value[i] !== "\n") i += 1
                out += "\n"
                continue
            }
            if (ch === "/" && next === "*") {
                i += 2
                while (i < value.length && !(value[i] === "*" && i + 1 < value.length && value[i + 1] === "/")) i += 1
                i += 1
                continue
            }
            out += ch
        }
        return out.replace(/,\s*([}\]])/g, "$1")
    }

    function titleCaseWord(word) {
        const value = String(word || "")
        if (value.length === 0) return ""
        if (/^gpt$/i.test(value)) return "GPT"
        if (/^api$/i.test(value)) return "API"
        if (/^ai$/i.test(value)) return "AI"
        if (/^v\d+$/i.test(value)) return value.toUpperCase()
        return value[0].toUpperCase() + value.slice(1)
    }

    function humanModelName(model) {
        let value = String(model || "").trim()
        if (value.length === 0) return ""
        value = value.replace(/^openai\//i, "")
        value = value.replace(/^anthropic\//i, "")
        value = value.replace(/^google\//i, "")
        if (/^gpt-/i.test(value)) return "GPT-" + value.slice(4).toUpperCase()
        if (/^o\d/i.test(value)) return value.toUpperCase()
        const words = value.replace(/[_.]/g, "-").split("-").filter(part => part.length > 0)
        if (words.length >= 4 && words[0] === "claude" && /^\d+$/.test(words[words.length - 2]) && /^\d+$/.test(words[words.length - 1])) {
            const head = words.slice(0, words.length - 2).map(titleCaseWord).join(" ")
            return head + " " + words[words.length - 2] + "." + words[words.length - 1]
        }
        return words.map(titleCaseWord).join(" ")
    }

    function providerName(provider) {
        const value = String(provider || "").trim()
        if (value.length === 0) return ""
        if (/^openai$/i.test(value)) return "OpenAI"
        if (/^anthropic$/i.test(value)) return "Anthropic"
        if (/^google$/i.test(value)) return "Google"
        return titleCaseWord(value)
    }

    function modelLabelFromSlug(value) {
        const raw = String(value || "").trim()
        if (raw.length === 0) return ""
        const parts = raw.split("/")
        const model = parts.length > 1 ? parts[parts.length - 1] : raw
        const provider = parts.length > 1 ? providerName(parts[0]) : ""
        const label = humanModelName(model)
        return provider.length > 0 ? label + " · " + provider : label
    }

    function parseOpenCodeModel(raw) {
        const text = stripJsonComments(raw)
        try {
            const data = JSON.parse(text)
            if (typeof data.model === "string") return data.model.trim()
            if (data.provider && data.model) return String(data.provider).trim() + "/" + String(data.model).trim()
        } catch (e) {}
        const match = text.match(/"model"\s*:\s*"([^"]+)"/)
        return match ? match[1].trim() : ""
    }

    function contextTokensFromCodexCache(slug) {
        const key = String(slug || "").split("/").pop()
        if (key.length === 0) return 0
        const raw = safeFileText(codexModelsCacheFile)
        if (raw.trim().length === 0) return 0
        try {
            const cache = JSON.parse(raw)
            const models = cache.models && cache.models.length !== undefined ? cache.models : []
            for (let i = 0; i < models.length; i++) {
                const model = models[i]
                if (model && model.slug === key) {
                    const context = Number(model.context_window || model.max_context_window || 0)
                    const percent = Number(model.effective_context_window_percent || 100)
                    if (isFinite(context) && context > 0)
                        return Math.round(context * (isFinite(percent) && percent > 0 ? percent : 100) / 100)
                }
            }
        } catch (e) {}
        return 0
    }

    function refreshModelDetections() {
        const codexConfig = safeFileText(codexConfigFile)
        detectedCodexModel = tomlStringValue(codexConfig, "model")
        detectedCodexReasoning = tomlStringValue(codexConfig, "model_reasoning_effort")
        detectedCodexModelLabel = modelLabelFromSlug(detectedCodexModel)
        detectedCodexContextTokens = 0
        const codexCache = safeFileText(codexModelsCacheFile)
        if (detectedCodexModel.length > 0 && codexCache.trim().length > 0) {
            try {
                const cache = JSON.parse(codexCache)
                const models = cache.models && cache.models.length !== undefined ? cache.models : []
                for (let i = 0; i < models.length; i++) {
                    const model = models[i]
                    if (model && model.slug === detectedCodexModel) {
                        if (model.display_name) detectedCodexModelLabel = String(model.display_name)
                        const context = Number(model.context_window || model.max_context_window || 0)
                        const percent = Number(model.effective_context_window_percent || 100)
                        if (isFinite(context) && context > 0)
                            detectedCodexContextTokens = Math.round(context * (isFinite(percent) && percent > 0 ? percent : 100) / 100)
                        break
                    }
                }
            } catch (e) {}
        }
        if (detectedCodexModelLabel.length > 0 && detectedCodexReasoning.length > 0)
            detectedCodexModelLabel += " · " + detectedCodexReasoning

        detectedOpenCodeModel = parseOpenCodeModel(safeFileText(opencodeConfigFile))
        detectedOpenCodeModelLabel = modelLabelFromSlug(detectedOpenCodeModel)
        detectedOpenCodeContextTokens = contextTokensFromCodexCache(detectedOpenCodeModel)
        detectedSuperClaudeModelLabel = modelLabelFromSlug(config.aiModelLabel)
    }

    function refreshBackendModelInfo() {
        const profile = activeBackendProfile()
        if (String(profile.type || "") !== "opencode")
            return
        modelInfoProcess.exec(["python3", config.backendStreamScriptPath, "info", "opencode", backendRegistry.workingDirectory()])
    }

    function ingestModelInfo(text) {
        const raw = String(text || "").trim()
        if (raw.length === 0) return
        try {
            const info = JSON.parse(raw)
            if (info.backend === "opencode" && info.model) {
                detectedOpenCodeModel = String(info.provider || "").length > 0 ? String(info.provider) + "/" + String(info.model) : String(info.model)
                detectedOpenCodeModelLabel = String(info.modelLabel || modelLabelFromSlug(detectedOpenCodeModel))
                detectedOpenCodeContextTokens = contextTokensFromCodexCache(info.model)
            }
        } catch (e) {}
    }

    function backendProfileIndex(id) {
        const key = String(id || "")
        for (let i = 0; i < backendProfiles.length; i++)
            if (backendProfiles[i].id === key) return i
        return -1
    }

    function defaultBackendProfileFor(id) {
        const key = String(id || "")
        const defaults = backendRegistry.defaultProfiles()
        for (let i = 0; i < defaults.length; i++) {
            if (defaults[i].id === key)
                return backendRegistry.normalizeProfile(null, defaults[i])
        }
        return null
    }

    function refreshAutomaticBackendProfiles() {
        const defaults = backendRegistry.defaultProfiles()
        const updated = backendProfiles.slice()
        for (let i = 0; i < defaults.length; i++) {
            const profile = backendRegistry.normalizeProfile(null, defaults[i])
            let index = -1
            for (let j = 0; j < updated.length; j++) {
                if (updated[j].id === profile.id) {
                    index = j
                    break
                }
            }
            if (index >= 0) {
                if (profile.id === "super-claude" && updated[index].permissionMode !== undefined)
                    profile.permissionMode = String(updated[index].permissionMode)
                updated[index] = profile
            }
            else updated.push(profile)
        }
        backendProfiles = updated
    }

    function applyAutomaticBackendProfile(id) {
        const profile = defaultBackendProfileFor(id)
        if (profile === null)
            return
        const updated = backendProfiles.slice()
        const index = backendProfileIndex(id)
        if (index >= 0) {
            if (profile.id === "super-claude" && updated[index].permissionMode !== undefined)
                profile.permissionMode = String(updated[index].permissionMode)
            updated[index] = profile
        }
        else updated.push(profile)
        backendProfiles = updated
    }

    function activeBackendProfile() {
        const index = backendProfileIndex(activeBackendId)
        if (index >= 0) return backendProfiles[index]
        return backendRegistry.activeProfile()
    }

    function ensureActiveBackend() {
        if (backendProfileIndex(activeBackendId) < 0)
            activeBackendId = backendRegistry.defaultBackendId
        if (backendProfileIndex(activeBackendId) < 0 && backendProfiles.length > 0)
            activeBackendId = backendProfiles[0].id
    }

    function backendLabel(id) {
        const index = backendProfileIndex(id)
        return index >= 0 ? backendProfiles[index].label : backendRegistry.labelFor(id)
    }

    function backendLabelMap() {
        const labels = ({})
        for (let i = 0; i < backendProfiles.length; i++)
            labels[backendProfiles[i].id] = backendProfiles[i].label
        return labels
    }

    function syncBackendFields() {
        const profile = activeBackendProfile()
        cfgAiBinary = String(profile.binary || "")
        cfgPermissionMode = String(profile.permissionMode || "")
        cfgWorkingDirectory = String(profile.workingDirectory || "")
        cfgBackendArgs = String(profile.argsTemplate || "")
    }

    function setActiveBackendField(field, value) {
        const index = backendProfileIndex(activeBackendId)
        if (index < 0) return
        const updated = backendProfiles.slice()
        const profile = ({})
        for (const key in updated[index]) profile[key] = updated[index][key]
        profile[field] = String(value || "")
        updated[index] = profile
        backendProfiles = updated
        syncBackendFields()
    }

    function switchBackend(id) {
        const next = String(id || "").trim()
        if (busy || next.length === 0 || backendProfileIndex(next) < 0 || next === activeBackendId)
            return
        activeBackendId = next
        applyAutomaticBackendProfile(next)
        syncBackendFields()
        refreshModelDetections()
        refreshBackendModelInfo()
        ensureActiveSession()
        applySessionToView()
        sessionPanelOpen = false
        settingsStatusText = "已切换到 " + backendLabel(next) + "，后端命令已自动配置。"
        saveMemory()
    }

    function sessionBackendId(session) {
        return String(session && session.backendId ? session.backendId : backendRegistry.defaultBackendId)
    }

    function sessionsForBackend(backendId) {
        const key = String(backendId || activeBackendId || backendRegistry.defaultBackendId)
        const list = []
        for (let i = 0; i < sessions.length; i++) {
            if (sessionBackendId(sessions[i]) === key)
                list.push(sessions[i])
        }
        return list
    }

    function makeSessionId() { return "s" + Date.now() + "-" + Math.round(Math.random() * 100000) }

    function compactTitle(text) {
        const value = String(text || "").replace(/\s+/g, " ").trim()
        if (value.length === 0) return "新会话"
        return value.length > 18 ? value.slice(0, 18) + "..." : value
    }

    function titleFromMessages(list) {
        if (!list || list.length === undefined) return "新会话"
        for (let i = 0; i < list.length; i++) {
            const message = list[i]
            if (message.role === "user" && message.content) return compactTitle(message.content)
        }
        return "新会话"
    }

    function normalizeMessages(list) {
        if (!list || list.length === undefined) return []
        const normalized = []
        for (let i = 0; i < list.length; i++) {
            const message = list[i]
            const content = String(message.content || "").trim()
            if (content.length > 0)
                normalized.push({ role: message.role === "assistant" ? "assistant" : "user", content: content, at: message.at || nowIso() })
        }
        return normalized.slice(-maxMemoryMessages)
    }

    function createSession(title, list, backendId) {
        const normalized = normalizeMessages(list)
        const stamp = normalized.length > 0 ? (normalized[normalized.length - 1].at || nowIso()) : nowIso()
        const ownerBackendId = String(backendId || activeBackendId || backendRegistry.defaultBackendId)
        const backendIndex = backendProfileIndex(ownerBackendId)
        const backend = backendIndex >= 0 ? backendProfiles[backendIndex] : activeBackendProfile()
        return {
            id: makeSessionId(),
            title: title && title.length > 0 ? compactTitle(title) : titleFromMessages(normalized),
            updatedAt: stamp,
            backendId: ownerBackendId,
            backendType: String(backend.type || "generic-cli"),
            backendLabel: String(backend.label || backendRegistry.typeLabel(backend.type)),
            nativeSessionId: "",
            messages: normalized
        }
    }

    function activeSessionIndex() {
        for (let i = 0; i < sessions.length; i++)
            if (sessions[i].id === activeSessionId && sessionBackendId(sessions[i]) === activeBackendId) return i
        return -1
    }

    function activeSessionTitle() {
        const index = activeSessionIndex()
        const prefix = backendLabel(activeBackendId)
        return prefix + " · " + (index >= 0 ? sessions[index].title : "新会话")
    }

    function sessionTime(session) {
        if (!session || !session.updatedAt) return ""
        return String(session.updatedAt).slice(5, 16).replace("T", " ")
    }

    function messageTime(at) {
        if (!at) return ""
        const d = new Date(at)
        const h = d.getHours(), m = d.getMinutes()
        return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0")
    }

    function activeModelLabel() {
        const profile = activeBackendProfile()
        const type = String(profile.type || "")
        if (type === "codex" && detectedCodexModelLabel.length > 0)
            return detectedCodexModelLabel
        if (type === "opencode" && detectedOpenCodeModelLabel.length > 0)
            return detectedOpenCodeModelLabel
        if (type === "super-claude" && detectedSuperClaudeModelLabel.length > 0)
            return detectedSuperClaudeModelLabel
        const model = String(profile.modelLabel || "").trim()
        return model.length > 0 ? model : backendLabel(activeBackendId)
    }

    function contextWindowTokens() {
        const profile = activeBackendProfile()
        if (String(profile.type || "") === "codex" && detectedCodexContextTokens > 0)
            return detectedCodexContextTokens
        if (String(profile.type || "") === "opencode" && detectedOpenCodeContextTokens > 0)
            return detectedOpenCodeContextTokens
        const value = Number(profile.contextTokens || 0)
        return isFinite(value) && value > 0 ? value : 128000
    }

    function estimateTokens(text) {
        const value = String(text || "")
        let tokens = 0
        let asciiRun = 0
        function flushAscii() {
            if (asciiRun <= 0) return
            tokens += Math.max(1, Math.ceil(asciiRun / 4))
            asciiRun = 0
        }
        for (let i = 0; i < value.length; i++) {
            const code = value.charCodeAt(i)
            const ch = value[i]
            if (code <= 0x7f) {
                if (/\s/.test(ch)) flushAscii()
                else asciiRun += 1
            } else {
                flushAscii()
                tokens += 1
            }
        }
        flushAscii()
        return tokens
    }

    function pendingFilesText() {
        if (!pendingFiles || pendingFiles.length === 0) return ""
        return pendingFiles.join("\n")
    }

    function contextUsedTokens() {
        let total = estimateTokens(memoryContext())
        if (busy || currentUserPrompt.length > 0) {
            total += currentRequestTokens > 0 ? currentRequestTokens : estimateTokens(currentUserPrompt)
            total += estimateTokens(rawAnswerText)
        } else {
            total += estimateTokens(inputText) + estimateTokens(pendingFilesText())
        }
        return total
    }

    function contextUsageRatio() {
        return Math.max(0, Math.min(1, contextUsedTokens() / contextWindowTokens()))
    }

    function contextUsageColor() {
        const ratio = contextUsageRatio()
        if (ratio >= 0.9) return activeTheme.danger
        if (ratio >= 0.72) return activeTheme.syntaxNumber
        return activeTheme.accent
    }

    function formatTokens(value) {
        const number = Math.max(0, Math.round(Number(value || 0)))
        if (number >= 1000000) return (number / 1000000).toFixed(1) + "m"
        if (number >= 1000) return (number / 1000).toFixed(number >= 10000 ? 0 : 1) + "k"
        return String(number)
    }

    function turnOutputDisplayTokens() {
        if (busy || rawAnswerText.length > 0)
            return tokenUsageActual ? turnOutputTokens : estimateTokens(rawAnswerText)
        return turnOutputTokens
    }

    function turnInputDisplayTokens() {
        if (!busy && currentUserPrompt.length === 0 && (inputText.trim().length > 0 || pendingFiles.length > 0))
            return estimateTokens(inputText) + estimateTokens(pendingFilesText())
        return turnInputTokens
    }

    function turnTotalTokens() {
        return turnInputDisplayTokens() + turnOutputDisplayTokens()
    }

    function usageLabel() {
        return tokenUsageActual ? "实际" : "估算"
    }

    function numberFromFields(object, names) {
        if (!object) return -1
        for (let i = 0; i < names.length; i++) {
            const value = Number(object[names[i]])
            if (isFinite(value) && value >= 0)
                return value
        }
        return -1
    }

    function ingestUsage(usage) {
        if (!usage) return false
        const input = numberFromFields(usage, ["input_tokens", "inputTokens", "prompt_tokens", "promptTokens"])
        const output = numberFromFields(usage, ["output_tokens", "outputTokens", "completion_tokens", "completionTokens"])
        let changed = false
        if (input >= 0) { turnInputTokens = Math.round(input); changed = true }
        if (output >= 0) { turnOutputTokens = Math.round(output); changed = true }
        if (changed) tokenUsageActual = true
        return changed
    }

    function applySessionToView() {
        const index = activeSessionIndex()
        if (index < 0) {
            messages = []
            answerText = welcomeText
        } else {
            messages = normalizeMessages(sessions[index].messages)
            if (messages.length > 0) {
                const last = messages[messages.length - 1]
                answerText = last.role === "assistant" ? last.content : "已加载 " + messages.length + " 条对话记忆。"
            } else {
                answerText = welcomeText
            }
        }
        statusText = ""
        rawAnswerText = answerText
        visibleAnswerText = answerText
        refreshInputHistoryFromMessages()
        resetInputHistoryNavigation()
    }

    function ensureActiveSession() {
        ensureActiveBackend()
        if (activeSessionIndex() >= 0)
            return
        for (let i = 0; i < sessions.length; i++) {
            if (sessionBackendId(sessions[i]) === activeBackendId) {
                activeSessionId = sessions[i].id
                return
            }
        }
        const session = createSession("新会话", [], activeBackendId)
        sessions = [session].concat(sessions).slice(0, maxSessions)
        activeSessionId = session.id
    }

    function loadMemory() {
        let raw = ""
        try { raw = memoryFile.text() } catch (e) {
            const session = createSession("新会话", [], activeBackendId)
            sessions = [session]; activeSessionId = session.id; applySessionToView(); memoryLoaded = true; return
        }
        if (!raw || raw.trim().length === 0) {
            const session = createSession("新会话", [], activeBackendId)
            sessions = [session]; activeSessionId = session.id; applySessionToView(); memoryLoaded = true; saveMemory(); return
        }
        try {
            const state = JSON.parse(raw)
            const loadedSessions = []
            if (state.sessions && state.sessions.length !== undefined) {
                for (let i = 0; i < state.sessions.length && loadedSessions.length < maxSessions; i++) {
                    const session = state.sessions[i]
                    const restored = createSession(session.title || "", session.messages || [], session.backendId || backendRegistry.defaultBackendId)
                    restored.id = session.id || restored.id
                    restored.updatedAt = session.updatedAt || restored.updatedAt
                    restored.backendType = session.backendType || restored.backendType
                    restored.backendLabel = session.backendLabel || backendLabel(restored.backendId)
                    restored.nativeSessionId = session.nativeSessionId || ""
                    loadedSessions.push(restored)
                }
                sessions = loadedSessions
                activeSessionId = state.activeSessionId || ""
            } else if (state.messages && state.messages.length !== undefined) {
                sessions = [createSession("", state.messages, backendRegistry.defaultBackendId)]; activeSessionId = sessions[0].id
            }
            ensureActiveSession()
            applySessionToView()
        } catch (e) {
            console.warn("cut-pet: failed to parse conversation memory")
            const backupPath = backupCorruptMemory(raw)
            const session = createSession("新会话", [], activeBackendId)
            sessions = [session]; activeSessionId = session.id; applySessionToView()
            rawAnswerText = "会话记忆文件损坏" + (backupPath.length > 0 ? ("，已备份至：" + backupPath) : "。"); answerText = rawAnswerText; statusText = rawAnswerText; visibleAnswerText = rawAnswerText
        }
        memoryLoaded = true
        saveMemory()
    }

    function backupCorruptMemory(raw) {
        try {
            const stamp = new Date().toISOString().replace(/[:.]/g, "-")
            corruptMemoryPath = memoryPath + ".corrupt-" + stamp
            corruptMemoryFile.setText(raw)
            return corruptMemoryPath
        } catch (e) { return "" }
    }

    function saveMemory() {
        if (!memoryLoaded) return
        memoryFile.setText(JSON.stringify({
            version: 3, updatedAt: nowIso(), activeBackendId: activeBackendId, activeSessionId: activeSessionId,
            sessions: sessions.slice(0, maxSessions)
        }, null, 2))
    }

    function loadSettings() {
        let raw = ""
        try { raw = settingsFile.text() } catch (e) { return }
        if (!raw || raw.trim().length === 0) return
        try {
            const s = JSON.parse(raw)
            if (s.chatWidth !== undefined) chatWidth = boundedNumber(s.chatWidth, chatMinWidth, maxAllowedChatWidth(), chatWidth)
            if (s.chatHeight !== undefined) chatHeight = boundedNumber(s.chatHeight, chatMinHeight, maxAllowedChatHeight(), chatHeight)
            if (s.activeThemeId && themeIndex(s.activeThemeId) >= 0) activeThemeId = String(s.activeThemeId)
            if (s.chatX !== undefined || s.chatY !== undefined)
                setChatPosition(s.chatX !== undefined ? boundedNumber(s.chatX, -100000, 100000, chatX) : chatX,
                                s.chatY !== undefined ? boundedNumber(s.chatY, -100000, 100000, chatY) : chatY)
            backendProfiles = backendRegistry.normalizeProfiles(s.backendProfiles, s.cfgAiBinary || config.aiBinary, s.cfgPermissionMode !== undefined ? s.cfgPermissionMode : config.aiPermissionMode)
            refreshAutomaticBackendProfiles()
            if (s.activeBackendId && backendProfileIndex(s.activeBackendId) >= 0)
                activeBackendId = s.activeBackendId
            ensureActiveBackend()
            syncBackendFields()
            if (s.cfgMaxMemory !== undefined) maxMemoryMessages = Math.round(boundedNumber(s.cfgMaxMemory, 8, 200, maxMemoryMessages))
            cfgMaxMemory = maxMemoryMessages
            if (s.cfgFontSize !== undefined) cfgFontSize = Math.round(boundedNumber(s.cfgFontSize, 11, 18, cfgFontSize))
        } catch (e) { console.warn("cut-pet: failed to parse ui-settings") }
    }

    function saveSettings() {
        settingsFile.setText(JSON.stringify({
            chatWidth, chatHeight, chatX, chatY, cfgMaxMemory: maxMemoryMessages,
            cfgAiBinary, cfgFontSize, cfgPermissionMode, cfgWorkingDirectory, cfgBackendArgs,
            activeBackendId, activeThemeId, backendProfiles
        }, null, 2))
        settingsStatusText = "设置已保存。"
    }

    function boundedNumber(value, min, max, fallback) {
        const number = Number(value)
        if (!isFinite(number)) return fallback
        return Math.max(min, Math.min(max, number))
    }

    function availableWidth() {
        return parent ? parent.width : 1920
    }

    function availableHeight() {
        return parent ? parent.height : 1080
    }

    function maxAllowedChatWidth() {
        return Math.max(chatMinWidth, Math.min(chatMaxWidth, availableWidth() - 32))
    }

    function maxAllowedChatHeight() {
        return Math.max(chatMinHeight, Math.min(chatMaxHeight, availableHeight() - 32))
    }

    function clampChatX(value) {
        return Math.max(16, Math.min(Math.max(16, availableWidth() - chatWidth - 16), value))
    }

    function clampChatY(value) {
        return Math.max(16, Math.min(Math.max(16, availableHeight() - chatHeight - 16), value))
    }

    function setChatPosition(nextX, nextY) {
        chatX = clampChatX(nextX)
        chatY = clampChatY(nextY)
    }

    function titleDragPoint(mouse) {
        if (!parent)
            return Qt.point(mouse.x, mouse.y)
        return titleDragArea.mapToItem(parent, mouse.x, mouse.y)
    }

    function resetSettings() {
        chatWidth = 420
        chatHeight = 360
        backendProfiles = backendRegistry.normalizeProfiles([], config.aiBinary, config.aiPermissionMode)
        refreshAutomaticBackendProfiles()
        activeBackendId = backendRegistry.defaultBackendId
        activeThemeId = "velvet-noir"
        syncBackendFields()
        cfgMaxMemory = 80
        maxMemoryMessages = 80
        cfgFontSize = 13
        setChatPosition(petX + petSize + 12, petY - 24)
        settingsPanel.cfgAiBinary = cfgAiBinary
        settingsPanel.cfgPermissionMode = cfgPermissionMode
        settingsPanel.cfgWorkingDirectory = cfgWorkingDirectory
        settingsPanel.cfgBackendArgs = cfgBackendArgs
        settingsPanel.cfgMaxMemory = cfgMaxMemory
        settingsPanel.cfgFontSize = cfgFontSize
        saveSettings()
    }

    function togglePetPicker() {
        petPickerOpen = !petPickerOpen
        sessionPanelOpen = false
        settingsOpen = false
    }

    function requestPetSwitch(kind) {
        const nextKind = String(kind || "").trim()
        if (petKinds.indexOf(nextKind) < 0)
            return

        petPickerOpen = false
        switchPetRequested(nextKind)
    }

    function updateActiveSession() {
        let index = activeSessionIndex()
        if (index < 0) { ensureActiveSession(); index = activeSessionIndex() }
        if (index < 0) return
        const updated = sessions.slice()
        const session = updated[index]
        session.messages = messages.slice(-maxMemoryMessages)
        session.updatedAt = nowIso()
        session.backendId = activeBackendId
        session.backendType = activeBackendProfile().type
        session.backendLabel = activeBackendProfile().label
        if (session.messages.length === 0) session.title = "新会话"
        else if (session.title === "新会话") session.title = titleFromMessages(session.messages)
        updated.splice(index, 1)
        updated.unshift(session)
        sessions = updated.slice(0, maxSessions)
        activeSessionId = session.id
    }

    function rememberMessage(role, content) {
        const trimmed = String(content || "").trim()
        if (trimmed.length === 0) return
        messages = messages.concat([{ role: role, content: trimmed, at: nowIso() }]).slice(-maxMemoryMessages)
        updateActiveSession()
        saveMemory()
    }

    function clearMemory() {
        messages = []; currentUserPrompt = ""; updateActiveSession(); saveMemory()
        rawAnswerText = "当前会话已清空。"; answerText = rawAnswerText; statusText = ""; visibleAnswerText = rawAnswerText
    }

    function clearAllSessions() {
        sessions = []
        activeSessionId = ""
        pendingFiles = []
        currentUserPrompt = ""
        input.text = ""
        inputText = ""
        inputHistory = []
        resetInputHistoryNavigation()
        ensureActiveSession()
        applySessionToView()
        saveMemory()
    }

    function newSession() {
        if (busy) return
        const current = activeSessionIndex()
        if (current >= 0 && sessions[current].messages.length === 0) {
            sessionPanelOpen = false; applySessionToView(); return
        }
        const session = createSession("新会话", [], activeBackendId)
        sessions = [session].concat(sessions).slice(0, maxSessions)
        activeSessionId = session.id
        pendingFiles = []; currentUserPrompt = ""; input.text = ""; inputText = ""
        sessionPanelOpen = false; petPickerOpen = false; applySessionToView(); saveMemory()
    }

    function selectSession(id) {
        if (busy || id === activeSessionId) return
        for (let i = 0; i < sessions.length; i++) {
            if (sessions[i].id === id && sessionBackendId(sessions[i]) !== activeBackendId)
                return
        }
        activeSessionId = id; pendingFiles = []; currentUserPrompt = ""; input.text = ""; inputText = ""
        sessionPanelOpen = false; applySessionToView(); saveMemory()
    }

    function memoryContext() {
        if (messages.length === 0) return ""
        let context = "以下是 cut-pet 与用户最近的多轮对话记忆，请保持上下文连续，但不要逐字复述：\n"
        for (let i = 0; i < messages.length; i++) {
            const message = messages[i]
            context += (message.role === "assistant" ? "AI" : "用户") + ": " + message.content + "\n"
        }
        return context + "\n"
    }

    function normalizeFileUrl(url) {
        let value = String(url || "")
        if (!value.startsWith("file://")) return ""
        value = value.slice(7)
        try { value = decodeURIComponent(value) } catch (e) { return "" }
        return value.startsWith("/") ? value : ""
    }

    function addFilePaths(paths) {
        if (!paths || paths.length === 0) return
        const clean = []
        for (let i = 0; i < paths.length && clean.length < 20; i++) {
            const path = String(paths[i] || "").trim()
            if (path.length > 0 && path.length < 4096 && path.startsWith("/") && clean.indexOf(path) < 0)
                clean.push(path)
        }
        if (clean.length === 0) return
        pendingFiles = pendingFiles.concat(clean).slice(-20)
        opened = true
        rawAnswerText = ""; answerText = "已吃下文件：\n" + pendingFiles.map(path => "- " + path).join("\n") + "\n\n输入问题后，我会把这些路径交给 AI。"
        statusText = answerText; visibleAnswerText = answerText; input.forceActiveFocus()
    }

    function refreshInputHistoryFromMessages() {
        const history = []
        for (let i = 0; i < messages.length; i++) {
            const message = messages[i]
            if (message.role !== "user")
                continue
            const text = String(message.content || "").trim()
            if (text.length > 0)
                history.push(text)
        }
        inputHistory = history.slice(-maxInputHistory)
    }

    function recordInputHistory(text) {
        const value = String(text || "").trim()
        if (value.length === 0)
            return
        const history = []
        for (let i = 0; i < inputHistory.length; i++) {
            if (inputHistory[i] !== value)
                history.push(inputHistory[i])
        }
        history.push(value)
        inputHistory = history.slice(-maxInputHistory)
        resetInputHistoryNavigation()
    }

    function resetInputHistoryNavigation() {
        inputHistoryIndex = -1
        inputHistoryDraft = ""
    }

    function setInputFromHistory(value) {
        applyingInputHistory = true
        inputText = String(value || "")
        input.text = inputText
        input.cursorPosition = input.text.length
        input.forceActiveFocus()
        applyingInputHistory = false
    }

    function inputAtFirstLine() {
        return input.text.length === 0 || input.cursorPosition === 0 || input.cursorRectangle.y <= 1
    }

    function inputAtLastLine() {
        return input.text.length === 0 || input.cursorPosition === input.text.length || input.cursorRectangle.y + input.cursorRectangle.height >= input.paintedHeight - 1
    }

    function navigateInputHistory(direction) {
        if (inputHistory.length === 0)
            return false
        if (direction < 0) {
            if (inputHistoryIndex < 0) {
                inputHistoryDraft = input.text
                inputHistoryIndex = inputHistory.length - 1
            } else if (inputHistoryIndex > 0) {
                inputHistoryIndex -= 1
            }
            setInputFromHistory(inputHistory[inputHistoryIndex])
            return true
        }
        if (inputHistoryIndex < 0)
            return false
        if (inputHistoryIndex >= inputHistory.length - 1) {
            inputHistoryIndex = -1
            setInputFromHistory(inputHistoryDraft)
            inputHistoryDraft = ""
        } else {
            inputHistoryIndex += 1
            setInputFromHistory(inputHistory[inputHistoryIndex])
        }
        return true
    }

    function addFiles(urls) {
        const paths = []
        for (let i = 0; i < urls.length; i++) { const path = normalizeFileUrl(urls[i]); if (path.length > 0) paths.push(path) }
        addFilePaths(paths)
    }

    function fileDisplayText(text, files) {
        let display = String(text || "").trim()
        if (display.length === 0) display = "请读取并分析这张截图。"
        if (files && files.length > 0) {
            display += "\n\n文件路径：\n"
            for (let i = 0; i < files.length; i++) display += "- " + files[i] + "\n"
        }
        return display.trim()
    }

    function isImagePath(path) { return /\.(png|jpe?g|webp|gif|bmp)$/i.test(String(path || "")) }
    function parentDir(path) { const value = String(path || ""); const index = value.lastIndexOf("/"); return index <= 0 ? "" : value.slice(0, index) }
    function allowedDirsForFiles(paths) {
        const dirs = []
        for (let i = 0; i < paths.length; i++) { const dir = parentDir(paths[i]); if (dir.length > 0 && dirs.indexOf(dir) < 0) dirs.push(dir) }
        return dirs
    }

    function buildAiCommand(prompt, files) {
        const dirs = allowedDirsForFiles(files)
        return backendRegistry.buildCommand(prompt, files, dirs)
    }

    function buildPrompt(text, files, includeMemory) {
        const attachedFiles = files || pendingFiles
        let prompt = text
        if (prompt.length === 0 && attachedFiles.length > 0) prompt = "请阅读并分析我拖给 cut-pet 的这些文件。"
        if (attachedFiles.length > 0) {
            const imageFiles = [], otherFiles = []
            for (let i = 0; i < attachedFiles.length; i++) {
                if (isImagePath(attachedFiles[i])) imageFiles.push(attachedFiles[i])
                else otherFiles.push(attachedFiles[i])
            }
            if (imageFiles.length > 0) {
                prompt += "\n\n用户提供的图片路径如下。请使用 Read 工具打开图片，直接分析画面内容：\n"
                for (let i = 0; i < imageFiles.length; i++) prompt += "- " + imageFiles[i] + "\n"
            }
            if (otherFiles.length > 0) {
                prompt += "\n\n用户拖给 cut-pet 的文件路径如下，请按需读取：\n"
                for (let i = 0; i < otherFiles.length; i++) prompt += "- " + otherFiles[i] + "\n"
            }
        }
        if (includeMemory === false) return prompt
        const context = memoryContext()
        if (context.length === 0) return prompt
        return context + "用户当前的新问题：\n" + prompt
    }

    function askText(text) {
        if (busy) return
        inputText = String(text || ""); input.text = inputText; ask()
    }

    function askFilePaths(paths, text, includeMemory) {
        if (!paths || paths.length === 0 || busy) return false
        const filesForPrompt = paths.slice()
        const trimmed = String(text || "").trim()
        const userText = trimmed.length > 0 ? trimmed : "请读取并分析这张截图。"
        const prompt = buildPrompt(userText, filesForPrompt, includeMemory)
        recordInputHistory(userText)
        currentRequestTokens = estimateTokens(prompt); turnInputTokens = currentRequestTokens; turnOutputTokens = 0; tokenUsageActual = false
        pendingFiles = []; opened = true; sessionPanelOpen = false; petPickerOpen = false
        currentUserPrompt = fileDisplayText(userText, filesForPrompt); statusText = ""
        busy = true; askingChanged(true)
        rawAnswerText = ""; answerText = ""; visibleAnswerText = ""; stdoutConsumed = 0; streamBuffer = ""; pendingAssistantCommit = false
        typewriterTimer.restart(); responseCollector.waitForEnd = false; errorCollector.waitForEnd = true
        aiProcess.exec(buildAiCommand(prompt, filesForPrompt))
        aiTimeoutTimer.restart(); input.text = ""; inputText = ""; input.forceActiveFocus(); return true
    }

    function askScreenshotPath(path) {
        const cleanPath = String(path || "").trim()
        if (cleanPath.length === 0) return false
        const instruction = input.text.trim()
        const guard = "请只依据当前截图分析画面内容，不要参考历史对话，不要把文件路径本身当成画面内容；如果截图内容看不清，请直接说明看不清，不要猜测。"
        const promptText = instruction.length > 0 ? instruction + "\n\n" + guard : guard
        return askFilePaths([cleanPath], promptText, false)
    }

    function ask() {
        const trimmed = input.text.trim()
        if ((trimmed.length === 0 && pendingFiles.length === 0) || busy) return
        const userText = trimmed.length > 0 ? trimmed : "请阅读并分析我拖给 cut-pet 的这些文件。"
        const filesForPrompt = pendingFiles.slice()
        currentUserPrompt = fileDisplayText(userText, filesForPrompt)
        recordInputHistory(userText)
        const prompt = buildPrompt(trimmed, filesForPrompt, true)
        currentRequestTokens = estimateTokens(prompt); turnInputTokens = currentRequestTokens; turnOutputTokens = 0; tokenUsageActual = false
        pendingFiles = []; statusText = ""; busy = true; askingChanged(true)
        rawAnswerText = ""; answerText = ""; visibleAnswerText = ""; stdoutConsumed = 0; streamBuffer = ""; pendingAssistantCommit = false
        typewriterTimer.restart(); responseCollector.waitForEnd = false; errorCollector.waitForEnd = true
        aiProcess.exec(buildAiCommand(prompt, filesForPrompt))
        aiTimeoutTimer.restart(); input.text = ""
    }

    function stopGeneration() {
        if (!busy) return
        pendingAssistantCommit = false
        aiTimeoutTimer.stop(); signalAiProcessTree("TERM"); aiKillTimer.restart()
        busy = false; askingChanged(false)
        if (visibleAnswerText.trim().length === 0) {
            rawAnswerText = "已停止。"; answerText = rawAnswerText
        } else {
            rawAnswerText = rawAnswerText + "\n\n[已停止]"; answerText = rawAnswerText
        }
        if (!tokenUsageActual) turnOutputTokens = estimateTokens(rawAnswerText)
    }

    function timeoutGeneration() {
        if (!busy) return
        pendingAssistantCommit = false
        signalAiProcessTree("TERM"); aiKillTimer.restart()
        busy = false; askingChanged(false)
        rawAnswerText = "AI 调用超时，已停止。可以重新截图或缩小截图区域后再试。"
        answerText = rawAnswerText; visibleAnswerText = rawAnswerText; typewriterTimer.stop()
        if (!tokenUsageActual) turnOutputTokens = estimateTokens(rawAnswerText)
    }

    function signalAiProcessTree(signal) {
        const pid = String(aiProcess.processId || "").trim()
        if (pid.length > 0) { const killer = signal === "KILL" ? aiKillTreeProcess : aiTermTreeProcess; killer.exec(["bash", config.killProcessTreeScriptPath, signal, pid]); return }
        if (aiProcess.running) aiProcess.signal(signal === "KILL" ? 9 : 15)
    }

    function appendPlainText(text) {
        if (!text || text.length === 0) return
        rawAnswerText += text; answerText = rawAnswerText
        if (!tokenUsageActual) turnOutputTokens = estimateTokens(rawAnswerText)
        if (!typewriterTimer.running) typewriterTimer.restart()
    }

    function finishAssistantCommit() {
        if (!pendingAssistantCommit)
            return
        if (visibleAnswerText.length < rawAnswerText.length)
            return
        pendingAssistantCommit = false
        if (!tokenUsageActual) root.turnOutputTokens = root.estimateTokens(root.rawAnswerText)
        root.rememberMessage("user", root.currentUserPrompt)
        root.rememberMessage("assistant", root.rawAnswerText)
        root.currentUserPrompt = ""
        root.visibleAnswerText = root.rawAnswerText
    }

    // ─── Markdown renderer ──────────────────────────────────────────────────
    function escapeHtml(text) {
        return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function escapeAttr(text) {
        return escapeHtml(text).replace(/"/g, "&quot;").replace(/'/g, "&#39;")
    }

    function safeHref(url) {
        const value = String(url || "").trim()
        if (/^https?:\/\//i.test(value)) return escapeAttr(value)
        return ""
    }

    function openSafeLink(link) {
        const value = String(link || "").trim()
        if (/^https?:\/\//i.test(value)) { Qt.openUrlExternally(value) } else {
            const warning = "已拦截不安全链接：" + value
            statusText = warning
            if (!busy && currentUserPrompt.length === 0) { rawAnswerText = warning; answerText = warning; visibleAnswerText = warning }
        }
    }

    function copyToClipboard(text) {
        clipboardProcess.exec(["bash", "-c", "printf %s \"$1\" | wl-copy", "cut-pet", String(text || "")])
    }

    function processFailureText(prefix, exitCode, stderrText) {
        const detail = String(stderrText || "").trim()
        return prefix + (detail.length > 0 ? detail : ("退出码 " + exitCode))
    }

    function animatedDots() {
        const count = replyAnimationFrame % 4
        let dots = ""
        for (let i = 0; i < count; i++) dots += "."
        return dots
    }

    function liveCursor() {
        return (replyAnimationFrame % 6) < 3 ? " ▌" : " ▏"
    }

    function replyWaitingText() {
        const phase = (replyAnimationFrame % 8) < 4 ? "连接 " : "思考 "
        return phase + backendLabel(activeBackendId) + animatedDots()
    }

    function replyActivityLabel() {
        const streaming = rawAnswerText.length > 0
        return streaming ? "流式回复" : "等待首字"
    }

    function replyWaveHtml() {
        const colors = [themeColor("wave1"), themeColor("wave2"), themeColor("wave3"), themeColor("wave4")]
        let html = '<div style="margin-bottom:7px;letter-spacing:3px;">'
        for (let i = 0; i < 6; i++) {
            const active = (i + replyAnimationFrame) % 6
            const color = active < 2 ? colors[(replyAnimationFrame + i) % colors.length] : themeColor("waveIdle")
            const dot = active < 2 ? "●" : "•"
            html += '<span style="color:' + color + ';font-size:' + Math.max(9, cfgFontSize - 2) + 'px;">' + dot + '</span>'
        }
        return html + '</div>'
    }

    function renderInlineMarkdown(text) {
        let html = escapeHtml(text)
        html = html.replace(/`([^`]+)`/g, '<span style="background:' + themeColor("inlineCodeBg") + ';color:' + themeColor("inlineCodeText") + ';font-family:monospace;padding:2px 5px;border-radius:5px;">$1</span>')
        html = html.replace(/\*\*([^*]+)\*\*/g, '<span style="font-weight:700;color:' + themeColor("boldText") + ';">$1</span>')
        html = html.replace(/__([^_]+)__/g, '<span style="font-weight:700;color:' + themeColor("boldText") + ';">$1</span>')
        html = html.replace(/~~([^~]+)~~/g, '<span style="text-decoration:line-through;color:' + themeColor("strikeText") + ';">$1</span>')
        html = html.replace(/\[([^\]]+)\]\(([^)]+)\)/g, (_, label, href) => {
            const safe = safeHref(href); return safe.length === 0 ? label : '<a href="' + safe + '" style="color:' + themeColor("link") + ';text-decoration:none;">' + label + '</a>'
        })
        html = html.replace(/(^|\s)\*([^*\n]+)\*/g, '$1<span style="font-style:italic;color:' + themeColor("italic") + ';">$2</span>')
        return html
    }

    function syntaxKeywords(lang) {
        const value = String(lang || "").toLowerCase()
        let words = "as async await break case catch class const continue default do else export extends false finally for from function if import in let new null return static switch throw true try var void while with yield".split(/\s+/)
        if (value.indexOf("py") === 0)
            words = words.concat("and assert def del elif except global is lambda nonlocal not or pass raise self with yield None True False".split(/\s+/))
        else if (value.indexOf("sh") >= 0 || value.indexOf("bash") >= 0 || value.indexOf("zsh") >= 0)
            words = words.concat("case done elif esac fi function local readonly set then unset".split(/\s+/))
        else if (value.indexOf("qml") >= 0)
            words = words.concat("alias bool color int property readonly real signal string var onTriggered onClicked".split(/\s+/))
        else if (value.indexOf("go") === 0)
            words = words.concat("chan defer fallthrough func go goto interface map package range select struct type".split(/\s+/))
        else if (value.indexOf("rs") === 0 || value.indexOf("rust") >= 0)
            words = words.concat("crate enum impl match mod move mut pub ref self Self trait use where".split(/\s+/))
        const map = ({})
        for (let i = 0; i < words.length; i++)
            if (words[i].length > 0) map[words[i]] = true
        return map
    }

    function codeSpan(color, text) {
        return '<span style="color:' + color + ';">' + escapeHtml(text) + '</span>'
    }

    function isIdentStart(ch) { return /[A-Za-z_$]/.test(ch) }
    function isIdentPart(ch) { return /[A-Za-z0-9_$]/.test(ch) }
    function isDigit(ch) { return /[0-9]/.test(ch) }

    function highlightCodeLine(line, keywords, lang) {
        const language = String(lang || "").toLowerCase()
        const hashComment = language.indexOf("py") === 0 || language.indexOf("sh") >= 0 || language.indexOf("bash") >= 0 || language.indexOf("zsh") >= 0 || language.indexOf("yaml") >= 0 || language.indexOf("yml") >= 0 || language.indexOf("ruby") >= 0
        let html = ""
        let i = 0
        while (i < line.length) {
            const ch = line[i]
            const next = i + 1 < line.length ? line[i + 1] : ""
            if (ch === "/" && next === "/") { html += codeSpan(themeColor("syntaxComment"), line.slice(i)); break }
            if (ch === "/" && next === "*") {
                const end = line.indexOf("*/", i + 2)
                const token = end >= 0 ? line.slice(i, end + 2) : line.slice(i)
                html += codeSpan(themeColor("syntaxComment"), token); i += token.length; continue
            }
            if (ch === "#" && (hashComment || i === 0)) { html += codeSpan(themeColor("syntaxComment"), line.slice(i)); break }
            if (ch === '"' || ch === "'" || ch === "`") {
                const quote = ch
                let j = i + 1
                while (j < line.length) {
                    if (line[j] === "\\") { j += 2; continue }
                    if (line[j] === quote) { j += 1; break }
                    j += 1
                }
                html += codeSpan(themeColor("syntaxString"), line.slice(i, j)); i = j; continue
            }
            if (isDigit(ch)) {
                let j = i + 1
                while (j < line.length && /[A-Za-z0-9_.]/.test(line[j])) j += 1
                html += codeSpan(themeColor("syntaxNumber"), line.slice(i, j)); i = j; continue
            }
            if (isIdentStart(ch)) {
                let j = i + 1
                while (j < line.length && isIdentPart(line[j])) j += 1
                const word = line.slice(i, j)
                let k = j
                while (k < line.length && /\s/.test(line[k])) k += 1
                if (keywords[word]) html += codeSpan(themeColor("syntaxKeyword"), word)
                else if (k < line.length && line[k] === "(") html += codeSpan(themeColor("syntaxFunction"), word)
                else if (/^[A-Z_][A-Z0-9_]+$/.test(word)) html += codeSpan(themeColor("syntaxConstant"), word)
                else html += escapeHtml(word)
                i = j; continue
            }
            if (/[{}[\]()<>=+\-*\/%,.:;!?|&]/.test(ch)) html += codeSpan(themeColor("syntaxSymbol"), ch)
            else html += escapeHtml(ch)
            i += 1
        }
        return html
    }

    function highlightCode(text, lang) {
        const keywords = syntaxKeywords(lang)
        const lines = String(text || "").split("\n")
        let html = ""
        for (let i = 0; i < lines.length; i++) {
            if (i > 0) html += "\n"
            html += highlightCodeLine(lines[i], keywords, lang)
        }
        return html
    }

    function renderMarkdown(text) {
        const lines = String(text || "").split("\n")
        let html = '<div style="color:' + themeColor("bodyText") + ';font-size:' + cfgFontSize + 'px;line-height:1.22;">'
        let inCode = false; let code = []; let inList = false; let listOrdered = false; let inQuote = false; let inTable = false
        let codeBlockIndex = 0; let codeLang = ""

        function closeList() { if (!inList) return; html += listOrdered ? '</ol>' : '</ul>'; inList = false }
        function closeQuote() { if (!inQuote) return; html += '</div>'; inQuote = false }
        function flushCode() {
            const lang = codeLang
            const codeId = "code-" + codeBlockIndex
            codeBlockIndex += 1
            const plainCode = code.join("\n")
            const codeHtml = highlightCode(plainCode, lang)
            const rawCodeHtml = escapeHtml(plainCode)
            const langLabel = lang.length > 0 ? '<div style="color:' + themeColor("codeLang") + ';font-size:10px;font-weight:700;margin-bottom:4px;text-transform:uppercase;letter-spacing:1px;">' + escapeHtml(lang) + '</div>' : ''
            html += '<div style="position:relative;margin:6px 0;background:' + themeColor("codeShell") + ';border:1px solid ' + themeColor("codeBorder") + ';border-radius:10px;padding:8px 10px;">' + langLabel + '<pre style="background:' + themeColor("codeBg") + ';color:' + themeColor("codeText") + ';border:0;border-radius:8px;padding:10px;padding-right:48px;white-space:pre-wrap;font-family:monospace;font-size:' + (cfgFontSize - 1) + 'px;overflow-x:auto;">' + codeHtml + '</pre>'
            html += '<button style="position:absolute;top:8px;right:8px;background:' + themeColor("codeButtonBg") + ';border:1px solid ' + themeColor("codeButtonBorder") + ';border-radius:6px;color:' + themeColor("codeButtonText") + ';font-size:11px;padding:3px 8px;cursor:pointer;" onclick="(function(){var t=document.getElementById(\'' + codeId + '\').innerText;if(navigator.clipboard)navigator.clipboard.writeText(t);})()">复制</button>'
            html += '<span id="' + codeId + '" style="display:none;">' + rawCodeHtml + '</span></div>'
            code = []; codeLang = ""
        }

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const trimmed = line.trim()

            if (trimmed.startsWith("```")) {
                closeList(); closeQuote()
                if (inCode) { flushCode(); inCode = false } else { inCode = true; code = []; codeLang = trimmed.slice(3).trim() }
                continue
            }
            if (inCode) { code.push(line); continue }
            if (trimmed.length === 0) { closeList(); closeQuote(); html += '<br/>'; continue }

            // Table
            if (trimmed.includes("|") && trimmed.startsWith("|")) {
                const cells = trimmed.split("|").filter((_, ci) => ci > 0 && ci < trimmed.split("|").length - 1)
                if (!inTable) { html += '<table style="border-collapse:collapse;width:100%;margin:6px 0;">'; inTable = true }
                if (trimmed.match(/^\|[-| :]+\|$/)) { inTable = false; html += '</table>' }
                else {
                    const isHeader = inTable && !html.endsWith('</table>')
                    html += '<tr>'
                    for (let c = 0; c < cells.length; c++) {
                        const tag = isHeader ? 'th' : 'td'
                        const style = isHeader ? 'style="color:' + themeColor("tableHeader") + ';font-weight:700;border-bottom:1px solid ' + themeColor("tableBorder") + ';padding:5px 8px;text-align:left;"' : 'style="color:' + themeColor("bodyText") + ';border-bottom:1px solid ' + themeColor("tableCellBorder") + ';padding:5px 8px;"'
                        html += '<' + tag + ' ' + style + '>' + renderInlineMarkdown(cells[c].trim()) + '</' + tag + '>'
                    }
                    html += '</tr>'
                }
                continue
            } else if (inTable) { html += '</table>'; inTable = false }

            const heading = trimmed.match(/^(#{1,3})\s+(.+)$/)
            if (heading) {
                closeList(); closeQuote()
                const size = heading[1].length === 1 ? 18 : (heading[1].length === 2 ? 16 : 14)
                html += '<div style="font-size:' + size + 'px;font-weight:700;color:' + themeColor("boldText") + ';margin-top:8px;margin-bottom:6px;">' + renderInlineMarkdown(heading[2]) + '</div>'
                continue
            }

            if (/^[-*_]{3,}$/.test(trimmed)) { closeList(); closeQuote(); html += '<hr style="border:0;border-top:1px solid ' + themeColor("hr") + ';margin:10px 0;"/>'; continue }

            if (trimmed.startsWith(">")) {
                closeList()
                if (!inQuote) { html += '<div style="border-left:3px solid ' + themeColor("quoteBorder") + ';background:' + themeColor("quoteBg") + ';color:' + themeColor("quoteText") + ';padding:7px 10px;margin:6px 0;border-radius:8px;">'; inQuote = true }
                html += renderInlineMarkdown(trimmed.replace(/^>\s?/, "")) + '<br/>'; continue
            }
            closeQuote()

            const bullet = trimmed.match(/^[-*+]\s+(.+)$/)
            if (bullet) {
                if (!inList || listOrdered) { closeList(); html += '<ul style="margin-top:4px;margin-bottom:4px;padding-left:18px;">'; inList = true; listOrdered = false }
                html += '<li>' + renderInlineMarkdown(bullet[1]) + '</li>'; continue
            }
            const ordered = trimmed.match(/^\d+\.\s+(.+)$/)
            if (ordered) {
                if (!inList || !listOrdered) { closeList(); html += '<ol style="margin-top:4px;margin-bottom:4px;padding-left:20px;">'; inList = true; listOrdered = true }
                html += '<li>' + renderInlineMarkdown(ordered[1]) + '</li>'; continue
            }
            closeList()
            html += '<p style="margin:4px 0;">' + renderInlineMarkdown(line) + '</p>'
        }
        if (inCode) flushCode()
        closeList(); closeQuote()
        if (inTable) html += '</table>'
        return html + '</div>'
    }

    function renderTranscriptMessage(role, content, live, at) {
        const user = role === "user"
        const label = user ? "你" : "cut-pet"
        const bg = user ? themeColor("userBg") : themeColor("aiBg")
        const border = user ? themeColor("userBorder") : (live ? themeColor("liveBorder") : themeColor("aiBorder"))
        const labelColor = user ? themeColor("userLabel") : themeColor("aiLabel")
        const shadow = user ? themeColor("userShadow") : themeColor("aiShadow")
        const timeStr = at ? '<span style="font-size:10px;opacity:0.55;margin-left:6px;">' + messageTime(at) + '</span>' : ""
        const body = String(content || "")
        return '<div style="margin-bottom:10px;">'
            + '<div style="font-size:11px;font-weight:700;color:' + labelColor + ';margin-bottom:3px;">' + label + (live ? ' · ' + replyActivityLabel() + animatedDots() : '') + timeStr + '</div>'
            + '<div style="background:' + bg + ';border:1px solid ' + border + ';border-left:4px solid ' + border + ';border-radius:10px;padding:8px 10px;box-shadow:0 0 0 1px ' + shadow + ';">'
            + (live ? replyWaveHtml() : '')
            + renderMarkdown(body)
            + '</div></div>'
    }

    function renderTranscriptNotice(text) {
        return '<div style="margin-bottom:10px;text-align:center;color:' + themeColor("subtle") + ';font-size:11px;">' + escapeHtml(text) + '</div>'
    }

    function renderHistoryTranscript() {
        const cache = renderedHistoryCache
        if (cache.revision === messagesRevision && cache.fontSize === cfgFontSize)
            return cache.html
        let html = ""
        const start = Math.max(0, messages.length - maxRenderedMessages)
        if (start > 0)
            html += renderTranscriptNotice("已折叠 " + start + " 条较早消息，仍会作为上下文发送给 AI。")
        for (let i = start; i < messages.length; i++) {
            const message = messages[i]
            html += renderTranscriptMessage(message.role, message.content, false, message.at)
        }
        cache.revision = messagesRevision
        cache.fontSize = cfgFontSize
        cache.html = html
        return html
    }

    function renderTranscript() {
        if (messages.length === 0 && !busy && currentUserPrompt.length === 0)
            return renderMarkdown(visibleAnswerText || welcomeText)
        let html = '<div style="font-size:' + cfgFontSize + 'px;line-height:1.22;">'
        html += renderHistoryTranscript()
        if (currentUserPrompt.length === 0 && statusText.length > 0)
            html += renderTranscriptMessage("assistant", statusText, false, null)
        if (currentUserPrompt.length > 0) {
            html += renderTranscriptMessage("user", currentUserPrompt, false, null)
            if (busy || rawAnswerText.length > 0) {
                const liveBody = visibleAnswerText.length > 0 ? visibleAnswerText + (busy && visibleAnswerText.length >= rawAnswerText.length ? liveCursor() : "") : (busy ? replyWaitingText() : "")
                html += renderTranscriptMessage("assistant", liveBody, busy, null)
            }
        }
        return html + '</div>'
    }

    function ingestStreamChunk(text) {
        streamBuffer += text
        const lines = streamBuffer.split("\n")
        streamBuffer = lines.pop()
        for (let i = 0; i < lines.length; i++) ingestStreamLine(lines[i])
    }

    function ingestStreamLine(text) {
        const line = text.trim()
        if (line.length === 0) return
        try {
            const wrapper = JSON.parse(line)
            const event = wrapper.event || wrapper
            ingestUsage(wrapper.usage)
            ingestUsage(event.usage)
            if (wrapper.message) ingestUsage(wrapper.message.usage)
            if (wrapper.result && typeof wrapper.result !== "string") ingestUsage(wrapper.result.usage)
            const delta = event.delta || {}
            if (delta.type === "text_delta" && delta.text) { appendPlainText(delta.text); return }
            if (delta.content) { appendPlainText(delta.content); return }
            if (wrapper.type === "text_delta" && wrapper.text) { appendPlainText(wrapper.text); return }
            if (wrapper.type === "text" && wrapper.part && wrapper.part.text) { appendPlainText(wrapper.part.text); return }
            if (wrapper.type === "item.completed" && wrapper.item && wrapper.item.type === "agent_message" && wrapper.item.text) { appendPlainText(wrapper.item.text); return }
            if (wrapper.choices && wrapper.choices.length > 0 && wrapper.choices[0].delta && wrapper.choices[0].delta.content) { appendPlainText(wrapper.choices[0].delta.content); return }
            if (wrapper.message && typeof wrapper.message.content === "string") { appendPlainText(wrapper.message.content); return }
            if (wrapper.type === "result" && typeof wrapper.result === "string" && rawAnswerText.trim().length === 0) { appendPlainText(wrapper.result); return }
        } catch (e) { appendPlainText(line + "\n") }
    }

    // ─── Timers & processes ─────────────────────────────────────────────────
    Timer { id: typewriterTimer; interval: 24; repeat: true; onTriggered: {
        if (visibleAnswerText.length < rawAnswerText.length) {
            const remaining = rawAnswerText.length - visibleAnswerText.length
            const chunkSize = remaining > 360 ? 24 : (remaining > 160 ? 12 : 4)
            visibleAnswerText += rawAnswerText.slice(visibleAnswerText.length, visibleAnswerText.length + chunkSize)
        } else if (!root.busy) { root.finishAssistantCommit(); stop() }
    }}
    Timer { id: replyAnimationTimer; interval: 180; running: root.busy; repeat: true; onTriggered: root.replyAnimationFrame = (root.replyAnimationFrame + 1) % 24 }
    Timer { id: aiTimeoutTimer; interval: 90000; repeat: false; onTriggered: root.timeoutGeneration() }
    Timer { id: aiKillTimer; interval: 1500; repeat: false; onTriggered: { if (aiProcess.running) root.signalAiProcessTree("KILL") } }
    Process { id: aiTermTreeProcess }
    Process { id: aiKillTreeProcess }
    Process {
        id: modelInfoProcess
        stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.ingestModelInfo(text) }
    }
    Process {
        id: aiProcess
        workingDirectory: backendRegistry.workingDirectory()
        stdout: StdioCollector { id: responseCollector; waitForEnd: false
            onDataChanged: {
                if (text.length > root.stdoutConsumed) { const chunk = text.slice(root.stdoutConsumed); root.stdoutConsumed = text.length; root.ingestStreamChunk(chunk) }
            }
            onStreamFinished: {
                if (root.rawAnswerText.trim().length === 0) { root.rawAnswerText = "没有收到回复。"; root.answerText = root.rawAnswerText }
            }
        }
        stderr: StdioCollector { id: errorCollector; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            aiTimeoutTimer.stop(); aiKillTimer.stop()
            const wasBusy = root.busy
            if (root.streamBuffer.length > 0) { root.ingestStreamLine(root.streamBuffer); root.streamBuffer = "" }
            root.busy = false; root.askingChanged(false)
            if (exitCode === 0 && wasBusy) {
                root.pendingAssistantCommit = true
                if (!typewriterTimer.running) typewriterTimer.restart()
            }
            else if (exitCode !== 0 && wasBusy) { root.rawAnswerText = root.processFailureText("调用失败：", exitCode, errorCollector.text); root.answerText = root.rawAnswerText; if (!root.tokenUsageActual) root.turnOutputTokens = root.estimateTokens(root.rawAnswerText); if (!typewriterTimer.running) typewriterTimer.restart() }
        }
    }

    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on x { enabled: !root.movingChat; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !root.movingChat; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on width { enabled: !root.resizing; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: !root.resizing; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    Process { id: clipboardProcess }

    // ═══════════════════════════════════════════════════════════════════════
    //  MAIN PANEL
    // ═══════════════════════════════════════════════════════════════════════
    Rectangle {
        anchors.fill: parent
        radius: 18
        color: root.activeTheme.panel
        border.color: root.activeTheme.panelBorder
        border.width: 1

        // ── Title bar ──────────────────────────────────────────────────────
        Rectangle {
            id: titleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.titleBarHeight
            radius: parent.radius
            color: root.activeTheme.titleBar

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.activeTheme.divider
            }

            // Drag area for title bar
            MouseArea {
                id: titleDragArea
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 50
                anchors.rightMargin: titleButtons.width + 16
                anchors.topMargin: -4
                anchors.bottomMargin: 0
                cursorShape: Qt.SizeAllCursor
                acceptedButtons: Qt.LeftButton
                onPressed: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        const point = root.titleDragPoint(mouse)
                        root.movingChat = true
                        root.dragStartX = point.x; root.dragStartY = point.y; root.dragStartChatX = root.chatX; root.dragStartChatY = root.chatY
                    }
                }
                onPositionChanged: (mouse) => {
                    if (root.movingChat && pressedButtons === Qt.LeftButton) {
                        const point = root.titleDragPoint(mouse)
                        const dx = point.x - root.dragStartX, dy = point.y - root.dragStartY
                        root.setChatPosition(root.dragStartChatX + dx, root.dragStartChatY + dy)
                    }
                }
                onReleased: {
                    root.movingChat = false
                    root.saveSettings()
                }
                onCanceled: root.movingChat = false
            }

            // Pet kind icon
            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28; radius: 8
                color: root.activeTheme.smallPanel; border.color: root.activeTheme.panelBorder

                Text {
                    anchors.centerIn: parent
                    text: root.petIcons[root.petKind] || "🐰"
                    font.pixelSize: 16
                }

                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePetPicker() }
            }

            // Title
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 50
                anchors.right: titleButtons.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: root.busy ? "AI 回复中…" : root.activeSessionTitle()
                color: root.activeTheme.text
                font.pixelSize: 14
                font.bold: true
                elide: Text.ElideRight
            }

            // Title bar buttons
            Row {
                id: titleButtons
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                // Minimize button
                Rectangle {
                    id: btnMinimize
                    width: 28; height: 28; radius: 8
                    color: btnMinimizeMa.containsMouse ? root.buttonHoverColor : root.buttonIdleColor
                    border.color: btnMinimizeMa.containsMouse ? root.buttonHoverBorder : root.buttonIdleBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "─"; color: root.buttonIconColor; font.pixelSize: 16; font.bold: true }
                    MouseArea { id: btnMinimizeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.opened = false; root.setChatPosition(root.chatX, root.petY - 24); root.saveSettings() } }
                }

                // Theme button
                Rectangle {
                    id: btnTheme
                    width: 28; height: 28; radius: 8
                    color: btnThemeMa.containsMouse ? root.activeTheme.accent : root.buttonIdleColor
                    border.color: btnThemeMa.containsMouse ? root.activeTheme.accentSoft : root.buttonIdleBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: root.activeTheme.icon; color: btnThemeMa.containsMouse ? root.activeTheme.accentText : root.buttonIconColor; font.pixelSize: 13; font.bold: true }
                    MouseArea { id: btnThemeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleTheme() }
                }

                // Pet picker button
                Rectangle {
                    id: btnPetPicker
                    width: 28; height: 28; radius: 8
                    color: root.petPickerOpen ? root.activeTheme.accent : (btnPetPickerMa.containsMouse ? root.buttonHoverColor : root.buttonIdleColor)
                    border.color: root.petPickerOpen ? root.activeTheme.accentSoft : (btnPetPickerMa.containsMouse ? root.buttonHoverBorder : root.buttonIdleBorder)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "🐾"; font.pixelSize: 14 }
                    MouseArea { id: btnPetPickerMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePetPicker() }
                }

                // Settings button
                Rectangle {
                    id: btnSettings
                    width: 28; height: 28; radius: 8
                    color: root.settingsOpen ? root.activeTheme.accent : (btnSettingsMa.containsMouse ? root.buttonHoverColor : root.buttonIdleColor)
                    border.color: root.settingsOpen ? root.activeTheme.accentSoft : (btnSettingsMa.containsMouse ? root.buttonHoverBorder : root.buttonIdleBorder)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "⚙"; color: root.settingsOpen ? root.activeTheme.accentText : root.buttonIconColor; font.pixelSize: 14; font.bold: true }
                    MouseArea { id: btnSettingsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.settingsOpen = !root.settingsOpen; root.sessionPanelOpen = false; root.petPickerOpen = false } }
                }

                // Session button
                Rectangle {
                    id: btnSession
                    width: 28; height: 28; radius: 8
                    color: root.sessionPanelOpen ? root.activeTheme.accent : (btnSessionMa.containsMouse ? root.buttonHoverColor : root.buttonIdleColor)
                    border.color: root.sessionPanelOpen ? root.activeTheme.accentSoft : (btnSessionMa.containsMouse ? root.buttonHoverBorder : root.buttonIdleBorder)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "💬"; font.pixelSize: 14 }
                    MouseArea { id: btnSessionMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.sessionPanelOpen = !root.sessionPanelOpen; root.settingsOpen = false; root.petPickerOpen = false } }
                }

                // Close button
                Rectangle {
                    id: btnClose
                    width: 28; height: 28; radius: 8
                    color: btnCloseMa.containsMouse ? root.activeTheme.danger : root.buttonIdleColor
                    border.color: btnCloseMa.containsMouse ? root.activeTheme.dangerBorder : root.buttonIdleBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "×"; color: btnCloseMa.containsMouse ? root.activeTheme.boldText : root.buttonIconColor; font.pixelSize: 18; font.bold: true }
                    MouseArea { id: btnCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.sessionPanelOpen = false; root.settingsOpen = false; root.petPickerOpen = false; root.opened = false } }
                }
            }
        }

        // ── Content area ───────────────────────────────────────────────────
        Column {
            anchors.top: titleBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.resizeHandle
            anchors.margins: 12
            spacing: 8

            // Pending files banner
            Rectangle {
                visible: root.pendingFiles.length > 0
                width: parent.width; height: 30; radius: 15; color: root.activeTheme.smallPanel
                Text {
                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    text: "已吃下 " + root.pendingFiles.length + " 个文件，输入问题后一起发送"
                    color: root.activeTheme.italic; font.pixelSize: 12; elide: Text.ElideMiddle
                }
            }

            // Message area
            Rectangle {
                width: parent.width
                height: Math.max(80, root.chatHeight - root.titleBarHeight - root.inputMinHeight - root.usageBarHeight - root.resizeHandle - 46 - (root.pendingFiles.length > 0 ? 38 : 0))
                radius: 14
                color: root.activeTheme.surface
                border.color: root.activeTheme.surfaceBorder
                border.width: 1

                Flickable {
                    id: answerScroll
                    anchors.fill: parent; anchors.margins: 12
                    contentWidth: width; contentHeight: answer.height; clip: true
                    boundsBehavior: Flickable.DragOverBounds
                    flickDeceleration: 3500
                    maximumFlickVelocity: 2200
                    onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
                    Behavior on contentY { enabled: !root.busy; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                    Text {
                        id: answer
                        width: parent.width
                        textFormat: Text.RichText
                        text: root.renderTranscript()
                        color: root.activeTheme.bodyText; wrapMode: Text.WordWrap; font.pixelSize: root.cfgFontSize; lineHeight: 1.16
                        linkColor: root.activeTheme.link
                        onLinkActivated: link => root.openSafeLink(link)
                    }
                }
            }

            // Input row
            Row {
                width: parent.width; spacing: 8

                // Screenshot button
                Rectangle {
                    id: screenshotButton
                    width: 38; height: 38; radius: 19
                    color: screenshotMouse.containsMouse ? root.buttonHoverColor : root.buttonIdleColor
                    border.color: screenshotMouse.containsMouse ? root.buttonHoverBorder : root.buttonIdleBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }
                    Text { anchors.centerIn: parent; text: "截"; color: root.buttonIconColor; font.pixelSize: 14; font.bold: true }
                    MouseArea { id: screenshotMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy
                        onClicked: root.screenshotRequested() }
                }

                // Text input (multi-line)
                Rectangle {
                    width: parent.width - 94; height: Math.max(root.inputMinHeight, inputArea.height + 14)
                    radius: 19; color: root.activeTheme.inputBg; border.color: input.activeFocus ? root.activeTheme.inputFocus : root.activeTheme.inputBorder
                    border.width: 1

                    Flickable {
                        id: inputArea
                        anchors.fill: parent; anchors.margins: 10
                        contentWidth: width; contentHeight: input.paintedHeight
                        clip: true; interactive: input.paintedHeight > inputArea.height - 14

                        TextEdit {
                            id: input
                            width: parent.width
                            height: Math.min(root.inputMaxHeight - 14, Math.max(root.inputMinHeight - 14, paintedHeight))
                            text: root.inputText
                            color: root.activeTheme.text; selectionColor: root.activeTheme.selection; selectedTextColor: root.activeTheme.selectionText
                            font.pixelSize: 14; wrapMode: TextEdit.Wrap; verticalAlignment: TextEdit.AlignVCenter
                            focus: true
                            onTextChanged: {
                                root.inputText = text
                                if (!root.applyingInputHistory)
                                    root.resetInputHistoryNavigation()
                            }
                            Keys.onReturnPressed: event => {
                                if (event.modifiers & Qt.ControlModifier) { root.ask(); event.accepted = true }
                                else if (input.height < root.inputMaxHeight - 14) { /* allow new line */ }
                            }
                            Keys.onEnterPressed: event => {
                                if (event.modifiers & Qt.ControlModifier) { root.ask(); event.accepted = true }
                            }
                            Keys.onUpPressed: event => {
                                if (event.modifiers === Qt.NoModifier && root.inputAtFirstLine())
                                    event.accepted = root.navigateInputHistory(-1)
                            }
                            Keys.onDownPressed: event => {
                                if (event.modifiers === Qt.NoModifier && root.inputAtLastLine())
                                    event.accepted = root.navigateInputHistory(1)
                            }
                            property string placeholder: root.pendingFiles.length > 0 ? "问问这些文件…" : "消息  (Ctrl+Enter 发送 · ↑↓ 历史)"
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: input.placeholder
                                color: root.activeTheme.muted; font.pixelSize: 13
                                visible: input.text.length === 0 && !input.activeFocus
                            }
                        }
                    }
                }

                // Send / Stop button
                Rectangle {
                    width: 38; height: 38; radius: 19
                    color: root.busy ? root.activeTheme.stopBg : root.activeTheme.sendBg
                    Text { anchors.centerIn: parent; text: root.busy ? "■" : "›"; color: root.activeTheme.sendText; font.pixelSize: root.busy ? 14 : 24; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: root.busy ? root.stopGeneration() : root.ask() }
                }
            }

            // Model/context usage bar
            Rectangle {
                width: parent.width
                height: root.usageBarHeight
                radius: 12
                color: root.activeTheme.smallPanel
                border.color: root.activeTheme.surfaceBorder
                border.width: 1

                Column {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 5

                    Item {
                        width: parent.width
                        height: 12

                        Text {
                            anchors.left: parent.left
                            anchors.right: tokenSummary.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.backendLabel(root.activeBackendId) + " · " + root.activeModelLabel() + " · 上下文 " + root.formatTokens(root.contextUsedTokens()) + "/" + root.formatTokens(root.contextWindowTokens()) + " (" + Math.round(root.contextUsageRatio() * 100) + "%)"
                            color: root.activeTheme.text
                            font.pixelSize: 10
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            id: tokenSummary
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(210, parent.width * 0.58)
                            text: root.usageLabel() + " token  in " + root.formatTokens(root.turnInputDisplayTokens()) + " · out " + root.formatTokens(root.turnOutputDisplayTokens()) + " · Σ " + root.formatTokens(root.turnTotalTokens())
                            color: root.activeTheme.subtle
                            font.pixelSize: 10
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideLeft
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: root.activeTheme.inputBg
                        border.color: root.activeTheme.buttonBorder
                        border.width: 1

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 1
                            width: Math.max(0, (parent.width - 2) * root.contextUsageRatio())
                            radius: 2
                            color: root.contextUsageColor()
                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                    }
                }
            }
        }

        // ── Resize handle (bottom-right) ───────────────────────────────────
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 4; anchors.bottomMargin: 4
            width: root.resizeHandle; height: root.resizeHandle
            radius: 4; color: "transparent"
            visible: !root.settingsOpen && !root.petPickerOpen

            MouseArea {
                id: resizeArea
                anchors.fill: parent; cursorShape: Qt.SizeFDiagCursor
                onPressed: (mouse) => {
                    const point = resizeArea.mapToItem(root, mouse.x, mouse.y)
                    root.resizing = true
                    root.resizeStartW = root.chatWidth; root.resizeStartH = root.chatHeight
                    root.resizeStartX = point.x; root.resizeStartY = point.y
                }
                onPositionChanged: (mouse) => {
                    if (root.resizing) {
                        const point = resizeArea.mapToItem(root, mouse.x, mouse.y)
                        const dw = point.x - root.resizeStartX, dh = point.y - root.resizeStartY
                        root.chatWidth = root.boundedNumber(root.resizeStartW + dw, root.chatMinWidth, root.maxAllowedChatWidth(), root.chatWidth)
                        root.chatHeight = root.boundedNumber(root.resizeStartH + dh, root.chatMinHeight, root.maxAllowedChatHeight(), root.chatHeight)
                    }
                }
                onReleased: { root.resizing = false; root.setChatPosition(root.chatX, root.chatY); root.saveSettings() }
            }
        }

        SessionPanel {
            id: sessionPanel
            opened: root.sessionPanelOpen && root.opened
            z: 20
            anchors.top: titleBar.bottom
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.rightMargin: 4
            panelWidth: root.petPickerGridW
            sessions: root.visibleSessions
            activeSessionId: root.activeSessionId
            backendLabels: root.backendLabels
            busy: root.busy
            theme: root.activeTheme
            onNewSessionRequested: root.newSession()
            onSelectSessionRequested: id => root.selectSession(id)
            onCloseRequested: root.sessionPanelOpen = false
        }

        PetPickerPanel {
            id: petPicker
            opened: root.petPickerOpen && root.opened
            z: 30
            anchors.top: titleBar.bottom
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.rightMargin: 4
            gridWidth: root.petPickerGridW
            rowHeight: root.petPickerRowH
            currentKind: root.petKind
            petKinds: root.petKinds
            petIcons: root.petIcons
            petLabels: root.petLabels
            petPreviewSources: root.petPreviewSources
            installBusy: root.petInstallBusy
            installStatus: root.petInstallStatus
            theme: root.activeTheme
            onSelectPetRequested: kind => root.requestPetSwitch(kind)
            onInstallCodexPetRequested: input => root.installCodexPetRequested(input)
            onCloseRequested: root.petPickerOpen = false
        }

        SettingsPanel {
            id: settingsPanel
            opened: root.settingsOpen && root.opened
            z: 20
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.rightMargin: 4
            panelWidth: root.settingsPanelWidth
            chatWidth: root.chatWidth
            chatHeight: root.chatHeight
            backendProfiles: root.backendProfiles
            activeBackendId: root.activeBackendId
            cfgAiBinary: root.cfgAiBinary
            cfgWorkingDirectory: root.cfgWorkingDirectory
            cfgBackendArgs: root.cfgBackendArgs
            statusText: root.settingsStatusText
            cfgPermissionMode: root.cfgPermissionMode
            cfgMaxMemory: root.cfgMaxMemory
            cfgFontSize: root.cfgFontSize
            theme: root.activeTheme
            onBackendSelected: backendId => root.switchBackend(backendId)
            onCfgPermissionModeChanged: { root.cfgPermissionMode = cfgPermissionMode; root.setActiveBackendField("permissionMode", cfgPermissionMode) }
            onCfgMaxMemoryChanged: { root.cfgMaxMemory = cfgMaxMemory; root.maxMemoryMessages = cfgMaxMemory }
            onCfgFontSizeChanged: root.cfgFontSize = cfgFontSize
            onSaveSettingsRequested: root.saveSettings()
            onClearMemoryRequested: root.clearAllSessions()
            onResetSettingsRequested: root.resetSettings()
            onCloseRequested: { root.settingsOpen = false; root.saveSettings() }
        }
    }

    Keys.onEscapePressed: {
        if (root.sessionPanelOpen || root.settingsOpen || root.petPickerOpen) {
            root.sessionPanelOpen = false; root.settingsOpen = false; root.petPickerOpen = false
        } else { root.opened = false }
    }

    // Keyboard shortcuts
    Keys.onPressed: event => {
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) { root.newSession(); event.accepted = true }
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) { root.clearMemory(); input.forceActiveFocus(); event.accepted = true }
    }
}
