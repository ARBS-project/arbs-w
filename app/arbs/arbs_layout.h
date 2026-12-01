// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2 (CC_TASK_UI2_S2 section 2): reader for the settings layout table app/gui/SettingsLayout.js.
// Pure C++ (no Qt) so the table rules are unit-tested; StreamingPreferences::reload() uses hiddenFixed() to apply the
// fixed value of every hidden setting, and the tests export the table as CSV (out/UI2/layout_W.csv).
// Row format (one row = one line between "// LAYOUT-BEGIN" and "// LAYOUT-END"):
//   {"key": "...", "common_id": "...", "section": "...", "tier": "...", "order": N, "fixed": <json>, "label_key": "..."},
#pragma once

#include <map>
#include <string>
#include <vector>

namespace arbsw {
namespace layout {

constexpr const char* kSections[] = {"display", "controller", "audio", "input", "connection", "diagnostics", "about"};
constexpr const char* kTiers[] = {"basic", "advanced", "hidden"};

struct Row {
    std::string key;        // settings-file key ("width/height" = two keys) or the id of a button/text row
    std::string commonId;   // same name as ARBS-A for the same option, "w_" prefix = ARBS-W only
    std::string section;    // kSections
    std::string tier;       // kTiers
    int order = 0;
    bool hasFixed = false;  // false = JSON null
    std::string fixed;      // JSON value as text: 4, true, or the string content
    std::string labelKey;   // qsTr source text in SettingsView.qml
    int line = 0;           // 1-based line in the file
};

// Parses the rows. false + *error (line number and reason) on the first malformed row or missing markers.
bool parse(const std::string& text, std::vector<Row>& rows, std::string* error);

// Table rules: known section/tier, unique keys (also after splitting "a/b"), unique snake_case common_id,
// order > 0, label_key not empty, "fixed" only on hidden rows. Returns one text per problem (empty = OK).
std::vector<std::string> validate(const std::vector<Row>& rows);

// "width/height" -> {"width", "height"}
std::vector<std::string> splitKeys(const std::string& key);

// settings-file key -> fixed value text, for every hidden row with a fixed value
std::map<std::string, std::string> hiddenFixed(const std::vector<Row>& rows);

int sectionIndex(const std::string& s);  // -1 = unknown
int tierIndex(const std::string& t);     // -1 = unknown

// CSV (UTF-8, no BOM, LF): header key,common_id,section,tier,order,fixed,label_key; rows sorted by section, tier,
// order (ties: file order). fixed is empty when null.
std::string toCsv(const std::vector<Row>& rows);

}  // namespace layout
}  // namespace arbsw
