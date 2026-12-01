// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 (CC_TASK_UI2_S2 1, 2-4): checks of the ARBS-W 0.1.3 table and page (counts, RG-01 silence option gone,
// host audio shown the other way round, Restore defaults refresh, bitrate row). Offscreen, mock singletons.
import QtQuick 2.9
import QtQuick.Controls 2.2
import QtTest 1.2
import StreamingPreferences 1.0
import "../gui"
import "../gui/SettingsLayout.js" as Layout

Item {
    id: root
    width: 1280
    height: 900

    Component {
        id: viewComp
        SettingsView {
            width: 1280
            height: 900
        }
    }

    TestCase {
        name: "LayoutW013"
        when: windowShown

        property var view: null

        function init() {
            StreamingPreferences.restoreArbsDefaults()
            StreamingPreferences.playAudioOnHost = false
            StreamingPreferences.width = 1920
            StreamingPreferences.height = 1080
            StreamingPreferences.fps = 60
            StreamingPreferences.bitrateKbps = 20000
            StreamingPreferences.autoAdjustBitrate = true
            view = createTemporaryObject(viewComp, root)
            verify(view !== null)
            wait(50)
        }

        function walk(item, fn) {
            fn(item)
            for (var i = 0; i < item.children.length; i++) walk(item.children[i], fn)
        }

        function rowItem(key) {
            var found = null
            walk(view.contentItem, function (it) { if (it.objectName === "row:" + key) found = it })
            return found ? found.item : null
        }

        function first(item, type) {
            var found = null
            walk(item, function (it) { if (found === null && it instanceof type) found = it })
            return found
        }

        function row(key) {
            return Layout.rows.filter(function (r) { return r.key === key })[0]
        }

        function test_counts() {
            var n = { basic: 0, advanced: 0, hidden: 0 }
            Layout.rows.forEach(function (r) { n[r.tier]++ })
            compare(Layout.rows.length, 54)
            compare(n.basic, 14)
            compare(n.advanced, 37)
            compare(n.hidden, 3)
        }

        function test_hidden_rows() {
            compare(row("arbssilence").tier, "hidden")
            compare(row("arbssilence").fixed, 4)
            compare(row("richpresence").fixed, true)
            compare(row("renderer").fixed, 0)
            verify(view.rowComponents["arbssilence"] === undefined, "silence option removed (RG-01)")
            view.advancedExpanded = true
            wait(50)
            walk(view.contentItem, function (it) {
                if (it.text && it.visible) {
                    verify(it.text.indexOf("Silence") < 0 && it.text.indexOf("keepalive") < 0, it.text)
                }
            })
        }

        // CC_TASK_UI2_S2 Q3: strength, trigger vibration, trigger strength (+ status, Restore defaults) basic; tuning advanced
        function test_haptics_tiers() {
            ["arbs_status", "arbsamp", "arbstrigger", "arbstriggerstrength", "arbs_restore_defaults"].forEach(function (k) {
                compare(row(k).tier, "basic", k)
                compare(row(k).section, "controller", k)
            })
            ;["arbsgain", "arbsgate", "arbscurve", "arbstaps", "arbsjitterfixed"].forEach(function (k) {
                compare(row(k).tier, "advanced", k)
                compare(row(k).section, "controller", k)
            })
            compare(row("gameopts").tier, "advanced")  // Q5
        }

        function test_section_columns() {
            compare(view.sectionsForColumn("basic", 0), ["display"])
            compare(view.sectionsForColumn("basic", 1), ["controller", "audio", "about"])
            compare(view.sectionsForColumn("advanced", 0), ["display", "controller"])
            compare(view.sectionsForColumn("advanced", 1), ["audio", "input", "connection", "diagnostics", "about"])
        }

        // UI2: "Play audio on the host PC too" = playAudioOnHost as is (upstream showed "Mute host PC speakers" = !value)
        function test_host_audio_shown_reversed() {
            var cb = rowItem("hostaudio")
            verify(cb !== null)
            compare(cb.checked, false)
            StreamingPreferences.playAudioOnHost = true
            compare(cb.checked, true)
            view.advancedExpanded = true
            wait(50)
            mouseClick(cb)
            compare(StreamingPreferences.playAudioOnHost, false)
        }

        function test_restore_defaults_refreshes_rows() {
            var amp = first(rowItem("arbsamp"), ComboBox)
            var trig = rowItem("arbstrigger")
            StreamingPreferences.arbsAmp = 40
            StreamingPreferences.arbsTrigger = false
            compare(amp.currentText, "40")
            compare(trig.checked, false)
            var btn = first(rowItem("arbs_restore_defaults"), Button)
            mouseClick(btn)
            compare(StreamingPreferences.arbsAmp, 127)
            compare(StreamingPreferences.arbsSilence, 4)
            compare(amp.currentIndex, amp.count - 1)
            compare(trig.checked, true)
        }

        function test_bitrate_row_follows_prefs() {
            var slider = first(rowItem("bitrate"), Slider)
            compare(slider.value, 20000)
            StreamingPreferences.bitrateKbps = 35000
            compare(slider.value, 35000)
            wait(50)
            var loader = null
            walk(view.contentItem, function (it) { if (it.objectName === "row:autoadjustbitrate") loader = it })
            verify(loader.visible, "Use Default shown when the bitrate differs")
            mouseClick(first(loader.item, Button))
            compare(StreamingPreferences.bitrateKbps, 20000)
            compare(StreamingPreferences.autoAdjustBitrate, true)
            compare(slider.value, 20000)
            verify(!loader.visible, "Use Default hidden at the default")
        }
    }
}
