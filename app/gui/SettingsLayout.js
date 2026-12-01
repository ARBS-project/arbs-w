.pragma library
// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W settings layout (UI2, CC_TASK_UI2_S2 section 2): the ONE place that decides where each setting is shown.
// To change where an option appears, edit its row below (one line):
//   section: "display" | "controller" | "audio" | "input" | "connection" | "diagnostics" | "about" (shown in this order)
//   tier:    "basic" (always shown) | "advanced" (under the folded "Advanced Settings") | "hidden" (not shown)
//   order:   position inside its section and tier (smaller = higher; ties keep the order of this file)
//   fixed:   only for tier "hidden": the stored value used instead of the saved one at startup
//            (StreamingPreferences::reload, same form as the settings file, e.g. 4 or true). null = keep the saved value.
//            Rows that are not hidden must have "fixed": null.
// Format rule (read by app/arbs/arbs_layout.cpp, the unit tests and the CSV export): one row = one line between
// LAYOUT-BEGIN and LAYOUT-END, the fields in this order, values in JSON. "key" = settings-file key (two keys joined by
// "/") or the id of a button/text row. "common_id" = the same name ARBS-A uses for the same option ("w_" = ARBS-W only).
// The text shown to the user is not here: SettingsView.qml (qsTr, "label_key" = its English source) + languages/*.ts.

var sections = ["display", "controller", "audio", "input", "connection", "diagnostics", "about"]
var tiers = ["basic", "advanced", "hidden"]

