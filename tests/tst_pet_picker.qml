import QtQuick 2.15
import QtTest 1.3
import "../cut-pet-ui/qml" as CutPet

TestCase {
    name: "PetPickerFlow"
    width: 800
    height: 600
    when: windowShown

    CutPet.PetPickerPanel {
        id: picker
        opened: true
        currentKind: "bunny"
        petKinds: ["bunny", "cat", "chick"]
        petIcons: ({ bunny: "B", cat: "C", chick: "K" })
        petLabels: ({ bunny: "兔兔", cat: "猫猫", chick: "小鸡" })
        property string selectedKind: ""

        onSelectPetRequested: kind => {
            selectedKind = kind
            currentKind = kind
        }
    }

    function init() {
        picker.opened = true
        picker.currentKind = "bunny"
        picker.selectedKind = ""
    }

    function test_selectsPet() {
        picker.requestSelect("cat")
        compare(picker.selectedKind, "cat")
        compare(picker.currentKind, "cat")
    }

    function test_closeEmitsClose() {
        let closed = false
        picker.closeRequested.connect(function() { closed = true })
        picker.requestClose()
        verify(closed)
    }

    function test_invalidPetIsIgnored() {
        picker.requestSelect("dragon")
        compare(picker.selectedKind, "")
        compare(picker.currentKind, "bunny")
    }
}
