#include "streamingpreferences.h"
#include "utils.h"

#include <QSettings>
#include <QTranslator>
#include <QCoreApplication>
#include <QLocale>
#include <QReadWriteLock>
#include <QtMath>

#include <QtDebug>
#include <QDesktopServices>
#include <QUrl>
#include <QFileInfo>

#include "path.h"
#ifdef ARBS_W
#include "arbs/arbs_bridge.h"
#include "arbs/arbs_layout.h"
#include "arbs/arbs_logic.h"
#include <QFile>
#include <QHash>
#endif

#define SER_STREAMSETTINGS "streamsettings"
#define SER_WIDTH "width"
#define SER_HEIGHT "height"
#define SER_FPS "fps"
#define SER_BITRATE "bitrate"
#define SER_UNLOCK_BITRATE "unlockbitrate"
#define SER_AUTOADJUSTBITRATE "autoadjustbitrate"
#define SER_FULLSCREEN "fullscreen"
#define SER_VSYNC "vsync"
#define SER_GAMEOPTS "gameopts"
#define SER_HOSTAUDIO "hostaudio"
#define SER_MULTICONT "multicontroller"
#define SER_AUDIOCFG "audiocfg"
#define SER_VIDEOCFG "videocfg"
#define SER_HDR "hdr"
#define SER_YUV444 "yuv444"
#define SER_VIDEODEC "videodec"
#define SER_WINDOWMODE "windowmode"
#define SER_MDNS "mdns"
#define SER_QUITAPPAFTER "quitAppAfter"
#define SER_ABSMOUSEMODE "mouseacceleration"
#define SER_ABSTOUCHMODE "abstouchmode"
#define SER_STARTWINDOWED "startwindowed"
#define SER_FRAMEPACING "framepacing"
#define SER_CONNWARNINGS "connwarnings"
#define SER_CONFWARNINGS "confwarnings"
#define SER_UIDISPLAYMODE "uidisplaymode"
#define SER_RICHPRESENCE "richpresence"
#define SER_GAMEPADMOUSE "gamepadmouse"
#define SER_DEFAULTVER "defaultver"
#define SER_PACKETSIZE "packetsize"
#define SER_DETECTNETBLOCKING "detectnetblocking"
#define SER_SHOWPERFOVERLAY "showperfoverlay"
#define SER_SWAPMOUSEBUTTONS "swapmousebuttons"
#define SER_MUTEONFOCUSLOSS "muteonfocusloss"
#define SER_BACKGROUNDGAMEPAD "backgroundgamepad"
#define SER_REVERSESCROLL "reversescroll"
#define SER_SWAPFACEBUTTONS "swapfacebuttons"
#define SER_CAPTURESYSKEYS "capturesyskeys"
#define SER_KEEPAWAKE "keepawake"
#define SER_LANGUAGE "language"
#define SER_RENDERER "renderer"

// ARBS-W (B2 D9)
#define SER_ARBS_AMP "arbsamp"
#define SER_ARBS_GAIN "arbsgain"
#define SER_ARBS_GATE "arbsgate"
#define SER_ARBS_SILENCE "arbssilence"
#define SER_ARBS_CURVE "arbscurve"
#define SER_ARBS_TAPS "arbstaps"
#define SER_ARBS_JITTER "arbsjitterfixed"
#define SER_ARBS_TRIGGER "arbstrigger"
#define SER_ARBS_TRIGGER_STRENGTH "arbstriggerstrength"
#define SER_ARBS_VERBOSE "arbsverboselog"
#define SER_ARBS_APEX_FIRST "arbsapexfirst"
#define SER_ARBS_APEX_ONLY "arbsapexonly"
#define SER_CHECKFORUPDATES "checkforupdates"

#define CURRENT_DEFAULT_VER 2

static StreamingPreferences* s_GlobalPrefs;

Q_GLOBAL_STATIC(QReadWriteLock, s_GlobalPrefsLock)

StreamingPreferences::StreamingPreferences(QQmlEngine *qmlEngine)
    : m_QmlEngine(qmlEngine)
{
    reload();
}

