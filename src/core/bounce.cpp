// 튕김(반동): 쏜 알갱이가 벽에 맞아 튀는 계산과 튕김 표(bounce.json) 읽기. 탄(무기)은 weapons.cpp
#include "sandsim.hpp"
#include "json_mini.hpp"
#include <algorithm>
#include <cmath>

namespace sandsim {

#define kindOf M.kindOf
// ---- 튕김(반동) ----
// 벽 면의 방향은 부딪힌 칸 둘레 5×5에서 막힌 칸들의 반대쪽 평균으로 어림한다
bool World::bounceOff(Particle &pt, int ix, int iy) {
	const int j = iy * W + ix, hm = mat[j], pm = pt.m;
	const int maxB = pt.nbMax >= 0 ? pt.nbMax : BT.maxBounces;
	if (pt.nb >= maxB) return false;
	const double sp = std::hypot(pt.vx, pt.vy);
	if (kindOf[hm] == 2) {   // 액체: 얕고 빠르게 닿을 때만 물수제비
		if (BT.e[pm] <= 0 || pt.vy <= 0 || sp < BT.skipSpeed || std::abs(pt.vy) > BT.skipSlope * std::abs(pt.vx)) return false;
		pt.vy = -std::abs(pt.vy) * BT.skipE; pt.vx *= 0.85; pt.nb++; ev("물수제비"); return true;
	}
	double e = BT.e[pm] * BT.e[hm], f = (BT.f[pm] + BT.f[hm]) * 0.5;
	if (burn[j] > 0) { e *= BT.burnE; f *= BT.burnF; }
	if (stainA[j] > 40) { e *= BT.stainE[stainM[j]]; f *= BT.stainF[stainM[j]]; }
	if (e <= 0) return false;
	double nx = 0, ny = 0;
	for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) {
		const int x = ix + dx, y = iy + dy;
		const bool solid = x < 0 || x >= W || y >= H || (y >= 0 && kindOf[mat[y * W + x]] != 0 && mat[y * W + x] != FIRE);
		if (solid) { nx -= dx; ny -= dy; }
	}
	double nl = std::hypot(nx, ny);
	if (nl < 1e-6) { if (sp < 1e-6) return false; nx = -pt.vx; ny = -pt.vy; nl = sp; }
	nx /= nl; ny /= nl;
	const double vn = pt.vx * nx + pt.vy * ny;
	if (vn >= 0) return false;   // 이미 벽에서 멀어지는 중
	double tx = pt.vx - vn * nx, ty = pt.vy - vn * ny;
	const double tl = std::hypot(tx, ty);
	if (tl > 1e-9) { const double k = std::max(0.0, 1 - f * (1 + e) * -vn / tl); tx *= k; ty *= k; }   // 쿨롱 마찰: 세게 박을수록 옆으로 덜 미끄러짐
	const double vx = tx - e * vn * nx, vy = ty - e * vn * ny;
	if (std::hypot(vx, vy) < BT.minSpeed) return false;
	pt.vx = vx; pt.vy = vy; pt.nb++; ev("튕김"); return true;
}

bool World::loadBounce(const std::string &json, std::string &err) {
	JVal d = parse_json(json, &err); if (!err.empty()) return false;
	if (d.type != JVal::OBJ) { err = "튕김 표는 { } 이어야 함"; return false; }
	BounceTune T;
	auto num = [&](const JVal *o, const char *k, double &out) { if (o) if (const JVal *v = o->get(k)) if (v->type == JVal::NUM) out = v->n; };
	num(&d, "minSpeed", T.minSpeed); double mb = T.maxBounces; num(&d, "maxBounces", mb); T.maxBounces = (int)mb;
	if (const JVal *b = d.get("burning")) { num(b, "e", T.burnE); num(b, "f", T.burnF); }
	if (const JVal *q = d.get("liquidSkip")) { num(q, "slope", T.skipSlope); num(q, "speed", T.skipSpeed); num(q, "e", T.skipE); }
	if (const JVal *ms = d.get("materials")) for (auto &kv : ms->o) { if (!kv.first.empty() && kv.first[0] == '_') continue; const int m = M.id(kv.first); if (m < 0) { err = "튕김 표에 없는 물질: " + kv.first; return false; } num(&kv.second, "e", T.e[m]); num(&kv.second, "f", T.f[m]); }
	if (const JVal *ss = d.get("stains")) for (auto &kv : ss->o) { if (!kv.first.empty() && kv.first[0] == '_') continue; const int m = M.id(kv.first); if (m < 0) { err = "튕김 표에 없는 물질: " + kv.first; return false; } num(&kv.second, "e", T.stainE[m]); num(&kv.second, "f", T.stainF[m]); }
	T.on = true; BT = T; return true;
}

void World::shoot(double x, double y, double vx, double vy, int m, int maxBounces, int burnT) {
	if (m < 0 || m >= M.N || (int)particles.size() >= 6000 * RES * RES) return;
	Particle p{ x, y, vx, vy, m, burnT, -1 }; p.nbMax = maxBounces; particles.push_back(p);
}

} // namespace sandsim
