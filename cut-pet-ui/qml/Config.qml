import QtQuick
import Quickshell

QtObject {
    id: root

    function envOr(name, fallback) {
        const value = String(Quickshell.env(name) || "").trim()
        return value.length > 0 ? value : fallback
    }

    function pathFromUrl(url) {
        const value = String(url)
        return decodeURIComponent(value.startsWith("file://") ? value.slice(7) : value)
    }

    function stripTrailingSlash(value) {
        return value.endsWith("/") ? value.slice(0, value.length - 1) : value
    }

    function parentDir(value) {
        const path = stripTrailingSlash(value)
        const index = path.lastIndexOf("/")
        return index > 0 ? path.slice(0, index) : path
    }

    readonly property string homeDir: envOr("HOME", "/tmp")
    readonly property string configHome: envOr("XDG_CONFIG_HOME", homeDir + "/.config")
    readonly property string configDir: configHome + "/cut-pet"
    readonly property string shellDir: stripTrailingSlash(pathFromUrl(Quickshell.shellDir))
    readonly property string projectRoot: envOr("CUT_PET_ROOT", parentDir(shellDir))
    readonly property string helperDir: envOr("CUT_PET_HELPER_DIR", projectRoot + "/scripts")

    readonly property string statePath: configDir + "/state.json"
    readonly property string memoryPath: configDir + "/conversation.json"
    readonly property string screenshotDir: configDir + "/screenshots"
    readonly property string screenshotScriptPath: envOr("CUT_PET_SCREENSHOT_SCRIPT", helperDir + "/capture-screenshot.sh")
    readonly property string cursorHelperPath: envOr("CUT_PET_CURSOR_HELPER", helperDir + "/cursorpos-helper.py")
    readonly property string killProcessTreeScriptPath: envOr("CUT_PET_KILL_PROCESS_TREE", helperDir + "/kill-process-tree.sh")
    readonly property string codexInstallScriptPath: envOr("CUT_PET_CODEX_INSTALL", helperDir + "/install-codex-pet.py")
    readonly property string backendStreamScriptPath: envOr("CUT_PET_BACKEND_STREAM", helperDir + "/backend-stream.py")
    readonly property string codexConfigPath: homeDir + "/.codex/config.toml"
    readonly property string codexModelsCachePath: homeDir + "/.codex/models_cache.json"
    readonly property string opencodeConfigPath: configHome + "/opencode/opencode.jsonc"

    readonly property string aiBinary: envOr("CUT_PET_AI_BIN", "super-claude-code")
    readonly property string aiWorkingDirectory: envOr("CUT_PET_AI_WORKDIR", homeDir)
    readonly property string aiPermissionMode: envOr("CUT_PET_AI_PERMISSION_MODE", "")
    readonly property string aiModelLabel: envOr("CUT_PET_AI_MODEL", envOr("ANTHROPIC_MODEL", envOr("CLAUDE_MODEL", envOr("CLAUDE_CODE_MODEL", ""))))
    readonly property int screenshotTimeoutMs: 10000
}
