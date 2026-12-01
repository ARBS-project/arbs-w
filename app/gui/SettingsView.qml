import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.2
import QtQuick.Window 2.2

import StreamingPreferences 1.0
import ComputerManager 1.0
import SdlGamepadKeyNavigation 1.0
import SystemProperties 1.0

import "SettingsLayout.js" as SettingsLayout

// ARBS-W UI2 (CC_TASK_UI2_S2): the page is built from the layout table in SettingsLayout.js. Each table row names a
// setting (key), its section, its tier (basic / advanced / hidden) and its order; this file only holds one component per
// key (rowComponents below). To move or hide an option, edit its row in SettingsLayout.js - not this file.
// Page = the basic rows section by section (two columns), then the folded "Advanced Settings" with the advanced rows,
// again section by section. Hidden rows are not shown; their fixed value is applied by StreamingPreferences::reload().
Flickable {
    id: settingsPage
    objectName: qsTr("Settings")

    signal languageChanged()

    // the table (tests replace it with an edited copy)
    property var layoutRows: SettingsLayout.rows
    property var layoutSections: SettingsLayout.sections
    property bool advancedExpanded: false
    // first control for gamepad navigation (set by the resolution row)
    property Item firstFocusItem: null

    boundsBehavior: Flickable.OvershootBounds

    contentWidth: settingsPage.width
    contentHeight: pageColumn.height

    ScrollBar.vertical: ScrollBar {
        anchors {
            left: parent.right
            leftMargin: -10
        }
    }

    function isChildOfFlickable(item) {
        while (item) {
            if (item.parent === contentItem) {
                return true
            }

            item = item.parent
        }
        return false
    }

    NumberAnimation on contentY {
        id: autoScrollAnimation
        duration: 100
    }

    Window.onActiveFocusItemChanged: {
        var item = Window.activeFocusItem
        if (item) {
            // Ignore non-child elements like the toolbar buttons
            if (!isChildOfFlickable(item)) {
                return
            }

            // Map the focus item's position into our content item's coordinate space
            var pos = item.mapToItem(contentItem, 0, 0)

            // Ensure some extra space is visible around the element we're scrolling to
            var scrollMargin = height > 100 ? 50 : 0

            if (pos.y - scrollMargin < contentY) {
                autoScrollAnimation.from = contentY
                autoScrollAnimation.to = Math.max(pos.y - scrollMargin, 0)
                autoScrollAnimation.start()
            }
            else if (pos.y + item.height + scrollMargin > contentY + height) {
                autoScrollAnimation.from = contentY
                autoScrollAnimation.to = Math.min(pos.y + item.height + scrollMargin - height, contentHeight - height)
                autoScrollAnimation.start()
            }
        }
    }

    StackView.onActivated: {
        // This enables Tab and BackTab based navigation rather than arrow keys.
        // It is required to shift focus between controls on the settings page.
        SdlGamepadKeyNavigation.setUiNavMode(true)

        // Highlight the first item if a gamepad is connected
        if (SdlGamepadKeyNavigation.getConnectedGamepads() > 0 && firstFocusItem) {
            firstFocusItem.forceActiveFocus(Qt.TabFocus)
        }
    }

    StackView.onDeactivating: {
        SdlGamepadKeyNavigation.setUiNavMode(false)

        // Save the prefs so the Session can observe the changes
        StreamingPreferences.save()
    }

    Component.onDestruction: {
        // Also save preferences on destruction, since we won't get a
        // deactivating callback if the user just closes Moonlight
        StreamingPreferences.save()
    }

    // ---- layout helpers -------------------------------------------------------------------------------------------

    function sectionTitle(section) {
        switch (section) {
        case "display": return qsTr("Display")
        case "controller": return qsTr("Controller · APEX")
        case "audio": return qsTr("Audio")
        case "input": return qsTr("Input")
        case "connection": return qsTr("Connection")
        case "diagnostics": return qsTr("Diagnostics · logs")
        case "about": return qsTr("About")
        }
        return section
    }

    // rows of one section and tier, by "order" (ties keep the table order)
    function rowsFor(section, tier) {
        var out = []
        for (var i = 0; i < layoutRows.length; i++) {
            var r = layoutRows[i]
            if (r.section === section && r.tier === tier) {
                out.push({ row: r, index: i })
            }
        }
        out.sort(function (a, b) { return a.row.order !== b.row.order ? a.row.order - b.row.order : a.index - b.index })
        return out.map(function (x) { return x.row })
    }

    // sections that have rows in this tier, in the fixed section order
    function sectionsFor(tier) {
        var out = []
        for (var i = 0; i < layoutSections.length; i++) {
            if (rowsFor(layoutSections[i], tier).length > 0) {
                out.push(layoutSections[i])
            }
        }
        return out
    }

    // two columns: the first sections go left, the rest right (reading order kept), split where the row counts are closest
    function sectionsForColumn(tier, column) {
        var secs = sectionsFor(tier)
        if (secs.length < 2) {
            return column === 0 ? secs : []
        }
        var counts = secs.map(function (s) { return rowsFor(s, tier).length })
        var total = counts.reduce(function (a, b) { return a + b }, 0)
        var best = 1
        var bestDiff = -1
        var left = 0
        for (var k = 1; k < secs.length; k++) {
            left += counts[k - 1]
            var diff = Math.abs(total - 2 * left)
            if (bestDiff < 0 || diff < bestDiff) {
                bestDiff = diff
                best = k
            }
        }
        return column === 0 ? secs.slice(0, best) : secs.slice(best)
    }

    function bitrateMax() {
        return StreamingPreferences.unlockBitrate ? 500000 : 150000
    }

    function defaultBitrate() {
        return StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height,
                                                      StreamingPreferences.fps, StreamingPreferences.enableYUV444)
    }

    // key in SettingsLayout.js -> component. Every row that is not hidden needs one (tests check both directions).
    // The silence option (arbssilence) has no component on purpose: it was removed (RG-01), the table keeps it hidden at 4.
    property var rowComponents: ({
        "width/height": resolutionRow,
        "fps": fpsRow,
        "bitrate": bitrateRow,
        "autoadjustbitrate": bitrateDefaultRow,
        "windowmode": windowModeRow,
        "vsync": vsyncRow,
        "framepacing": framePacingRow,
        "hdr": hdrRow,
        "videodec": decoderRow,
        "videocfg": codecRow,
        "renderer": rendererRow,
        "yuv444": yuv444Row,
        "unlockbitrate": unlockBitrateRow,
        "uidisplaymode": uiDisplayModeRow,
        "keepawake": keepAwakeRow,
        "audiocfg": audioConfigRow,
        "hostaudio": hostAudioRow,
        "muteonfocusloss": muteOnFocusLossRow,
        "gameopts": gameOptsRow,
        "quitAppAfter": quitAppAfterRow,
        "language": languageRow,
        "connwarnings": connWarningsRow,
        "confwarnings": confWarningsRow,
        "richpresence": richPresenceRow,
        "mouseacceleration": absoluteMouseRow,
        "capturesyskeys": captureSysKeysRow,
        "abstouchmode": absoluteTouchRow,
        "swapmousebuttons": swapMouseButtonsRow,
        "reversescroll": reverseScrollRow,
        "swapfacebuttons": swapFaceButtonsRow,
        "multicontroller": singleControllerRow,
        "gamepadmouse": gamepadMouseRow,
        "backgroundgamepad": backgroundGamepadRow,
        "mdns": mdnsRow,
        "detectnetblocking": detectNetBlockingRow,
        "showperfoverlay": perfOverlayRow,
        "arbs_status": arbsStatusRow,
        "arbsamp": arbsAmpRow,
        "arbsgain": arbsGainRow,
        "arbsgate": arbsGateRow,
        "arbscurve": arbsCurveRow,
        "arbstaps": arbsTapsRow,
        "arbsjitterfixed": arbsJitterRow,
        "arbstrigger": arbsTriggerRow,
        "arbstriggerstrength": arbsStrengthRow,
        "arbsapexonly": arbsApexOnlyRow,
        "arbsapexfirst": arbsApexFirstRow,
        "arbsverboselog": arbsVerboseRow,
        "arbs_restore_defaults": arbsRestoreRow,
        "arbs_open_log": arbsOpenLogRow,
        "checkforupdates": checkForUpdatesRow,
        "arbs_about": arbsAboutRow,
        "arbs_project_page": arbsProjectPageRow
    })

    // ---- page -----------------------------------------------------------------------------------------------------

    Column {
        id: pageColumn
        width: settingsPage.width

        Repeater {
            model: ["basic", "advanced"]

            delegate: Column {
                id: tierBlock
                property string tierName: modelData
                width: pageColumn.width

                Button {
                    objectName: "advancedToggle"
                    visible: tierBlock.tierName === "advanced"
                    x: 10
                    flat: true
                    font.pointSize: 12
                    text: (settingsPage.advancedExpanded ? "▼  " : "▶  ") + qsTr("Advanced Settings")
                    onClicked: settingsPage.advancedExpanded = !settingsPage.advancedExpanded
                }

                Row {
                    objectName: "tier:" + tierBlock.tierName
                    visible: tierBlock.tierName === "basic" || settingsPage.advancedExpanded
                    width: parent.width

                    Repeater {
                        model: [0, 1]

                        delegate: Column {
                            id: sectionColumn
                            property int columnIndex: modelData
                            padding: 10
                            rightPadding: columnIndex === 1 ? 20 : 10
                            width: settingsPage.width / 2
                            spacing: 15

                            Repeater {
                                model: settingsPage.sectionsForColumn(tierBlock.tierName, sectionColumn.columnIndex)

                                delegate: GroupBox {
                                    id: sectionBox
                                    property string sectionId: modelData
                                    objectName: "section:" + tierBlock.tierName + ":" + sectionId
                                    width: (sectionColumn.width - (sectionColumn.leftPadding + sectionColumn.rightPadding))
                                    padding: 12
                                    title: "<font color=\"skyblue\">" + settingsPage.sectionTitle(sectionId) + "</font>"
                                    font.pointSize: 12

                                    Column {
                                        anchors.fill: parent
                                        spacing: 5

                                        Repeater {
                                            model: settingsPage.rowsFor(sectionBox.sectionId, tierBlock.tierName)

                                            delegate: Loader {
                                                property var row: modelData
                                                property string rowKey: row.key
                                                property string rowTier: row.tier
                                                property string rowSection: row.section
                                                objectName: "row:" + row.key
                                                width: parent.width
                                                sourceComponent: settingsPage.rowComponents[row.key] || null
                                                // a row component may set rowVisible (platform features); it is not "visible"
                                                // so that the Loader does not feed back into the item's own visibility
                                                visible: status === Loader.Ready && (item.rowVisible === undefined || item.rowVisible)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- one component per table key -----------------------------------------------------------------------------
    // (inside a row component, refer to other rows only through StreamingPreferences or settingsPage)

    Component {
        id: resolutionRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Resolution")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            Label {
                width: parent.width
                text: qsTr("Setting values too high for your PC or network connection may cause lag, stuttering, or errors.")
                font.pointSize: 9
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                property int lastIndexValue

                function addDetectedResolution(friendlyNamePrefix, rect) {
                    var indexToAdd = 0
                    for (var j = 0; j < resolutionComboBox.count; j++) {
                        var existing_width = parseInt(resolutionListModel.get(j).video_width);
                        var existing_height = parseInt(resolutionListModel.get(j).video_height);

                        if (rect.width === existing_width && rect.height === existing_height) {
                            // Duplicate entry, skip
                            indexToAdd = -1
                            break
                        }
                        else if (rect.width * rect.height > existing_width * existing_height) {
                            // Candidate entrypoint after this entry
                            indexToAdd = j + 1
                        }
                    }

                    // Insert this display's resolution if it's not a duplicate
                    if (indexToAdd >= 0) {
                        resolutionListModel.insert(indexToAdd,
                                                   {
                                                       "text": friendlyNamePrefix+" ("+rect.width+"x"+rect.height+")",
                                                       "video_width": ""+rect.width,
                                                       "video_height": ""+rect.height,
                                                       "is_custom": false
                                                   })
                    }
                }

                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    settingsPage.firstFocusItem = resolutionComboBox

                    // Refresh display data before using it to build the list
                    SystemProperties.refreshDisplays()

                    // Add native and safe area resolutions for all attached displays
                    var done = false
                    for (var displayIndex = 0; !done; displayIndex++) {
                        var screenRect = SystemProperties.getNativeResolution(displayIndex);
                        var safeAreaRect = SystemProperties.getSafeAreaResolution(displayIndex);

                        if (screenRect.width === 0) {
                            // Exceeded max count of displays
                            done = true
                            break
                        }

                        addDetectedResolution(qsTr("Native"), screenRect)
                        addDetectedResolution(qsTr("Native (Excluding Notch)"), safeAreaRect)
                    }

                    // Prune resolutions that are over the decoder's maximum
                    var max_pixels = SystemProperties.maximumResolution.width * SystemProperties.maximumResolution.height;
                    if (max_pixels > 0) {
                        for (var j = 0; j < resolutionComboBox.count; j++) {
                            var existing_width = parseInt(resolutionListModel.get(j).video_width);
                            var existing_height = parseInt(resolutionListModel.get(j).video_height);

                            if (existing_width * existing_height > max_pixels) {
                                resolutionListModel.remove(j)
                                j--
                            }
                        }
                    }

                    // load the saved width/height, and iterate through the ComboBox until a match is found
                    // and set it to that index.
                    var saved_width = StreamingPreferences.width
                    var saved_height = StreamingPreferences.height
                    var index_set = false
                    for (var i = 0; i < resolutionListModel.count; i++) {
                        var el_width = parseInt(resolutionListModel.get(i).video_width);
                        var el_height = parseInt(resolutionListModel.get(i).video_height);

                        if (saved_width === el_width && saved_height === el_height) {
                            currentIndex = i
                            index_set = true
                            break
                        }
                    }

                    if (!index_set) {
                        // We did not find a match. This must be a custom resolution.
                        resolutionListModel.append({
                                                       "text": qsTr("Custom")+" ("+StreamingPreferences.width+"x"+StreamingPreferences.height+")",
                                                       "video_width": ""+StreamingPreferences.width,
                                                       "video_height": ""+StreamingPreferences.height,
                                                       "is_custom": true
                                                   })
                        currentIndex = resolutionListModel.count - 1
                    }
                    else {
                        resolutionListModel.append({
                                                       "text": qsTr("Custom"),
                                                       "video_width": "",
                                                       "video_height": "",
                                                       "is_custom": true
                                                   })
                    }

                    // Since we don't call activate() here, we need to trigger
                    // width calculation manually
                    recalculateWidth()

                    lastIndexValue = currentIndex
                }

                id: resolutionComboBox
                maximumWidth: parent.width
                textRole: "text"
                model: ListModel {
                    id: resolutionListModel
                    // Other elements may be added at runtime
                    // based on attached display resolution
                    ListElement {
                        text: qsTr("720p")
                        video_width: "1280"
                        video_height: "720"
                        is_custom: false
                    }
                    ListElement {
                        text: qsTr("1080p")
                        video_width: "1920"
                        video_height: "1080"
                        is_custom: false
                    }
                    ListElement {
                        text: qsTr("1440p")
                        video_width: "2560"
                        video_height: "1440"
                        is_custom: false
                    }
                    ListElement {
                        text: qsTr("4K")
                        video_width: "3840"
                        video_height: "2160"
                        is_custom: false
                    }
                }

                function updateBitrateForSelection() {
                    var selectedWidth = parseInt(resolutionListModel.get(currentIndex).video_width)
                    var selectedHeight = parseInt(resolutionListModel.get(currentIndex).video_height)

                    // Only modify the bitrate if the values actually changed
                    if (StreamingPreferences.width !== selectedWidth || StreamingPreferences.height !== selectedHeight) {
                        StreamingPreferences.width = selectedWidth
                        StreamingPreferences.height = selectedHeight

                        if (StreamingPreferences.autoAdjustBitrate) {
                            // the bitrate row follows StreamingPreferences.bitrateChanged
                            StreamingPreferences.bitrateKbps = settingsPage.defaultBitrate()
                        }
                    }

                    lastIndexValue = currentIndex
                }

                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    if (resolutionListModel.get(currentIndex).is_custom) {
                        customResolutionDialog.open()
                    }
                    else {
                        updateBitrateForSelection()
                    }
                }

                NavigableDialog {
                    id: customResolutionDialog
                    standardButtons: Dialog.Ok | Dialog.Cancel
                    onOpened: {
                        // Force keyboard focus on the textbox so keyboard navigation works
                        widthField.forceActiveFocus()

                        // standardButton() was added in Qt 5.10, so we must check for it first
                        if (customResolutionDialog.standardButton) {
                            customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid()
                        }
                    }

                    onClosed: {
                        widthField.clear()
                        heightField.clear()
                    }

                    onRejected: {
                        resolutionComboBox.currentIndex = resolutionComboBox.lastIndexValue
                    }

                    function isInputValid() {
                        // If we have text in either textbox that isn't valid,
                        // reject the input.
                        if ((!widthField.acceptableInput && widthField.text) ||
                                (!heightField.acceptableInput && heightField.text)) {
                            return false
                        }

                        // The textboxes need to have text or placeholder text
                        if ((!widthField.text && !widthField.placeholderText) ||
                                (!heightField.text && !heightField.placeholderText)) {
                            return false
                        }

                        return true
                    }

                    onAccepted: {
                        // Reject if there's invalid input
                        if (!isInputValid()) {
                            reject()
                            return
                        }

                        var width = widthField.text ? widthField.text : widthField.placeholderText
                        var height = heightField.text ? heightField.text : heightField.placeholderText

                        // Find and update the custom entry
                        for (var i = 0; i < resolutionListModel.count; i++) {
                            if (resolutionListModel.get(i).is_custom) {
                                resolutionListModel.setProperty(i, "video_width", width)
                                resolutionListModel.setProperty(i, "video_height", height)
                                resolutionListModel.setProperty(i, "text", "Custom ("+width+"x"+height+")")

                                // Now update the bitrate using the custom resolution
                                resolutionComboBox.currentIndex = i
                                resolutionComboBox.updateBitrateForSelection()

                                // Update the combobox width too
                                resolutionComboBox.recalculateWidth()
                                break
                            }
                        }
                    }

                    ColumnLayout {
                        Label {
                            // UI2: the GeForce Experience sentence is obsolete (ARBS hosts are Vibepollo / Sunshine)
                            text: qsTr("A custom resolution may not change the host display resolution. You may need to set it on the host or in the game.") + "\n\n" +
                                  qsTr("Resolutions that are not supported by your client or host PC may cause streaming errors.") + "\n"
                            wrapMode: Label.WordWrap
                            Layout.maximumWidth: 300
                        }

                        Label {
                            text: qsTr("Enter a custom resolution:")
                            font.bold: true
                        }

                        RowLayout {
                            TextField {
                                id: widthField
                                maximumLength: 5
                                inputMethodHints: Qt.ImhDigitsOnly
                                placeholderText: resolutionListModel.get(resolutionComboBox.currentIndex).video_width
                                validator: IntValidator{bottom:256; top:8192}
                                focus: true

                                onTextChanged: {
                                    // standardButton() was added in Qt 5.10, so we must check for it first
                                    if (customResolutionDialog.standardButton) {
                                        customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid()
                                    }
                                }

                                Keys.onReturnPressed: {
                                    customResolutionDialog.accept()
                                }

                                Keys.onEnterPressed: {
                                    customResolutionDialog.accept()
                                }
                            }

                            Label {
                                text: "x"
                                font.bold: true
                            }

                            TextField {
                                id: heightField
                                maximumLength: 5
                                inputMethodHints: Qt.ImhDigitsOnly
                                placeholderText: resolutionListModel.get(resolutionComboBox.currentIndex).video_height
                                validator: IntValidator{bottom:256; top:8192}

                                onTextChanged: {
                                    // standardButton() was added in Qt 5.10, so we must check for it first
                                    if (customResolutionDialog.standardButton) {
                                        customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid()
                                    }
                                }

                                Keys.onReturnPressed: {
                                    customResolutionDialog.accept()
                                }

                                Keys.onEnterPressed: {
                                    customResolutionDialog.accept()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: fpsRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Frame rate (FPS)")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                property int lastIndexValue

                function updateBitrateForSelection() {
                    // Only modify the bitrate if the values actually changed
                    var selectedFps = parseInt(model.get(fpsComboBox.currentIndex).video_fps)
                    if (StreamingPreferences.fps !== selectedFps) {
                        StreamingPreferences.fps = selectedFps

                        if (StreamingPreferences.autoAdjustBitrate) {
                            StreamingPreferences.bitrateKbps = settingsPage.defaultBitrate()
                        }
                    }

                    lastIndexValue = currentIndex
                }

                NavigableDialog {
                    function isInputValid() {
                        // If we have text that isn't valid, reject the input.
                        if (!fpsField.acceptableInput && fpsField.text) {
                            return false
                        }

                        // The textbox needs to have text or placeholder text
                        if (!fpsField.text && !fpsField.placeholderText) {
                            return false
                        }

                        return true
                    }

                    id: customFpsDialog
                    standardButtons: Dialog.Ok | Dialog.Cancel
                    onOpened: {
                        // Force keyboard focus on the textbox so keyboard navigation works
                        fpsField.forceActiveFocus()

                        // standardButton() was added in Qt 5.10, so we must check for it first
                        if (customFpsDialog.standardButton) {
                            customFpsDialog.standardButton(Dialog.Ok).enabled = customFpsDialog.isInputValid()
                        }
                    }

                    onClosed: {
                        fpsField.clear()
                    }

                    onRejected: {
                        fpsComboBox.currentIndex = fpsComboBox.lastIndexValue
                    }

                    onAccepted: {
                        // Reject if there's invalid input
                        if (!isInputValid()) {
                            reject()
                            return
                        }

                        var fps = fpsField.text ? fpsField.text : fpsField.placeholderText

                        // Find and update the custom entry
                        for (var i = 0; i < fpsListModel.count; i++) {
                            if (fpsListModel.get(i).is_custom) {
                                fpsListModel.setProperty(i, "video_fps", fps)
                                fpsListModel.setProperty(i, "text", qsTr("Custom (%1 FPS)").arg(fps))

                                // Now update the bitrate using the custom resolution
                                fpsComboBox.currentIndex = i
                                fpsComboBox.updateBitrateForSelection()

                                // Update the combobox width too
                                fpsComboBox.recalculateWidth()
                                break
                            }
                        }
                    }

                    ColumnLayout {
                        Label {
                            text: qsTr("Enter a custom frame rate:")
                            font.bold: true
                        }

                        RowLayout {
                            TextField {
                                id: fpsField
                                maximumLength: 4
                                inputMethodHints: Qt.ImhDigitsOnly
                                placeholderText: fpsListModel.get(fpsComboBox.currentIndex).video_fps
                                validator: IntValidator{bottom:10; top:9999}
                                focus: true

                                onTextChanged: {
                                    // standardButton() was added in Qt 5.10, so we must check for it first
                                    if (customFpsDialog.standardButton) {
                                        customFpsDialog.standardButton(Dialog.Ok).enabled = customFpsDialog.isInputValid()
                                    }
                                }

                                Keys.onReturnPressed: {
                                    customFpsDialog.accept()
                                }

                                Keys.onEnterPressed: {
                                    customFpsDialog.accept()
                                }
                            }
                        }
                    }
                }

                function addRefreshRateOrdered(fpsListModel, refreshRate, description, custom) {
                    var indexToAdd = 0
                    for (var j = 0; j < fpsListModel.count; j++) {
                        var existing_fps = parseInt(fpsListModel.get(j).video_fps);

                        if (refreshRate === existing_fps || (custom && fpsListModel.get(j).is_custom)) {
                            // Duplicate entry, skip
                            indexToAdd = -1
                            break
                        }
                        else if (refreshRate > existing_fps) {
                            // Candidate entrypoint after this entry
                            indexToAdd = j + 1
                        }
                    }

                    // Insert this frame rate if it's not a duplicate
                    if (indexToAdd >= 0) {
                        // Custom values always go at the end of the list
                        if (custom) {
                            indexToAdd = fpsListModel.count
                        }

                        fpsListModel.insert(indexToAdd,
                                            {
                                                "text": description,
                                                "video_fps": ""+refreshRate,
                                                "is_custom": custom
                                            })
                    }

                    return indexToAdd
                }

                function reinitialize() {
                    // Add native refresh rate for all attached displays
                    var done = false
                    for (var displayIndex = 0; !done; displayIndex++) {
                        var refreshRate = SystemProperties.getRefreshRate(displayIndex);
                        if (refreshRate === 0) {
                            // Exceeded max count of displays
                            done = true
                            break
                        }

                        addRefreshRateOrdered(fpsListModel, refreshRate, qsTr("%1 FPS").arg(refreshRate), false)
                    }

                    var saved_fps = StreamingPreferences.fps
                    var found = false
                    for (var i = 0; i < model.count; i++) {
                        var el_fps = parseInt(model.get(i).video_fps);

                        // Look for a matching frame rate
                        if (saved_fps === el_fps) {
                            currentIndex = i
                            found = true
                            break
                        }
                    }

                    // If we didn't find one, add a custom frame rate for the current value
                    if (!found) {
                        currentIndex = addRefreshRateOrdered(model, saved_fps, qsTr("Custom (%1 FPS)").arg(saved_fps), true)
                    }
                    else {
                        addRefreshRateOrdered(model, "", qsTr("Custom"), true)
                    }

                    recalculateWidth()

                    lastIndexValue = currentIndex
                }

                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    reinitialize()
                    settingsPage.languageChanged.connect(reinitialize)
                }

                model: ListModel {
                    id: fpsListModel
                    // Other elements may be added at runtime
                    ListElement {
                        text: qsTr("30 FPS")
                        video_fps: "30"
                        is_custom: false
                    }
                    ListElement {
                        text: qsTr("60 FPS")
                        video_fps: "60"
                        is_custom: false
                    }
                }

                id: fpsComboBox
                maximumWidth: parent.width
                textRole: "text"
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    if (model.get(currentIndex).is_custom) {
                        customFpsDialog.open()
                    }
                    else {
                        updateBitrateForSelection()
                    }
                }
            }
        }
    }

    Component {
        id: bitrateRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                id: bitrateTitle
                text: qsTr("Video bitrate:")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            Label {
                width: parent.width
                id: bitrateDesc
                text: qsTr("Lower the bitrate on slower connections. Raise the bitrate to increase image quality.")
                font.pointSize: 9
                wrapMode: Text.Wrap
            }

            Slider {
                id: slider

                value: StreamingPreferences.bitrateKbps

                stepSize: 500
                from : 500
                to: settingsPage.bitrateMax()

                snapMode: "SnapOnRelease"
                width: Math.min(bitrateDesc.implicitWidth, parent.width)

                onValueChanged: {
                    bitrateTitle.text = qsTr("Video bitrate: %1 Mbps").arg(value / 1000.0)
                    StreamingPreferences.bitrateKbps = value
                }

                onMoved: {
                    StreamingPreferences.autoAdjustBitrate = false
                }

                Component.onCompleted: {
                    // Refresh the text after translations change
                    settingsPage.languageChanged.connect(valueChanged)
                }

                // other rows (resolution, FPS, YUV 4:4:4, bitrate limit, "Use Default") change the bitrate in
                // StreamingPreferences; follow it here
                Connections {
                    target: StreamingPreferences
                    function onBitrateChanged() {
                        if (slider.value !== StreamingPreferences.bitrateKbps) {
                            slider.value = StreamingPreferences.bitrateKbps
                        }
                    }
                }
            }
        }
    }

    Component {
        id: bitrateDefaultRow

        // own natural width (the Loader sets the row width)
        Row {
            property bool rowVisible: StreamingPreferences.bitrateKbps !== settingsPage.defaultBitrate()

            Button {
                text: qsTr("Use Default (%1 Mbps)").arg(settingsPage.defaultBitrate() / 1000.0)
                onClicked: {
                    StreamingPreferences.bitrateKbps = settingsPage.defaultBitrate()
                    StreamingPreferences.autoAdjustBitrate = true
                }
            }
        }
    }

    Component {
        id: windowModeRow

        Column {
            property bool rowVisible: SystemProperties.hasDesktopEnvironment
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Display mode")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                function createModel() {
                    var model = Qt.createQmlObject('import QtQuick 2.0; ListModel {}', parent, '')

                    model.append({
                                     text: qsTr("Fullscreen"),
                                     val: StreamingPreferences.WM_FULLSCREEN
                                 })

                    model.append({
                                     text: qsTr("Borderless windowed"),
                                     val: StreamingPreferences.WM_FULLSCREEN_DESKTOP
                                 })

                    model.append({
                                     text: qsTr("Windowed"),
                                     val: StreamingPreferences.WM_WINDOWED
                                 })


                    // Set the recommended option based on the OS
                    for (var i = 0; i < model.count; i++) {
                        var thisWm = model.get(i).val;
                        if (thisWm === StreamingPreferences.recommendedFullScreenMode) {
                            model.get(i).text += " " + qsTr("(Recommended)")
                            model.move(i, 0, 1)
                            break
                        }
                    }

                    return model
                }


                // This is used on initialization and upon retranslation
                function reinitialize() {
                    if (!SystemProperties.hasDesktopEnvironment) {
                        // Do nothing if the control won't even be visible
                        return
                    }

                    model = createModel()
                    currentIndex = 0

                    // Set the current value based on the saved preferences
                    var savedWm = StreamingPreferences.windowMode
                    for (var i = 0; i < model.count; i++) {
                         var thisWm = model.get(i).val;
                         if (savedWm === thisWm) {
                             currentIndex = i
                             break
                         }
                    }

                    activated(currentIndex)
                }

                Component.onCompleted: {
                    reinitialize()
                    settingsPage.languageChanged.connect(reinitialize)
                }

                enabled: !SystemProperties.rendererAlwaysFullScreen
                hoverEnabled: true
                textRole: "text"
                onActivated: {
                    StreamingPreferences.windowMode = model.get(currentIndex).val
                }

                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Fullscreen generally provides the best performance, but borderless windowed may work better with features like macOS Spaces, Alt+Tab, screenshot tools, on-screen overlays, etc.")
            }
        }
    }

    Component {
        id: vsyncRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("V-Sync")
            font.pointSize:  12
            checked: StreamingPreferences.enableVsync
            onCheckedChanged: {
                StreamingPreferences.enableVsync = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Disabling V-Sync allows sub-frame rendering latency, but it can display visible tearing")
        }
    }

    Component {
        id: framePacingRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Frame pacing")
            font.pointSize:  12
            enabled: StreamingPreferences.enableVsync
            checked: StreamingPreferences.enableVsync && StreamingPreferences.framePacing
            onCheckedChanged: {
                StreamingPreferences.framePacing = checked
            }
            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Frame pacing reduces micro-stutter by delaying frames that come in too early")
        }
    }

    Component {
        id: hdrRow

        CheckBox {
            text: qsTr("Enable HDR")
            font.pointSize: 12

            enabled: SystemProperties.supportsHdr
            checked: enabled && StreamingPreferences.enableHdr
            onCheckedChanged: {
                StreamingPreferences.enableHdr = checked
            }

            // Updating StreamingPreferences.videoCodecConfig is handled above

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: enabled ?
                              qsTr("The stream will be HDR-capable, but some games may require an HDR monitor on your host PC to enable HDR mode.")
                            :
                              qsTr("HDR streaming is not supported on this PC.")
        }
    }

    Component {
        id: audioConfigRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Audio configuration")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_audio = StreamingPreferences.audioConfig
                    currentIndex = 0
                    for (var i = 0; i < audioListModel.count; i++) {
                        var el_audio = audioListModel.get(i).val;
                        if (saved_audio === el_audio) {
                            currentIndex = i
                            break
                        }
                    }
                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: audioListModel
                    ListElement {
                        text: qsTr("Stereo")
                        val: StreamingPreferences.AC_STEREO
                    }
                    ListElement {
                        text: qsTr("5.1 surround sound")
                        val: StreamingPreferences.AC_51_SURROUND
                    }
                    ListElement {
                        text: qsTr("7.1 surround sound")
                        val: StreamingPreferences.AC_71_SURROUND
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    StreamingPreferences.audioConfig = audioListModel.get(currentIndex).val
                }
            }
        }
    }

    // UI2: shown the other way round from upstream ("Mute host PC speakers"), same as ARBS-A "play audio on the PC too".
    // The stored key and value (hostaudio = playAudioOnHost) are unchanged.
    Component {
        id: hostAudioRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Play audio on the host PC too")
            font.pointSize: 12
            checked: StreamingPreferences.playAudioOnHost
            onCheckedChanged: {
                StreamingPreferences.playAudioOnHost = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("You must restart any game currently in progress for this setting to take effect")
        }
    }

    Component {
        id: muteOnFocusLossRow

        CheckBox {
            property bool rowVisible: SystemProperties.hasDesktopEnvironment
            hoverEnabled: true
            text: qsTr("Mute audio stream when ARBS-W is not the active window")
            font.pointSize: 12
            checked: StreamingPreferences.muteOnFocusLoss
            onCheckedChanged: {
                StreamingPreferences.muteOnFocusLoss = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Mutes the stream audio when you Alt+Tab out of the stream or click on a different window.")
        }
    }

    Component {
        id: gameOptsRow

        CheckBox {
            text: qsTr("Optimize game settings for streaming")
            font.pointSize:  12
            checked: StreamingPreferences.gameOptimizations
            onCheckedChanged: {
                StreamingPreferences.gameOptimizations = checked
            }
        }
    }

    Component {
        id: quitAppAfterRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Quit app on host PC after ending stream")
            font.pointSize: 12
            checked: StreamingPreferences.quitAppAfter
            onCheckedChanged: {
                StreamingPreferences.quitAppAfter = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("This will close the app or game you are streaming when you end your stream. You will lose any unsaved progress!")
        }
    }

    Component {
        id: languageRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Language")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_language = StreamingPreferences.language
                    currentIndex = 0
                    for (var i = 0; i < languageListModel.count; i++) {
                        var el_language = languageListModel.get(i).val;
                        if (saved_language === el_language) {
                            currentIndex = i
                            break
                        }
                    }

                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: languageListModel
                    ListElement {
                        text: qsTr("Automatic")
                        val: StreamingPreferences.LANG_AUTO
                    }
                    ListElement {
                        text: "Deutsch" // German
                        val: StreamingPreferences.LANG_DE
                    }
                    ListElement {
                        text: "English"
                        val: StreamingPreferences.LANG_EN
                    }
                    ListElement {
                        text: "Français" // French
                        val: StreamingPreferences.LANG_FR
                    }
                    ListElement {
                        text: "简体中文" // Simplified Chinese
                        val: StreamingPreferences.LANG_ZH_CN
                    }
                    ListElement {
                        text: "Norwegian Bokmål"
                        val: StreamingPreferences.LANG_NB_NO
                    }
                    ListElement {
                        text: "русский" // Russian
                        val: StreamingPreferences.LANG_RU
                    }
                    ListElement {
                        text: "Español" // Spanish
                        val: StreamingPreferences.LANG_ES
                    }
                    ListElement {
                        text: "日本語" // Japanese
                        val: StreamingPreferences.LANG_JA
                    }
                    ListElement {
                        text: "Tiếng Việt" // Vietnamese
                        val: StreamingPreferences.LANG_VI
                    }
                    ListElement {
                        text: "ภาษาไทย" // Thai
                        val: StreamingPreferences.LANG_TH
                    }
                    ListElement {
                        text: "한국어" // Korean
                        val: StreamingPreferences.LANG_KO
                    }
                    ListElement {
                        text: "Magyar" // Hungarian
                        val: StreamingPreferences.LANG_HU
                    }
                    ListElement {
                        text: "Nederlands" // Dutch
                        val: StreamingPreferences.LANG_NL
                    }
                    ListElement {
                        text: "Svenska" // Swedish
                        val: StreamingPreferences.LANG_SV
                    }
                    ListElement {
                        text: "Türkçe" // Turkish
                        val: StreamingPreferences.LANG_TR
                    }
                    /* ListElement {
                        text: "Українська" // Ukrainian
                        val: StreamingPreferences.LANG_UK
                    } */
                    ListElement {
                        text: "繁體中文" // Traditional Chinese
                        val: StreamingPreferences.LANG_ZH_TW
                    }
                    ListElement {
                        text: "Português" // Portuguese
                        val: StreamingPreferences.LANG_PT
                    }
                    ListElement {
                        text: "Português do Brasil" // Brazilian Portuguese
                        val: StreamingPreferences.LANG_PT_BR
                    }
                    ListElement {
                        text: "Ελληνικά" // Greek
                        val: StreamingPreferences.LANG_EL
                    }
                    ListElement {
                        text: "Italiano" // Italian
                        val: StreamingPreferences.LANG_IT
                    }
                    /* ListElement {
                        text: "हिन्दी, हिंदी" // Hindi
                        val: StreamingPreferences.LANG_HI
                    } */
                    ListElement {
                        text: "Język polski" // Polish
                        val: StreamingPreferences.LANG_PL
                    }
                    ListElement {
                        text: "Čeština" // Czech
                        val: StreamingPreferences.LANG_CS
                    }
                    /* ListElement {
                        text: "עִבְרִית" // Hebrew
                        val: StreamingPreferences.LANG_HE
                    } */
                    /* ListElement {
                        text: "کرمانجیی خواروو" // Central Kurdish
                        val: StreamingPreferences.LANG_CKB
                    } */
                    /* ListElement {
                        text: "Lietuvių kalba" // Lithuanian
                        val: StreamingPreferences.LANG_LT
                    } */
                    /* ListElement {
                        text: "Eesti" // Estonian
                        val: StreamingPreferences.LANG_ET
                    } */
                    ListElement {
                        text: "Български" // Bulgarian
                        val: StreamingPreferences.LANG_BG
                    }
                    /* ListElement {
                        text: "Esperanto"
                        val: StreamingPreferences.LANG_EO
                    } */
                    ListElement {
                        text: "தமிழ்" // Tamil
                        val: StreamingPreferences.LANG_TA
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    // Retranslating is expensive, so only do it if the language actually changed
                    var new_language = languageListModel.get(currentIndex).val
                    if (StreamingPreferences.language !== new_language) {
                        StreamingPreferences.language = languageListModel.get(currentIndex).val
                        if (!StreamingPreferences.retranslate()) {
                            ToolTip.show(qsTr("You must restart ARBS-W for this change to take effect"), 5000)
                        }
                        else {
                            // Force the back operation to pop any AppView pages that exist.
                            // The AppView stops working after retranslate() for some reason.
                            window.clearOnBack = true

                            // Signal other controls to adjust their text
                            settingsPage.languageChanged()
                        }
                    }
                }
            }
        }
    }

    Component {
        id: uiDisplayModeRow

        Column {
            property bool rowVisible: SystemProperties.hasDesktopEnvironment
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("GUI display mode")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    if (!SystemProperties.hasDesktopEnvironment) {
                        // Do nothing if the control won't even be visible
                        return
                    }

                    var saved_uidisplaymode = StreamingPreferences.uiDisplayMode
                    currentIndex = 0
                    for (var i = 0; i < uiDisplayModeListModel.count; i++) {
                        var el_uidisplaymode = uiDisplayModeListModel.get(i).val;
                        if (saved_uidisplaymode === el_uidisplaymode) {
                            currentIndex = i
                            break
                        }
                    }

                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: uiDisplayModeListModel
                    ListElement {
                        text: qsTr("Windowed")
                        val: StreamingPreferences.UI_WINDOWED
                    }
                    ListElement {
                        text: qsTr("Maximized")
                        val: StreamingPreferences.UI_MAXIMIZED
                    }
                    ListElement {
                        text: qsTr("Fullscreen")
                        val: StreamingPreferences.UI_FULLSCREEN
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    StreamingPreferences.uiDisplayMode = uiDisplayModeListModel.get(currentIndex).val
                }
            }
        }
    }

    Component {
        id: connWarningsRow

        CheckBox {
            text: qsTr("Show connection quality warnings")
            font.pointSize: 12
            checked: StreamingPreferences.connectionWarnings
            onCheckedChanged: {
                StreamingPreferences.connectionWarnings = checked
            }
        }
    }

    Component {
        id: confWarningsRow

        CheckBox {
            text: qsTr("Show configuration warnings")
            font.pointSize: 12
            checked: StreamingPreferences.configurationWarnings
            onCheckedChanged: {
                StreamingPreferences.configurationWarnings = checked
            }
        }
    }

    Component {
        id: richPresenceRow

        CheckBox {
            property bool rowVisible: SystemProperties.hasDiscordIntegration
            hoverEnabled: true
            text: qsTr("Discord Rich Presence integration")
            font.pointSize: 12
            checked: StreamingPreferences.richPresence
            onCheckedChanged: {
                StreamingPreferences.richPresence = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Updates your Discord status to display the name of the game you're streaming.")
        }
    }

    Component {
        id: keepAwakeRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Keep the display awake while streaming")
            font.pointSize: 12
            checked: StreamingPreferences.keepAwake
            onCheckedChanged: {
                StreamingPreferences.keepAwake = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Prevents the screensaver from starting or the display from going to sleep while streaming.")
        }
    }

    Component {
        id: absoluteMouseRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Optimize mouse for remote desktop instead of games")
            font.pointSize:  12
            checked: StreamingPreferences.absoluteMouseMode
            onCheckedChanged: {
                StreamingPreferences.absoluteMouseMode = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 10000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("This enables seamless mouse control without capturing the client's mouse cursor. It is ideal for remote desktop usage but will not work in most games.") + " " +
                          qsTr("You can toggle this while streaming using Ctrl+Alt+Shift+M.")
            // UI2: upstream GeForce Experience multi-monitor note removed (obsolete for ARBS hosts)
        }
    }

    Component {
        id: captureSysKeysRow

        Row {
            spacing: 5

            CheckBox {
                id: captureSysKeysCheck
                hoverEnabled: true
                text: qsTr("Capture system keyboard shortcuts")
                font.pointSize: 12
                enabled: SystemProperties.hasDesktopEnvironment
                checked: StreamingPreferences.captureSysKeysMode !== StreamingPreferences.CSK_OFF || !SystemProperties.hasDesktopEnvironment

                ToolTip.delay: 1000
                ToolTip.timeout: 10000
                ToolTip.visible: hovered
                ToolTip.text: qsTr("This enables the capture of system-wide keyboard shortcuts like Alt+Tab that would normally be handled by the client OS while streaming.") + "\n\n" +
                              qsTr("NOTE: Certain keyboard shortcuts like Ctrl+Alt+Del on Windows cannot be intercepted by any application, including ARBS-W.")
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_syskeysmode = StreamingPreferences.captureSysKeysMode
                    currentIndex = 0
                    for (var i = 0; i < captureSysKeysModeListModel.count; i++) {
                        var el_syskeysmode = captureSysKeysModeListModel.get(i).val;
                        if (saved_syskeysmode === el_syskeysmode) {
                            currentIndex = i
                            break
                        }
                    }

                    activated(currentIndex)
                }

                enabled: captureSysKeysCheck.checked && captureSysKeysCheck.enabled
                textRole: "text"
                model: ListModel {
                    id: captureSysKeysModeListModel
                    ListElement {
                        text: qsTr("in fullscreen")
                        val: StreamingPreferences.CSK_FULLSCREEN
                    }
                    ListElement {
                        text: qsTr("always")
                        val: StreamingPreferences.CSK_ALWAYS
                    }
                }

                function updatePref() {
                    if (!enabled) {
                        StreamingPreferences.captureSysKeysMode = StreamingPreferences.CSK_OFF
                    }
                    else {
                        StreamingPreferences.captureSysKeysMode = captureSysKeysModeListModel.get(currentIndex).val
                    }
                }

                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated: {
                    updatePref()
                }

                // This handles transition of the checkbox state
                onEnabledChanged: {
                    updatePref()
                }
            }
        }
    }

    Component {
        id: absoluteTouchRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Use touchscreen as a virtual trackpad")
            font.pointSize:  12
            checked: !StreamingPreferences.absoluteTouchMode
            onCheckedChanged: {
                StreamingPreferences.absoluteTouchMode = !checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("When checked, the touchscreen acts like a trackpad. When unchecked, the touchscreen will directly control the mouse pointer.")
        }
    }

    Component {
        id: swapMouseButtonsRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Swap left and right mouse buttons")
            font.pointSize:  12
            checked: StreamingPreferences.swapMouseButtons
            onCheckedChanged: {
                StreamingPreferences.swapMouseButtons = checked
            }
        }
    }

    Component {
        id: reverseScrollRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Reverse mouse scrolling direction")
            font.pointSize: 12
            checked: StreamingPreferences.reverseScrollDirection
            onCheckedChanged: {
                StreamingPreferences.reverseScrollDirection = checked
            }
        }
    }

    Component {
        id: swapFaceButtonsRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Swap A/B and X/Y gamepad buttons")
            font.pointSize: 12
            checked: StreamingPreferences.swapFaceButtons
            onCheckedChanged: {
                StreamingPreferences.swapFaceButtons = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("This switches gamepads into a Nintendo-style button layout")
        }
    }

    Component {
        id: singleControllerRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Force gamepad #1 always connected")
            font.pointSize:  12
            checked: !StreamingPreferences.multiController
            onCheckedChanged: {
                StreamingPreferences.multiController = !checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Forces a single gamepad to always stay connected to the host, even if no gamepads are actually connected to this PC.") + " " +
                          qsTr("Only enable this option when streaming a game that doesn't support gamepads being connected after startup.")
        }
    }

    Component {
        id: gamepadMouseRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Enable mouse control with gamepads by holding the 'Start' button")
            font.pointSize: 12
            checked: StreamingPreferences.gamepadMouse
            onCheckedChanged: {
                StreamingPreferences.gamepadMouse = checked
            }
        }
    }

    Component {
        id: backgroundGamepadRow

        CheckBox {
            property bool rowVisible: SystemProperties.hasDesktopEnvironment
            hoverEnabled: true
            text: qsTr("Process gamepad input when ARBS-W is in the background")
            font.pointSize: 12
            checked: StreamingPreferences.backgroundGamepad
            onCheckedChanged: {
                StreamingPreferences.backgroundGamepad = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Allows ARBS-W to capture gamepad inputs even if it's not the current window in focus")
        }
    }

    Component {
        id: decoderRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Video decoder")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_vds = StreamingPreferences.videoDecoderSelection
                    currentIndex = 0
                    for (var i = 0; i < decoderListModel.count; i++) {
                        var el_vds = decoderListModel.get(i).val;
                        if (saved_vds === el_vds) {
                            currentIndex = i
                            break
                        }
                    }
                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: decoderListModel
                    ListElement {
                        text: qsTr("Automatic (Recommended)")
                        val: StreamingPreferences.VDS_AUTO
                    }
                    ListElement {
                        text: qsTr("Force software decoding")
                        val: StreamingPreferences.VDS_FORCE_SOFTWARE
                    }
                    ListElement {
                        text: qsTr("Force hardware decoding")
                        val: StreamingPreferences.VDS_FORCE_HARDWARE
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated: {
                    if (enabled) {
                        StreamingPreferences.videoDecoderSelection = decoderListModel.get(currentIndex).val
                    }
                }
            }
        }
    }

    Component {
        id: codecRow

        Column {
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Video codec")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_vcc = StreamingPreferences.videoCodecConfig

                    // Default to Automatic (relevant if HDR is enabled,
                    // where we will match none of the codecs in the list)
                    currentIndex = 0

                    for(var i = 0; i < codecListModel.count; i++) {
                        var el_vcc = codecListModel.get(i).val;
                        if (saved_vcc === el_vcc) {
                            currentIndex = i
                            break
                        }
                    }

                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: codecListModel
                    ListElement {
                        text: qsTr("Automatic (Recommended)")
                        val: StreamingPreferences.VCC_AUTO
                    }
                    ListElement {
                        text: qsTr("H.264")
                        val: StreamingPreferences.VCC_FORCE_H264
                    }
                    ListElement {
                        text: qsTr("HEVC (H.265)")
                        val: StreamingPreferences.VCC_FORCE_HEVC
                    }
                    ListElement {
                        text: qsTr("AV1")
                        val: StreamingPreferences.VCC_FORCE_AV1
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    if (enabled) {
                        StreamingPreferences.videoCodecConfig = codecListModel.get(currentIndex).val
                    }
                }
            }
        }
    }

    Component {
        id: rendererRow

        Column {
            property bool rowVisible: SystemProperties.isDarwin
            spacing: 5

            Label {
                width: parent.width
                text: qsTr("Renderer")
                font.pointSize: 12
                wrapMode: Text.Wrap
            }

            AutoResizingComboBox {
                // ignore setting the index at first, and actually set it when the component is loaded
                Component.onCompleted: {
                    var saved_rs = StreamingPreferences.rendererSelection

                    // Default to Automatic
                    currentIndex = 0

                    for(var i = 0; i < rendererListModel.count; i++) {
                        var el_rs = rendererListModel.get(i).val;
                        if (saved_rs === el_rs) {
                            currentIndex = i
                            break
                        }
                    }

                    activated(currentIndex)
                }

                textRole: "text"
                model: ListModel {
                    id: rendererListModel
                    ListElement {
                        text: qsTr("Automatic (Recommended)")
                        val: StreamingPreferences.RS_AUTO
                    }
                    ListElement {
                        text: "Vulkan"
                        val: StreamingPreferences.RS_VULKAN
                    }
                    ListElement {
                        text: "Metal"
                        val: StreamingPreferences.RS_METAL
                    }
                    ListElement {
                        text: "AVSampleBufferDisplayLayer"
                        val: StreamingPreferences.RS_AVSBDL
                    }
                }
                // ::onActivated must be used, as it only listens for when the index is changed by a human
                onActivated : {
                    StreamingPreferences.rendererSelection = rendererListModel.get(currentIndex).val
                }
            }
        }
    }

    Component {
        id: yuv444Row

        CheckBox {
            hoverEnabled: true
            text: qsTr("Enable YUV 4:4:4")
            font.pointSize: 12

            checked: StreamingPreferences.enableYUV444
            onCheckedChanged: {
                // This is called on init, so only reset to default bitrate when checked state changes.
                if (StreamingPreferences.enableYUV444 != checked) {
                    StreamingPreferences.enableYUV444 = checked
                    if (StreamingPreferences.autoAdjustBitrate) {
                        StreamingPreferences.bitrateKbps = settingsPage.defaultBitrate()
                    }
                }
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: enabled ?
                              qsTr("Good for streaming desktop and text-heavy games, but not recommended for fast-paced games.")
                            :
                              qsTr("YUV 4:4:4 is not supported on this PC.")
        }
    }

    Component {
        id: unlockBitrateRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Unlock bitrate limit (Experimental)")
            font.pointSize: 12

            checked: StreamingPreferences.unlockBitrate
            onCheckedChanged: {
                StreamingPreferences.unlockBitrate = checked
                StreamingPreferences.bitrateKbps = Math.min(StreamingPreferences.bitrateKbps, settingsPage.bitrateMax())
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("This unlocks extremely high video bitrates for use with Sunshine hosts. It should only be used when streaming over an Ethernet LAN connection.")
        }
    }

    Component {
        id: mdnsRow

        CheckBox {
            text: qsTr("Automatically find PCs on the local network (Recommended)")
            font.pointSize: 12
            checked: StreamingPreferences.enableMdns
            onCheckedChanged: {
                // This is called on init, so only do the work if we've
                // actually changed the value.
                if (StreamingPreferences.enableMdns != checked) {
                    StreamingPreferences.enableMdns = checked

                    // Restart polling so the mDNS change takes effect
                    if (window.pollingActive) {
                        ComputerManager.stopPollingAsync()
                        ComputerManager.startPolling()
                    }
                }
            }
        }
    }

    // UI2: "(Recommended)" removed - ARBS-W ships this off (streamingpreferences.cpp, b2f)
    Component {
        id: detectNetBlockingRow

        CheckBox {
            text: qsTr("Automatically detect blocked connections")
            font.pointSize: 12
            checked: StreamingPreferences.detectNetworkBlocking
            onCheckedChanged: {
                StreamingPreferences.detectNetworkBlocking = checked
            }
        }
    }

    Component {
        id: perfOverlayRow

        CheckBox {
            hoverEnabled: true
            text: qsTr("Show performance stats while streaming")
            font.pointSize: 12
            checked: StreamingPreferences.showPerformanceOverlay
            onCheckedChanged: {
                StreamingPreferences.showPerformanceOverlay = checked
            }

            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Display real-time stream performance information while streaming.") + "\n\n" +
                          qsTr("You can toggle it at any time while streaming using Ctrl+Alt+Shift+S or Select+L1+R1+X.") + "\n\n" +
                          qsTr("The performance overlay is not supported on Steam Link or Raspberry Pi.")
        }
    }

    // ---- ARBS-W: APEX 6 Pro haptics (ARBS Core). Changes apply from the next stream start (same as ARBS-A).
    // The silence handling option is gone (RG-01): the engine always uses mode 4 (arbs_settings.h, SettingsLayout.js).
    // Every ARBS control re-reads its value on StreamingPreferences.arbsChanged (e.g. after "Restore defaults").

    Component {
        id: arbsStatusRow

        Label {
            text: qsTr("Applies from the next stream. Last APEX state: %1").arg(StreamingPreferences.arbsStatus()) + "\n" +
                  qsTr("While streaming: Ctrl+Alt+Shift+H = stop/resume APEX output, Ctrl+Alt+Shift+J = reconnect APEX")
            font.pointSize: 10
            wrapMode: Text.Wrap
        }
    }

    Component {
        id: arbsAmpRow

        ArbsChoice {
            title: qsTr("APEX vibration strength (default %1)").arg(127)
            prefKey: "arbsAmp"
            options: [ {text: "0", val: 0}, {text: "10", val: 10}, {text: "20", val: 20}, {text: "30", val: 30},
                       {text: "40", val: 40}, {text: "50", val: 50}, {text: "60", val: 60}, {text: "80", val: 80},
                       {text: "100", val: 100}, {text: qsTr("%1 (default)").arg("127"), val: 127} ]
        }
    }

    Component {
        id: arbsGainRow

        ArbsChoice {
            title: qsTr("Vibration gain (default %1)").arg("1.0")
            prefKey: "arbsGain"
            options: [ {text: qsTr("%1 (default)").arg("1.0"), val: 1.0}, {text: "2.0", val: 2.0}, {text: "3.0", val: 3.0},
                       {text: "4.0", val: 4.0}, {text: "6.0", val: 6.0}, {text: "8.0", val: 8.0} ]
        }
    }

    Component {
        id: arbsGateRow

        ArbsChoice {
            title: qsTr("Noise gate (default off)")
            prefKey: "arbsGate"
            options: [ {text: qsTr("Off (default)"), val: 0}, {text: "1 %FS", val: 1}, {text: "2 %FS", val: 2}, {text: "4 %FS", val: 4} ]
        }
    }

    Component {
        id: arbsCurveRow

        ArbsChoice {
            title: qsTr("Amplitude curve (default standard)")
            prefKey: "arbsCurve"
            options: [ {text: qsTr("Standard (default)"), val: 0}, {text: "tanh", val: 1} ]
        }
    }

    Component {
        id: arbsTapsRow

        ArbsChoice {
            title: qsTr("Filter length (default %1)").arg(321)
            prefKey: "arbsTaps"
            options: [ {text: "161", val: 161}, {text: qsTr("%1 (default)").arg("321"), val: 321}, {text: "641", val: 641} ]
        }
    }

    Component {
        id: arbsJitterRow

        ArbsChoice {
            title: qsTr("Vibration delay buffer (default automatic)")
            prefKey: "arbsJitterFixed"
            options: [ {text: qsTr("Automatic: p95 + 4 ms (default)"), val: 0}, {text: qsTr("Fixed %1 ms").arg(16), val: 16},
                       {text: qsTr("Fixed %1 ms").arg(24), val: 24}, {text: qsTr("Fixed %1 ms").arg(32), val: 32},
                       {text: qsTr("Fixed %1 ms").arg(48), val: 48}, {text: qsTr("Fixed %1 ms").arg(64), val: 64},
                       {text: qsTr("Fixed %1 ms").arg(80), val: 80} ]
        }
    }

    Component {
        id: arbsTriggerRow

        CheckBox {
            id: arbsTriggerCheck
            text: qsTr("APEX trigger vibration (adaptive trigger effects on the APEX triggers)")
            font.pointSize: 12
            checked: StreamingPreferences.arbsTrigger
            onCheckedChanged: {
                StreamingPreferences.arbsTrigger = checked
            }
            Connections {
                target: StreamingPreferences
                function onArbsChanged() { arbsTriggerCheck.checked = StreamingPreferences.arbsTrigger }
            }
        }
    }

    Component {
        id: arbsStrengthRow

        ArbsChoice {
            title: qsTr("Trigger vibration strength (default %1)").arg("100%")
            prefKey: "arbsTriggerStrength"
            options: [ {text: "0%", val: 0}, {text: "20%", val: 20}, {text: "40%", val: 40}, {text: "60%", val: 60},
                       {text: "80%", val: 80}, {text: qsTr("%1 (default)").arg("100%"), val: 100} ]
        }
    }

    // B2c 2-1: independent of "Force gamepad #1 always connected"
    Component {
        id: arbsApexOnlyRow

        CheckBox {
            id: arbsApexOnlyCheck
            text: qsTr("APEX only: hide other gamepads from the host while the APEX is connected (default on)")
            font.pointSize: 12
            checked: StreamingPreferences.arbsApexOnly
            onCheckedChanged: {
                StreamingPreferences.arbsApexOnly = checked
            }
            Connections {
                target: StreamingPreferences
                function onArbsChanged() { arbsApexOnlyCheck.checked = StreamingPreferences.arbsApexOnly }
            }
        }
    }

    Component {
        id: arbsApexFirstRow

        CheckBox {
            id: arbsApexFirstCheck
            text: qsTr("APEX first: report the APEX as gamepad #1 (player 1), other gamepads after it (default on, used when APEX only is off)")
            font.pointSize: 12
            // APEX only on = the APEX is always gamepad #1 and the others are hidden, so this choice is not used
            enabled: !StreamingPreferences.arbsApexOnly
            checked: StreamingPreferences.arbsApexFirst
            onCheckedChanged: {
                StreamingPreferences.arbsApexFirst = checked
            }
            Connections {
                target: StreamingPreferences
                function onArbsChanged() { arbsApexFirstCheck.checked = StreamingPreferences.arbsApexFirst }
            }
        }
    }

    Component {
        id: arbsVerboseRow

        CheckBox {
            id: arbsVerboseCheck
            text: qsTr("Verbose APEX log (keep per-second lines after 20 MB)")
            font.pointSize: 12
            checked: StreamingPreferences.arbsVerboseLog
            onCheckedChanged: {
                StreamingPreferences.arbsVerboseLog = checked
            }
            Connections {
                target: StreamingPreferences
                function onArbsChanged() { arbsVerboseCheck.checked = StreamingPreferences.arbsVerboseLog }
            }
        }
    }

    Component {
        id: arbsRestoreRow

        // own natural width (the Loader sets the row width)
        Row {
            Button {
                text: qsTr("Restore defaults")
                // resets the APEX items above (not the update check) and saves; StreamingPreferences emits arbsChanged
                onClicked: StreamingPreferences.restoreArbsDefaults()
            }
        }
    }

    Component {
        id: arbsOpenLogRow

        // own natural width (the Loader sets the row width)
        Row {
            Button {
                text: qsTr("Open log folder")
                onClicked: StreamingPreferences.openLogFolder()
            }
        }
    }

    Component {
        id: checkForUpdatesRow

        CheckBox {
            text: qsTr("Check for ARBS-W updates at startup (off by default)")
            font.pointSize: 12
            checked: StreamingPreferences.checkForUpdates
            onCheckedChanged: {
                StreamingPreferences.checkForUpdates = checked
            }
        }
    }

    // GPL-3.0 notice: keep this row visible (CLAUDE.md rule 5)
    Component {
        id: arbsAboutRow

        Label {
            text: qsTr("ARBS-W %1 · based on Moonlight-qt %2 · GPL-3.0").arg(SystemProperties.arbsVersionString).arg(SystemProperties.versionString)
            font.pointSize: 12
            wrapMode: Text.Wrap
        }
    }

    Component {
        id: arbsProjectPageRow

        // own natural width (the Loader sets the row width)
        Row {
            property bool rowVisible: SystemProperties.hasBrowser

            Button {
                text: qsTr("Open project page")
                onClicked: Qt.openUrlExternally("https://github.com/arbs-project/arbs-w")
            }
        }
    }
}
