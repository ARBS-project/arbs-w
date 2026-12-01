// SPDX-License-Identifier: GPL-3.0-or-later
// ARBS-W UI2: settings layout table reader (see arbs_layout.h).
#include "arbs_layout.h"

#include <algorithm>
#include <cstddef>
#include <set>

namespace arbsw {
namespace layout {

namespace {

const char* const kFieldOrder[] = {"key", "common_id", "section", "tier", "order", "fixed", "label_key"};

std::string trim(const std::string& s) {
    size_t a = 0;
    size_t b = s.size();
    while (a < b && (s[a] == ' ' || s[a] == '\t' || s[a] == '\r')) a++;
    while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r')) b--;
    return s.substr(a, b - a);
}

struct Value {
    enum Kind { String, Number, Bool, Null } kind = Null;
    std::string text;
};

// minimal JSON for one flat object: strings (\" and \\ escapes only), integers/decimals, true, false, null
class LineParser {
public:
    explicit LineParser(const std::string& s) : s_(s) {}

    bool object(std::vector<std::pair<std::string, Value>>& out, std::string& why) {
        ws();
        if (!eat('{')) return fail(why, "expected {");
        ws();
        if (eat('}')) return end(why);
        for (;;) {
            ws();
            std::string name;
            if (!str(name)) return fail(why, "expected a field name");
            ws();
            if (!eat(':')) return fail(why, "expected :");
            ws();
            Value v;
            if (!value(v)) return fail(why, "bad value for " + name);
            out.emplace_back(name, v);
            ws();
            if (eat(',')) continue;
            if (eat('}')) return end(why);
            return fail(why, "expected , or }");
        }
    }

private:
    bool end(std::string& why) {
        ws();
        if (i_ != s_.size()) return fail(why, "text after }");
        return true;
    }
    static bool fail(std::string& why, const std::string& w) {
        why = w;
        return false;
    }
    void ws() {
        while (i_ < s_.size() && (s_[i_] == ' ' || s_[i_] == '\t')) i_++;
    }
    bool eat(char c) {
        if (i_ < s_.size() && s_[i_] == c) {
            i_++;
            return true;
        }
        return false;
    }
    bool str(std::string& out) {
        if (!eat('"')) return false;
        out.clear();
        while (i_ < s_.size()) {
            const char c = s_[i_++];
            if (c == '"') return true;
            if (c == '\\') {
                if (i_ >= s_.size()) return false;
                const char e = s_[i_++];
                if (e != '"' && e != '\\') return false;
                out += e;
            } else {
                out += c;
            }
        }
        return false;
    }
    bool word(const char* w) {
        const std::string lit(w);
        if (s_.compare(i_, lit.size(), lit) == 0) {
            i_ += lit.size();
            return true;
        }
        return false;
    }
    bool value(Value& v) {
        if (i_ < s_.size() && s_[i_] == '"') {
            v.kind = Value::String;
            return str(v.text);
        }
        if (word("true")) {
            v.kind = Value::Bool;
            v.text = "true";
            return true;
        }
        if (word("false")) {
            v.kind = Value::Bool;
            v.text = "false";
            return true;
        }
        if (word("null")) {
            v.kind = Value::Null;
            v.text.clear();
            return true;
        }
        const size_t start = i_;
        if (i_ < s_.size() && s_[i_] == '-') i_++;
        bool digits = false;
        while (i_ < s_.size() && ((s_[i_] >= '0' && s_[i_] <= '9') || s_[i_] == '.')) {
            digits = true;
            i_++;
        }
        if (!digits) return false;
        v.kind = Value::Number;
        v.text = s_.substr(start, i_ - start);
        return true;
    }

