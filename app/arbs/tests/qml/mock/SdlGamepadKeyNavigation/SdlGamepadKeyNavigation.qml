// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 test mock (offscreen QML tests only).
pragma Singleton
import QtQuick 2.9

QtObject {
    function setUiNavMode(on) { }
    function getConnectedGamepads() { return 0 }
}
