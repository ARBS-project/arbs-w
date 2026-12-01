// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2: offscreen picture of the settings view (mock StreamingPreferences, no registry or files besides the PNGs).
// Run by app/arbs/tests/run_qml_tests.ps1 -Capture; the PNGs land next to this file in the work copy.
import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Controls.Material 2.2
import QtTest 1.2
import "../gui"

Item {
    id: root
    width: 1280
    height: 900

    Rectangle {
        id: page
        color: "#303030"   // main.qml Material 2 background
        width: root.width
        height: Math.max(200, view.contentHeight)
        SettingsView {
            id: view
            width: parent.width
            height: parent.height
            interactive: false
        }
    }

    TestCase {
        name: "Capture"
        when: windowShown

        function grabTo(name) {
            var done = false
            var ok = false
            wait(300)
            page.height = Math.max(200, view.contentHeight)
            wait(200)
            page.grabToImage(function (r) { ok = r.saveToFile(Qt.resolvedUrl(name).toString().replace(/^file:\/\/\//, "")); done = true })
            tryVerify(function () { return done }, 10000)
            verify(ok, name)
        }

        function test_1_basic() {
            grabTo("settings-basic.png")
        }

        // new view only: open the folded "Advanced" part (the 0.1.2 view has no such button)
        function test_2_advanced() {
            if (typeof view.advancedExpanded === "undefined") {
                skip("no advanced toggle (0.1.2 view)")
            }
            view.advancedExpanded = true
            grabTo("settings-advanced.png")
        }
    }
}
