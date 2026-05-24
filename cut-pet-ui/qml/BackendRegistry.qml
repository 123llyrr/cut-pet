import QtQuick

Item {
    id: root

    Config {
        id: config
    }

    property var profiles: []
    property string activeBackendId: defaultBackendId
    readonly property string defaultBackendId: "super-claude"

    function defaultProfiles() {
        return [
            {
                id: "super-claude",
                type: "super-claude",
                label: "Super Claude",
                binary: config.aiBinary,
                workingDirectory: config.aiWorkingDirectory,
                argsTemplate: "",
                permissionMode: config.aiPermissionMode,
                outputFormat: "stream-json",
                sessionMode: "local-memory",
                modelLabel: "Claude Code",
                contextTokens: 200000
            },
            {
                id: "codex",
                type: "codex",
                label: "Codex",
                binary: "codex",
                workingDirectory: config.homeDir,
                argsTemplate: "native app-server streaming",
                permissionMode: "",
                outputFormat: "stream-json",
                sessionMode: "local-memory",
                modelLabel: "Codex Auto",
                contextTokens: 128000
            },
            {
                id: "opencode",
                type: "opencode",
                label: "OpenCode",
                binary: "opencode",
                workingDirectory: config.homeDir,
                argsTemplate: "native SSE streaming",
                permissionMode: "",
                outputFormat: "stream-json",
                sessionMode: "local-memory",
                modelLabel: "OpenCode Auto",
                contextTokens: 128000
            }
        ]
    }

    function stringOr(value, fallback) {
        const text = String(value === undefined || value === null ? "" : value).trim()
        return text.length > 0 ? text : fallback
    }

    function isDeprecatedProfile(profile) {
        if (!profile)
            return false
        const id = String(profile.id || "").trim()
        const type = String(profile.type || "").trim()
        return id === "openclaw" || type === "openclaw"
    }

    function profileIndex(id) {
        const key = String(id || "")
        for (let i = 0; i < profiles.length; i++) {
            if (profiles[i].id === key)
                return i
        }
        return -1
    }

    function profileFor(id) {
        const index = profileIndex(id)
        return index >= 0 ? profiles[index] : null
    }

    function activeProfile() {
        return profileFor(activeBackendId) || profileFor(defaultBackendId) || defaultProfiles()[0]
    }

    function normalizeProfile(profile, fallback) {
        const source = profile || ({})
        const base = fallback || ({})
        const type = stringOr(source.type, stringOr(base.type, "generic-cli"))
        return {
            id: stringOr(source.id, stringOr(base.id, type)),
            type: type,
            label: stringOr(source.label, stringOr(base.label, typeLabel(type))),
            binary: stringOr(source.binary, stringOr(base.binary, type)),
            workingDirectory: stringOr(source.workingDirectory, stringOr(base.workingDirectory, config.homeDir)),
            argsTemplate: stringOr(source.argsTemplate, base.argsTemplate !== undefined ? String(base.argsTemplate) : "{prompt}"),
            permissionMode: String(source.permissionMode !== undefined ? source.permissionMode : (base.permissionMode || "")),
            outputFormat: stringOr(source.outputFormat, stringOr(base.outputFormat, type === "super-claude" ? "stream-json" : "plain")),
            sessionMode: stringOr(source.sessionMode, stringOr(base.sessionMode, "local-memory")),
            modelLabel: stringOr(source.modelLabel, stringOr(base.modelLabel, typeLabel(type) + " Auto")),
            contextTokens: Number(source.contextTokens !== undefined ? source.contextTokens : (base.contextTokens || 128000))
        }
    }

    function normalizeProfiles(savedProfiles, legacyBinary, legacyPermissionMode) {
        const defaults = defaultProfiles()
        const result = []
        const saved = savedProfiles && savedProfiles.length !== undefined ? savedProfiles : []

        for (let i = 0; i < defaults.length; i++) {
            let match = null
            for (let j = 0; j < saved.length; j++) {
                if (saved[j] && saved[j].id === defaults[i].id) {
                    match = saved[j]
                    break
                }
            }
            const normalized = normalizeProfile(match, defaults[i])
            if (normalized.id === "super-claude") {
                if ((!match || match.binary === undefined) && legacyBinary)
                    normalized.binary = String(legacyBinary)
                if ((!match || match.permissionMode === undefined) && legacyPermissionMode !== undefined)
                    normalized.permissionMode = String(legacyPermissionMode)
            }
            result.push(normalized)
        }

        for (let k = 0; k < saved.length; k++) {
            const custom = saved[k]
            if (!custom || !custom.id || isDeprecatedProfile(custom))
                continue
            let exists = false
            for (let n = 0; n < result.length; n++) {
                if (result[n].id === custom.id) {
                    exists = true
                    break
                }
            }
            if (!exists)
                result.push(normalizeProfile(custom, null))
        }
        return result
    }

    function typeLabel(type) {
        const value = String(type || "")
        if (value === "super-claude") return "Super Claude"
        if (value === "codex") return "Codex"
        if (value === "opencode") return "OpenCode"
        return "Generic CLI"
    }

    function labelFor(id) {
        const profile = profileFor(id)
        return profile ? profile.label : typeLabel(id)
    }

    function workingDirectory() {
        const profile = activeProfile()
        return stringOr(profile.workingDirectory, config.homeDir)
    }

    function splitArgs(text) {
        const value = String(text || "")
        const args = []
        let current = ""
        let quote = ""
        for (let i = 0; i < value.length; i++) {
            const ch = value[i]
            if (quote.length > 0) {
                if (ch === quote) quote = ""
                else current += ch
            } else if (ch === "'" || ch === "\"") {
                quote = ch
            } else if (/\s/.test(ch)) {
                if (current.length > 0) {
                    args.push(current)
                    current = ""
                }
            } else {
                current += ch
            }
        }
        if (current.length > 0)
            args.push(current)
        return args
    }

    function addPromptArgs(args, template, prompt) {
        const parts = splitArgs(template || "{prompt}")
        let usedPrompt = false
        for (let i = 0; i < parts.length; i++) {
            const part = parts[i]
            if (part.indexOf("{prompt}") >= 0) {
                args.push(part.split("{prompt}").join(prompt))
                usedPrompt = true
            } else {
                args.push(part)
            }
        }
        if (!usedPrompt)
            args.push(prompt)
    }

    function buildCommand(prompt, files, dirs) {
        const profile = activeProfile()
        if (profile.type === "codex") {
            const args = ["python3", config.backendStreamScriptPath, "codex", workingDirectory(), prompt]
            if (dirs && dirs.length > 0) {
                for (let i = 0; i < dirs.length; i++)
                    args.push(dirs[i])
            }
            return args
        }
        if (profile.type === "opencode") {
            const args = ["python3", config.backendStreamScriptPath, "opencode", workingDirectory(), prompt]
            if (dirs && dirs.length > 0) {
                for (let i = 0; i < dirs.length; i++)
                    args.push(dirs[i])
            }
            return args
        }
        const binary = stringOr(profile.binary, profile.type)
        if (profile.type === "super-claude") {
            const args = [binary, "--bare", "--no-session-persistence", "-p", "--verbose", "--output-format", "stream-json", "--include-partial-messages"]
            const perm = String(profile.permissionMode || "").trim()
            if (perm.length > 0)
                args.push("--permission-mode", perm)
            args.push(prompt)
            if (dirs && dirs.length > 0) {
                args.push("--add-dir")
                for (let i = 0; i < dirs.length; i++)
                    args.push(dirs[i])
            }
            return args
        }

        const genericArgs = [binary]
        addPromptArgs(genericArgs, profile.argsTemplate, prompt)
        return genericArgs
    }
}