StreamingPreferences* StreamingPreferences::get(QQmlEngine *qmlEngine)
{
    {
        QReadLocker readGuard(s_GlobalPrefsLock);

        // If we have a preference object and it's associated with a QML engine or
        // if the caller didn't specify a QML engine, return the existing object.
        if (s_GlobalPrefs && (s_GlobalPrefs->m_QmlEngine || !qmlEngine)) {
            // The lifetime logic here relies on the QML engine also being a singleton.
            Q_ASSERT(!qmlEngine || s_GlobalPrefs->m_QmlEngine == qmlEngine);
            return s_GlobalPrefs;
        }
    }

    {
        QWriteLocker writeGuard(s_GlobalPrefsLock);

        // If we already have an preference object but the QML engine is now available,
        // associate the QML engine with the preferences.
        if (s_GlobalPrefs) {
            if (!s_GlobalPrefs->m_QmlEngine) {
                s_GlobalPrefs->m_QmlEngine = qmlEngine;
            }
            else {
                // We could reach this codepath if another thread raced with us
                // and created the object while we were outside the pref lock.
                Q_ASSERT(!qmlEngine || s_GlobalPrefs->m_QmlEngine == qmlEngine);
            }
        }
        else {
            s_GlobalPrefs = new StreamingPreferences(qmlEngine);
        }

        return s_GlobalPrefs;
    }
}

#ifdef ARBS_W
// UI2 (CC_TASK_UI2_S2 2-1): every hidden row of the settings layout table (app/gui/SettingsLayout.js, in qml.qrc) with
// a "fixed" value overrides the stored value of that key when the settings are read. [count] = number of keys, -1 when
// the table could not be read (then nothing is overridden; arbssilence stays 4 through arbs_settings.h anyway).
static QHash<QString, QString> arbsLayoutFixedValues(int* count)
{
    QHash<QString, QString> out;
    *count = -1;
    QFile f(QStringLiteral(":/gui/SettingsLayout.js"));
    if (!f.open(QIODevice::ReadOnly)) {
        return out;
    }
    std::vector<arbsw::layout::Row> rows;
    std::string error;
    if (!arbsw::layout::parse(f.readAll().toStdString(), rows, &error)) {
        qWarning() << "ARBS-W: settings layout table not read:" << QString::fromStdString(error);
        return out;
    }
    for (const auto& kv : arbsw::layout::hiddenFixed(rows)) {
        out.insert(QString::fromStdString(kv.first), QString::fromStdString(kv.second));
    }
    *count = out.size();
    return out;
}
#endif

