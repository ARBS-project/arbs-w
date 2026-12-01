// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 (CC_TASK_UI2_S2 1, 2-4): checks of the ARBS-W page (counts on screen = counts from the table, RG-01 silence
// option gone, column split, host audio shown the other way round, Restore defaults refresh, bitrate row). Offscreen, mock
// singletons. No tier decision (Q3, Q5, counts) is fixed here - the table is the only source (EA-UI2-R-03); only the RG-01
// silence row is guarded on purpose. Also runs against table copies (run_qml_tests.ps1 -LayoutEdit).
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

        // rows placed on the page in a tier (loaded row items; a row may still hide itself, e.g. "Use Default" at the default)
        function placedRows(tier) {
            var n = 0
            walk(view.contentItem, function (it) {
                if (it.objectName && it.objectName.indexOf("row:") === 0 && it.rowTier === tier && it.status === Loader.Ready) n++
            })
            return n
        }

        function tierShown(tier) {
            var found = null
            walk(view.contentItem, function (it) { if (it.objectName === "tier:" + tier) found = it })
            return found !== null && found.visible
        }

        function tableCount(tier) {
            return Layout.rows.filter(function (r) { return r.tier === tier }).length
        }

        // the behaviour tests below need their row on screen; a row hidden in the table is skipped, not failed
        function needShown(key) {
            if (row(key) === undefined || row(key).tier === "hidden") skip(key + " is hidden in the table")
        }

        // counts on screen = counts computed from the table (EA-UI2-R-03: no fixed numbers, a one-row edit keeps this green)
        function test_counts() {
            compare(placedRows("basic"), tableCount("basic"), "basic rows placed")
            compare(placedRows("advanced"), tableCount("advanced"), "advanced rows placed")
            compare(placedRows("hidden"), 0, "hidden rows placed")
            verify(tierShown("basic"), "basic block shown (folded)")
            verify(!tierShown("advanced"), "advanced block hidden while folded")
            view.advancedExpanded = true
            wait(50)
            verify(tierShown("basic"), "basic block shown (open)")
            verify(tierShown("advanced"), "advanced block shown when open")
            compare(tableCount("basic") + tableCount("advanced") + tableCount("hidden"), Layout.rows.length)
        }

        // RG-01 SAFETY GUARD (intended, keep): the silence handling row stays hidden with fixed 4 and has no control on the
        // page. Moving "arbssilence" to basic/advanced in SettingsLayout.js fails here ON PURPOSE (motor noise while idle).
        function test_rg01_silence_row_stays_hidden_fixed_4() {
            compare(row("arbssilence").tier, "hidden")
            compare(row("arbssilence").fixed, 4)
            verify(view.rowComponents["arbssilence"] === undefined, "silence option removed (RG-01)")
            view.advancedExpanded = true
            wait(50)
            walk(view.contentItem, function (it) {
                if (it.text && it.visible) {
                    verify(it.text.indexOf("Silence") < 0 && it.text.indexOf("keepalive") < 0, it.text)
                }
            })
        }

        // two columns: every section with rows of the tier appears once, in screen order, left part then right part,
        // split where the row counts of the two columns are closest - all computed from the table
        function test_section_columns() {
            ["basic", "advanced"].forEach(function (tier) {
                var expected = Layout.sections.filter(function (s) {
                    return Layout.rows.some(function (r) { return r.section === s && r.tier === tier })
                })
                var left = view.sectionsForColumn(tier, 0)
                var right = view.sectionsForColumn(tier, 1)
                compare(left.concat(right), expected, tier)
                if (expected.length >= 2) {
                    verify(left.length > 0 && right.length > 0, tier + ": both columns used")
                    var n = function (secs) {
                        return Layout.rows.filter(function (r) { return r.tier === tier && secs.indexOf(r.section) >= 0 }).length
                    }
                    var diff = Math.abs(n(left) - n(right))
                    for (var k = 1; k < expected.length; k++) {
                        verify(diff <= Math.abs(n(expected.slice(0, k)) - n(expected.slice(k))), tier + ": split " + k + " is closer")
                    }
                }
            })
        }

        // UI2: "Play audio on the host PC too" = playAudioOnHost as is (upstream showed "Mute host PC speakers" = !value)
        function test_host_audio_shown_reversed() {
            needShown("hostaudio")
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
            needShown("arbsamp")
            needShown("arbstrigger")
            needShown("arbs_restore_defaults")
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
            needShown("bitrate")
            needShown("autoadjustbitrate")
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
