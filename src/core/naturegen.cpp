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
};

struct Ctx {
	Canvas &c; const Mats &M; const Params &p; const KindDef *k; Rect r;
	double v(const char *key) const {
		auto it = p.find(key); if (it != p.end()) return it->second;
		for (auto &d : k->params) if (std::string(d.key) == key) return d.def;
		return 0;
	}
	int get(int x, int y) const { return c.get(x, y); }
	bool air(int x, int y) const { return c.get(x, y) == M.air; }
	bool ground(int x, int y) const { const int m = c.get(x, y); return m >= 0 && m < (int)M.ground.size() && M.ground[m]; }
	void put(int x, int y, int m) { if (m < 0 || x < 0 || y < 0 || x >= c.W || y >= c.H) return; if (c.get(x, y) == m) return; c.put(x, y, m); r.add(x, y); }
	void putAir(int x, int y, int m) { if (air(x, y)) put(x, y, m); }   // 빈 칸에만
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
			if (d < grass) m = grassM;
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
		C.put(x, y, mm);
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
struct Seg { double x0, y0, x1, y1, w0, w1, t0, t1; };
struct Blob { double x, y, r, t; };

static void stampDisc(Ctx &C, double x, double y, double r, int m, bool overSoft) {
	const int R = (int)std::ceil(r) + 1;
	for (int yy = (int)std::floor(y) - R; yy <= (int)std::floor(y) + R; yy++) for (int xx = (int)std::floor(x) - R; xx <= (int)std::floor(x) + R; xx++) {
		const double dx = xx + 0.5 - x, dy = yy + 0.5 - y;
		if (dx * dx + dy * dy > r * r + 0.25) continue;
		const int c = C.get(xx, yy); if (c < 0) continue;
		if (c == C.M.air || c == C.M.leaf || (overSoft && c < (int)C.M.soft.size() && C.M.soft[c])) C.put(xx, yy, m);
	}
}

static void genTree(Ctx &C) {
	const int W = C.c.W; const uint32_t s = (uint32_t)C.v("seed"); Rng R(s);
	const double x = C.v("x"); const int kind = (int)C.v("kind");
	const double height = C.v("height"), trunk = C.v("trunk"), decay = C.v("decay"), thin = C.v("thin");
	const double spread = C.v("angle") * PI / 180, jit = C.v("jitter") * PI / 180 * (kind == 2 ? 1.8 : 1.0), lean = C.v("lean") * PI / 180;
	const int depth = (int)C.v("depth"), split = (int)C.v("split"), roots = (int)C.v("roots");
	const double leaf = C.v("leaf"), leafy = C.v("leafy"), grow = C.v("grow");
	const int wood = C.M.wood; if (wood < 0) return;
	const int sy = C.v("y") >= 0 ? (int)C.v("y") : C.surface(std::max(0, std::min(W - 1, (int)x)));
	const double bx = x + 0.5, by = sy + 0.5;
	std::vector<Seg> segs; std::vector<Blob> blobs;
	double maxD = 1;
	// 가지: 길이를 따라 3마디로 휘며 나아감. d = 뿌리부터 거리(자라는 순서)
	std::function<void(double, double, double, double, double, int, double)> branch = [&](double px, double py, double a, double len, double wid, int dep, double d) {
		const int n = 3; double w = wid;
		for (int i = 0; i < n; i++) {
			a += R.r(-jit, jit) * 0.35;
			const double nx = px + std::sin(a) * len / n, ny = py - std::cos(a) * len / n;
			const double nw = wid * (1 - (1 - thin) * (i + 1) / n);
			segs.push_back({px, py, nx, ny, w, nw, d, d + len / n});
			d += len / n; px = nx; py = ny; w = nw;
		}
		maxD = std::max(maxD, d);
		if (dep <= 0 || len < 2.5) { if (kind != 2) blobs.push_back({px, py, leaf * R.r(0.8, 1.2), d}); return; }
		int k = split; if (R.f() < 0.25) k += (R.f() < 0.5 ? -1 : 1); k = std::max(1, std::min(5, k));
		for (int i = 0; i < k; i++) {
			const double off = k == 1 ? 0 : spread * (2.0 * i / (k - 1) - 1);
			const double na = a + off + R.r(-jit, jit);
			branch(px, py, na, len * decay * R.r(0.85, 1.12), w * thin / std::max(1.0, std::sqrt(k * 0.5)) + 0.3, dep - 1, d);
		}
		if (kind == 0 && dep <= 1) blobs.push_back({px, py, leaf * 0.7, d});
		if (kind == 2 && R.f() < 0.5) {   // 죽은 나무: 짧은 잔가지
			const double na = a + R.r(-1.2, 1.2);
			segs.push_back({px, py, px + std::sin(na) * len * 0.3, py - std::cos(na) * len * 0.3, std::max(0.6, w * 0.4), 0.5, d, d + len * 0.3});
		}
	};
	if (kind == 1) {   // 침엽수: 곧은 줄기 + 층층 세모 잎
		const double top = height; const int n = 6;
		for (int i = 0; i < n; i++) {
			const double t0 = top * i / n, t1 = top * (i + 1) / n;
			segs.push_back({bx + std::sin(lean) * t0, by - std::cos(lean) * t0, bx + std::sin(lean) * t1, by - std::cos(lean) * t1, trunk * (1 - 0.85 * i / n), trunk * (1 - 0.85 * (i + 1) / n), t0, t1});
		}
		maxD = top;
		const int tiers = std::max(2, (int)(height / 9));
		for (int i = 0; i < tiers; i++) {
			const double f = (double)i / tiers;   // 0 = 아래층
			const double ty = height * (0.25 + 0.72 * f);
			const double tw = (leaf * 1.6 + 2) * (1 - f * 0.8) + 1;
			const double cxx = bx + std::sin(lean) * ty, cyy = by - std::cos(lean) * ty;
			// 층 = 아래가 넓은 세모: 작은 원 여러 개로
			for (int j = 0; j <= 6; j++) {
				const double u = (j / 6.0) * 2 - 1;
				blobs.push_back({cxx + u * tw, cyy + 2 + std::fabs(u) * 2 + R.r(-1, 1), std::max(1.5, (1 - std::fabs(u) * 0.6) * tw * 0.42), ty});
			}
			for (int sd = -1; sd <= 1; sd += 2) segs.push_back({cxx, cyy, cxx + sd * tw * 0.8, cyy + tw * 0.25, std::max(0.6, trunk * 0.3), 0.5, ty, ty + tw});
		}
	} else if (kind == 3) {   // 덤불: 줄기 없이 낮게 여러 갈래
		const int stems = 3 + (int)(R.f() * 3);
		for (int i = 0; i < stems; i++) branch(bx + R.r(-trunk, trunk), by, lean + R.r(-0.9, 0.9), height * 0.35, std::max(1.0, trunk * 0.5), std::min(depth, 2), 0);
		for (int i = 0; i < 6; i++) blobs.push_back({bx + R.r(-height * 0.35, height * 0.35), by - R.r(height * 0.15, height * 0.45), leaf * R.r(0.7, 1.1), height * 0.3});
	} else {
		const double len0 = height * (1 - decay) / std::max(0.05, 1 - std::pow(decay, depth + 1)) * 1.25;
		branch(bx, by, lean, len0, trunk, depth, 0);
	}
	// 그리기: grow에 맞춰 뿌리 쪽부터
	const double woodSpan = 0.8;   // 나무는 grow 0~0.8 동안, 잎은 끝이 생기고 나서 0.25 동안 커짐
	for (auto &g : segs) {
		const double a0 = g.t0 / maxD * woodSpan, a1 = g.t1 / maxD * woodSpan;
		if (grow <= a0) continue;
		const double f = a1 > a0 ? std::min(1.0, (grow - a0) / (a1 - a0)) : 1;
		const double ex = g.x0 + (g.x1 - g.x0) * f, ey = g.y0 + (g.y1 - g.y0) * f;
		const double L = std::hypot(ex - g.x0, ey - g.y0); const int steps = std::max(1, (int)std::ceil(L * 2));
		for (int i = 0; i <= steps; i++) {
			const double t = (double)i / steps; const double r = std::max(0.5, (g.w0 + (g.w1 - g.w0) * t * f) * 0.5);
			stampDisc(C, g.x0 + (ex - g.x0) * t, g.y0 + (ey - g.y0) * t, r, wood, false);
		}
	}
	// 밑동 넓게 + 뿌리(흙 속으로)
	if (grow > 0.05 && kind != 3) {
		stampDisc(C, bx, by - 1, trunk * 0.75, wood, true);
		for (int i = 0; i < roots; i++) {
			Rng RR(s * 31 + 1000 + i);   // 뿌리마다 따로: 자라는 중에 그려도 같은 모양
			const double side = (i % 2 == 0) ? 1 : -1;
			double a = PI + side * RR.r(0.6, 1.3); double px = bx, py = by - 0.5, w = std::max(1.0, trunk * 0.6);
			const double lenFull = height * 0.22 * RR.r(0.7, 1.3);
			const double len = lenFull * std::min(1.0, grow / woodSpan);
			const double dw = 0.25 * trunk / std::max(1.0, lenFull);
			for (double d = 0; d < len; d += 0.5) {
				px += std::sin(a) * 0.5; py -= std::cos(a) * 0.5; a += side * RR.r(-0.02, 0.06); w = std::max(0.5, w - dw);
				stampDisc(C, px, py, w * 0.5, wood, true);
			}
		}
	}
	// 잎
	if (C.M.leaf >= 0 && leaf > 0 && leafy > 0) {
		for (auto &b : blobs) {
			const double a0 = b.t / maxD * woodSpan; if (grow <= a0) continue;
			const double f = std::min(1.0, (grow - a0) / 0.25);
			const double r = b.r * f; if (r < 0.5) continue;
			const int Rr = (int)std::ceil(r * 1.4) + 1;
			for (int yy = (int)b.y - Rr; yy <= (int)b.y + Rr; yy++) for (int xx = (int)b.x - Rr; xx <= (int)b.x + Rr; xx++) {
				const double dx = xx + 0.5 - b.x, dy = yy + 0.5 - b.y; const double d = std::sqrt(dx * dx + dy * dy) / std::max(0.5, b.r);
				const double edge = (0.85 + 0.35 * noise2(xx * 0.35, yy * 0.35, s + 50)) * f;
				if (d > edge) continue;
				if ((noise2(xx * 0.7, yy * 0.7, s + 51) + 1) * 0.5 > leafy * 1.15 + 0.05 * (1 - d)) continue;   // 빈틈
				C.putAir(xx, yy, C.M.leaf);
			}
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
	M.ground.assign(T.N, 0); M.soft.assign(T.N, 0);
	for (int i = 0; i < T.N; i++) {
		const int k = T.kindOf[i];
		M.ground[i] = (k == K_STATIC || k == K_POWDER) && i != M.wood && i != M.leaf;
	}
	for (int i : {M.dirtwall, M.dirt, M.grass, M.sand, M.moss, M.gravel}) if (i >= 0) M.soft[i] = 1;
	if (M.rock < 0) M.rock = M.air;   // 바위가 없는 표: 아무것도 못 그림
	if (M.dirtwall < 0) M.dirtwall = M.rock; if (M.dirt < 0) M.dirt = M.rock;
}
Gen::~Gen() { delete cv; }
int Gen::surface(int x) const { Params p; Ctx C{*cv, M, p, &kinds()[0], {}}; return C.surface(x); }

Rect Gen::generate(const std::string &k, const Params &p) {
	const KindDef *kd = kind(k); if (!kd) return {};
	Ctx C{*cv, M, p, kd, {}};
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