void StreamingPreferences::reload()
{
    QSettings settings;
#ifdef ARBS_W
    int layoutFixed = -1;
    const QHash<QString, QString> fixedValues = arbsLayoutFixedValues(&layoutFixed);
    // value of a key: the layout table's fixed value for hidden settings, otherwise the stored value or the default
    auto readSetting = [&](const char* key, const QVariant& def) -> QVariant {
        const auto it = fixedValues.constFind(QString::fromLatin1(key));
        return it != fixedValues.cend() ? QVariant(it.value()) : settings.value(key, def);
    };
#else
    auto readSetting = [&](const char* key, const QVariant& def) -> QVariant { return settings.value(key, def); };
#endif

    int defaultVer = readSetting(SER_DEFAULTVER, 0).toInt();

#ifdef Q_OS_DARWIN
    recommendedFullScreenMode = WindowMode::WM_FULLSCREEN_DESKTOP;
#else
    // Wayland doesn't support modesetting, so use fullscreen desktop mode
    // unless we have a slow GPU (which can take advantage of wp_viewporter
    // to reduce GPU load with lower resolution video streams).
    if (WMUtils::isRunningWayland() && !WMUtils::isGpuSlow()) {
        recommendedFullScreenMode = WindowMode::WM_FULLSCREEN_DESKTOP;
    }
    else {
        recommendedFullScreenMode = WindowMode::WM_FULLSCREEN;
    }
#endif

    width = readSetting(SER_WIDTH, 1920).toInt();
    height = readSetting(SER_HEIGHT, 1080).toInt();
    fps = readSetting(SER_FPS, 60).toInt();
    enableYUV444 = readSetting(SER_YUV444, false).toBool();
    bitrateKbps = readSetting(SER_BITRATE, getDefaultBitrate(width, height, fps, enableYUV444)).toInt();
    unlockBitrate = readSetting(SER_UNLOCK_BITRATE, false).toBool();
    autoAdjustBitrate = readSetting(SER_AUTOADJUSTBITRATE, true).toBool();
    enableVsync = readSetting(SER_VSYNC, true).toBool();
    gameOptimizations = readSetting(SER_GAMEOPTS, true).toBool();
    playAudioOnHost = readSetting(SER_HOSTAUDIO, false).toBool();
    multiController = readSetting(SER_MULTICONT, true).toBool();
    enableMdns = readSetting(SER_MDNS, true).toBool();
    quitAppAfter = readSetting(SER_QUITAPPAFTER, false).toBool();
    absoluteMouseMode = readSetting(SER_ABSMOUSEMODE, false).toBool();
    absoluteTouchMode = readSetting(SER_ABSTOUCHMODE, true).toBool();
    framePacing = readSetting(SER_FRAMEPACING, false).toBool();
    connectionWarnings = readSetting(SER_CONNWARNINGS, true).toBool();
    configurationWarnings = readSetting(SER_CONFWARNINGS, true).toBool();
    richPresence = readSetting(SER_RICHPRESENCE, true).toBool();
#ifdef ARBS_W
    // ARBS-W b2f (B4 feature cleanup 1, provisional decision D-B4-6, planner has not ruled): default off for a new
    // settings file (upstream: true). The checkboxes stay in the settings view, so turning them on restores upstream.
    gamepadMouse = readSetting(SER_GAMEPADMOUSE, false).toBool();
    detectNetworkBlocking = readSetting(SER_DETECTNETBLOCKING, false).toBool();
#else
    gamepadMouse = readSetting(SER_GAMEPADMOUSE, true).toBool();
    detectNetworkBlocking = readSetting(SER_DETECTNETBLOCKING, true).toBool();
#endif
    showPerformanceOverlay = readSetting(SER_SHOWPERFOVERLAY, false).toBool();
    packetSize = readSetting(SER_PACKETSIZE, 0).toInt();
    swapMouseButtons = readSetting(SER_SWAPMOUSEBUTTONS, false).toBool();
    muteOnFocusLoss = readSetting(SER_MUTEONFOCUSLOSS, false).toBool();
    backgroundGamepad = readSetting(SER_BACKGROUNDGAMEPAD, false).toBool();
    reverseScrollDirection = readSetting(SER_REVERSESCROLL, false).toBool();
    swapFaceButtons = readSetting(SER_SWAPFACEBUTTONS, false).toBool();
    keepAwake = readSetting(SER_KEEPAWAKE, true).toBool();
    enableHdr = readSetting(SER_HDR, false).toBool();
    captureSysKeysMode = static_cast<CaptureSysKeysMode>(readSetting(SER_CAPTURESYSKEYS,
                                                         static_cast<int>(CaptureSysKeysMode::CSK_OFF)).toInt());
    audioConfig = static_cast<AudioConfig>(readSetting(SER_AUDIOCFG,
                                                  static_cast<int>(AudioConfig::AC_STEREO)).toInt());
    videoCodecConfig = static_cast<VideoCodecConfig>(readSetting(SER_VIDEOCFG,
                                                  static_cast<int>(VideoCodecConfig::VCC_AUTO)).toInt());
    videoDecoderSelection = static_cast<VideoDecoderSelection>(readSetting(SER_VIDEODEC,
                                                  static_cast<int>(VideoDecoderSelection::VDS_AUTO)).toInt());
    rendererSelection = static_cast<RendererSelection>(readSetting(SER_RENDERER,
                                                  static_cast<int>(RendererSelection::RS_AUTO)).toInt());
    windowMode = static_cast<WindowMode>(readSetting(SER_WINDOWMODE,
                                                        // Try to load from the old preference value too
                                                        static_cast<int>(readSetting(SER_FULLSCREEN, true).toBool() ?
                                                                             recommendedFullScreenMode : WindowMode::WM_WINDOWED)).toInt());
    uiDisplayMode = static_cast<UIDisplayMode>(readSetting(SER_UIDISPLAYMODE,
                                               static_cast<int>(readSetting(SER_STARTWINDOWED, true).toBool() ? UIDisplayMode::UI_WINDOWED
                                                                                                                 : UIDisplayMode::UI_MAXIMIZED)).toInt());
    language = static_cast<Language>(readSetting(SER_LANGUAGE,
                                                    static_cast<int>(Language::LANG_AUTO)).toInt());

    // ARBS-W: values outside the allowed lists fall back to the ASB defaults (ARBS-A A1-4b)
    {
        const arbsw::ArbsSettings d;
        arbsw::ArbsSettings s;
        s.amp = readSetting(SER_ARBS_AMP, d.amp).toInt();
        s.gain = readSetting(SER_ARBS_GAIN, d.gain).toDouble();
        s.gatePct = readSetting(SER_ARBS_GATE, d.gatePct).toInt();
        s.silence = readSetting(SER_ARBS_SILENCE, d.silence).toInt();
        s.curve = readSetting(SER_ARBS_CURVE, d.curve).toInt();
        s.taps = readSetting(SER_ARBS_TAPS, d.taps).toInt();
        s.jitterFixedMs = readSetting(SER_ARBS_JITTER, d.jitterFixedMs).toInt();
        s.trigger = readSetting(SER_ARBS_TRIGGER, d.trigger).toBool();
        s.triggerStrength = readSetting(SER_ARBS_TRIGGER_STRENGTH, d.triggerStrength).toInt();
        s.verbose = readSetting(SER_ARBS_VERBOSE, d.verbose).toBool();
        s.apexFirst = readSetting(SER_ARBS_APEX_FIRST, d.apexFirst).toBool();
        s.apexOnly = readSetting(SER_ARBS_APEX_ONLY, d.apexOnly).toBool();
        setArbsSettings(arbsw::settings::normalize(s));
    }
    checkForUpdates = readSetting(SER_CHECKFORUPDATES, false).toBool();

    // B4b F1/F2 (D-B4b-1): record the source of the defaults in question (key present in the settings file or not).
    // Read only - nothing is written here. The ARBS log line is a no-op before ArbsBridge::initEarly (dump mode).
    arbsSource = arbsw::PrefsSource();
    arbsSource.iniFormat = settings.format() == QSettings::IniFormat;
    arbsSource.iniExists = arbsSource.iniFormat && QFileInfo::exists(settings.fileName());
    arbsSource.gamepadMouse = gamepadMouse;
    arbsSource.gamepadMouseFromFile = settings.contains(SER_GAMEPADMOUSE);
    arbsSource.netBlock = detectNetworkBlocking;
    arbsSource.netBlockFromFile = settings.contains(SER_DETECTNETBLOCKING);
    arbsSource.silence = arbsSilence;
    arbsSource.silenceFromFile = settings.contains(SER_ARBS_SILENCE);
#ifdef ARBS_W
    arbsSource.layoutFixed = layoutFixed;
#endif
#ifdef ARBS_W
    ArbsBridge::log(arbsw::prefsSourceLine(arbsSource).c_str());
#endif


    // Perform default settings updates as required based on last default version
    if (defaultVer < 1) {
#ifdef Q_OS_DARWIN
        // Update window mode setting on macOS from full-screen (old default) to borderless windowed (new default)
        if (windowMode == WindowMode::WM_FULLSCREEN) {
            windowMode = WindowMode::WM_FULLSCREEN_DESKTOP;
        }
#endif
    }
    if (defaultVer < 2) {
        if (windowMode == WindowMode::WM_FULLSCREEN && WMUtils::isRunningWayland()) {
            windowMode = WindowMode::WM_FULLSCREEN_DESKTOP;
        }
    }

    // Fixup VCC value to the new settings format with codec and HDR separate
    if (videoCodecConfig == VCC_FORCE_HEVC_HDR_DEPRECATED) {
        videoCodecConfig = VCC_AUTO;
        enableHdr = true;
    }
}

