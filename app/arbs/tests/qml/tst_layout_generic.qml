// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 (CC_TASK_UI2_S2 2-4): rules that hold for ANY settings layout table, so the same file also runs against
// copies of SettingsLayout.js with one row changed (run_qml_tests.ps1 -LayoutEdit). Offscreen, mock singletons.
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
        name: "LayoutGeneric"
        when: windowShown

        property var view: null

        function init() {
            StreamingPreferences.restoreArbsDefaults()
            view = createTemporaryObject(viewComp, root)
            verify(view !== null, "SettingsView created")
            wait(50)
        }

        function walk(item, fn) {
            fn(item)
            for (var i = 0; i < item.children.length; i++) {
                walk(item.children[i], fn)
            }
        }

        function rowLoaders() {
            var out = []
            walk(view.contentItem, function (it) {
                if (it.objectName && it.objectName.indexOf("row:") === 0) out.push(it)
            })
            return out
        }

        function ancestorWithPrefix(item, prefix) {
            while (item) {
                if (item.objectName && item.objectName.indexOf(prefix) === 0) return item
                item = item.parent
            }
            return null
        }

        function isControl(it) {
            return it instanceof AbstractButton || it instanceof ComboBox || it instanceof Slider || it instanceof TextField
        }

        function shownTexts() {
            var out = []
            walk(view.contentItem, function (it) {
                if (!it.visible) return
                if ((it instanceof Label || it instanceof AbstractButton) && it.text) out.push(it.text)
                if (it instanceof GroupBox && it.title) out.push(it.title)
                if (it instanceof ComboBox) {
                    for (var i = 0; i < it.count; i++) out.push(it.textAt(i))
                }
            })
            return out
        }

        function test_table_rules() {
            var keys = {}
            var ids = {}
            verify(Layout.rows.length > 0)
            for (var i = 0; i < Layout.rows.length; i++) {
                var r = Layout.rows[i]
                verify(Layout.sections.indexOf(r.section) >= 0, r.key + " section " + r.section)
                verify(Layout.tiers.indexOf(r.tier) >= 0, r.key + " tier " + r.tier)
                verify(r.order > 0, r.key + " order")
                verify(r.label_key.length > 0, r.key + " label_key")
                verify(r.tier === "hidden" || r.fixed === null, r.key + ": fixed only on hidden rows")
                var parts = r.key.split("/")
                for (var j = 0; j < parts.length; j++) {
                    verify(keys[parts[j]] === undefined, "key twice: " + parts[j])
                    keys[parts[j]] = true
                }
                verify(ids[r.common_id] === undefined, "common_id twice: " + r.common_id)
                ids[r.common_id] = true
            }
        }

        // every key in the component registry is a table key (no control outside the table)
        function test_registry_keys_in_table() {
            var tableKeys = Layout.rows.map(function (r) { return r.key })
            var regKeys = Object.keys(view.rowComponents)
            for (var i = 0; i < regKeys.length; i++) {
                verify(tableKeys.indexOf(regKeys[i]) >= 0, "component without table row: " + regKeys[i])
            }
        }

        // non-hidden row = exactly one instance, in the group of its tier and section; hidden row = none
        function test_rows_placed() {
            view.advancedExpanded = true
            wait(50)
            var loaders = rowLoaders()
            for (var i = 0; i < Layout.rows.length; i++) {
                var r = Layout.rows[i]
                var found = loaders.filter(function (l) { return l.rowKey === r.key })
                if (r.tier === "hidden") {
                    compare(found.length, 0, "hidden row on screen: " + r.key)
                    continue
                }
                compare(found.length, 1, "row instances: " + r.key)
                compare(found[0].status, Loader.Ready, "component for " + r.key)
                var group = ancestorWithPrefix(found[0], "section:")
                verify(group !== null, "group of " + r.key)
                compare(group.objectName, "section:" + r.tier + ":" + r.section, "group of " + r.key)
            }
            compare(loaders.length, Layout.rows.filter(function (r) { return r.tier !== "hidden" }).length)
        }

        // every control on the page belongs to a table row (except the "Advanced Settings" fold button)
        function test_no_controls_outside_table() {
            view.advancedExpanded = true
            wait(50)
            var stray = []
            var controls = 0
            walk(view.contentItem, function (it) {
                if (!isControl(it)) return
                controls++
                if (it.objectName === "advancedToggle") return
                if (ancestorWithPrefix(it, "row:") === null) stray.push(it.toString() + " " + (it.text || ""))
            })
            verify(controls > 0)
            compare(stray.length, 0, "controls outside the table: " + stray.join(", "))
        }

        function test_advanced_fold() {
            var toggle = null
            walk(view.contentItem, function (it) { if (it.objectName === "advancedToggle") toggle = it })
            verify(toggle !== null && toggle.visible, "fold button")
            compare(view.advancedExpanded, false, "folded at start")
            var loaders = rowLoaders()
            function shown(tier) {
                return loaders.filter(function (l) { return l.rowTier === tier && l.visible }).length
            }
            var advancedRows = Layout.rows.filter(function (r) { return r.tier === "advanced" }).length
            compare(shown("advanced"), 0, "advanced rows hidden while folded")
            verify(shown("basic") > 0, "basic rows shown")
            mouseClick(toggle)
            wait(50)
            compare(view.advancedExpanded, true, "opened by the button")
            verify(advancedRows === 0 || shown("advanced") > 0, "advanced rows shown when open")
            mouseClick(toggle)
            wait(50)
            compare(view.advancedExpanded, false, "closed by the button")
            compare(shown("advanced"), 0, "advanced rows hidden again")
        }

        // no ASB wording or development stage marks on the page (the ASB notice stays in NOTICE-ARBS.md)
        function test_no_dev_words() {
            view.advancedExpanded = true
            wait(50)
            var texts = shownTexts()
            verify(texts.length > 20)
            for (var i = 0; i < texts.length; i++) {
                verify(texts[i].indexOf("ASB") < 0, "ASB in: " + texts[i])
                verify(!/\b[AB]\d-\d/.test(texts[i]), "stage mark in: " + texts[i])
            }
        }
    }
}
