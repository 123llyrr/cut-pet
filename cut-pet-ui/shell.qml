import QtQuick
import Quickshell
import Quickshell.Wayland
import "qml"

Scope {
    id: root

    PetWindow {
        id: petWindow
    }

    ScreenshotSelectorWindow {
        screen: petWindow.screen
        visible: petWindow.screenshotSelectorActive
        eggSize: petWindow.eggSize
        onAccepted: region => petWindow.acceptScreenshotRegion(region)
        onCancelled: detail => petWindow.failScreenshot(detail)
    }
}
