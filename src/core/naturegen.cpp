// 자연물 생성기 (naturegen.hpp 설명 참고)
#include "naturegen.hpp"
#include "sandsim.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <functional>

namespace sandsim {
namespace nature {

static const double PI = 3.14159265358979323846;

// ---------------- 값 목록 (실험장 슬라이더도 여기서 만든다) ----------------
const std::vector<KindDef> &kinds() {
	static const std::vector<KindDef> K = {
		{"ground", "바닥", {
			{"base", "땅 높이 (위에서부터 비율)", 0.15, 0.98, 0.01, 0.68, nullptr},
			{"amp", "기복 크기 (칸)", 0, 120, 1, 18, nullptr},
			{"freq", "기복 촘촘함", 0.002, 0.06, 0.001, 0.012, nullptr},
			{"rough", "잔 기복 (거칠기)", 0, 1, 0.01, 0.35, nullptr},
			{"grass", "풀 두께", 0, 6, 1, 2, nullptr},
			{"loose", "푸석한 흙 두께 (가루라 흘러내림)", 0, 10, 1, 0, nullptr},
			{"soil", "흙 두께", 0, 80, 1, 12, nullptr},
			{"soil_var", "흙 두께 들쭉날쭉", 0, 30, 1, 5, nullptr},
			{"stones", "흙 속 돌", 0, 1, 0.01, 0.3, nullptr},
			{"strata", "바위 층 무늬", 0, 1, 0.01, 0.35, nullptr},
			{"caves", "동굴 양", 0, 1, 0.01, 0, nullptr},
			{"cave_scale", "동굴 크기", 0.3, 3, 0.05, 1, nullptr},
			{"ox", "세상 가로 위치 (이어 붙이기용)", -100000, 100000, 1, 0, nullptr},
			{"x0", "시작 열", 0, 100000, 1, 0, nullptr},
			{"x1", "끝 열 (-1 = 끝까지)", -1, 100000, 1, -1, nullptr},
			{"seed", "씨앗", 0, 99999, 1, 1, nullptr},
		}},
		{"cliff", "절벽", {
			{"x", "절벽 면 자리 (열)", 0, 100000, 1, 220, nullptr},
			{"height", "높이 (땅 위로 칸)", 5, 300, 1, 60, nullptr},
			{"width", "윗면 폭", 2, 400, 1, 50, nullptr},
			{"face", "바라보는 쪽", 0, 1, 1, 0, "왼쪽|오른쪽"},
			{"slope", "면 기울기 (0 = 수직)", 0, 1.5, 0.01, 0.12, nullptr},
			{"back", "뒤쪽 비탈 (클수록 완만)", 0.2, 4, 0.05, 1.2, nullptr},
			{"overhang", "처마 (위가 튀어나옴)", 0, 40, 1, 8, nullptr},
			{"rough", "면 울퉁불퉁", 0, 20, 0.5, 4, nullptr},
			{"ledges", "턱 수", 0, 8, 1, 2, nullptr},
			{"strata", "층 무늬", 0, 1, 0.01, 0.6, nullptr},
			{"rubble", "아래 돌 무더기", 0, 1, 0.01, 0.5, nullptr},
			{"cap", "윗면 흙 두께", 0, 10, 1, 3, nullptr},
			{"seed", "씨앗", 0, 99999, 1, 2, nullptr},
		}},
		{"rock", "바위", {
			{"x", "자리 (열)", 0, 100000, 1, 120, nullptr},
			{"y", "높이 (-1 = 땅 위에 놓기)", -1, 100000, 1, -1, nullptr},
			{"w", "폭", 2, 200, 1, 30, nullptr},
			{"h", "높이", 2, 200, 1, 22, nullptr},
			{"rough", "울퉁불퉁", 0, 0.8, 0.01, 0.25, nullptr},
			{"lumps", "혹 촘촘함", 0.5, 10, 0.1, 2.5, nullptr},
			{"squar", "각진 정도", 1.2, 6, 0.1, 2.4, nullptr},
			{"tilt", "기울기 (도)", -60, 60, 1, 0, nullptr},
			{"sink", "땅에 묻힘", 0, 0.9, 0.01, 0.25, nullptr},
			{"cracks", "금", 0, 10, 1, 2, nullptr},
			{"speck", "얼룩", 0, 1, 0.01, 0.3, nullptr},
			{"moss", "이끼 (윗면)", 0, 1, 0.01, 0.4, nullptr},
			{"skirt", "둘레 자갈", 0, 1, 0.01, 0.4, nullptr},
			{"mat", "재질", 0, 3, 1, 0, "바위|사암|짙은 바위|용암석"},
			{"seed", "씨앗", 0, 99999, 1, 3, nullptr},
		}},
		{"tree", "나무", {
			{"x", "자리 (열)", 0, 100000, 1, 60, nullptr},
			{"y", "밑동 높이 (-1 = 땅 위, 자라게 할 땐 처음 값으로 고정)", -1, 100000, 1, -1, nullptr},
			{"kind", "종류", 0, 3, 1, 0, "활엽수|침엽수|죽은 나무|덤불"},
			{"height", "키", 6, 250, 1, 55, nullptr},
			{"trunk", "줄기 굵기", 1, 16, 0.5, 4, nullptr},
			{"depth", "가지 단계", 1, 7, 1, 4, nullptr},
			{"split", "갈래 수", 2, 4, 1, 2, nullptr},
			{"angle", "가지 벌어짐 (도)", 5, 80, 1, 30, nullptr},
			{"jitter", "가지 흔들림 (도)", 0, 40, 1, 12, nullptr},
			{"decay", "가지 길이 줄어듦", 0.4, 0.95, 0.01, 0.72, nullptr},
			{"thin", "가지 굵기 줄어듦", 0.4, 0.95, 0.01, 0.68, nullptr},
			{"lean", "기울기 (도)", -40, 40, 1, 0, nullptr},
			{"leaf", "잎 뭉치 크기", 0, 30, 0.5, 8, nullptr},
			{"leafy", "잎 빽빽함", 0, 1, 0.01, 0.75, nullptr},
			{"roots", "뿌리 수", 0, 8, 1, 3, nullptr},
			{"grow", "자란 정도 (0~1)", 0, 1, 0.01, 1, nullptr},
			{"vary", "씨앗마다 모양·크기 변화 (0 = 똑같이)", 0, 1, 0.01, 0.6, nullptr},
			{"seed", "씨앗", 0, 99999, 1, 4, nullptr},
		}},
		{"water", "물", {
			{"liquid", "액체", 0, 5, 1, 0, "물|기름|산|용암|점액|독"},
			{"fill", "웅덩이 채움 (깊이 비율)", 0, 1, 0.01, 1, nullptr},
			{"min_depth", "이보다 얕은 웅덩이는 무시", 0, 30, 1, 2, nullptr},
			{"sea", "바다 높이 (아래에서 비율, 0 = 끔)", 0, 1, 0.01, 0, nullptr},
			{"x0", "시작 열", 0, 100000, 1, 0, nullptr},
			{"x1", "끝 열 (-1 = 끝까지)", -1, 100000, 1, -1, nullptr},
		}},
	};
	return K;
}
const KindDef *kind(const std::string &id) { for (auto &k : kinds()) if (id == k.id) return &k; return nullptr; }

// ---------------- 잡음·난수 (세상 난수와 따로) ----------------
static inline uint32_t hash3(int x, int y, uint32_t s) {
	uint32_t h = (uint32_t)x * 0x27d4eb2du ^ (uint32_t)y * 0x165667b1u ^ s * 0x9e3779b9u;
	h ^= h >> 15; h *= 0x85ebca6bu; h ^= h >> 13; h *= 0xc2b2ae35u; h ^= h >> 16; return h;
}
static inline double h01(int x, int y, uint32_t s) { return hash3(x, y, s) / 4294967296.0; }
static inline double fade(double t) { return t * t * (3 - 2 * t); }
static double noise1(double x, uint32_t s) {   // -1~1
	const double fx = std::floor(x); const int ix = (int)fx; const double t = fade(x - fx);
	const double a = h01(ix, 0, s) * 2 - 1, b = h01(ix + 1, 0, s) * 2 - 1; return a + (b - a) * t;
}
static double noise2(double x, double y, uint32_t s) {
	const double fx = std::floor(x), fy = std::floor(y); const int ix = (int)fx, iy = (int)fy;
	const double tx = fade(x - fx), ty = fade(y - fy);
	const double a = h01(ix, iy, s), b = h01(ix + 1, iy, s), c = h01(ix, iy + 1, s), d = h01(ix + 1, iy + 1, s);
	return (a + (b - a) * tx + (c - a) * ty + (a - b - c + d) * tx * ty) * 2 - 1;
}
static double fbm1(double x, int oct, uint32_t s) { double v = 0, a = 1, n = 0; for (int i = 0; i < oct; i++) { v += a * noise1(x, s + i * 101); n += a; a *= 0.5; x *= 2.03; } return v / n; }
static double fbm2(double x, double y, int oct, uint32_t s) { double v = 0, a = 1, n = 0; for (int i = 0; i < oct; i++) { v += a * noise2(x, y, s + i * 101); n += a; a *= 0.5; x *= 2.03; y *= 2.03; } return v / n; }

struct Rng {
	uint32_t s;
	explicit Rng(uint32_t seed) : s(seed * 2654435761u + 0x6d2b79f5u) { if (!s) s = 1; for (int i = 0; i < 4; i++) f(); }
	double f() { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return s / 4294967296.0; }
	double r(double a, double b) { return a + (b - a) * f(); }
};

// ---------------- 대상 ----------------
struct WorldCanvas : Canvas {
	World *w;
	explicit WorldCanvas(World *p) : w(p) { W = p->W; H = p->H; }
	int get(int x, int y) const override { return (x < 0 || y < 0 || x >= W || y >= H) ? -1 : w->mat[y * W + x]; }
	void put(int x, int y, int m) override { if (x >= 0 && y >= 0 && x < W && y < H && m >= 0) w->setCell(x, y, m); }
	void shade(int x, int y, int v) override { if (x >= 0 && y >= 0 && x < W && y < H) w->shade[y * W + x] = (uint8_t)std::max(0, std::min(255, v)); }
};

struct Ctx {
	Canvas &c; const Mats &M; const Params &p; const KindDef *k; Rect r;
	std::vector<int> *written = nullptr;   // 이번에 그린 칸(지우고 다시 그릴 때 씀)
	double v(const char *key) const {
		auto it = p.find(key); if (it != p.end()) return it->second;
		for (auto &d : k->params) if (std::string(d.key) == key) return d.def;
		return 0;
	}
	int get(int x, int y) const { return c.get(x, y); }
	bool air(int x, int y) const { return c.get(x, y) == M.air; }
	bool ground(int x, int y) const { const int m = c.get(x, y); return m >= 0 && m < (int)M.ground.size() && M.ground[m]; }
	void put(int x, int y, int m) { if (m < 0 || x < 0 || y < 0 || x >= c.W || y >= c.H) return; if (c.get(x, y) == m) return; c.put(x, y, m); r.add(x, y); if (written) written->push_back(y * c.W + x); }
	void putAir(int x, int y, int m) { if (air(x, y)) put(x, y, m); }   // 빈 칸에만
	void putS(int x, int y, int m, int sh) { if (m < 0 || x < 0 || y < 0 || x >= c.W || y >= c.H) return; if (c.get(x, y) != m) { c.put(x, y, m); r.add(x, y); } c.shade(x, y, sh); if (written) written->push_back(y * c.W + x); }
	bool isLeaf(int m) const { return m >= 0 && m < (int)M.leafy.size() && M.leafy[m]; }
	bool isWood(int m) const { return m >= 0 && m < (int)M.woody.size() && M.woody[m]; }
	int surface(int x) const { for (int y = 0; y < c.H; y++) if (ground(x, y)) return y; return c.H; }
};

static int fb(int a, int b) { return a >= 0 ? a : b; }

// 층 무늬 물질: 띠마다 바위·사암·짙은 바위
static int strataMat(const Ctx &C, double x, double y, double amount, uint32_t s, double band) {
	const double yy = y + 3.0 * noise1(x * 0.045, s + 7) + 1.5 * noise1(x * 0.17, s + 9);
	const int b = (int)std::floor(yy / band);
	const double h = h01(b, 0, s + 13);
	if (h < amount * 0.35) return C.M.sandstone;
	if (h > 1 - amount * 0.3) return C.M.darkrock;
	return C.M.rock;
}

// ---------------- 바닥 ----------------
static void genGround(Ctx &C) {
	const int W = C.c.W, H = C.c.H; const uint32_t s = (uint32_t)C.v("seed");
	const int x0 = std::max(0, (int)C.v("x0")); const int x1v = (int)C.v("x1"); const int x1 = x1v < 0 ? W - 1 : std::min(W - 1, x1v);
	const double base = C.v("base") * H, amp = C.v("amp"), freq = C.v("freq"), rough = C.v("rough");
	const int grass = (int)C.v("grass"), loose = (int)C.v("loose");
	const double soil = C.v("soil"), soilVar = C.v("soil_var"), stones = C.v("stones"), strata = C.v("strata"), caves = C.v("caves"), cs = C.v("cave_scale");
	const double ox = C.v("ox");
	const int grassM = fb(C.M.grass, C.M.dirtwall);
	for (int x = x0; x <= x1; x++) {
		const double wx = x + ox;
		const double h = base + amp * (noise1(wx * freq, s) * 0.8 + 0.2 * noise1(wx * freq * 2.1, s + 1)
			+ rough * (0.35 * noise1(wx * freq * 5.3, s + 2) + 0.15 * noise1(wx * freq * 13.7, s + 3)));
		const int top = std::max(0, (int)std::floor(h));
		const double sd = std::max(0.0, soil + soilVar * noise1(wx * 0.05, s + 4));
		for (int y = top; y < H; y++) {
			const double d = y - h;
			int m;
			if (d < grass) {   // 풀: 맨 윗줄은 밝게(군데군데), 아래는 어둡게
				m = grassM;
				if (C.M.grassT[1] >= 0) m = d < 1 ? (noise1(wx * 0.35, s + 30) > -0.25 ? C.M.grassT[0] : C.M.grassT[1]) : (d < grass - 1 ? C.M.grassT[1] : C.M.grassT[2]);
			}
			else if (d < grass + loose) m = C.M.dirt;
			else if (d < grass + loose + sd) {
				m = C.M.dirtwall;
				if (stones > 0 && fbm2(wx * 0.16, y * 0.2, 2, s + 5) > 1 - stones * 0.75) m = C.M.rock;
			} else {
				m = strataMat(C, wx, y - h * 0.6, strata, s + 6, 6.5);
				// 흙과 바위 사이를 들쭉날쭉하게
				if (d < grass + loose + sd + 3 && noise2(wx * 0.4, y * 0.4, s + 8) > 0.3) m = C.M.dirtwall;
			}
			if (caves > 0 && d > grass + loose + sd + 4 && y < H - 4) {
				const double t = noise2(wx * 0.035 / cs, y * 0.06 / cs, s + 20) + 0.35 * noise2(wx * 0.11 / cs, y * 0.11 / cs, s + 21);
				const double big = fbm2(wx * 0.018 / cs, y * 0.03 / cs, 2, s + 22);
				if (std::fabs(t) < caves * 0.28 || big > 1 - caves * 0.6) m = C.M.air;
			}
			C.put(x, y, m);
		}
	}
}

// ---------------- 절벽 ----------------
static void genCliff(Ctx &C) {
	const int W = C.c.W, H = C.c.H; const uint32_t s = (uint32_t)C.v("seed"); Rng R(s);
	const int fx = (int)C.v("x"); const double height = C.v("height"), width = C.v("width");
	const int dir = C.v("face") >= 0.5 ? 1 : -1;
	const double slope = C.v("slope"), back = C.v("back"), over = C.v("overhang"), rough = C.v("rough"), strata = C.v("strata"), rubble = C.v("rubble");
	const int cap = (int)C.v("cap"); const int nl = (int)C.v("ledges");
	int sy = C.surface(std::max(0, std::min(W - 1, fx)));
	if (sy >= H) sy = H - 1;
	const int top = (int)std::floor(sy - height);
	std::vector<double> lt, lw;
	for (int i = 0; i < nl; i++) { lt.push_back(R.r(0.25, 0.85)); lw.push_back(R.r(3, 9)); }
	auto faceOut = [&](int y) {
		const double t = (y - top) / std::max(1.0, height);
		double o = slope * height * std::min(1.0, std::max(0.0, t));
		const double q = std::max(0.0, 1 - t / 0.32); o += over * q * q;
		o += rough * (0.7 * noise1(y * 0.13, s + 1) + 0.3 * noise1(y * 0.45, s + 2));
		for (int i = 0; i < nl; i++) if (t > lt[i]) o += lw[i];
		return o;
	};
	const int yEnd = std::min(H - 1, sy + 12);
	for (int y = std::max(0, top); y <= yEnd; y++) {
		const double fo = faceOut(y);
		const double faceX = fx + dir * fo;
		const double backX = fx - dir * (width + (y - top) * back + (2 + rough) * (0.8 * noise1(y * 0.09, s + 3) + 0.4 * noise1(y * 0.3, s + 4)));
		const int a = (int)std::floor(std::min(faceX, backX)), b = (int)std::ceil(std::max(faceX, backX));
		for (int x = std::max(0, a); x <= std::min(W - 1, b); x++) {
			if (!C.air(x, y)) continue;
			int m = strataMat(C, x, y, strata, s + 5, 5.5);
			if (noise2(x * 0.3, y * 0.3, s + 9) > 0.78) m = fb(C.M.darkrock, C.M.rock);   // 잔 얼룩
			C.put(x, y, m);
		}
	}
	// 윗면 흙·풀
	if (cap > 0) {
		const int ca = (int)std::floor(fx - dir * (width + height * back)), cb = (int)std::ceil(fx + dir * (faceOut(top) + 2));
		for (int x = std::max(0, std::min(ca, cb)); x <= std::min(W - 1, std::max(ca, cb)); x++) {
			const int ty = C.surface(x); if (ty >= sy - 1) continue;
			const int th = cap + (int)std::round(1.2 * noise1(x * 0.2, s + 11));
			for (int y = ty; y < ty + th && y < H; y++) if (C.ground(x, y)) C.put(x, y, y == ty ? fb(C.M.grass, C.M.dirtwall) : C.M.dirtwall);
		}
	}
	// 아래 돌 무더기
	if (rubble > 0) {
		const double footX = fx + dir * faceOut(sy);
		const double L = rubble * height * 0.7 + 3, ph = rubble * height * 0.28 + 1;
		for (int k = 0; k <= (int)L; k++) {
			const int x = (int)std::round(footX + dir * (k - 2));
			if (x < 0 || x >= W) continue;
			const double f = 1 - k / L; double hh = ph * std::pow(std::max(0.0, f), 1.4) + 1.5 * noise1(k * 0.5, s + 12);
			const int gy = C.surface(x);
			for (int y = gy - 1; y >= gy - (int)std::round(hh) && y >= 0; y--) {
				const int m = noise2(x * 0.35, y * 0.35, s + 13) > 0.25 ? C.M.rock : fb(C.M.gravel, C.M.rock);
				C.putAir(x, y, m);
			}
		}
	}
}

// ---------------- 바위 ----------------
static void genRock(Ctx &C) {
	const int W = C.c.W, H = C.c.H; const uint32_t s = (uint32_t)C.v("seed"); Rng R(s);
	const double cxv = C.v("x"); const double w = C.v("w"), h = C.v("h");
	const double rough = C.v("rough"), lumps = C.v("lumps"), p = C.v("squar"), sink = C.v("sink"), speck = C.v("speck"), moss = C.v("moss"), skirt = C.v("skirt");
	const double tilt = C.v("tilt") * PI / 180; const int cracks = (int)C.v("cracks");
	const int mi = (int)C.v("mat");
	int m = C.M.rock;
	if (mi == 1) m = fb(C.M.sandstone, C.M.rock); else if (mi == 2) m = fb(C.M.darkrock, C.M.rock); else if (mi == 3) m = fb(C.M.lavarock, C.M.rock);
	const double hw = std::max(1.0, w * 0.5), hh = std::max(1.0, h * 0.5);
	double cy;
	if (C.v("y") < 0) { const int sy = C.surface(std::max(0, std::min(W - 1, (int)cxv))); cy = sy + h * sink - hh; }
	else cy = C.v("y");
	const double cx = cxv;
	const double ca = std::cos(tilt), sa = std::sin(tilt);
	const int Rr = (int)std::ceil(std::max(hw, hh) * (1 + rough) + 2);
	std::vector<int> shape; const int bx = (int)cx - Rr, by = (int)cy - Rr, bw = 2 * Rr + 1;
	shape.assign(bw * bw, 0);
	auto inside = [&](int x, int y) { const int i = (y - by) * bw + (x - bx); return x >= bx && y >= by && x < bx + bw && y < by + bw && shape[i]; };
	for (int y = by; y < by + bw; y++) for (int x = bx; x < bx + bw; x++) {
		const double dx = x + 0.5 - cx, dy = y + 0.5 - cy;
		const double u = (dx * ca + dy * sa) / hw, vv = (-dx * sa + dy * ca) / hh;
		const double th = std::atan2(vv, u);
		const double r = std::pow(std::pow(std::fabs(u), p) + std::pow(std::fabs(vv), p), 1 / p);
		const double edge = 1 + rough * fbm2(std::cos(th) * lumps + 50, std::sin(th) * lumps + 50, 3, s);
		const double flat = vv > 0.7 ? (vv - 0.7) * 0.6 : 0;   // 밑은 조금 평평하게
		if (r + flat <= edge) shape[(y - by) * bw + (x - bx)] = 1;
	}
	for (int y = by; y < by + bw; y++) for (int x = bx; x < bx + bw; x++) {
		if (!inside(x, y) || y < 0 || y >= H || x < 0 || x >= W) continue;
		int mm = m;
		if (speck > 0 && fbm2(x * 0.22, y * 0.22, 2, s + 3) > 1 - speck * 0.8) mm = (m == C.M.darkrock) ? C.M.rock : fb(C.M.darkrock, C.M.rock);
		// 빛(왼쪽 위): 둥근 면의 방향으로 밝은 면·그늘
		const double dx = x + 0.5 - cx, dy = y + 0.5 - cy;
		const double u = (dx * ca + dy * sa) / hw, vv = (-dx * sa + dy * ca) / hh;
		double nx = u * ca - vv * sa, ny = u * sa + vv * ca; const double nl = std::sqrt(nx * nx + ny * ny);
		const double rr = std::min(1.0, nl); if (nl > 1e-6) { nx /= nl; ny /= nl; }
		const double lam = (nx * -0.55 + ny * -0.72) * rr + std::sqrt(std::max(0.0, 1 - rr * rr)) * 0.42 + 0.1 * noise2(x * 0.3, y * 0.3, s + 5);
		if (m == C.M.rock && mm == m) { if (lam > 0.62) mm = C.M.rockLt; else if (lam < -0.05) mm = fb(C.M.darkrock, C.M.rock); }
		C.putS(x, y, mm, 128 + (int)(10 * noise2(x * 0.5, y * 0.5, s + 6)));
	}
	// 금: 가장자리에서 안쪽으로 구불구불
	const int crackM = (m == C.M.darkrock) ? fb(C.M.lavarock, C.M.rock) : fb(C.M.darkrock, C.M.rock);
	for (int i = 0; i < cracks; i++) {
		double a = R.r(-PI, PI); double px = cx + std::cos(a) * hw * 1.2, py = cy + std::sin(a) * hh * 1.2;
		double da = a + PI + R.r(-0.5, 0.5);
		const int len = (int)(std::min(hw, hh) * R.r(0.5, 1.1));
		for (int k = 0; k < len * 2; k++) {
			px += std::cos(da) * 0.5; py += std::sin(da) * 0.5; da += R.r(-0.35, 0.35);
			const int x = (int)std::floor(px), y = (int)std::floor(py);
			if (inside(x, y) && inside(x, y - 1) && inside(x, y + 1) && inside(x - 1, y) && inside(x + 1, y)) C.put(x, y, crackM);
		}
	}
	// 이끼: 위가 비어 있는 윗면
	if (moss > 0 && C.M.moss >= 0) {
		for (int x = bx; x < bx + bw; x++) for (int y = by; y < by + bw; y++) {
			if (!inside(x, y)) continue;
			if (C.air(x, y - 1)) {
				if (noise1(x * 0.25, s + 30) * 0.5 + 0.5 < moss) { C.put(x, y, C.M.moss); if (noise2(x * 0.5, y, s + 31) > 0.2) C.put(x, y + 1, C.M.moss); }
			}
			break;
		}
	}
	// 둘레 자갈
	if (skirt > 0 && C.M.gravel >= 0) {
		const double sw = hw * (1.0 + skirt * 0.8);
		for (int x = (int)(cx - sw); x <= (int)(cx + sw); x++) {
			const double f = 1 - std::fabs(x - cx) / sw; if (f <= 0) continue;
			const int gy = C.surface(x);
			const int n = (int)std::round(skirt * hh * 0.35 * f + 0.8 * noise1(x * 0.6, s + 40));
			for (int y = gy - 1; y >= gy - n && y >= 0; y--) C.putAir(x, y, C.M.gravel);
		}
	}
}

// ---------------- 나무 ----------------
// 다 자란 모양(뼈대·잎)을 먼저 정하고, 나이 grow(0~1)에 맞춰 보이는 만큼 그린다.
//  - 가지마다 태어나는 때(tb)와 자라는 빠르기가 있다: 부모 가지가 그 자리까지 자라야 돋아난다
//  - 줄기는 나이에 따라 굵어진다
//  - 잎은 한 장(작은 잎 모양 몇 칸)이 단위: 가지가 그 자리를 지나간 뒤 한 장씩 통째로 돋고, 막 돋은 잎은 연두색
//  - 잎 색은 빛(왼쪽 위)과 수관 속 그늘로 5단계
//  매번 지금 나이의 모습을 전부 다시 그린다(칸을 더하기만 하므로 자라는 중에 불러도 다 자란 모습과 같음)
struct TBr { std::vector<double> x, y, w, d; int depth; double tb; int parent; };   // 마디 점들(d = 가지 시작부터 거리)
struct TLeaf { double x, y; int shape; double tb, ax, ay, ar; };                     // ax,ay,ar: 이 잎이 속한 뭉치 중심·반지름

// 잎 모양: 칸 (dx, dy, 밝기 더함)
static const int LEAF_SHAPES[][8][3] = {
	{{0, 0, 1}, {1, 0, 0}, {0, 1, 0}, {1, 1, -1}, {9, 9, 0}},                          // 2x2
	{{0, 0, 1}, {1, 0, 1}, {2, 0, 0}, {0, 1, 0}, {1, 1, -1}, {9, 9, 0}},               // 3x2 오른쪽 아래 빠짐
	{{1, 0, 1}, {0, 1, 1}, {1, 1, 0}, {2, 1, 0}, {1, 2, -1}, {9, 9, 0}},               // 작은 +
	{{1, 0, 1}, {2, 0, 0}, {0, 1, 1}, {1, 1, 0}, {2, 1, -1}, {3, 1, -1}, {9, 9, 0}},   // 4x2 비스듬
	{{0, 0, 1}, {0, 1, 0}, {1, 1, 0}, {1, 2, -1}, {9, 9, 0}},                          // 세로 늘어짐
	{{0, 0, 0}, {1, 0, 0}, {2, 0, -1}, {9, 9, 0}},                                     // 바늘잎(침엽수)
	{{1, 0, 1}, {2, 0, 1}, {0, 1, 1}, {1, 1, 0}, {2, 1, 0}, {3, 1, 0}, {2, 2, -1}, {9, 9, 0}},   // 어린 잎: 오른쪽으로 뻗은 큰 잎
	{{2, 0, 1}, {1, 0, 1}, {0, 1, 0}, {1, 1, 0}, {2, 1, 0}, {3, 1, 1}, {1, 2, -1}, {9, 9, 0}},   // 어린 잎: 왼쪽
	{{1, 0, 1}, {0, 1, 1}, {1, 1, 0}, {2, 1, 0}, {1, 2, 0}, {2, 2, -1}, {1, 3, -1}, {9, 9, 0}},  // 어린 잎: 늘어진
};

// ---- 활엽수·덤불: 정해진 수관 윤곽 안에 둥근 잎 뭉치를 쌓는 방식 ----
// 씨앗(vary 만큼)으로 키·굵기·기울기·수관 모양(둥근 돔 / 넓은 우산 / 길쭉한 타원 / 여러 덩어리)이 달라진다.
// 뭉치마다 구(球)처럼 빛(왼쪽 위)·그늘 띠를 칠하고, 아래쪽 뭉치부터 그려서 위 뭉치가 앞에 겹친다.
// 자라기: 떡잎·새순 → 큰 잎 몇 장 → 나무 전체가 커지며 뭉치가 안쪽부터 하나씩 부풀어 오름.
struct Clump { double x, y, r, tb; int limb; };
static void genCrownTree(Ctx &C) {
	const int W = C.c.W; const uint32_t s = (uint32_t)C.v("seed");
	Rng R(s); Rng V(s * 13 + 7);
	const int kind = (int)C.v("kind"); const bool bush = kind == 3;
	const double x = C.v("x"), vary = C.v("vary");
	const double age = std::max(0.0, std::min(1.0, C.v("grow")));
	auto vr = [&](double a, double b) { return 1 + vary * V.r(a, b); };
	const double H = C.v("height") * vr(-0.4, 0.4);
	const double trunkW = std::max(1.0, C.v("trunk") * vr(-0.3, 0.35));
	const double lean = (C.v("lean") + vary * V.r(-12, 12)) * PI / 180;
	const double bendAmt = vary * V.r(-0.35, 0.35);
	const double leafR = std::max(2.0, C.v("leaf") * vr(-0.25, 0.25));
	const double dens = std::max(0.2, C.v("leafy"));
	const double widthMul = C.v("angle") / 30.0;
	const int shapeType = bush ? 0 : (vary > 0.15 ? (int)(V.f() * 4) : 0);
	const int wood = C.M.wood; if (wood < 0) return;
	const int sy = C.v("y") >= 0 ? (int)C.v("y") : C.surface(std::max(0, std::min(W - 1, (int)x)));
	const double bx = x + 0.5, by = sy + 0.5;
	// 수관 모양
	double trunkH, cw, ch;
	switch (shapeType) {
		case 1: trunkH = H * V.r(0.42, 0.55); cw = H * 1.25; ch = H * 0.42; break;   // 넓은 우산
		case 2: trunkH = H * V.r(0.25, 0.35); cw = H * 0.6; ch = H * 0.72; break;    // 길쭉한 타원
		case 3: trunkH = H * V.r(0.3, 0.42); cw = H * 1.0; ch = H * 0.62; break;     // 여러 덩어리
		default: trunkH = H * V.r(0.3, 0.42); cw = H * 0.95; ch = H * 0.64; break;   // 둥근 돔
	}
	if (bush) { trunkH = H * 0.08; cw = H * 1.5; ch = H * 0.85; }
	cw *= widthMul;
	// 줄기 끝(갈라지는 곳)
	const double fx = bx + std::sin(lean) * trunkH + bendAmt * trunkH * 0.3, fy = by - std::cos(lean) * trunkH;
	struct Ell { double x, y, rx, ry; };
	std::vector<Ell> ells;
	const double ccx = fx + std::sin(lean) * ch * 0.3, ccy = fy - ch * 0.3;   // 갈라지는 곳이 수관 속에 묻히게
	if (shapeType == 3) {   // 2~3 덩어리
		const int n = 2 + (int)(V.f() * 2);
		for (int i = 0; i < n; i++) {
			const double u = n == 1 ? 0 : (2.0 * i / (n - 1) - 1);
			ells.push_back({ccx + u * cw * 0.32 + V.r(-2, 2), ccy + std::fabs(u) * ch * 0.18 - (i == n / 2 ? ch * 0.15 : 0) + V.r(-2, 2), cw * V.r(0.28, 0.38), ch * V.r(0.36, 0.48)});
		}
	} else ells.push_back({ccx, ccy, cw * 0.5, ch * 0.5});
	if (bush) ells[0].y = by - ch * 0.45;
	// 뭉치 놓기: 윤곽 안을 고르게(가장자리에 조금 더), 뭉치가 윤곽 밖으로 너무 나가지 않게
	std::vector<Clump> cl;
	double area = 0; for (auto &e : ells) area += PI * e.rx * e.ry;
	const int N = std::max(4, std::min(400, (int)(dens * 1.9 * area / (PI * leafR * leafR))));
	for (int i = 0, tries = 0; i < N && tries < N * 20; tries++) {
		const Ell &e = ells[(size_t)(R.f() * ells.size()) % ells.size()];
		const double a = R.r(-PI, PI), q = std::pow(R.f(), 0.38);
		const double r = leafR * R.r(0.75, 1.25);
		const double px = e.x + std::cos(a) * q * std::max(1.0, e.rx - r * 0.55), py = e.y + std::sin(a) * q * std::max(1.0, e.ry - r * 0.55);
		cl.push_back({px, py, r, 0, 0}); i++;
	}
	// 큰 가지(3~5개): 뭉치들을 방향으로 나눠 맡는다
	const int nl = bush ? 4 : 3 + (int)(V.f() * 3);
	std::vector<double> la(nl);
	for (int i = 0; i < nl; i++) la[i] = (nl == 1 ? 0 : (2.0 * i / (nl - 1) - 1)) * (bush ? 1.1 : 0.9) + V.r(-0.15, 0.15);
	std::vector<double> lx2(nl, 0), ly2(nl, 0), lc(nl, 0);
	double maxd = 1;
	for (auto &c : cl) {
		const double a = std::atan2(c.x - fx, -(c.y - fy));
		int best = 0; for (int i = 1; i < nl; i++) if (std::fabs(la[i] - a) < std::fabs(la[best] - a)) best = i;
		c.limb = best; lx2[best] += c.x; ly2[best] += c.y; lc[best] += 1;
		maxd = std::max(maxd, std::hypot(c.x - fx, c.y - fy));
	}
	for (int i = 0; i < nl; i++) if (lc[i] > 0) { lx2[i] /= lc[i]; ly2[i] /= lc[i]; } else { lx2[i] = fx + std::sin(la[i]) * cw * 0.3; ly2[i] = fy - ch * 0.4; }
	// 자라는 때: 안쪽·아래 뭉치부터
	const double sprout = 0.08;
	for (auto &c : cl) c.tb = 0.3 + 0.5 * std::hypot(c.x - fx, c.y - fy) / maxd + R.r(0, 0.1);
	// 아래쪽 뭉치부터 그리도록(위 뭉치가 앞에 겹침)
	std::stable_sort(cl.begin(), cl.end(), [](const Clump &a, const Clump &b) { return a.y > b.y; });

	const double S = age <= sprout ? 0.0 : 0.14 + 0.86 * std::pow((age - sprout) / (1 - sprout), 0.7);
	auto TX = [&](double px) { return bx + (px - bx) * S; };
	auto TY = [&](double py) { return by + (py - by) * S; };
	auto bark = [&](int t) { return fb(C.M.barkT[t], wood); };
	auto leafM = [&](int t) { t = std::max(0, std::min(4, t)); return fb(C.M.leafT[t], C.M.leaf); };
	auto stemM = [&](int t) { if (age < sprout + 0.1) return leafM(t + 1); if (age < 0.4) return bark(std::max(0, t - 1)); return bark(t); };
	const double thick = S * (0.55 + 0.45 * age);
	std::vector<std::pair<int, int>> trunkCells;
	// 휜 선 하나를 굵기 w0→w1로 그림(빛 쪽 밝게)
	auto limb = [&](double x0, double y0, double x1, double y1, double bend, double w0, double w1, double frac, bool mark) {
		if (frac <= 0) return;
		const double L = std::hypot(x1 - x0, y1 - y0); const int steps = std::max(2, (int)std::ceil(L * frac * 2));
		const double nx = -(y1 - y0) / std::max(1e-6, L), ny = (x1 - x0) / std::max(1e-6, L);
		for (int i = 0; i <= steps; i++) {
			const double t = frac * i / steps; const double b = std::sin(t * PI) * bend * L;
			const double px = x0 + (x1 - x0) * t + nx * b, py = y0 + (y1 - y0) * t + ny * b;
			const double r = std::max(0.5, (w0 + (w1 - w0) * t) * 0.5 * std::min(1.0, (frac - t) * L / 3 + 0.4));
			const int R0 = (int)std::ceil(r) + 1;
			for (int yy = (int)std::floor(py) - R0; yy <= (int)std::floor(py) + R0; yy++) for (int xx = (int)std::floor(px) - R0; xx <= (int)std::floor(px) + R0; xx++) {
				const double dx = xx + 0.5 - px, dy = yy + 0.5 - py; if (dx * dx + dy * dy > r * r + 0.25) continue;
				const int c = C.get(xx, yy); if (c < 0 || !(c == C.M.air || C.isLeaf(c) || C.isWood(c))) continue;
				const double side = r > 0.9 ? (dx * -0.9 + dy * -0.3) / r : 0;
				C.putS(xx, yy, stemM(side > 0.35 ? 0 : (side < -0.25 ? 2 : 1)), 128);
				if (mark && r >= 1.2) trunkCells.push_back({xx, yy});
			}
		}
	};
	if (S > 0) {
		// 줄기(밑이 넓고 위로 가늘게) → 큰 가지 → 잔가지
		const double tf = std::min(1.0, (age - sprout) / 0.05);
		if (!bush) limb(bx, by, TX(fx), TY(fy), bendAmt * 0.12, trunkW * 1.25 * thick, trunkW * 0.8 * thick, tf, true);
		for (int i = 0; i < nl; i++) {
			if (lc[i] <= 0) continue;   // 잎 뭉치가 없는 큰 가지는 그리지 않음(맨가지 방지)
			const double tb = sprout + 0.08 + i * 0.025;
			const double f = std::max(0.0, std::min(1.0, (age - tb) / 0.15));
			const double sxp = bush ? bx + (i - nl / 2.0) * 1.5 : TX(fx), syp = bush ? by : TY(fy);
			limb(sxp, syp, TX(lx2[i]), TY(ly2[i]), V.r(-0.12, 0.12), trunkW * (bush ? 0.45 : 0.6) * thick, std::max(0.8, trunkW * 0.25 * thick), f, false);
		}
		for (auto &c : cl) {
			const double f = std::max(0.0, std::min(1.0, (age - (c.tb - 0.06)) / 0.1));
			const double mx = fx + (lx2[c.limb] - fx) * 0.6, my = fy + (ly2[c.limb] - fy) * 0.6;
			limb(TX(mx), TY(my), TX(c.x), TY(c.y), 0.08, std::max(0.8, trunkW * 0.28 * thick), 0.6, f, false);
		}
	}
	// 밑동 넓게 + 뿌리
	if (!bush && S > 0) {
		const double flare = trunkW * 0.6 * thick;
		if (flare > 0.8) for (int yy = (int)by - 2; yy <= (int)by; yy++) for (int xx = (int)(bx - flare - 2); xx <= (int)(bx + flare + 2); xx++) {
			const double w = flare + (yy - (by - 3)) * 0.8 * std::min(1.0, S * 2); if (std::fabs(xx + 0.5 - bx) > w) continue;
			const int c = C.get(xx, yy); if (c == C.M.air || C.isLeaf(c) || (c >= 0 && c < (int)C.M.soft.size() && C.M.soft[c])) C.putS(xx, yy, stemM(xx + 0.5 < bx ? 1 : 2), 128);
		}
		const int roots = (int)C.v("roots");
		for (int i = 0; i < roots; i++) {
			Rng RR(s * 31 + 1000 + i); const double side = (i % 2 == 0) ? 1 : -1;
			double a = PI + side * RR.r(0.7, 1.35), px = bx, py = by - 0.5;
			const double len = H * 0.2 * RR.r(0.7, 1.3) * S, w0 = std::max(1.0, trunkW * 0.55 * thick);
			for (double d = 0; d < len; d += 0.5) {
				px += std::sin(a) * 0.5; py -= std::cos(a) * 0.5; a += side * RR.r(-0.02, 0.06);
				const double r = std::max(0.5, w0 * (1 - d / std::max(1.0, len)) * 0.5);
				for (int yy = (int)std::floor(py - r); yy <= (int)std::floor(py + r); yy++) for (int xx = (int)std::floor(px - r); xx <= (int)std::floor(px + r); xx++) {
					const int c = C.get(xx, yy); if (c >= 0 && c < (int)C.M.soft.size() && C.M.soft[c]) C.putS(xx, yy, bark(2), 128);
				}
			}
		}
	}
	// 떡잎·새순
	if (age > 0 && age < sprout + 0.12) {
		const int tx = (int)std::floor(bx), base = (int)std::floor(by) - 1;
		const double f = std::min(1.0, age / sprout); const int h = 1 + (int)std::round(f * 5); const bool wilt = age >= sprout + 0.05;
		if (age < sprout) for (int k = 0; k < h; k++) C.putS(tx, base - k, leafM(2), 128);
		const int cy = base - std::min(h, 3);
		if (f > 0.12) {
			const int L[][3] = {{-1, 0, 0}, {-2, 0, 0}, {-3, 0, 1}, {-2, -1, 0}, {-3, 1, 1}, {1, 0, 0}, {2, 0, 0}, {3, 0, 1}, {2, -1, 0}, {3, 1, 2}};
			for (auto &q : L) { const int yy = cy + q[1] + (wilt ? 1 : 0); const int c = C.get(tx + q[0], yy); if (c == C.M.air || C.isLeaf(c)) C.putS(tx + q[0], yy, leafM((wilt ? 3 : 0) + q[2]), 128); }
		}
		if (f > 0.55 && age < sprout) {
			const int L[][3] = {{-1, 0, 0}, {-2, -1, 0}, {1, 0, 1}, {2, -1, 1}};
			for (auto &q : L) { const int c = C.get(tx + q[0], base - h + 1 + q[1]); if (c == C.M.air || C.isLeaf(c)) C.putS(tx + q[0], base - h + 1 + q[1], leafM(q[2]), 128); }
		}
	}
	// 잎 뭉치
	if (S > 0 && C.M.leaf >= 0) {
		std::vector<unsigned char> tm; int mx0 = 1 << 30, my0 = 1 << 30, mx1 = -(1 << 30), my1 = -(1 << 30);
		for (auto &t : trunkCells) { mx0 = std::min(mx0, t.first); mx1 = std::max(mx1, t.first); my0 = std::min(my0, t.second); my1 = std::max(my1, t.second); }
		const int mw = mx1 - mx0 + 1, mh = my1 - my0 + 1;
		if (!trunkCells.empty() && mw * mh < 4000000) { tm.assign((size_t)mw * mh, 0); for (auto &t : trunkCells) tm[(t.second - my0) * mw + (t.first - mx0)] = 1; }
		const double lx = -0.55, ly = -0.72, lz = 0.42;
		double gx0 = 1e9, gx1 = -1e9, gy0 = 1e9, gy1 = -1e9;
		for (auto &c : cl) { gx0 = std::min(gx0, c.x - c.r); gx1 = std::max(gx1, c.x + c.r); gy0 = std::min(gy0, c.y - c.r); gy1 = std::max(gy1, c.y + c.r); }
		const double gcx = (gx0 + gx1) / 2, gcy = (gy0 + gy1) / 2, grx = std::max(2.0, (gx1 - gx0) / 2), gry = std::max(2.0, (gy1 - gy0) / 2);
		int ci = 0;
		for (auto &c : cl) {
			ci++;
			const double f = std::max(0.0, std::min(1.0, (age - c.tb) / 0.12));
			if (f <= 0) continue;
			const bool fresh = age - c.tb < 0.08;
			const double cxp = TX(c.x), cyp = TY(c.y), rr = c.r * S * (0.35 + 0.65 * f);
			if (rr < 1.6) {   // 아직 작을 땐 큰 잎 한 장
				const int sh = 6 + ci % 3;
				for (int k = 0; k < 8; k++) {
					const int *p = LEAF_SHAPES[sh][k]; if (p[0] == 9) break;
					const int xx = (int)std::floor(cxp) + p[0] - 1, yy = (int)std::floor(cyp) + p[1] - 1;
					const int cc = C.get(xx, yy); if (cc == C.M.air || C.isLeaf(cc)) C.putS(xx, yy, leafM(1 - p[2]), 128);
				}
				continue;
			}
			// 수관 전체에서 이 뭉치 자리의 빛(위·왼쪽 뭉치는 밝고 아래·오른쪽은 어둡게)
			double gxn = (c.x - gcx) / grx, gyn = (c.y - gcy) / gry; double g2 = gxn * gxn + gyn * gyn; if (g2 > 1) { gxn /= std::sqrt(g2); gyn /= std::sqrt(g2); g2 = 1; }
			const double lamG = gxn * lx + gyn * ly + std::sqrt(1 - g2) * lz;
			const int R0 = (int)std::ceil(rr * 1.25) + 1;
			const uint32_t cs = s * 977 + ci * 131;
			for (int yy = (int)std::floor(cyp) - R0; yy <= (int)std::floor(cyp) + R0; yy++) for (int xx = (int)std::floor(cxp) - R0; xx <= (int)std::floor(cxp) + R0; xx++) {
				const double dx = xx + 0.5 - cxp, dy = yy + 0.5 - cyp; const double d = std::sqrt(dx * dx + dy * dy);
				const double ang = std::atan2(dy, dx);
				// 잎 모양 울퉁불퉁한 테두리
				const double edge = rr * (1 + 0.16 * noise1(ang * 2.2 + 10, cs) + 0.08 * noise1(ang * 6.0 + 30, cs + 1));
				if (d > edge) continue;
				const int cc = C.get(xx, yy); if (cc < 0 || !(cc == C.M.air || C.isLeaf(cc) || C.isWood(cc))) continue;
				if (!tm.empty()) { const int ix = xx - mx0, iy = yy - my0; if (ix >= 0 && iy >= 0 && ix < mw && iy < mh && tm[iy * mw + ix]) continue; }
				double nx = dx / edge, ny = dy / edge; const double n2 = std::min(1.0, nx * nx + ny * ny);
				const double lamL = nx * lx + ny * ly + std::sqrt(1 - n2) * lz;
				double v = 0.62 * lamL + 0.4 * lamG - 0.26 + 0.12 * noise2(xx * 0.5, yy * 0.5, s + 61);
				const double hsh = h01(xx, yy, s + 62);   // 잎결: 군데군데 한 단계 밝거나 어둡게
				if (hsh < 0.1) v += 0.28; else if (hsh > 0.88) v -= 0.28;
				if (d > edge - 1.2 && ny > 0.15) v -= 0.25;   // 아래쪽 가장자리 테두리 그늘(뭉치 사이 경계)
				int tone = v > 0.6 ? 0 : v > 0.32 ? 1 : v > 0.05 ? 2 : v > -0.25 ? 3 : 4;
				if (fresh) tone = std::max(0, tone - 1);
				C.putS(xx, yy, leafM(tone), 128);
			}
		}
	}
	// 밑동 풀
	if (!bush && C.M.grassT[1] >= 0 && age > 0.3) {
		const double gw = (trunkW * 2.5 + 5) * S * std::min(1.0, (age - 0.3) / 0.3);
		for (int xx = (int)(bx - gw); xx <= (int)(bx + gw); xx++) {
			const double f = 1 - std::fabs(xx + 0.5 - bx) / std::max(0.5, gw); if (f <= 0) continue;
			int gy = sy; for (int k = 0; k < 4 && !C.ground(xx, gy); k++) gy++;
			const int n = (int)std::round(f * 2.2 + 0.8 * noise1(xx * 0.7, s + 70));
			for (int k = 1; k <= n; k++) { const int yy = gy - k; if (!C.air(xx, yy)) continue; C.putS(xx, yy, C.M.grassT[k == n ? 0 : 1], 128); }
		}
	}
}

static void genTree(Ctx &C) {
	const int W = C.c.W; const uint32_t s = (uint32_t)C.v("seed"); Rng R(s);
	const double x = C.v("x"); const int kind = (int)C.v("kind");
	const double height = C.v("height"), trunk = C.v("trunk"), decay = C.v("decay"), thin = C.v("thin");
	const double spread = C.v("angle") * PI / 180, jit = C.v("jitter") * PI / 180 * (kind == 2 ? 1.8 : 1.0), lean = C.v("lean") * PI / 180;
	const int depth = (int)C.v("depth"), split = (int)C.v("split"), roots = (int)C.v("roots");
	const double leafR = C.v("leaf"), leafy = C.v("leafy"), age = std::max(0.0, std::min(1.0, C.v("grow")));
	const int wood = C.M.wood; if (wood < 0) return;
	if (kind == 0 || kind == 3) { genCrownTree(C); return; }   // 활엽수·덤불은 뭉치 수관 방식
	const int sy = C.v("y") >= 0 ? (int)C.v("y") : C.surface(std::max(0, std::min(W - 1, (int)x)));
	const double bx = x + 0.5, by = sy + 0.5;

	// ---- 1. 뼈대 ----
	std::vector<TBr> brs;
	auto grow = [&](auto &&self, double px, double py, double a, double len, double wid, int dep, int parent, double bend) -> void {
		TBr b; b.depth = depth - dep; b.parent = parent; b.tb = 0;
		const int n = std::max(3, (int)(len / 3));
		double d = 0;
		b.x.push_back(px); b.y.push_back(py); b.w.push_back(wid); b.d.push_back(0);
		for (int i = 0; i < n; i++) {
			a += bend / n + R.r(-jit, jit) * 0.25;
			px += std::sin(a) * len / n; py -= std::cos(a) * len / n; d += len / n;
			b.x.push_back(px); b.y.push_back(py); b.w.push_back(wid * (1 - (1 - thin) * (i + 1) / n)); b.d.push_back(d);
		}
		const int me = (int)brs.size(); brs.push_back(b);
		if (dep <= 0 || len < 2.5) return;
		int k = split; if (R.f() < 0.3) k += (R.f() < 0.5 ? -1 : 1); k = std::max(1, std::min(5, k));
		const double cw = brs[me].w.back();
		for (int i = 0; i < k; i++) {
			const double off = k == 1 ? R.r(-0.3, 0.3) : spread * (2.0 * i / (k - 1) - 1);
			// 가지는 끝에서만이 아니라 뒤쪽 60~100% 자리에서도 갈라져 나온다
			const double at = (i == 0 || i == k - 1) ? 1.0 : R.r(0.6, 0.95);
			const int pi = std::max(1, std::min(n, (int)std::round(at * n)));
			const double ca = a - bend * (1 - at);
			self(self, brs[me].x[pi], brs[me].y[pi], ca + off + R.r(-jit, jit), len * decay * R.r(0.85, 1.12),
				std::max(0.6, (at < 1 ? brs[me].w[pi] : cw) * thin / std::max(1.0, std::sqrt(k * 0.5)) + 0.25), dep - 1, me, R.r(-0.25, 0.25) - off * 0.25);
		}
	};
	const double sideBend = R.r(-0.35, 0.35);
	if (kind == 1) {   // 침엽수: 곧은 줄기, 층층이 옆가지(아래로 처짐)
		grow(grow, bx, by, lean, height, trunk, 0, -1, 0);
		const int tiers = std::max(3, (int)(height / 5));
		for (int i = 0; i < tiers; i++) {
			const double f = (double)i / tiers;
			const double at = 0.22 + 0.76 * f;
			const int pi = std::max(1, std::min((int)brs[0].x.size() - 1, (int)std::round(at * (brs[0].x.size() - 1))));
			const double L = (leafR * 1.7 + 3) * (1 - f * 0.85) + 1;
			for (int sd = -1; sd <= 1; sd += 2) {
				TBr b; b.depth = 1; b.parent = 0; b.tb = 0;
				const double ox = brs[0].x[pi], oy = brs[0].y[pi]; const int n = std::max(2, (int)(L / 2));
				for (int j = 0; j <= n; j++) { const double t = (double)j / n; b.x.push_back(ox + sd * L * t); b.y.push_back(oy + L * t * t * 0.45 + R.r(-0.3, 0.3)); b.w.push_back(std::max(0.6, trunk * 0.35 * (1 - t))); b.d.push_back(L * t); }
				brs.push_back(b);
			}
		}
	} else if (kind == 3) {   // 덤불: 낮게 여러 줄기
		const int stems = 3 + (int)(R.f() * 3);
		for (int i = 0; i < stems; i++) grow(grow, bx + R.r(-trunk, trunk), by, lean + R.r(-1.0, 1.0), height * 0.45, std::max(1.0, trunk * 0.5), std::min(depth, 2), -1, R.r(-0.4, 0.4));
	} else {
		// 활엽·죽은 나무: 굵고 조금 휜 밑줄기
		const double len0 = height * (1 - decay) / std::max(0.05, 1 - std::pow(decay, depth + 1)) * 1.15;
		grow(grow, bx, by, lean, len0, trunk, depth, -1, sideBend);
	}
	// ---- 2. 자라는 때 ----
	// 0 ~ sprout: 떡잎·새순. 그 뒤 나무 전체가 커지면서(크기 S) 가지가 뿌리 쪽부터 차례로 돋는다
	const double sprout = 0.08, branchGrow = 0.1;
	double maxEnd = 0;
	std::vector<double> t0(brs.size(), 0);
	for (size_t i = 0; i < brs.size(); i++) {
		TBr &b = brs[i];
		if (b.parent >= 0) {
			const TBr &p = brs[b.parent];
			double best = 1e9, dd = p.d.back();
			for (size_t j = 0; j < p.x.size(); j++) { const double e = std::hypot(p.x[j] - b.x[0], p.y[j] - b.y[0]); if (e < best) { best = e; dd = p.d[j]; } }
			t0[i] = t0[b.parent] + dd + 0.6 * (1 + height * 0.04);
		}
		maxEnd = std::max(maxEnd, t0[i] + b.d.back() * 0.3);
	}
	for (size_t i = 0; i < brs.size(); i++) brs[i].tb = sprout + 0.55 * t0[i] / std::max(1e-6, maxEnd);
	auto fracAt = [&](const TBr &b, double a) { return std::max(0.0, std::min(1.0, (a - b.tb) / (b.parent < 0 ? 0.04 : branchGrow))); };
	const double S = age <= sprout ? 0.0 : 0.14 + 0.86 * std::pow((age - sprout) / (1 - sprout), 0.7);   // 나무 전체 크기
	auto TX = [&](double px) { return bx + (px - bx) * S; };
	auto TY = [&](double py) { return by + (py - by) * S; };

	// ---- 3. 잎 (다 자란 모습 기준으로 자리·돋는 때를 정함) ----
	std::vector<TLeaf> leaves; std::vector<double> rank;
	if (kind != 2 && C.M.leaf >= 0 && leafR > 0 && leafy > 0) {
		for (size_t i = 0; i < brs.size(); i++) {
			const TBr &b = brs[i];
			const bool tipBranch = kind == 1 || b.depth >= 1 || (kind == 3);   // 줄기 말고 모든 가지에 잎(속이 빈 수관 방지)
			const double fromD = kind == 1 ? 1.0 : (b.depth == 0 ? b.d.back() * 0.45 : (tipBranch ? 0 : b.d.back() * 0.6));
			if (!tipBranch && b.depth == 0 && kind != 0) continue;
			const double step = kind == 1 ? 1.2 : 1.6;
			for (double d = fromD; d <= b.d.back(); d += step) {
				size_t j = 1; while (j < b.d.size() - 1 && b.d[j] < d) j++;
				const double f = (d - b.d[j - 1]) / std::max(1e-6, b.d[j] - b.d[j - 1]);
				const double px = b.x[j - 1] + (b.x[j] - b.x[j - 1]) * f, py = b.y[j - 1] + (b.y[j] - b.y[j - 1]) * f;
				const bool tip = d + step > b.d.back();
				const double rr = kind == 1 ? leafR * 0.35 + 1 : (tip ? leafR : leafR * (b.depth >= depth - 1 ? 0.75 : 0.9));
				// 덮을 넓이 / 잎 한 장 넓이(≈4칸) 만큼: 끝은 둥근 뭉치, 가지 옆은 띠
				const double area = tip ? PI * rr * rr : 2 * rr * step;
				const int nl = (int)std::round(leafy * area / (kind == 1 ? 2.2 : 3.6));
				for (int k = 0; k < nl; k++) {
					const double a = R.r(-PI, PI), rad = rr * std::sqrt(R.f());
					TLeaf L; L.x = px + std::cos(a) * rad; L.y = py + std::sin(a) * rad * (kind == 1 ? 0.6 : 0.85) - (kind == 1 ? 0 : rr * 0.15);
					L.shape = kind == 1 ? 5 : (int)(R.f() * 5);
					// 가지가 그 자리까지 자란 뒤 한 장씩
					L.tb = b.tb + (d / std::max(1.0, b.d.back())) * branchGrow + 0.01 + R.r(0, 0.14);
					L.ax = px; L.ay = py - (kind == 1 ? 0 : rr * 0.15); L.ar = rr;
					leaves.push_back(L);
				}
			}
		}
		std::stable_sort(leaves.begin(), leaves.end(), [](const TLeaf &a, const TLeaf &b) { return a.tb < b.tb; });
		double lt = 0; for (auto &L : leaves) lt = std::max(lt, L.tb);
		if (lt > 0.95) for (auto &L : leaves) L.tb = sprout + (L.tb - sprout) * (0.95 - sprout) / (lt - sprout);
		Rng RK(s * 7 + 3); rank.resize(leaves.size()); for (auto &r : rank) r = RK.f();
	}
	// 어릴 땐 잎이 드문드문(큰 잎 몇 장), 자라며 빽빽해짐
	const double dens = std::max(0.3, std::min(1.0, 0.3 + 0.7 * (age - 0.2) / 0.55));
	double cx0 = 1e9, cx1 = -1e9, cy0 = 1e9, cy1 = -1e9;
	for (auto &L : leaves) { cx0 = std::min(cx0, L.x); cx1 = std::max(cx1, L.x); cy0 = std::min(cy0, L.y); cy1 = std::max(cy1, L.y); }
	const double ccx = (cx0 + cx1) * 0.5, ccy = (cy0 + cy1) * 0.5, crx = std::max(2.0, (cx1 - cx0) * 0.5), cry = std::max(2.0, (cy1 - cy0) * 0.5);

	// ---- 4. 그리기 ----
	const double lx = -0.55, ly = -0.72, lz = 0.42;   // 빛: 왼쪽 위 앞
	auto bark = [&](int t) { return fb(C.M.barkT[t], wood); };
	auto leafM = [&](int t) { t = std::max(0, std::min(4, t)); return fb(C.M.leafT[t], C.M.leaf); };
	// 줄기 색: 아주 어릴 땐 초록 새순, 그다음 밝은 껍질, 다 자라면 빛·그늘 3단계
	auto stemM = [&](int t) {
		if (age < sprout + 0.1) return leafM(t + 1);
		if (age < 0.4) return bark(std::max(0, t - 1));
		return bark(t);
	};
	const double thick = S * (0.55 + 0.45 * age);   // 크기와 함께, 나이 들수록 더 굵게
	// 4-1 줄기·가지(굵은 줄기는 잎이 덮지 못하게 따로 표시)
	std::vector<std::pair<int, int>> trunkCells;
	if (S > 0) for (auto &b : brs) {
		const double fr = fracAt(b, age); if (fr <= 0) continue;
		const double L = b.d.back() * fr;
		for (size_t j = 1; j < b.x.size(); j++) {
			if (b.d[j - 1] >= L) break;
			const double f = std::min(1.0, (L - b.d[j - 1]) / std::max(1e-6, b.d[j] - b.d[j - 1]));
			const double x0 = TX(b.x[j - 1]), y0 = TY(b.y[j - 1]);
			const double ex = TX(b.x[j - 1] + (b.x[j] - b.x[j - 1]) * f), ey = TY(b.y[j - 1] + (b.y[j] - b.y[j - 1]) * f);
			const double seg = std::hypot(ex - x0, ey - y0); const int steps = std::max(1, (int)std::ceil(seg * 2));
			for (int i = 0; i <= steps; i++) {
				const double t = (double)i / steps; const double px = x0 + (ex - x0) * t, py = y0 + (ey - y0) * t;
				const double dHere = b.d[j - 1] + (b.d[j] - b.d[j - 1]) * f * t;
				const double tipTaper = std::min(1.0, (L - dHere) / 3.0 + 0.35);   // 자라는 끝은 가늘게
				const double r = std::max(0.5, (b.w[j - 1] + (b.w[j] - b.w[j - 1]) * f * t) * 0.5 * thick * tipTaper);
				const int R0 = (int)std::ceil(r) + 1;
				for (int yy = (int)std::floor(py) - R0; yy <= (int)std::floor(py) + R0; yy++) for (int xx = (int)std::floor(px) - R0; xx <= (int)std::floor(px) + R0; xx++) {
					const double dx = xx + 0.5 - px, dy = yy + 0.5 - py; if (dx * dx + dy * dy > r * r + 0.25) continue;
					const int c = C.get(xx, yy); if (c < 0) continue;
					if (!(c == C.M.air || C.isLeaf(c) || C.isWood(c))) continue;
					const double side = r > 0.9 ? (dx * -0.9 + dy * -0.3) / r : 0;   // 빛 쪽(왼쪽)은 밝게
					int tt = side > 0.35 ? 0 : (side < -0.25 ? 2 : 1);
					if (b.depth > 0 && !leaves.empty() && age > 0.5 && yy < TY(cy1) && std::fabs(xx - TX(ccx)) < crx * S) tt = 2;   // 수관 속 가지는 그늘
					C.putS(xx, yy, stemM(tt), 128);
					if (r >= 1.2) trunkCells.push_back({xx, yy});
				}
			}
		}
	}
	// 4-2 밑동 넓게 + 뿌리(흙 속으로)
	if (kind != 3 && S > 0) {
		const double flare = trunk * 0.5 * thick;
		if (flare > 0.8) for (int yy = (int)by - 2; yy <= (int)by; yy++) for (int xx = (int)(bx - flare - 2); xx <= (int)(bx + flare + 2); xx++) {
			const double w = flare + (yy - (by - 3)) * 0.7 * std::min(1.0, S * 2); if (std::fabs(xx + 0.5 - bx) > w) continue;
			const int c = C.get(xx, yy); if (c == C.M.air || C.isLeaf(c) || (c >= 0 && c < (int)C.M.soft.size() && C.M.soft[c])) C.putS(xx, yy, stemM(xx + 0.5 < bx ? 1 : 2), 128);
		}
		for (int i = 0; i < roots; i++) {
			Rng RR(s * 31 + 1000 + i);
			const double side = (i % 2 == 0) ? 1 : -1;
			double a = PI + side * RR.r(0.7, 1.35); double px = bx, py = by - 0.5;
			const double lenFull = height * 0.2 * RR.r(0.7, 1.3) * S, len = lenFull;
			const double w0 = std::max(1.0, trunk * 0.55 * thick);
			for (double d = 0; d < len; d += 0.5) {
				px += std::sin(a) * 0.5; py -= std::cos(a) * 0.5; a += side * RR.r(-0.02, 0.06);
				const double r = std::max(0.5, w0 * (1 - d / std::max(1.0, lenFull)) * 0.5);
				for (int yy = (int)std::floor(py - r); yy <= (int)std::floor(py + r); yy++) for (int xx = (int)std::floor(px - r); xx <= (int)std::floor(px + r); xx++) {
					const int c = C.get(xx, yy); if (c >= 0 && c < (int)C.M.soft.size() && C.M.soft[c]) C.putS(xx, yy, bark(2), 128);
				}
			}
		}
	}
	// 4-3 떡잎·새순 (0 ~ sprout, 그 뒤 잠깐 시들어 있다 사라짐)
	if (kind != 2 && age > 0 && age < sprout + 0.12) {
		const int tx = (int)std::floor(bx), base = (int)std::floor(by) - 1;
		const double f = std::min(1.0, age / sprout);
		const int h = 1 + (int)std::round(f * 5);
		const bool wilt = age >= sprout + 0.05;
		if (age < sprout) for (int k = 0; k < h; k++) C.putS(tx, base - k, leafM(2), 128);   // 새순 줄기
		const int cy = base - std::min(h, 3);
		if (f > 0.12) {   // 떡잎 두 장(둥글고 큼)
			const int t0 = wilt ? 3 : 0;
			const int L[][3] = {{-1, 0, 0}, {-2, 0, 0}, {-3, 0, 1}, {-2, -1, 0}, {-3, 1, 1}, {1, 0, 0}, {2, 0, 0}, {3, 0, 1}, {2, -1, 0}, {3, 1, 2}};
			for (auto &q : L) { const int yy = cy + q[1] + (wilt ? 1 : 0); const int c = C.get(tx + q[0], yy); if (c == C.M.air || C.isLeaf(c)) C.putS(tx + q[0], yy, leafM(t0 + q[2]), 128); }
		}
		if (f > 0.55 && age < sprout) {   // 본잎 한 쌍
			const int ty = base - h + 1;
			const int L[][3] = {{-1, 0, 0}, {-2, -1, 0}, {1, 0, 1}, {2, -1, 1}};
			for (auto &q : L) { const int c = C.get(tx + q[0], ty + q[1]); if (c == C.M.air || C.isLeaf(c)) C.putS(tx + q[0], ty + q[1], leafM(q[2]), 128); }
		}
	}
	// 4-4 잎: 돋은 순서대로(나중 잎이 위에). 크기가 작을 땐 큰 잎 모양
	if (S > 0 && !leaves.empty()) {
		std::vector<unsigned char> trunkMask;   // 굵은 줄기 칸은 잎이 덮지 않음
		int mx0 = 1 << 30, my0 = 1 << 30, mx1 = -(1 << 30), my1 = -(1 << 30);
		for (auto &tc : trunkCells) { mx0 = std::min(mx0, tc.first); mx1 = std::max(mx1, tc.first); my0 = std::min(my0, tc.second); my1 = std::max(my1, tc.second); }
		const int mw = mx1 - mx0 + 1, mh = my1 - my0 + 1;
		if (!trunkCells.empty() && mw * mh < 4000000) {
			trunkMask.assign((size_t)mw * mh, 0);
			for (auto &tc : trunkCells) trunkMask[(tc.second - my0) * mw + (tc.first - mx0)] = 1;
		}
		const bool young = S < 0.5;
		for (size_t li = 0; li < leaves.size(); li++) {
			const TLeaf &L = leaves[li];
			if (age < L.tb) break;
			if (rank[li] > dens) continue;
			// 그 잎이 달린 가지가 화면에 있어야(어린 나무에서 허공에 뜬 잎 방지)
			const bool fresh = age - L.tb < 0.05;
			double nx = (L.x - L.ax) / L.ar, ny = (L.y - L.ay) / L.ar; double n2 = nx * nx + ny * ny; if (n2 > 1) { nx /= std::sqrt(n2); ny /= std::sqrt(n2); n2 = 1; }
			const double lamL = nx * lx + ny * ly + std::sqrt(1 - n2) * lz;
			double gx = (L.x - ccx) / crx, gy = (L.y - ccy) / cry; double g2 = gx * gx + gy * gy; if (g2 > 1) { gx /= std::sqrt(g2); gy /= std::sqrt(g2); g2 = 1; }
			const double lamG = gx * lx + gy * ly + std::sqrt(1 - g2) * lz;
			const double crease = (ny > 0.45 && n2 > 0.35) ? 0.35 * (ny - 0.45) / 0.55 : 0;   // 뭉치 아래 틈(수관 주름)
			double v = 0.65 * lamL + 0.45 * lamG - 0.26 - 0.3 * std::max(0.0, gy) - crease + 0.1 * noise2(L.x * 0.3, L.y * 0.3, s + 60);
			if (young) v += 0.25;   // 어린 나무는 잎이 드물어 그늘이 적음
			int tone = v > 0.62 ? 0 : v > 0.36 ? 1 : v > 0.08 ? 2 : v > -0.22 ? 3 : 4;
			if (kind == 1) tone = std::max(1, std::min(4, tone + 1));   // 침엽수는 짙게
			if (fresh) tone = std::max(0, tone - 2);                    // 막 돋은 잎은 연두
			const int shape = (young && kind != 1) ? 6 + (int)(rank[li] * 3) % 3 : L.shape;
			const int lx0 = (int)std::floor(TX(L.x)), ly0 = (int)std::floor(TY(L.y));
			for (int k = 0; k < 8; k++) {
				const int *px = LEAF_SHAPES[shape][k]; if (px[0] == 9) break;
				const int xx = lx0 + px[0], yy = ly0 + px[1];
				const int c = C.get(xx, yy); if (c < 0) continue;
				if (!(c == C.M.air || C.isLeaf(c) || C.isWood(c))) continue;
				if (!trunkMask.empty()) { const int ix = xx - mx0, iy = yy - my0; if (ix >= 0 && iy >= 0 && ix < mw && iy < mh && trunkMask[iy * mw + ix]) continue; }
				C.putS(xx, yy, leafM(tone - px[2]), 128);
			}
		}
	}
	// 4-5 밑동 풀 덤불
	if (kind != 1 && kind != 2 && C.M.grassT[1] >= 0 && age > 0.3) {
		const double gw = (trunk * 2.5 + 5) * S * std::min(1.0, (age - 0.3) / 0.3);
		for (int xx = (int)(bx - gw); xx <= (int)(bx + gw); xx++) {
			const double f = 1 - std::fabs(xx + 0.5 - bx) / std::max(0.5, gw); if (f <= 0) continue;
			int gy = sy; for (int k = 0; k < 4 && !C.ground(xx, gy); k++) gy++;   // 밑동 높이 기준(이미 그린 풀 위로 쌓지 않게)
			const int n = (int)std::round(f * 2.2 + 0.8 * noise1(xx * 0.7, s + 70));
			for (int k = 1; k <= n; k++) { const int yy = gy - k; if (!C.air(xx, yy)) continue; C.putS(xx, yy, C.M.grassT[k == n ? 0 : 1], 128); }
		}
	}
}

// ---------------- 물 ----------------
static void genWater(Ctx &C) {
	const int W = C.c.W, H = C.c.H;
	const int li = std::max(0, std::min((int)C.M.liquids.size() - 1, (int)C.v("liquid")));
	const int liq = C.M.liquids.empty() ? -1 : C.M.liquids[li]; if (liq < 0) return;
	const int x0 = std::max(0, (int)C.v("x0")); const int x1v = (int)C.v("x1"); const int x1 = x1v < 0 ? W - 1 : std::min(W - 1, x1v);
	if (x1 < x0) return;
	const double fill = C.v("fill"), minD = C.v("min_depth"), sea = C.v("sea");
	const int n = x1 - x0 + 1;
	std::vector<int> e(n), L(n), Rm(n);
	for (int i = 0; i < n; i++) e[i] = H - C.surface(x0 + i);   // 높이(아래에서)
	for (int i = 0; i < n; i++) L[i] = i ? std::max(L[i - 1], e[i]) : e[i];
	for (int i = n - 1; i >= 0; i--) Rm[i] = i < n - 1 ? std::max(Rm[i + 1], e[i]) : e[i];
	const int seaTop = sea > 0 ? (int)std::floor(H - sea * H) : H;   // 이 y보다 아래는 바다
	// 열마다 물 맨 윗줄을 정하고(씨앗), 거기서 같은 높이 아래 빈 칸으로 퍼뜨려 채운다(바위 밑·처마 밑도 채움)
	std::vector<unsigned char> seen((size_t)W * H, 0);
	std::vector<int> st;
	for (int i = 0; i < n; i++) {
		const int x = x0 + i; const int sy = H - e[i];
		int topY = sy;   // sy면 없음
		const int depth = std::min(L[i], Rm[i]) - e[i];
		bool thin = false;   // 처마·나뭇가지처럼 밑이 빈 얇은 바닥 위에서는 시작하지 않음
		for (int k = 1; k <= 3; k++) if (C.air(x, sy + k)) thin = true;
		if (depth >= minD && depth > 0 && !thin) topY = sy - (int)std::round(depth * fill);
		if (seaTop < topY) topY = seaTop;
		if (topY >= sy || sy - 1 < 0 || !C.air(x, sy - 1)) continue;
		const int lev = std::max(0, topY);
		st.clear(); st.push_back((sy - 1) * W + x);
		while (!st.empty()) {
			const int c = st.back(); st.pop_back();
			const int cx = c % W, cy = c / W;
			if (cx < x0 || cx > x1 || cy < lev || seen[c] || !C.air(cx, cy)) continue;
			seen[c] = 1; C.put(cx, cy, liq);
			if (cx > 0) st.push_back(c - 1);
			if (cx < W - 1) st.push_back(c + 1);
			if (cy > 0) st.push_back(c - W);
			if (cy < H - 1) st.push_back(c + W);
		}
	}
}

// ---------------- Gen ----------------
Gen::Gen(World *wp) : w(wp), cv(new WorldCanvas(wp)) {
	const MatTable &T = w->M;
	auto id = [&](const char *s) { return T.id(s); };
	M.air = w->AIR; M.rock = id("rock"); M.dirtwall = fb(id("dirtwall"), M.rock); M.dirt = fb(id("dirt"), M.dirtwall);
	M.grass = id("grass"); M.leaf = id("leaf"); M.moss = fb(id("moss"), M.grass); M.sandstone = fb(id("sandstone"), M.rock);
	M.darkrock = fb(id("darkrock"), M.rock); M.gravel = fb(id("gravel"), M.rock); M.sand = id("sand"); M.wood = id("wood"); M.lavarock = fb(id("lavarock"), M.darkrock);
	for (const char *l : {"water", "oil", "acid", "lava", "slime", "poison"}) M.liquids.push_back(fb(id(l), id("water")));
	const char *lt[5] = {"leaf_hi", "leaf_lt", "leaf", "leaf_dk", "leaf_sh"};
	for (int i = 0; i < 5; i++) M.leafT[i] = fb(id(lt[i]), M.leaf);
	M.barkT[0] = fb(id("bark_lt"), M.wood); M.barkT[1] = M.wood; M.barkT[2] = fb(id("bark_dk"), M.wood);
	M.grassT[0] = fb(id("grass_lt"), M.grass); M.grassT[1] = M.grass; M.grassT[2] = fb(id("grass_dk"), M.grass);
	M.rockLt = fb(id("rock_lt"), M.rock);
	M.ground.assign(T.N, 0); M.soft.assign(T.N, 0); M.leafy.assign(T.N, 0); M.woody.assign(T.N, 0);
	for (int i : M.leafT) if (i >= 0) M.leafy[i] = 1;
	for (int i : M.barkT) if (i >= 0) M.woody[i] = 1;
	for (int i = 0; i < T.N; i++) {
		const int k = T.kindOf[i];
		M.ground[i] = (k == K_STATIC || k == K_POWDER) && !M.leafy[i] && !M.woody[i];
	}
	for (int i : {M.dirtwall, M.dirt, M.grass, M.sand, M.moss, M.gravel, M.grassT[0], M.grassT[2]}) if (i >= 0) M.soft[i] = 1;
	if (M.rock < 0) M.rock = M.air;   // 바위가 없는 표: 아무것도 못 그림
	if (M.dirtwall < 0) M.dirtwall = M.rock; if (M.dirt < 0) M.dirt = M.rock;
}
Gen::~Gen() { delete cv; }
// 나무가 그린 칸을 되돌림: 아직 나무 물질이면 밑동 줄(baseY)보다 위는 빈 칸, 땅속은 흙벽, 밑동 줄은 풀
Rect Gen::erase(const std::vector<int> &cells, int baseY) {
	Rect r; const int W = w->W, H = w->H;
	for (int i : cells) {
		if (i < 0 || i >= W * H) continue;
		const int x = i % W, y = i / W; const int m = cv->get(x, y);
		const bool mine = (m >= 0 && m < (int)M.leafy.size() && (M.leafy[m] || M.woody[m])) || m == M.grassT[0] || m == M.grassT[1] || m == M.grassT[2];
		if (!mine) continue;
		int to = M.air;
		if (baseY >= 0 && y > baseY) to = M.dirtwall; else if (baseY >= 0 && y == baseY) to = fb(M.grassT[1], M.dirtwall);
		if (m == to) continue;
		cv->put(x, y, to); r.add(x, y);
	}
	if (!r.empty()) w->markRect(std::max(0, r.x0 - 1), std::max(0, r.y0 - 1), std::min(W - 1, r.x1 + 1), std::min(H - 1, r.y1 + 1));
	return r;
}
int Gen::surface(int x) const { Params p; Ctx C{*cv, M, p, &kinds()[0], {}}; return C.surface(x); }

Rect Gen::generate(const std::string &k, const Params &p) {
	const KindDef *kd = kind(k); if (!kd) return {};
	Ctx C{*cv, M, p, kd, {}};
	last.clear(); C.written = &last;
	if (k == "ground") genGround(C);
	else if (k == "cliff") genCliff(C);
	else if (k == "rock") genRock(C);
	else if (k == "tree") genTree(C);
	else if (k == "water") genWater(C);
	if (!C.r.empty()) w->markRect(std::max(0, C.r.x0 - 1), std::max(0, C.r.y0 - 1), std::min(w->W - 1, C.r.x1 + 1), std::min(w->H - 1, C.r.y1 + 1));
	return C.r;
}

}   // namespace nature
}   // namespace sandsim