bool StreamingPreferences::retranslate()
{
    static QTranslator* translator = nullptr;

#if QT_VERSION < QT_VERSION_CHECK(5, 10, 0)
    if (m_QmlEngine != nullptr) {
        // Dynamic retranslation is not supported until Qt 5.10
        return false;
    }
#endif

    QTranslator* newTranslator = new QTranslator();
    QString languageSuffix = getSuffixFromLanguage(language);

    // Remove the old translator, even if we can't load a new one.
    // Otherwise we'll be stuck with the old translated values instead
    // of defaulting to English.
    if (translator != nullptr) {
        QCoreApplication::removeTranslator(translator);
        delete translator;
        translator = nullptr;
    }

    if (newTranslator->load(QString(":/languages/qml_") + languageSuffix)) {
        qInfo() << "Successfully loaded translation for" << languageSuffix;

        translator = newTranslator;
        QCoreApplication::installTranslator(translator);
    }
    else {
        qInfo() << "No translation available for" << languageSuffix;
        delete newTranslator;
    }

    if (m_QmlEngine != nullptr) {
#if QT_VERSION >= QT_VERSION_CHECK(5, 10, 0)
        // This is a dynamic retranslation from the settings page.
        // We have to kick the QML engine into reloading our text.
        m_QmlEngine->retranslate();
#else
        // Unreachable below Qt 5.10 due to the check above
        Q_ASSERT(false);
#endif
    }
    else {
        // This is a translation from a non-QML context, which means
        // it is probably app startup. There's nothing to refresh.
    }

    return true;
}