    const std::string& s_;
    size_t i_ = 0;
};

bool isSnake(const std::string& s) {
    if (s.empty() || !(s[0] >= 'a' && s[0] <= 'z')) return false;
    for (char c : s) {
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_')) return false;
    }
    return true;
}

std::string csvField(const std::string& s) {
    if (s.find_first_of(",\"\n\r") == std::string::npos) return s;
    std::string o = "\"";
    for (char c : s) {
        if (c == '"') o += '"';
        o += c;
    }
    return o + "\"";
}

}  // namespace

int sectionIndex(const std::string& s) {
    for (size_t i = 0; i < sizeof(kSections) / sizeof(kSections[0]); i++) {
        if (s == kSections[i]) return static_cast<int>(i);
    }
    return -1;
}

int tierIndex(const std::string& t) {
    for (size_t i = 0; i < sizeof(kTiers) / sizeof(kTiers[0]); i++) {
        if (t == kTiers[i]) return static_cast<int>(i);
    }
    return -1;
}

bool parse(const std::string& text, std::vector<Row>& rows, std::string* error) {
    rows.clear();
    bool inside = false;
    bool sawBegin = false;
    bool sawEnd = false;
    int lineNo = 0;
    size_t pos = 0;
    while (pos <= text.size()) {
        const size_t nl = text.find('\n', pos);
        const std::string raw = text.substr(pos, nl == std::string::npos ? std::string::npos : nl - pos);
        pos = nl == std::string::npos ? text.size() + 1 : nl + 1;
        lineNo++;
        std::string line = trim(raw);
        if (line == "// LAYOUT-BEGIN") {
            if (sawBegin) {
                if (error) *error = "line " + std::to_string(lineNo) + ": second LAYOUT-BEGIN";
                return false;
            }
            sawBegin = inside = true;
            continue;
        }
        if (line == "// LAYOUT-END") {
            if (!inside) {
                if (error) *error = "line " + std::to_string(lineNo) + ": LAYOUT-END without LAYOUT-BEGIN";
                return false;
            }
            inside = false;
            sawEnd = true;
            continue;
        }
        if (!inside || line.empty() || line.rfind("//", 0) == 0) continue;
        if (line.back() == ',') line.pop_back();
        std::vector<std::pair<std::string, Value>> fields;
        std::string why;
        LineParser p(line);
        if (!p.object(fields, why)) {
            if (error) *error = "line " + std::to_string(lineNo) + ": " + why;
            return false;
        }
        const size_t n = sizeof(kFieldOrder) / sizeof(kFieldOrder[0]);
        if (fields.size() != n) {
            if (error) *error = "line " + std::to_string(lineNo) + ": expected 7 fields";
            return false;
        }
        for (size_t i = 0; i < n; i++) {
            if (fields[i].first != kFieldOrder[i]) {
                if (error) *error = "line " + std::to_string(lineNo) + ": field " + std::to_string(i + 1) + " must be " + kFieldOrder[i];
                return false;
            }
        }
        Row r;
        r.line = lineNo;
        const Value& order = fields[4].second;
        const bool strings = fields[0].second.kind == Value::String && fields[1].second.kind == Value::String &&
                             fields[2].second.kind == Value::String && fields[3].second.kind == Value::String &&
                             fields[6].second.kind == Value::String;
        if (!strings || order.kind != Value::Number || order.text.find('.') != std::string::npos || order.text.size() > 6) {
            if (error) *error = "line " + std::to_string(lineNo) + ": wrong value type";
            return false;
        }
        r.key = fields[0].second.text;
        r.commonId = fields[1].second.text;
        r.section = fields[2].second.text;
        r.tier = fields[3].second.text;
        r.order = std::stoi(order.text);
        r.hasFixed = fields[5].second.kind != Value::Null;
        r.fixed = fields[5].second.text;
        r.labelKey = fields[6].second.text;
        rows.push_back(r);
    }
    if (!sawBegin || !sawEnd) {
        if (error) *error = "LAYOUT-BEGIN / LAYOUT-END markers missing";
        return false;
    }
    return true;
}

std::vector<std::string> splitKeys(const std::string& key) {
    std::vector<std::string> out;
    size_t start = 0;
    for (;;) {
        const size_t slash = key.find('/', start);
        out.push_back(key.substr(start, slash == std::string::npos ? std::string::npos : slash - start));
        if (slash == std::string::npos) break;
        start = slash + 1;
    }
    return out;
}

std::vector<std::string> validate(const std::vector<Row>& rows) {
    std::vector<std::string> problems;
    std::set<std::string> keys;
    std::set<std::string> ids;
    for (const Row& r : rows) {
        const std::string at = "line " + std::to_string(r.line) + " (" + r.key + "): ";
        if (sectionIndex(r.section) < 0) problems.push_back(at + "unknown section " + r.section);
        if (tierIndex(r.tier) < 0) problems.push_back(at + "unknown tier " + r.tier);
        if (r.order <= 0) problems.push_back(at + "order must be > 0");
        if (r.labelKey.empty()) problems.push_back(at + "label_key empty");
        if (!isSnake(r.commonId)) problems.push_back(at + "common_id must be snake_case");
        if (!ids.insert(r.commonId).second) problems.push_back(at + "common_id used twice");
        if (r.hasFixed && r.tier != "hidden") problems.push_back(at + "fixed only allowed on hidden rows");
        for (const std::string& k : splitKeys(r.key)) {
            if (k.empty()) problems.push_back(at + "empty key");
            else if (!keys.insert(k).second) problems.push_back(at + "key " + k + " used twice");
        }
    }
    return problems;
}

std::map<std::string, std::string> hiddenFixed(const std::vector<Row>& rows) {
    std::map<std::string, std::string> out;
    for (const Row& r : rows) {
        if (r.tier != "hidden" || !r.hasFixed) continue;
        for (const std::string& k : splitKeys(r.key)) out[k] = r.fixed;
    }
    return out;
}

std::string toCsv(const std::vector<Row>& rows) {
    std::vector<const Row*> sorted;
    for (const Row& r : rows) sorted.push_back(&r);
    std::stable_sort(sorted.begin(), sorted.end(), [](const Row* a, const Row* b) {
        const int sa = sectionIndex(a->section), sb = sectionIndex(b->section);
        if (sa != sb) return sa < sb;
        const int ta = tierIndex(a->tier), tb = tierIndex(b->tier);
        if (ta != tb) return ta < tb;
        return a->order < b->order;
    });
    std::string o = "key,common_id,section,tier,order,fixed,label_key\n";
    for (const Row* r : sorted) {
        o += csvField(r->key) + "," + csvField(r->commonId) + "," + csvField(r->section) + "," + csvField(r->tier) + "," +
             std::to_string(r->order) + "," + (r->hasFixed ? csvField(r->fixed) : std::string()) + "," +
             csvField(r->labelKey) + "\n";
    }
    return o;
}

}  // namespace layout
}  // namespace arbsw
