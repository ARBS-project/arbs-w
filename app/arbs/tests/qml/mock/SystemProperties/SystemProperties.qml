// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 test mock of the C++ SystemProperties singleton (offscreen QML tests only).
pragma Singleton
import QtQuick 2.9

QtObject {
    property bool hasDesktopEnvironment: true
    property bool rendererAlwaysFullScreen: false
    property bool supportsHdr: true
    property bool hasDiscordIntegration: false
    property bool isDarwin: false
    property bool hasBrowser: true
    property bool usesMaterial3Theme: true
    property size maximumResolution: Qt.size(0, 0)
    property string arbsVersionString: "(mock)"
    property string versionString: "6.2.0"
    function refreshDisplays() { }
    function getNativeResolution(i) { return i === 0 ? Qt.rect(0, 0, 1920, 1080) : Qt.rect(0, 0, 0, 0) }
    function getSafeAreaResolution(i) { return i === 0 ? Qt.rect(0, 0, 1920, 1080) : Qt.rect(0, 0, 0, 0) }
    function getRefreshRate(i) { return i === 0 ? 60 : 0 }
}