var rows = [
// LAYOUT-BEGIN
    {"key": "width/height", "common_id": "resolution", "section": "display", "tier": "basic", "order": 10, "fixed": null, "label_key": "Resolution"},
    {"key": "fps", "common_id": "fps", "section": "display", "tier": "basic", "order": 20, "fixed": null, "label_key": "Frame rate (FPS)"},
    {"key": "bitrate", "common_id": "bitrate", "section": "display", "tier": "basic", "order": 30, "fixed": null, "label_key": "Video bitrate:"},
    {"key": "autoadjustbitrate", "common_id": "w_bitrate_use_default", "section": "display", "tier": "basic", "order": 40, "fixed": null, "label_key": "Use Default (%1 Mbps)"},
    {"key": "windowmode", "common_id": "display_mode", "section": "display", "tier": "basic", "order": 50, "fixed": null, "label_key": "Display mode"},
    {"key": "vsync", "common_id": "w_vsync", "section": "display", "tier": "advanced", "order": 110, "fixed": null, "label_key": "V-Sync"},
    {"key": "framepacing", "common_id": "frame_pacing", "section": "display", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Frame pacing"},
    {"key": "hdr", "common_id": "hdr", "section": "display", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Enable HDR"},
    {"key": "videodec", "common_id": "w_video_decoder", "section": "display", "tier": "advanced", "order": 140, "fixed": null, "label_key": "Video decoder"},
    {"key": "videocfg", "common_id": "video_codec", "section": "display", "tier": "advanced", "order": 150, "fixed": null, "label_key": "Video codec"},
    {"key": "yuv444", "common_id": "w_yuv444", "section": "display", "tier": "advanced", "order": 160, "fixed": null, "label_key": "Enable YUV 4:4:4"},
    {"key": "unlockbitrate", "common_id": "w_unlock_bitrate", "section": "display", "tier": "advanced", "order": 170, "fixed": null, "label_key": "Unlock bitrate limit (Experimental)"},
    {"key": "uidisplaymode", "common_id": "w_ui_display_mode", "section": "display", "tier": "advanced", "order": 180, "fixed": null, "label_key": "GUI display mode"},
    {"key": "keepawake", "common_id": "w_keep_awake", "section": "display", "tier": "advanced", "order": 190, "fixed": null, "label_key": "Keep the display awake while streaming"},
    {"key": "renderer", "common_id": "w_renderer", "section": "display", "tier": "hidden", "order": 900, "fixed": 0, "label_key": "Renderer"},
    {"key": "arbs_status", "common_id": "apex_status", "section": "controller", "tier": "basic", "order": 10, "fixed": null, "label_key": "Applies from the next stream. Last APEX state: %1"},
    {"key": "arbsamp", "common_id": "apex_haptics_strength", "section": "controller", "tier": "basic", "order": 20, "fixed": null, "label_key": "APEX vibration strength (default %1)"},
    {"key": "arbstrigger", "common_id": "apex_trigger_rumble", "section": "controller", "tier": "basic", "order": 30, "fixed": null, "label_key": "APEX trigger vibration (adaptive trigger effects on the APEX triggers)"},
    {"key": "arbstriggerstrength", "common_id": "apex_trigger_strength", "section": "controller", "tier": "basic", "order": 40, "fixed": null, "label_key": "Trigger vibration strength (default %1)"},
    {"key": "arbs_restore_defaults", "common_id": "apex_reset_defaults", "section": "controller", "tier": "basic", "order": 50, "fixed": null, "label_key": "Restore defaults"},
    {"key": "arbsgain", "common_id": "apex_haptics_gain", "section": "controller", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Vibration gain (default %1)"},
    {"key": "arbsgate", "common_id": "apex_noise_gate", "section": "controller", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Noise gate (default off)"},
    {"key": "arbscurve", "common_id": "apex_amp_curve", "section": "controller", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Amplitude curve (default standard)"},
    {"key": "arbstaps", "common_id": "apex_filter_length", "section": "controller", "tier": "advanced", "order": 140, "fixed": null, "label_key": "Filter length (default %1)"},
    {"key": "arbsjitterfixed", "common_id": "apex_jitter_buffer", "section": "controller", "tier": "advanced", "order": 150, "fixed": null, "label_key": "Vibration delay buffer (default automatic)"},
    {"key": "arbsapexonly", "common_id": "w_apex_only", "section": "controller", "tier": "advanced", "order": 160, "fixed": null, "label_key": "APEX only: hide other gamepads from the host while the APEX is connected (default on)"},
    {"key": "arbsapexfirst", "common_id": "apex_first_controller", "section": "controller", "tier": "advanced", "order": 170, "fixed": null, "label_key": "APEX first: report the APEX as gamepad #1 (player 1), other gamepads after it (default on, used when APEX only is off)"},
    {"key": "swapfacebuttons", "common_id": "swap_face_buttons", "section": "controller", "tier": "advanced", "order": 180, "fixed": null, "label_key": "Swap A/B and X/Y gamepad buttons"},
    {"key": "multicontroller", "common_id": "gamepad1_always_connected", "section": "controller", "tier": "advanced", "order": 190, "fixed": null, "label_key": "Force gamepad #1 always connected"},
    {"key": "gamepadmouse", "common_id": "gamepad_mouse", "section": "controller", "tier": "advanced", "order": 200, "fixed": null, "label_key": "Enable mouse control with gamepads by holding the 'Start' button"},
    {"key": "backgroundgamepad", "common_id": "w_background_gamepad", "section": "controller", "tier": "advanced", "order": 210, "fixed": null, "label_key": "Process gamepad input when ARBS-W is in the background"},
    {"key": "arbssilence", "common_id": "silence_mode", "section": "controller", "tier": "hidden", "order": 900, "fixed": 4, "label_key": "Silence handling"},
    {"key": "audiocfg", "common_id": "audio_config", "section": "audio", "tier": "basic", "order": 10, "fixed": null, "label_key": "Audio configuration"},
    {"key": "hostaudio", "common_id": "host_audio", "section": "audio", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Play audio on the host PC too"},
    {"key": "muteonfocusloss", "common_id": "w_mute_on_focus_loss", "section": "audio", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Mute audio stream when ARBS-W is not the active window"},
    {"key": "mouseacceleration", "common_id": "absolute_mouse_mode", "section": "input", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Optimize mouse for remote desktop instead of games"},
    {"key": "capturesyskeys", "common_id": "w_capture_sys_keys", "section": "input", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Capture system keyboard shortcuts"},
    {"key": "abstouchmode", "common_id": "touchscreen_trackpad", "section": "input", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Use touchscreen as a virtual trackpad"},
    {"key": "swapmousebuttons", "common_id": "w_swap_mouse_buttons", "section": "input", "tier": "advanced", "order": 140, "fixed": null, "label_key": "Swap left and right mouse buttons"},
    {"key": "reversescroll", "common_id": "w_reverse_scroll", "section": "input", "tier": "advanced", "order": 150, "fixed": null, "label_key": "Reverse mouse scrolling direction"},
    {"key": "gameopts", "common_id": "game_optimization", "section": "connection", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Optimize game settings for streaming"},
    {"key": "quitAppAfter", "common_id": "w_quit_app_after", "section": "connection", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Quit app on host PC after ending stream"},
    {"key": "mdns", "common_id": "w_mdns", "section": "connection", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Automatically find PCs on the local network (Recommended)"},
    {"key": "detectnetblocking", "common_id": "w_detect_net_blocking", "section": "connection", "tier": "advanced", "order": 140, "fixed": null, "label_key": "Automatically detect blocked connections"},
    {"key": "arbsverboselog", "common_id": "verbose_log", "section": "diagnostics", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Verbose APEX log (keep per-second lines after 20 MB)"},
    {"key": "arbs_open_log", "common_id": "open_log", "section": "diagnostics", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Open log folder"},
    {"key": "showperfoverlay", "common_id": "perf_overlay", "section": "diagnostics", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Show performance stats while streaming"},
    {"key": "arbs_about", "common_id": "about", "section": "about", "tier": "basic", "order": 10, "fixed": null, "label_key": "ARBS-W %1 · based on Moonlight-qt %2 · GPL-3.0"},
    {"key": "checkforupdates", "common_id": "check_updates", "section": "about", "tier": "basic", "order": 20, "fixed": null, "label_key": "Check for ARBS-W updates at startup (off by default)"},
    {"key": "arbs_project_page", "common_id": "w_project_page", "section": "about", "tier": "basic", "order": 30, "fixed": null, "label_key": "Open project page"},
    {"key": "language", "common_id": "language", "section": "about", "tier": "advanced", "order": 110, "fixed": null, "label_key": "Language"},
    {"key": "connwarnings", "common_id": "w_connection_warnings", "section": "about", "tier": "advanced", "order": 120, "fixed": null, "label_key": "Show connection quality warnings"},
    {"key": "confwarnings", "common_id": "w_configuration_warnings", "section": "about", "tier": "advanced", "order": 130, "fixed": null, "label_key": "Show configuration warnings"},
    {"key": "richpresence", "common_id": "w_discord_presence", "section": "about", "tier": "hidden", "order": 900, "fixed": true, "label_key": "Discord Rich Presence integration"},
// LAYOUT-END
]