QString StreamingPreferences::getSuffixFromLanguage(StreamingPreferences::Language lang)
{
    switch (lang)
    {
    case LANG_DE:
        return "de";
    case LANG_EN:
        return "en";
    case LANG_FR:
        return "fr";
    case LANG_ZH_CN:
        return "zh_CN";
    case LANG_NB_NO:
        return "nb_NO";
    case LANG_RU:
        return "ru";
    case LANG_ES:
        return "es";
    case LANG_JA:
        return "ja";
    case LANG_VI:
        return "vi";
    case LANG_TH:
        return "th";
    case LANG_KO:
        return "ko";
    case LANG_HU:
        return "hu";
    case LANG_NL:
        return "nl";
    case LANG_SV:
        return "sv";
    case LANG_TR:
        return "tr";
    case LANG_UK:
        return "uk";
    case LANG_ZH_TW:
        return "zh_TW";
    case LANG_PT:
        return "pt";
    case LANG_PT_BR:
        return "pt_BR";
    case LANG_EL:
        return "el";
    case LANG_IT:
        return "it";
    case LANG_HI:
        return "hi";
    case LANG_PL:
        return "pl";
    case LANG_CS:
        return "cs";
    case LANG_HE:
        return "he";
    case LANG_CKB:
        return "ckb";
    case LANG_LT:
        return "lt";
    case LANG_ET:
        return "et";
    case LANG_BG:
        return "bg";
    case LANG_EO:
        return "eo";
    case LANG_TA:
        return "ta";
    case LANG_AUTO:
    default:
        return QLocale::system().name();
    }
}

void StreamingPreferences::save()
{
    QSettings settings;

    settings.setValue(SER_WIDTH, width);
    settings.setValue(SER_HEIGHT, height);
    settings.setValue(SER_FPS, fps);
    settings.setValue(SER_BITRATE, bitrateKbps);
    settings.setValue(SER_UNLOCK_BITRATE, unlockBitrate);
    settings.setValue(SER_AUTOADJUSTBITRATE, autoAdjustBitrate);
    settings.setValue(SER_VSYNC, enableVsync);
    settings.setValue(SER_GAMEOPTS, gameOptimizations);
    settings.setValue(SER_HOSTAUDIO, playAudioOnHost);
    settings.setValue(SER_MULTICONT, multiController);
    settings.setValue(SER_MDNS, enableMdns);
    settings.setValue(SER_QUITAPPAFTER, quitAppAfter);
    settings.setValue(SER_ABSMOUSEMODE, absoluteMouseMode);
    settings.setValue(SER_ABSTOUCHMODE, absoluteTouchMode);
    settings.setValue(SER_FRAMEPACING, framePacing);
    settings.setValue(SER_CONNWARNINGS, connectionWarnings);
    settings.setValue(SER_CONFWARNINGS, configurationWarnings);
    settings.setValue(SER_RICHPRESENCE, richPresence);
    settings.setValue(SER_GAMEPADMOUSE, gamepadMouse);
    settings.setValue(SER_PACKETSIZE, packetSize);
    settings.setValue(SER_DETECTNETBLOCKING, detectNetworkBlocking);
    settings.setValue(SER_SHOWPERFOVERLAY, showPerformanceOverlay);
    settings.setValue(SER_AUDIOCFG, static_cast<int>(audioConfig));
    settings.setValue(SER_HDR, enableHdr);
    settings.setValue(SER_YUV444, enableYUV444);
    settings.setValue(SER_VIDEOCFG, static_cast<int>(videoCodecConfig));
    settings.setValue(SER_VIDEODEC, static_cast<int>(videoDecoderSelection));
    settings.setValue(SER_RENDERER, static_cast<int>(rendererSelection));
    settings.setValue(SER_WINDOWMODE, static_cast<int>(windowMode));
    settings.setValue(SER_UIDISPLAYMODE, static_cast<int>(uiDisplayMode));
    settings.setValue(SER_LANGUAGE, static_cast<int>(language));
    settings.setValue(SER_DEFAULTVER, CURRENT_DEFAULT_VER);
    settings.setValue(SER_SWAPMOUSEBUTTONS, swapMouseButtons);
    settings.setValue(SER_MUTEONFOCUSLOSS, muteOnFocusLoss);
    settings.setValue(SER_BACKGROUNDGAMEPAD, backgroundGamepad);
    settings.setValue(SER_REVERSESCROLL, reverseScrollDirection);
    settings.setValue(SER_SWAPFACEBUTTONS, swapFaceButtons);
    settings.setValue(SER_CAPTURESYSKEYS, captureSysKeysMode);
    settings.setValue(SER_KEEPAWAKE, keepAwake);
    settings.setValue(SER_ARBS_AMP, arbsAmp);
    settings.setValue(SER_ARBS_GAIN, arbsGain);
    settings.setValue(SER_ARBS_GATE, arbsGate);
    settings.setValue(SER_ARBS_SILENCE, arbsSilence);
    settings.setValue(SER_ARBS_CURVE, arbsCurve);
    settings.setValue(SER_ARBS_TAPS, arbsTaps);
    settings.setValue(SER_ARBS_JITTER, arbsJitterFixed);
    settings.setValue(SER_ARBS_TRIGGER, arbsTrigger);
    settings.setValue(SER_ARBS_TRIGGER_STRENGTH, arbsTriggerStrength);
    settings.setValue(SER_ARBS_VERBOSE, arbsVerboseLog);
    settings.setValue(SER_ARBS_APEX_FIRST, arbsApexFirst);
    settings.setValue(SER_ARBS_APEX_ONLY, arbsApexOnly);
    settings.setValue(SER_CHECKFORUPDATES, checkForUpdates);
}

