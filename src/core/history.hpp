// 시간 기록기: 매 틱 상태를 쌓아 두고 앞뒤로 오간다 (Godot에 의존하지 않음).
// 고정 부분(칸 배열)은 앞 프레임과의 XOR 차분을 0 구간 길이로 압축해 저장하고,
// 가변 부분(입자·몸체 등)은 프레임마다 통째로 저장한다.
// 차분은 대칭이라 같은 차분으로 앞으로도 뒤로도 간다: state[k] ^ delta[k] = state[k+1]
#pragma once
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <deque>
#include <vector>

namespace sandsim {

class History {
public:
	size_t maxBytes = 256u << 20;

	bool empty() const { return vars.empty(); }
	int length() const { return (int)vars.size(); }
	int index() const { return pos; }
	int base() const { return first; }   // 지워진(너무 오래된) 프레임 수
	size_t bytes() const { return total; }
	bool atEnd() const { return pos == (int)vars.size() - 1; }
	const uint8_t *fixed() const { return cur.data(); }
	size_t fixedSize() const { return cur.size(); }
	const std::vector<uint8_t> &var() const { return vars[pos]; }

	void clear() { cur.clear(); deltas.clear(); vars.clear(); pos = -1; total = 0; first = 0; }

	// 새 프레임을 맨 끝에 추가. 지금 위치가 끝이 아니면 그 뒤를 버린다(갈래)
	void record(const uint8_t *fx, size_t n, std::vector<uint8_t> &&var) {
		if (vars.empty() || cur.size() != n) {
			clear(); cur.assign(fx, fx + n); vars.push_back(std::move(var)); pos = 0; total = n + vars.back().size(); return;
		}
		truncate();
		std::vector<uint8_t> d; encode(cur.data(), fx, n, d);
		memcpy(cur.data(), fx, n);
		total += d.size() + var.size();
		deltas.push_back(std::move(d)); vars.push_back(std::move(var)); pos++;
		while (total > maxBytes && pos > 0 && deltas.size() > 1) {
			total -= deltas.front().size() + vars.front().size();
			deltas.pop_front(); vars.pop_front(); pos--; first++;
		}
	}
	// 지금 위치 뒤의 기록을 버림
	void truncate() {
		while ((int)vars.size() - 1 > pos) { total -= deltas.back().size() + vars.back().size(); deltas.pop_back(); vars.pop_back(); }
	}
	// target 프레임으로 이동 (0 = 가장 오래된 것)
	void seek(int target) {
		if (vars.empty()) return;
		if (target < 0) target = 0; if (target > (int)vars.size() - 1) target = (int)vars.size() - 1;
		while (pos > target) { apply(deltas[pos - 1]); pos--; }
		while (pos < target) { apply(deltas[pos]); pos++; }
	}
	// 지금 위치에서 k 프레임 전 고정 상태를 out에 만든다(복원 붓의 기준)
	void fixedAt(int target, std::vector<uint8_t> &out) const {
		out = cur; if (vars.empty()) return;
		if (target < 0) target = 0; if (target > (int)vars.size() - 1) target = (int)vars.size() - 1;
		for (int p = pos; p > target; p--) applyTo(out, deltas[p - 1]);
		for (int p = pos; p < target; p++) applyTo(out, deltas[p]);
	}

	static void encode(const uint8_t *a, const uint8_t *b, size_t n, std::vector<uint8_t> &out) {
		size_t i = 0;
		while (i < n) {
			size_t z = i;
			while (z + 8 <= n) { uint64_t x, y; memcpy(&x, a + z, 8); memcpy(&y, b + z, 8); if (x != y) break; z += 8; }
			while (z < n && a[z] == b[z]) z++;
			if (z >= n) break;
			size_t l = z, eq = 0;
			while (l < n) { if (a[l] == b[l]) { if (++eq >= 16) break; } else eq = 0; l++; }
			const size_t end = l < n ? l + 1 - eq : n - eq;
			put(out, z - i); put(out, end - z);
			for (size_t k = z; k < end; k++) out.push_back(a[k] ^ b[k]);
			i = end;
		}
	}

private:
	std::vector<uint8_t> cur;
	std::deque<std::vector<uint8_t>> deltas, vars;
	int pos = -1, first = 0;
	size_t total = 0;

	static void put(std::vector<uint8_t> &o, size_t v) { while (v >= 0x80) { o.push_back((uint8_t)(v | 0x80)); v >>= 7; } o.push_back((uint8_t)v); }
	static size_t get(const uint8_t *&p) { size_t v = 0; int s = 0; while (*p & 0x80) { v |= (size_t)(*p++ & 0x7f) << s; s += 7; } v |= (size_t)(*p++) << s; return v; }
	static void applyTo(std::vector<uint8_t> &st, const std::vector<uint8_t> &d) {
		const uint8_t *p = d.data(), *e = p + d.size(); size_t at = 0; uint8_t *s = st.data();
		while (p < e) { at += get(p); size_t l = get(p); for (size_t k = 0; k < l; k++) s[at++] ^= *p++; }
	}
	void apply(const std::vector<uint8_t> &d) { applyTo(cur, d); }
};

} // namespace sandsim
