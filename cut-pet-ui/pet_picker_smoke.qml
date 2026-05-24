import QtQuick
import Quickshell
import "qml" as CutPet

Scope {
    id: root
    property string selectedKind: ""

    CutPet.Config {
        id: smokeConfig
    }

    CutPet.PetRegistry {
        id: petRegistry
    }

    Item {
        width: 800
        height: 600

        CutPet.ChatOverlay {
            id: overlay
            opened: true
            petKind: "bunny"
            petKinds: petRegistry.petKinds
            petIcons: petRegistry.petIcons
            petLabels: petRegistry.petLabels
            petPreviewSources: petRegistry.petPreviewSources
            memoryPath: "/tmp/opencode/cut-pet-smoke-conversation.json"
            settingsPath: "/tmp/opencode/cut-pet-smoke-ui-settings.json"
            onSwitchPetRequested: kind => {
                root.selectedKind = kind
                petKind = kind
            }
        }

        CutPet.CodexPetSprite {
            id: codexSprite
            size: 128
            petKind: "orapebble"
            stateName: "idle"
            load: true
            visible: false
        }
    }

    Timer {
        interval: 180
        running: true
        repeat: false
        onTriggered: {
            overlay.togglePetPicker()
            if (!overlay.petPickerOpen) {
                console.log("PET_PICKER_SMOKE=fail-open")
                Qt.quit()
                return
            }

            overlay.chatWidth = 420
            overlay.chatHeight = 360
            overlay.requestPetSwitch("orapebble")
            overlay.switchBackend("codex")
            const backendOk = overlay.activeBackendId === "codex"
                && overlay.activeSessionId.length > 0
                && overlay.visibleSessions.length > 0
                && overlay.visibleSessions[0].backendId === "codex"
                && overlay.cfgAiBinary === "codex"
                && overlay.cfgWorkingDirectory === smokeConfig.homeDir
                && overlay.cfgBackendArgs === "native app-server streaming"
            overlay.setChatPosition(220, 180)
            const moved = overlay.chatX === 220 && overlay.chatY === 180
            overlay.setChatPosition(-999, -999)
            const clamped = overlay.chatX === 16 && overlay.chatY === 16
            const scriptPathsOk = smokeConfig.cursorHelperPath.indexOf("qrc:") !== 0
                && smokeConfig.cursorHelperPath.indexOf("/scripts/cursorpos-helper.py") > 0
                && smokeConfig.screenshotScriptPath.indexOf("/scripts/capture-screenshot.sh") > 0
            const codexSpriteOk = codexSprite.imageReady
            overlay.recordInputHistory("first prompt")
            overlay.recordInputHistory("second prompt")
            overlay.setInputFromHistory("draft prompt")
            const historyOk = overlay.navigateInputHistory(-1) && overlay.inputText === "second prompt"
                && overlay.navigateInputHistory(-1) && overlay.inputText === "first prompt"
                && overlay.navigateInputHistory(1) && overlay.inputText === "second prompt"
                && overlay.navigateInputHistory(1) && overlay.inputText === "draft prompt"
            const themeStart = overlay.activeThemeId
            overlay.cycleTheme()
            const themeOk = overlay.activeThemeId !== themeStart && overlay.activeTheme.label.length > 0
            const highlighted = overlay.renderMarkdown("```js\nconst value = 42\nfunction test() { return value }\n```")
            const highlightOk = highlighted.indexOf(overlay.themeColor("syntaxKeyword")) >= 0 && highlighted.indexOf(overlay.themeColor("syntaxNumber")) >= 0 && highlighted.indexOf(overlay.themeColor("syntaxFunction")) >= 0
            const roleColorsOk = overlay.renderTranscriptMessage("user", "hello", false, null).indexOf(overlay.themeColor("userBg")) >= 0
                && overlay.renderTranscriptMessage("assistant", "hello", false, null).indexOf(overlay.themeColor("aiBg")) >= 0
            overlay.ingestUsage({ input_tokens: 12, output_tokens: 5 })
            const modelDetectOk = overlay.tomlStringValue("model = \"gpt-5.5\"", "model") === "gpt-5.5"
                && overlay.modelLabelFromSlug("openai/gpt-5.5") === "GPT-5.5 · OpenAI"
                && overlay.modelLabelFromSlug("anthropic/claude-sonnet-4-5") === "Claude Sonnet 4.5 · Anthropic"
                && overlay.parseOpenCodeModel("{\n  // comment\n  \"model\": \"anthropic/claude-sonnet-4-5\",\n}") === "anthropic/claude-sonnet-4-5"
            overlay.ingestModelInfo('{"backend":"opencode","model":"gpt-5.5","provider":"openai","variant":"xhigh","modelLabel":"GPT-5.5 · OpenAI · xhigh"}')
            const runtimeModelOk = overlay.detectedOpenCodeModelLabel === "GPT-5.5 · OpenAI · xhigh"
            const usageOk = overlay.activeModelLabel().length > 0
                && overlay.contextWindowTokens() > 0
                && overlay.estimateTokens("hello 世界") > 0
                && overlay.contextUsedTokens() > 0
                && overlay.turnInputTokens === 12
                && overlay.turnOutputDisplayTokens() === 5
                && overlay.usageLabel() === "实际"
            overlay.currentUserPrompt = "commit user"
            overlay.rawAnswerText = "commit assistant response"
            overlay.visibleAnswerText = "commit"
            overlay.pendingAssistantCommit = true
            overlay.finishAssistantCommit()
            const deferredCommitOk = overlay.pendingAssistantCommit && overlay.currentUserPrompt === "commit user"
            overlay.visibleAnswerText = overlay.rawAnswerText
            overlay.finishAssistantCommit()
            const committedOk = !overlay.pendingAssistantCommit && overlay.currentUserPrompt === "" && overlay.messages.length >= 2 && overlay.messages[overlay.messages.length - 1].content === "commit assistant response"

            if (root.selectedKind === "orapebble" && overlay.petKind === "orapebble" && !overlay.petPickerOpen && moved && clamped && scriptPathsOk && codexSpriteOk && backendOk && historyOk && themeOk && highlightOk && roleColorsOk && modelDetectOk && runtimeModelOk && usageOk && deferredCommitOk && committedOk)
                console.log("PET_PICKER_SMOKE=pass")
            else
                console.log("PET_PICKER_SMOKE=fail selected=" + root.selectedKind + " kind=" + overlay.petKind + " open=" + overlay.petPickerOpen + " moved=" + moved + " clamped=" + clamped + " codex=" + codexSpriteOk + " backend=" + backendOk + " history=" + historyOk + " theme=" + themeOk + " highlight=" + highlightOk + " roleColors=" + roleColorsOk + " modelDetect=" + modelDetectOk + " runtimeModel=" + runtimeModelOk + " usage=" + usageOk + " deferred=" + deferredCommitOk + " committed=" + committedOk + " activeBackend=" + overlay.activeBackendId + " cursorPath=" + smokeConfig.cursorHelperPath)
            Qt.quit()
        }
    }
}
