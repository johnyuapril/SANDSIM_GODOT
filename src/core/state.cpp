// 상태 저장·복원: 시간 되감기(기록기)와 '복원 붓'이 쓴다.
// 고정 부분은 배열별로 이어 붙인 평면 배치: [mat][life][burn][elec][shade][conc][fireT][stainM][stainA][fallN][dir][vel][hv][creep][VU][VV]
#include "sandsim.hpp"
#include <algorithm>
#include <cstring>

namespace sandsim {

namespace {
struct Wr {
	std::vector<uint8_t> &o;
	template <class T> void v(const T &x) { const uint8_t *p = (const uint8_t *)&x; o.insert(o.end(), p, p + sizeof(T)); }
	template <class T> void vec(const std::vector<T> &a) { v((uint32_t)a.size()); if (!a.empty()) { const uint8_t *p = (const uint8_t *)a.data(); o.insert(o.end(), p, p + a.size() * sizeof(T)); } }
	void str(const std::string &s) { v((uint32_t)s.size()); o.insert(o.end(), s.begin(), s.end()); }
};
struct Rd {
	const uint8_t *&p; const uint8_t *e; bool ok = true;
	template <class T> void v(T &x) { if (p + sizeof(T) > e) { ok = false; return; } memcpy(&x, p, sizeof(T)); p += sizeof(T); }
	template <class T> void vec(std::vector<T> &a) { uint32_t n = 0; v(n); if (!ok || p + (size_t)n * sizeof(T) > e) { ok = false; a.clear(); return; } a.resize(n); if (n) memcpy(a.data(), p, (size_t)n * sizeof(T)); p += (size_t)n * sizeof(T); }
	void str(std::string &s) { uint32_t n = 0; v(n); if (!ok || p + n > e) { ok = false; return; } s.assign((const char *)p, n); p += n; }
};
} // namespace

// 칸 하나의 바이트 수(배열 순서대로)
static const int CELL_SZ[] = { 1, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 4, 4, 4 };
static const int NPLANE = 14;

size_t World::fixedSize() const {
	size_t n = 0; for (int k = 0; k < NPLANE; k++) n += (size_t)CELL_SZ[k] * S;
	return n + (VU.size() + VV.size()) * sizeof(float);
}

void World::saveFixed(uint8_t *out) const {
	const void *src[NPLANE] = { mat, life, burn, elec, shade, conc, fireT, stainM, stainA, fallN, dir, vel, hv, creep };
	for (int k = 0; k < NPLANE; k++) { const size_t n = (size_t)CELL_SZ[k] * S; memcpy(out, src[k], n); out += n; }
	memcpy(out, VU.data(), VU.size() * sizeof(float)); out += VU.size() * sizeof(float);
	memcpy(out, VV.data(), VV.size() * sizeof(float));
}

void World::loadFixed(const uint8_t *in) {
	void *dst[NPLANE] = { mat, life, burn, elec, shade, conc, fireT, stainM, stainA, fallN, dir, vel, hv, creep };
	for (int k = 0; k < NPLANE; k++) { const size_t n = (size_t)CELL_SZ[k] * S; memcpy(dst[k], in, n); in += n; }
	memcpy(VU.data(), in, VU.size() * sizeof(float)); in += VU.size() * sizeof(float);
	memcpy(VV.data(), in, VV.size() * sizeof(float));
	memset(stamp, 0, S);
	std::fill(tileDirty.begin(), tileDirty.end(), 1);
	markRect(0, 0, W - 1, H - 1);
}

void World::saveVar(std::vector<uint8_t> &out) const {
	Wr w{ out };
	w.v((uint32_t)0x53415631);   // 'SAV1'
	w.v(seed); w.v(frame); w.v(curStamp); w.v(smokeCnt); w.v(smokeK); w.v(velUsed); w.v(GDN); w.v(gM); w.v(gUp);
	w.vec(particles); w.vec(projs); w.vec(beams); w.vec(bolts);
	w.vec(broken); w.vec(crackFx); w.vec(boltFx);
	std::vector<int> cr(cracks.begin(), cracks.end()); w.vec(cr);
	w.v((uint32_t)explQueue.size());
	for (auto &e : explQueue) { w.v(e.x); w.v(e.y); w.v(e.r); w.v(e.p); w.str(e.by); }
}

bool World::loadVar(const uint8_t *&p, const uint8_t *end) {
	Rd r{ p, end };
	uint32_t tag = 0; r.v(tag); if (tag != 0x53415631) return false;
	r.v(seed); r.v(frame); r.v(curStamp); r.v(smokeCnt); r.v(smokeK); r.v(velUsed); r.v(GDN); r.v(gM); r.v(gUp);
	r.vec(particles); r.vec(projs); r.vec(beams); r.vec(bolts);
	r.vec(broken); r.vec(crackFx); r.vec(boltFx);
	std::vector<int> cr; r.vec(cr); cracks.assign(cr.begin(), cr.end());
	uint32_t ne = 0; r.v(ne); explQueue.clear();
	for (uint32_t k = 0; k < ne && r.ok; k++) { ExplReq e; r.v(e.x); r.v(e.y); r.v(e.r); r.v(e.p); r.str(e.by); explQueue.push_back(e); }
	return r.ok;
}

int World::restoreCells(const uint8_t *ref, int cx, int cy, int r, double prob) {
	void *dst[NPLANE] = { mat, life, burn, elec, shade, conc, fireT, stainM, stainA, fallN, dir, vel, hv, creep };
	size_t off[NPLANE]; size_t o = 0; for (int k = 0; k < NPLANE; k++) { off[k] = o; o += (size_t)CELL_SZ[k] * S; }
	int n = 0;
	const int x0 = std::max(0, cx - r), x1 = std::min(W - 1, cx + r), y0 = std::max(0, cy - r), y1 = std::min(H - 1, cy + r);
	for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
		const int dx = x - cx, dy = y - cy; if (dx * dx + dy * dy > r * r) continue;
		const int i = y * W + x;
		if (mat[i] == ref[i] && burn[i] == 0 && fireT[i] == 0) continue;
		if (prob < 1 && rnd() > prob) continue;
		for (int k = 0; k < NPLANE; k++) { const int c = CELL_SZ[k]; memcpy((uint8_t *)dst[k] + (size_t)i * c, ref + off[k] + (size_t)i * c, c); }
		n++;
	}
	if (n) {
		const int TH = (H + TSZ - 1) / TSZ;
		for (int ty = std::max(0, y0 / TSZ); ty <= std::min(TH - 1, y1 / TSZ); ty++) for (int tx = std::max(0, x0 / TSZ); tx <= std::min(TW - 1, x1 / TSZ); tx++) tileDirty[ty * TW + tx] = 1;
		markRect(x0 - 2, y0 - 2, x1 + 2, y1 + 2);
	}
	return n;
}

} // namespace sandsim
