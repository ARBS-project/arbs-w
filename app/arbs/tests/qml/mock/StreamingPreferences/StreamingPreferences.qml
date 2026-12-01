// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 test mock of the C++ StreamingPreferences singleton (app/settings/streamingpreferences.h).
// Only for the offscreen QML tests in app/arbs/tests/qml - no registry, no files, no network.
// Same property names, enum values and defaults as streamingpreferences.cpp reload() (ARBS-W build).
pragma Singleton
import QtQuick 2.9

QtObject {
    enum AudioConfig { AC_STEREO = 0, AC_51_SURROUND = 1, AC_71_SURROUND = 2 }
    enum VideoCodecConfig { VCC_AUTO = 0, VCC_FORCE_H264 = 1, VCC_FORCE_HEVC = 2, VCC_FORCE_HEVC_HDR_DEPRECATED = 3, VCC_FORCE_AV1 = 4 }
    enum VideoDecoderSelection { VDS_AUTO = 0, VDS_FORCE_HARDWARE = 1, VDS_FORCE_SOFTWARE = 2 }
    enum RendererSelection { RS_PROBE_ONLY = -1, RS_AUTO = 0, RS_VULKAN = 1, RS_METAL = 2, RS_AVSBDL = 3 }
    enum WindowMode { WM_FULLSCREEN = 0, WM_FULLSCREEN_DESKTOP = 1, WM_WINDOWED = 2 }
    enum UIDisplayMode { UI_WINDOWED = 0, UI_MAXIMIZED = 1, UI_FULLSCREEN = 2 }
    enum Language {
        LANG_AUTO = 0, LANG_EN = 1, LANG_FR = 2, LANG_ZH_CN = 3, LANG_DE = 4, LANG_NB_NO = 5, LANG_RU = 6, LANG_ES = 7,
        LANG_JA = 8, LANG_VI = 9, LANG_TH = 10, LANG_KO = 11, LANG_HU = 12, LANG_NL = 13, LANG_SV = 14, LANG_TR = 15,
        LANG_UK = 16, LANG_ZH_TW = 17, LANG_PT = 18, LANG_PT_BR = 19, LANG_EL = 20, LANG_IT = 21, LANG_HI = 22,
        LANG_PL = 23, LANG_CS = 24, LANG_HE = 25, LANG_CKB = 26, LANG_LT = 27, LANG_ET = 28, LANG_BG = 29, LANG_EO = 30,
        LANG_TA = 31
    }
    enum CaptureSysKeysMode { CSK_OFF = 0, CSK_FULLSCREEN = 1, CSK_ALWAYS = 2 }

    property int width: 1920
    property int height: 1080
    property int fps: 60
    property int bitrateKbps: 20000
    property bool unlockBitrate: false
    property bool autoAdjustBitrate: true
    property bool enableVsync: true
    property bool gameOptimizations: true
    property bool playAudioOnHost: false
    property bool multiController: true
    property bool enableMdns: true
    property bool quitAppAfter: false
    property bool absoluteMouseMode: false
    property bool absoluteTouchMode: true
    property bool framePacing: false
    property bool connectionWarnings: true
    property bool configurationWarnings: true
    property bool richPresence: true
    property bool gamepadMouse: false
    property bool detectNetworkBlocking: false
    property bool showPerformanceOverlay: false
    property int audioConfig: 0
    property int videoCodecConfig: 0
    property bool enableHdr: false
    property bool enableYUV444: false
    property int videoDecoderSelection: 0
    property int rendererSelection: 0
    property int windowMode: 0
    property int recommendedFullScreenMode: 0
    property int uiDisplayMode: 0
    property bool swapMouseButtons: false
    property bool muteOnFocusLoss: false
    property bool backgroundGamepad: false
    property bool reverseScrollDirection: false
    property bool swapFaceButtons: false
    property bool keepAwake: true
    property int captureSysKeysMode: 0
    property int language: 0

    property int arbsAmp: 127
    property double arbsGain: 1.0
    property int arbsGate: 0
    property int arbsSilence: 4
    property int arbsCurve: 0
    property int arbsTaps: 321
    property int arbsJitterFixed: 0
    property bool arbsTrigger: true
    property int arbsTriggerStrength: 100
    property bool arbsVerboseLog: false
    property bool arbsApexFirst: true
    property bool arbsApexOnly: true
    property bool checkForUpdates: false

    // C++ NOTIFY names that differ from the QML default "<property>Changed"
    signal bitrateChanged()
    signal displayModeChanged()
    signal arbsChanged()
    onBitrateKbpsChanged: bitrateChanged()
    onWidthChanged: displayModeChanged()
    onHeightChanged: displayModeChanged()
    onFpsChanged: displayModeChanged()
    onArbsAmpChanged: arbsChanged()
    onArbsGainChanged: arbsChanged()
    onArbsGateChanged: arbsChanged()
    onArbsSilenceChanged: arbsChanged()
    onArbsCurveChanged: arbsChanged()
    onArbsTapsChanged: arbsChanged()
    onArbsJitterFixedChanged: arbsChanged()
    onArbsTriggerChanged: arbsChanged()
    onArbsTriggerStrengthChanged: arbsChanged()
    onArbsVerboseLogChanged: arbsChanged()
    onArbsApexFirstChanged: arbsChanged()
    onArbsApexOnlyChanged: arbsChanged()

    // test bookkeeping
    property int saveCount: 0
    property int openLogCount: 0

    function save() { saveCount++ }
    function retranslate() { return true }
    function openLogFolder() { openLogCount++ }
    function arbsStatus() { return "NONE" }
    function restoreArbsDefaults() {
        arbsAmp = 127; arbsGain = 1.0; arbsGate = 0; arbsSilence = 4; arbsCurve = 0; arbsTaps = 321; arbsJitterFixed = 0
        arbsTrigger = true; arbsTriggerStrength = 100; arbsVerboseLog = false; arbsApexFirst = true; arbsApexOnly = true
        save()
        arbsChanged()
    }
    // same formula as StreamingPreferences::getDefaultBitrate
    function getDefaultBitrate(w, h, f, yuv444) {
        var frameRateFactor = (f <= 60 ? f : (Math.sqrt(f / 60.0) * 60.0)) / 30.0
        var table = [[640 * 360, 1], [854 * 480, 2], [1280 * 720, 5], [1920 * 1080, 10], [2560 * 1440, 20], [3840 * 2160, 40]]
        var pixels = w * h
        var factor = table[table.length - 1][1]
        for (var i = 0; i < table.length; i++) {
            if (pixels === table[i][0]) { factor = table[i][1]; break }
            if (pixels < table[i][0]) {
                factor = i === 0 ? table[0][1]
                                 : (pixels - table[i - 1][0]) / (table[i][0] - table[i - 1][0]) * (table[i][1] - table[i - 1][1]) + table[i - 1][1]
                break
            }
        }
        if (yuv444) factor *= 2
        return Math.round(factor * frameRateFactor) * 1000
    }
}
