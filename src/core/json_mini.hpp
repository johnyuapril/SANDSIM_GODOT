// 아주 작은 JSON 읽개 (물질·반응 표 읽기용). 외부 라이브러리 없이 엔진 코어만으로 빌드되게 한다.
#pragma once
#include <cstdlib>
#include <map>
#include <memory>
#include <string>
#include <vector>

namespace sandsim {

struct JVal {
	enum Type { NUL, BOOL, NUM, STR, ARR, OBJ } type = NUL;
	bool b = false;
	double n = 0;
	std::string s;
	std::vector<JVal> a;
	std::vector<std::pair<std::string, JVal>> o; // 순서 유지

	const JVal *get(const std::string &k) const {
		if (type != OBJ) return nullptr;
		for (auto &kv : o) if (kv.first == k) return &kv.second;
		return nullptr;
	}
	bool has(const std::string &k) const { return get(k) != nullptr; }
	double num(const std::string &k, double def) const { const JVal *v = get(k); return v && v->type == NUM ? v->n : def; }
	std::string str(const std::string &k, const std::string &def = "") const { const JVal *v = get(k); return v && v->type == STR ? v->s : def; }
	bool flag(const std::string &k) const { const JVal *v = get(k); return v && ((v->type == BOOL && v->b) || (v->type == NUM && v->n != 0)); }
};

class JParser {
public:
	explicit JParser(const std::string &t) : s(t) {}
	std::string err;
	JVal parse() { ws(); JVal v = value(); ws(); if (err.empty() && p != s.size()) fail("뒤에 남은 글자"); return v; }

private:
	const std::string &s;
	size_t p = 0;
	void fail(const char *m) { if (err.empty()) err = std::string("JSON: ") + m + " @" + std::to_string(p); p = s.size(); }
	char at() const { return p < s.size() ? s[p] : '\0'; }
	void ws() { while (p < s.size() && (s[p] == ' ' || s[p] == '\n' || s[p] == '\r' || s[p] == '\t')) p++; }
	JVal value() {
		if (p >= s.size()) { fail("끝"); return JVal(); }
		char c = s[p];
		JVal v;
		if (c == '{') {
			v.type = JVal::OBJ; p++; ws();
			if (at() == '}') { p++; return v; }
			while (true) {
				ws(); if (at() != '"') { fail("키"); return v; }
				std::string k = str(); ws(); if (at() != ':') { fail(":"); return v; } p++; ws();
				v.o.emplace_back(k, value()); ws();
				if (at() == ',') { p++; continue; }
				if (at() == '}') { p++; break; }
				fail("객체"); return v;
			}
		} else if (c == '[') {
			v.type = JVal::ARR; p++; ws();
			if (at() == ']') { p++; return v; }
			while (true) {
				ws(); v.a.push_back(value()); ws();
				if (at() == ',') { p++; continue; }
				if (at() == ']') { p++; break; }
				fail("배열"); return v;
			}
		} else if (c == '"') {
			v.type = JVal::STR; v.s = str();
		} else if (s.compare(p, 4, "true") == 0) { v.type = JVal::BOOL; v.b = true; p += 4; }
		else if (s.compare(p, 5, "false") == 0) { v.type = JVal::BOOL; v.b = false; p += 5; }
		else if (s.compare(p, 4, "null") == 0) { v.type = JVal::NUL; p += 4; }
		else {
			const char *b = s.c_str() + p; char *e = nullptr;
			v.type = JVal::NUM; v.n = std::strtod(b, &e);
			if (e == b) { fail("값"); return v; }
			p += (size_t)(e - b);
		}
		return v;
	}
	std::string str() {
		std::string r; p++;
		while (p < s.size() && s[p] != '"') {
			char c = s[p++];
			if (c == '\\') {
				char e = s[p++];
				switch (e) {
					case 'n': r += '\n'; break; case 't': r += '\t'; break; case 'r': r += '\r'; break;
					case 'b': r += '\b'; break; case 'f': r += '\f'; break;
					case 'u': {
						unsigned cp = (unsigned)std::strtoul(s.substr(p, 4).c_str(), nullptr, 16); p += 4;
						if (cp < 0x80) r += (char)cp;
						else if (cp < 0x800) { r += (char)(0xC0 | (cp >> 6)); r += (char)(0x80 | (cp & 63)); }
						else { r += (char)(0xE0 | (cp >> 12)); r += (char)(0x80 | ((cp >> 6) & 63)); r += (char)(0x80 | (cp & 63)); }
						break;
					}
					default: r += e;
				}
			} else r += c;
		}
		p++;
		return r;
	}
};

inline JVal parse_json(const std::string &text, std::string *err = nullptr) { JParser P(text); JVal v = P.parse(); if (err) *err = P.err; return v; }

} // namespace sandsim