void StreamingPreferences::setArbsSettings(const arbsw::ArbsSettings& s)
{
    arbsAmp = s.amp;
    arbsGain = s.gain;
    arbsGate = s.gatePct;
    arbsSilence = s.silence;
    arbsCurve = s.curve;
    arbsTaps = s.taps;
    arbsJitterFixed = s.jitterFixedMs;
    arbsTrigger = s.trigger;
    arbsTriggerStrength = s.triggerStrength;
    arbsVerboseLog = s.verbose;
    arbsApexFirst = s.apexFirst;
    arbsApexOnly = s.apexOnly;
}

void StreamingPreferences::restoreArbsDefaults()
{
    setArbsSettings(arbsw::ArbsSettings());
    save();
    emit arbsChanged();
}

void StreamingPreferences::openLogFolder()
{
    QDesktopServices::openUrl(QUrl::fromLocalFile(Path::getLogDir()));
}

QString StreamingPreferences::arbsStatus()
{
#ifdef ARBS_W
    return ArbsBridge::statusText();
#else
    return QStringLiteral("NONE");
#endif
}

int StreamingPreferences::getDefaultBitrate(int width, int height, int fps, bool yuv444)
{
    // Don't scale bitrate linearly beyond 60 FPS. It's definitely not a linear
    // bitrate increase for frame rate once we get to values that high.
    float frameRateFactor = (fps <= 60 ? fps : (qSqrt(fps / 60.f) * 60.f)) / 30.f;

    // TODO: Collect some empirical data to see if these defaults make sense.
    // We're just using the values that the Shield used, as we have for years.
    static const struct resTable {
        int pixels;
        int factor;
    } resTable[] {
        { 640 * 360, 1 },
        { 854 * 480, 2 },
        { 1280 * 720, 5 },
        { 1920 * 1080, 10 },
        { 2560 * 1440, 20 },
        { 3840 * 2160, 40 },
        { -1, -1 },
    };

    // Calculate the resolution factor by linear interpolation of the resolution table
    float resolutionFactor;
    int pixels = width * height;
    for (int i = 0;; i++) {
        if (pixels == resTable[i].pixels) {
            // We can bail immediately for exact matches
            resolutionFactor = resTable[i].factor;
            break;
        }
        else if (pixels < resTable[i].pixels) {
            if (i == 0) {
                // Never go below the lowest resolution entry
                resolutionFactor = resTable[i].factor;
            }
            else {
                // Interpolate between the entry greater than the chosen resolution (i) and the entry less than the chosen resolution (i-1)
                resolutionFactor = ((float)(pixels - resTable[i-1].pixels) / (resTable[i].pixels - resTable[i-1].pixels)) * (resTable[i].factor - resTable[i-1].factor) + resTable[i-1].factor;
            }
            break;
        }
        else if (resTable[i].pixels == -1) {
            // Never go above the highest resolution entry
            resolutionFactor = resTable[i-1].factor;
            break;
        }
    }

    if (yuv444) {
        // This is rough estimation based on the fact that 4:4:4 doubles the amount of raw YUV data compared to 4:2:0
        resolutionFactor *= 2;
    }

    return qRound(resolutionFactor * frameRateFactor) * 1000;
}
