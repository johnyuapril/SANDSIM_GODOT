#include <tuple>
#include <queue>
#include <unordered_map>
#include <unordered_set>
#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif
#include <unordered_map>
#include <unordered_set>
#include "sand_bodies.h"
#include <algorithm>
#include <cstdlib>
#include <cstdio>
#include <cstring>
#include <cmath>
#include <godot_cpp/classes/physics_server2d.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

using namespace godot;
using sandsim::World;

static const uint8_t EMPTY = 255;
#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif
static inline PhysicsServer2D *PS() { return PhysicsServer2D::get_singleton(); }

SandBodies::SandBodies(World *w, double phys_px) : S(w) {
	W = S->W; H = S->H; RES = S->RES;
	SC = 8.0 * RES; cellPx = phys_px; origin = Vector2();
	space = PS()->space_create(); PS()->space_set_active(space, true);
	PS()->area_set_param(space, PhysicsServer2D::AREA_PARAM_GRAVITY, GRAV * SC * cellPx);
	PS()->area_set_param(space, PhysicsServer2D::AREA_PARAM_GRAVITY_VECTOR, Vector2(0, 1));
	PS()->area_set_param(space, PhysicsServer2D::AREA_PARAM_LINEAR_DAMP, 0.0);
	PS()->area_set_param(space, PhysicsServer2D::AREA_PARAM_ANGULAR_DAMP, 0.0);
	TW = (W + TS - 1) / TS; TH = (H + TS - 1) / TS;
	tiles.assign(TW * TH, RID()); tileShapes.assign(TW * TH, {}); tileBuilt.assign(TW * TH, 0);
	owner.assign(S->S, 0); visit.assign(S->S, 0); anch.assign(S->S, 0); visit2.assign(S->S, 0); tmp.assign(1 << 16, 0); lostG.assign(1 << 16, 0);
	gravScale = 1;
	for (int i = 0; i < 256; i++) { RD[i] = 2; FR[i] = 0.7f; RS[i] = 0.05f; FD[i] = 0; DRAG[i] = 0; }
	auto setP = [&](const char *id, float d, float f, float r) { int k = MID(id); if (k >= 0) { RD[k] = d; FR[k] = f; RS[k] = r; } };
	setP("rock", 2.6f, 0.8f, 0.05f); setP("lavarock", 2.7f, 0.85f, 0.05f); setP("dirtwall", 1.9f, 0.9f, 0.02f); setP("wood", 0.6f, 0.6f, 0.1f); setP("ice", 0.9f, 0.05f, 0.05f); setP("steel", 3.0f, 0.4f, 0.15f);
	auto setF = [&](const char *id, float d, float c) { int k = MID(id); if (k >= 0) { FD[k] = d; DRAG[k] = c; } };
	setF("water", 1, 5); setF("blood", 1.05f, 5); setF("oil", 0.85f, 5); setF("acid", 1.1f, 5); setF("poison", 1.05f, 5); setF("slime", 1.3f, 16); setF("lava", 3.2f, 14);
	setF("sand", 1.7f, 60); setF("dirt", 1.8f, 60); setF("gravel", 2.0f, 60); setF("gunpowder", 1.6f, 60); setF("iceshard", 1.0f, 40); setF("metal", 3.5f, 60);
	PS()->space_set_param(space, PhysicsServer2D::SPACE_PARAM_SOLVER_ITERATIONS, 32);   // 흔들다리 사슬이 덜 늘어나게
	// 맵 가장자리 벽
	ground = PS()->body_create(); PS()->body_set_mode(ground, PhysicsServer2D::BODY_MODE_STATIC); PS()->body_set_space(ground, space);
	const double t = 2 * SC;
	auto box = [&](double x0, double y0, double x1, double y1) {
		RID s = PS()->rectangle_shape_create(); PS()->shape_set_data(s, Vector2((real_t)((x1 - x0) / 2 * cellPx), (real_t)((y1 - y0) / 2 * cellPx)));
		PS()->body_add_shape(ground, s, Transform2D(0, g((x0 + x1) / 2, (y0 + y1) / 2))); groundShapes.push_back(s);
	};
	box(-t, H, W + t, H + t); box(-t, -t, W + t, 0); box(-t, -t, 0, H + t); box(W, -t, W + t, H + t);
}

SandBodies::~SandBodies() {
	clear();
	for (size_t t = 0; t < tiles.size(); t++) { if (tiles[t].is_valid()) PS()->free_rid(tiles[t]); for (RID s : tileShapes[t]) PS()->free_rid(s); }
	PS()->free_rid(ground); for (RID s : groundShapes) PS()->free_rid(s);
	PS()->free_rid(space);
}

// ---- 1) 지형 타일 충돌 모양 ----
bool SandBodies::terrainAt(int x, int y) const { if (x < 0 || y < 0 || x >= W || y >= H) return true; const int i = y * W + x; return S->M.kindOf[S->mat[i]] == 3 && owner[i] == 0; }

typedef std::array<double, 2> P2;
static std::vector<P2> simplify(const std::vector<P2> &pts, double eps) {
	if (pts.size() <= 2) return pts;
	std::vector<uint8_t> keep(pts.size(), 0); keep[0] = keep[pts.size() - 1] = 1;
	std::vector<std::pair<int, int>> st{ { 0, (int)pts.size() - 1 } };
	while (!st.empty()) {
		auto [a, b] = st.back(); st.pop_back();
		const double ax = pts[a][0], ay = pts[a][1], dx = pts[b][0] - ax, dy = pts[b][1] - ay; double L = std::hypot(dx, dy); if (!L) L = 1;
		double md = -1; int mi = -1;
		for (int k = a + 1; k < b; k++) { const double d = std::abs((pts[k][0] - ax) * dy - (pts[k][1] - ay) * dx) / L; if (d > md) { md = d; mi = k; } }
		if (md > eps) { keep[mi] = 1; st.push_back({ a, mi }); st.push_back({ mi, b }); }
	}
	std::vector<P2> r; for (size_t k = 0; k < pts.size(); k++) if (keep[k]) r.push_back(pts[k]);
	return r;
}

void SandBodies::buildTile(int t) {
	const int tx = t % TW, ty = t / TW, x0 = tx * TS, y0 = ty * TS, x1 = std::min(W, x0 + TS), y1 = std::min(H, y0 + TS);
	if (tiles[t].is_valid()) { PS()->free_rid(tiles[t]); tiles[t] = RID(); for (RID s : tileShapes[t]) PS()->free_rid(s); tileShapes[t].clear(); }
	tileBuilt[t] = 1; S->tileDirty[t] = 0; stats["tileBuilds"]++;
	for (SBody *B : bodies) { const double r = std::max(B->gw, B->gh); if (B->px + r > x0 - 4 && B->px - r < x1 + 4 && B->py + r > y0 - 4 && B->py - r < y1 + 4) wakeBody(*B); }
	struct E { long long a, b; int ax, ay, bx, by, m; bool used; };
	const long long VW1 = W + 1; std::vector<E> edges; std::unordered_map<long long, std::vector<int>> out; std::unordered_map<long long, int> inc;
	auto add = [&](int ax, int ay, int bx, int by, int m) { E e{ ay * VW1 + ax, by * VW1 + bx, ax, ay, bx, by, m, false }; out[e.a].push_back((int)edges.size()); inc[e.b]++; edges.push_back(e); };
	for (int y = y0; y < y1; y++) for (int x = x0; x < x1; x++) {
		if (!terrainAt(x, y)) continue; const int m = S->mat[y * W + x];
		if (!terrainAt(x, y - 1)) add(x, y, x + 1, y, m);
		if (!terrainAt(x + 1, y)) add(x + 1, y, x + 1, y + 1, m);
		if (!terrainAt(x, y + 1)) add(x + 1, y + 1, x, y + 1, m);
		if (!terrainAt(x - 1, y)) add(x, y + 1, x, y, m);
	}
	if (edges.empty()) return;
	RID body = PS()->body_create(); PS()->body_set_mode(body, PhysicsServer2D::BODY_MODE_STATIC); PS()->body_set_space(body, space); tiles[t] = body;
	struct Chain { std::vector<P2> pts; std::vector<int> ms; bool closed; };
	std::vector<Chain> chains;
	auto follow = [&](int e0) {
		Chain ch; ch.pts.push_back({ (double)edges[e0].ax, (double)edges[e0].ay }); ch.closed = false; int e = e0;
		while (e >= 0) {
			edges[e].used = true; ch.pts.push_back({ (double)edges[e].bx, (double)edges[e].by }); ch.ms.push_back(edges[e].m);
			if (edges[e].b == edges[e0].a) { ch.closed = true; break; }
			auto it = out.find(edges[e].b); int nxt = -1;
			if (it != out.end()) {
				const int dx = edges[e].bx - edges[e].ax, dy = edges[e].by - edges[e].ay;
				for (int c : it->second) if (!edges[c].used) { if (nxt < 0) nxt = c; else { const int cx = edges[c].bx - edges[c].ax, cy = edges[c].by - edges[c].ay; if (dx * cy - dy * cx > 0) nxt = c; } }
			}
			e = nxt;
		}
		chains.push_back(ch);
	};
	for (size_t e = 0; e < edges.size(); e++) if (!edges[e].used && !inc.count(edges[e].a)) follow((int)e);
	for (size_t e = 0; e < edges.size(); e++) if (!edges[e].used) follow((int)e);
	const double eps = 0.8, T = 1.6, EX = 0.3;
	double frSum = 0; int frN = 0;
	for (auto &ch : chains) {
		std::vector<P2> p; const auto &a = ch.pts;
		for (size_t k = 0; k < a.size(); k++) if (k == 0 || k == a.size() - 1 || (a[k + 1][0] - a[k][0]) * (a[k][1] - a[k - 1][1]) != (a[k + 1][1] - a[k][1]) * (a[k][0] - a[k - 1][0])) p.push_back(a[k]);
		if (ch.closed && p.size() > 3) {
			size_t far = 1; double fd = -1; for (size_t k = 1; k + 1 < p.size(); k++) { const double d = (p[k][0] - p[0][0]) * (p[k][0] - p[0][0]) + (p[k][1] - p[0][1]) * (p[k][1] - p[0][1]); if (d > fd) { fd = d; far = k; } }
			std::vector<P2> h1(p.begin(), p.begin() + far + 1), h2(p.begin() + far, p.end());
			auto s1 = simplify(h1, eps), s2 = simplify(h2, eps); s1.insert(s1.end(), s2.begin() + 1, s2.end()); p = s1;
		} else p = simplify(p, eps);
		frSum += FR[ch.ms[0]]; frN++;
		for (size_t k = 0; k + 1 < p.size(); k++) {
			const double ax = p[k][0], ay = p[k][1], bx = p[k + 1][0], by = p[k + 1][1], L = std::hypot(bx - ax, by - ay);
			if (L < 0.3) continue;
			const double dx = (bx - ax) / L, dy = (by - ay) / L, nx = -dy * T, ny = dx * T;
			const double qax = ax - dx * EX, qay = ay - dy * EX, qbx = bx + dx * EX, qby = by + dy * EX;
			PackedVector2Array poly; poly.push_back(g(qax, qay)); poly.push_back(g(qbx, qby)); poly.push_back(g(qbx + nx, qby + ny)); poly.push_back(g(qax + nx, qay + ny));
			RID s = PS()->convex_polygon_shape_create(); PS()->shape_set_data(s, poly); PS()->body_add_shape(body, s); tileShapes[t].push_back(s);
		}
	}
	PS()->body_set_param(body, PhysicsServer2D::BODY_PARAM_FRICTION, frN ? frSum / frN : 0.7);
	PS()->body_set_param(body, PhysicsServer2D::BODY_PARAM_BOUNCE, 0.05);
}
void SandBodies::ensureTiles(double x0, double y0, double x1, double y1) {
	const int tx0 = std::max(0, (int)std::floor(x0 / TS)), ty0 = std::max(0, (int)std::floor(y0 / TS)), tx1 = std::min(TW - 1, (int)std::floor(x1 / TS)), ty1 = std::min(TH - 1, (int)std::floor(y1 / TS));
	for (int ty = ty0; ty <= ty1; ty++) for (int tx = tx0; tx <= tx1; tx++) { const int t = ty * TW + tx; if (!tileBuilt[t]) buildTile(t); else if (S->tileDirty[t] && buildBudget > 0) { buildBudget--; buildTile(t); } }
}
void SandBodies::markDirty(int x0, int y0, int x1, int y1) {
	for (int ty = std::max(0, y0 >> 6); ty <= std::min(TH - 1, y1 >> 6); ty++) for (int tx = std::max(0, x0 >> 6); tx <= std::min(TW - 1, x1 >> 6); tx++) S->tileDirty[ty * TW + tx] = 1;
}

// ---- 2) 덩어리 ----
std::vector<std::array<int, 4>> SandBodies::rects(SBody &B, int block) {
	const int gw = B.gw, gh = B.gh, bw = (gw + block - 1) / block, bh = (gh + block - 1) / block;
	std::vector<uint8_t> fill(bw * bh, 0), used(bw * bh, 0);
	for (int y = 0; y < bh; y++) for (int x = 0; x < bw; x++) {
		int c = 0, n = 0;
		for (int yy = y * block; yy < std::min(gh, (y + 1) * block); yy++) for (int xx = x * block; xx < std::min(gw, (x + 1) * block); xx++) { n++; if (B.m[yy * gw + xx] != EMPTY) c++; }
		fill[y * bw + x] = (block > 1 ? c == n : c * 2 >= n) && c > 0 ? 1 : 0;
	}
	std::vector<std::array<int, 4>> outv;
	for (int y = 0; y < bh; y++) for (int x = 0; x < bw; x++) {
		if (!fill[y * bw + x] || used[y * bw + x]) continue;
		int w = 1; while (x + w < bw && fill[y * bw + x + w] && !used[y * bw + x + w]) w++;
		int h = 1; for (; y + h < bh; h++) { bool ok = true; for (int k = 0; k < w; k++) if (!fill[(y + h) * bw + x + k] || used[(y + h) * bw + x + k]) { ok = false; break; } if (!ok) break; }
		for (int yy = 0; yy < h; yy++) for (int k = 0; k < w; k++) used[(y + yy) * bw + x + k] = 1;
		outv.push_back({ x * block, y * block, std::min(gw, (x + w) * block) - x * block, std::min(gh, (y + h) * block) - y * block });
	}
	return outv;
}
void SandBodies::fixtures(SBody &B) {
	PS()->body_clear_shapes(B.rid); for (RID s : B.shapes) PS()->free_rid(s); B.shapes.clear();
	// 질량·무게중심·마찰은 칸에서 직접 계산(원본 Box2D의 밀도×넓이와 같은 단위)
	double mass = 0, mx = 0, my = 0, fr = 0, rs = 0; int c = 0;
	for (int y = 0; y < B.gh; y++) for (int x = 0; x < B.gw; x++) {
		const int mm = B.m[y * B.gw + x]; if (mm == EMPTY) continue;
		const double d = (B.dens ? B.dens : RD[mm]) / (SC * SC); mass += d; mx += d * (x + 0.5 - B.ox); my += d * (y + 0.5 - B.oy); fr += FR[mm]; rs += RS[mm]; c++;
	}
	if (!c) return;
	B.mass = std::max(1e-4, mass); B.comx = mx / mass; B.comy = my / mass;
	if (B.circle) {
		RID s = PS()->circle_shape_create(); PS()->shape_set_data(s, (real_t)(B.cr * cellPx));
		PS()->body_add_shape(B.rid, s, Transform2D(0, Vector2((real_t)((B.ccx - B.ox) * cellPx), (real_t)((B.ccy - B.oy) * cellPx)))); B.shapes.push_back(s);
		B.comx = B.ccx - B.ox; B.comy = B.ccy - B.oy;
	} else {
		std::vector<std::array<int, 4>> rs4 = rects(B, 1); int bl = 1;
		while (rs4.size() > 48 && bl < 16) { auto r2 = rects(B, bl * 2); if (r2.empty()) break; bl *= 2; rs4 = r2; }
		for (auto &r : rs4) {
			const double ins = bl > 1 ? std::min({ 0.4, r[2] / 4.0, r[3] / 4.0 }) : 0;
			RID s = PS()->rectangle_shape_create(); PS()->shape_set_data(s, Vector2((real_t)((r[2] / 2.0 - ins) * cellPx), (real_t)((r[3] / 2.0 - ins) * cellPx)));
			PS()->body_add_shape(B.rid, s, Transform2D(0, Vector2((real_t)((r[0] + r[2] / 2.0 - B.ox) * cellPx), (real_t)((r[1] + r[3] / 2.0 - B.oy) * cellPx)))); B.shapes.push_back(s);
		}
	}
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_MASS, B.mass * B.mk);
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_CENTER_OF_MASS, Vector2((real_t)(B.comx * cellPx), (real_t)(B.comy * cellPx)));
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_INERTIA, 0.0);   // 모양으로 자동 계산
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_FRICTION, B.fric ? B.fric : fr / c);
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_BOUNCE, B.circle ? 0.1 : rs / c);
}
SBody *SandBodies::newBody(SBody *B, double x, double y, double angle) {
	B->id = nextId = (nextId % 65000) + 1; while (byId.count(B->id)) B->id = nextId = (nextId % 65000) + 1;
	B->rid = PS()->body_create();
	PS()->body_set_mode(B->rid, PhysicsServer2D::BODY_MODE_RIGID);
	PS()->body_set_space(B->rid, space);
	PS()->body_set_state(B->rid, PhysicsServer2D::BODY_STATE_TRANSFORM, Transform2D((real_t)angle, g(x, y)));
	PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_GRAVITY_SCALE, gravScale);
	PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_LINEAR_DAMP_MODE, PhysicsServer2D::BODY_DAMP_MODE_REPLACE);
	PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_ANGULAR_DAMP_MODE, PhysicsServer2D::BODY_DAMP_MODE_REPLACE);
	PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_LINEAR_DAMP, 0.0);
	PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_ANGULAR_DAMP, 0.05);
	PS()->body_set_state(B->rid, PhysicsServer2D::BODY_STATE_CAN_SLEEP, true);
	B->px = x; B->py = y; B->ang = angle; B->vx = B->vy = B->w = 0;
	B->st.clear(); B->stN = 0; B->still = 0; B->lost = 0; B->age = 0; B->n = 0;
	for (uint8_t v : B->m) if (v != EMPTY) B->n++;
	if (B->n0 < 0) B->n0 = B->n;
	fixtures(*B);
	bodies.push_back(B); byId[B->id] = B;
	return B;
}
void SandBodies::removeBody(SBody *B) {
	std::vector<SBody *> partners;
	for (size_t k = 0; k < joints.size();) { if (joints[k].A == B || joints[k].B == B) { partners.push_back(joints[k].A == B ? joints[k].B : joints[k].A); PS()->free_rid(joints[k].j); joints.erase(joints.begin() + k); } else k++; }
	for (SBody *P : partners) if (P != B) setJointMass(P);
	PS()->free_rid(B->rid); for (RID s : B->shapes) PS()->free_rid(s);
	byId.erase(B->id); bodies.erase(std::find(bodies.begin(), bodies.end(), B)); delete B;
}
void SandBodies::toDust(const std::vector<std::array<double, 3>> &list, double vx, double vy) {
	for (auto &q : list) {
		if ((int)S->particles.size() > 6000 * RES * RES) break;
		const int m = (int)q[2]; const int lm = S->M.looseOf[m] >= 0 && S->M.looseOf[m] != S->AIR ? S->M.looseOf[m] : (S->M.kindOf[m] == 3 ? -1 : m); if (lm < 0) continue;
		S->particles.push_back({ q[0], q[1], vx + (rand01() - 0.5) * 0.4, vy - rand01() * 0.3, lm, 0, -1 }); stats["dust"]++;
	}
}
void SandBodies::worldOf(const SBody &B, int gx, int gy, double &x, double &y) const {
	const double c = std::cos(B.ang), s = std::sin(B.ang), lx = gx + 0.5 - B.ox, ly = gy + 0.5 - B.oy;
	x = B.px + c * lx - s * ly; y = B.py + s * lx + c * ly;
}
void SandBodies::readState(SBody &B) {
	Transform2D xf = PS()->body_get_state(B.rid, PhysicsServer2D::BODY_STATE_TRANSFORM);
	Vector2 lv = PS()->body_get_state(B.rid, PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
	B.px = (xf.get_origin().x - origin.x) / cellPx; B.py = (xf.get_origin().y - origin.y) / cellPx; B.ang = xf.get_rotation();
	B.vx = lv.x / cellPx / SC; B.vy = lv.y / cellPx / SC;   // 원본 단위(물리 단위/초)
	B.w = (double)PS()->body_get_state(B.rid, PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
}
void SandBodies::wakeBody(SBody &B) { PS()->body_set_state(B.rid, PhysicsServer2D::BODY_STATE_SLEEPING, false); }
void SandBodies::applyForce(SBody &B, double fx, double fy, double wx, double wy) {
	const double k = SC * cellPx * B.mk;
	PS()->body_apply_force(B.rid, Vector2((real_t)(fx * k), (real_t)(fy * k)), Vector2((real_t)((wx - B.px) * cellPx), (real_t)((wy - B.py) * cellPx)));
}
void SandBodies::applyImpulse(SBody &B, double jx, double jy, double wx, double wy) {
	const double k = SC * cellPx * B.mk;
	PS()->body_apply_impulse(B.rid, Vector2((real_t)(jx * k), (real_t)(jy * k)), Vector2((real_t)((wx - B.px) * cellPx), (real_t)((wy - B.py) * cellPx)));
	wakeBody(B);
}
void SandBodies::setVel(SBody &B, double vx, double vy) { B.vx = vx; B.vy = vy; PS()->body_set_state(B.rid, PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY, Vector2((real_t)(vx * SC * cellPx), (real_t)(vy * SC * cellPx))); }
void SandBodies::setAngVel(SBody &B, double w) { B.w = w; PS()->body_set_state(B.rid, PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY, w); }
void SandBodies::velAt(const SBody &B, double wx, double wy, double &vx, double &vy) const {
	const double c = std::cos(B.ang), s = std::sin(B.ang), cx = B.px + c * B.comx - s * B.comy, cy = B.py + s * B.comx + c * B.comy;
	const double rx = (wx - cx) / SC, ry = (wy - cy) / SC;
	vx = B.vx - B.w * ry; vy = B.vy + B.w * rx;
}

SBody *SandBodies::fromCells(const std::vector<int> &cells, const std::string &kind) {
	int x0 = W, y0 = H, x1 = 0, y1 = 0;
	for (int j : cells) { const int x = j % W, y = j / W; x0 = std::min(x0, x); y0 = std::min(y0, y); x1 = std::max(x1, x); y1 = std::max(y1, y); }
	if ((int)cells.size() < 6 * RES || bodies.size() >= 90) {
		std::vector<std::array<double, 3>> l; for (int j : cells) l.push_back({ j % W + 0.5, j / W + 0.5, (double)S->mat[j] });
		toDust(l, 0, 0); for (int j : cells) { S->mat[j] = (uint8_t)S->AIR; S->burn[j] = 0; }
		markDirty(x0, y0, x1, y1); S->markRect(x0 - 1, y0 - 1, x1 + 1, y1 + 1); return nullptr;
	}
	SBody *B = new SBody(); B->kind = kind;
	B->gw = x1 - x0 + 1; B->gh = y1 - y0 + 1; B->m.assign(B->gw * B->gh, EMPTY); B->bu.assign(B->gw * B->gh, 0); B->sh.assign(B->gw * B->gh, 0);
	double sx = 0, sy = 0;
	for (int j : cells) { const int x = j % W - x0, y = j / W - y0, gg = y * B->gw + x; B->m[gg] = S->mat[j]; B->bu[gg] = S->burn[j]; B->sh[gg] = S->shade[j]; sx += x + 0.5; sy += y + 0.5; S->mat[j] = (uint8_t)S->AIR; S->burn[j] = 0; }
	B->ox = sx / cells.size(); B->oy = sy / cells.size();
	markDirty(x0, y0, x1, y1); S->markRect(x0 - 1, y0 - 1, x1 + 1, y1 + 1);
	newBody(B, x0 + B->ox, y0 + B->oy, 0);
	stats["made"]++;
	return B;
}
static const SBoom *boomFor(const std::string &id) {
	static SBoom oil, fgas, gp; static bool init = false;
	if (!init) {
		oil.r = 9; oil.p = 6; oil.hp = 30; oil.name = "기름통 폭발"; oil.spill = "oil"; oil.burn = true; oil.amount = 0.3;
		fgas.r = 12; fgas.p = 6; fgas.hp = 20; fgas.name = "가스통 폭발";
		gp.r = 14; gp.p = 8; gp.hp = 40; gp.name = "폭탄 상자 폭발"; gp.spill = "fire"; gp.amount = 0.15;
		init = true;
	}
	if (id == "oil") return &oil; if (id == "fgas") return &fgas; if (id == "gunpowder") return &gp; return nullptr;
}
SBody *SandBodies::addBarrel(int cx, int cy, int content, int r) {
	if (r < 0) r = 4 * RES;
	SBody *B = new SBody(); B->kind = "barrel"; B->gw = B->gh = 2 * r + 1;
	B->m.assign(B->gw * B->gh, EMPTY); B->bu.assign(B->m.size(), 0); B->sh.assign(B->m.size(), 0); B->inner.assign(B->m.size(), 0);
	const int steel = MID("steel");
	for (int y = 0; y < B->gh; y++) for (int x = 0; x < B->gw; x++) { const double d = std::hypot(x + 0.5 - B->gw / 2.0, y + 0.5 - B->gh / 2.0); if (d > r + 0.2) continue; const int gg = y * B->gw + x; B->m[gg] = (uint8_t)steel; B->sh[gg] = (uint8_t)(rand01() * 255); if (d < r - 1.1) B->inner[gg] = 1; }
	B->ox = B->gw / 2.0; B->oy = B->gh / 2.0; B->content = content; B->circle = true; B->ccx = B->gw / 2.0; B->ccy = B->gh / 2.0; B->cr = r + 0.3;
	B->dens = S->M.kindOf[content] == 0 ? 0.5 : 1.3; B->fric = 0.5;
	if (const SBoom *bd = boomFor(S->M.ids[content])) { B->hasBoom = true; B->boom = *bd; B->boom.fuse = -1; }
	return newBody(B, cx, cy, 0);
}
SBody *SandBodies::addCrate(int cx, int cy, int s) {
	if (s < 0) s = 6 * RES;
	SBody *B = new SBody(); B->kind = "crate"; B->gw = B->gh = s;
	B->m.assign(s * s, (uint8_t)MID("wood")); B->bu.assign(s * s, 0); B->sh.assign(s * s, 0); B->inner.assign(s * s, 0);
	for (auto &v : B->sh) v = (uint8_t)(rand01() * 255);
	for (int y = 1; y < s - 1; y++) for (int x = 1; x < s - 1; x++) if ((x + y) % 3 == 0 || (x - y + 99) % 3 == 0) B->inner[y * s + x] = 1;
	B->ox = B->oy = s / 2.0; B->content = MID("gunpowder"); B->dens = 0.9;
	B->hasBoom = true; B->boom = *boomFor("gunpowder"); B->boom.fuse = -1;
	return newBody(B, cx, cy, 0);
}
SBody *SandBodies::addBoulder(int cx, int cy, int r, int m0) {
	if (r < 0) r = 4 * RES; if (m0 < 0) m0 = MID("rock");
	SBody *B = new SBody(); B->kind = "boulder"; B->gw = B->gh = 2 * r + 1;
	B->m.assign(B->gw * B->gh, EMPTY); B->bu.assign(B->m.size(), 0); B->sh.assign(B->m.size(), 0);
	for (int y = 0; y < B->gh; y++) for (int x = 0; x < B->gw; x++) { if (std::hypot(x + 0.5 - B->gw / 2.0, y + 0.5 - B->gh / 2.0) > r + 0.2) continue; B->m[y * B->gw + x] = (uint8_t)m0; B->sh[y * B->gw + x] = (uint8_t)(rand01() * 255); }
	B->ox = B->oy = B->gw / 2.0; B->circle = true; B->ccx = B->ccy = B->gw / 2.0; B->cr = r + 0.3; B->dens = RD[m0]; B->fric = 0.9;
	return newBody(B, cx, cy, 0);
}

// ---- 3) 찍기·지우기 ----
void SandBodies::stamp(SBody &B, bool permanent) {
	auto &K = S->M.kindOf; uint8_t *mat = S->mat; uint16_t *burn = S->burn;
	const double c = std::cos(B.ang), s = std::sin(B.ang), px = B.px, py = B.py;
	double ax0 = 1e9, ay0 = 1e9, ax1 = -1e9, ay1 = -1e9;
	const int cs[4][2] = { { 0, 0 }, { B.gw, 0 }, { 0, B.gh }, { B.gw, B.gh } };
	for (auto &q : cs) { const double lx = q[0] - B.ox, ly = q[1] - B.oy, wx = px + c * lx - s * ly, wy = py + s * lx + c * ly; ax0 = std::min(ax0, wx); ax1 = std::max(ax1, wx); ay0 = std::min(ay0, wy); ay1 = std::max(ay1, wy); }
	const int X0 = std::max(0, (int)std::floor(ax0)), Y0 = std::max(0, (int)std::floor(ay0)), X1 = std::min(W - 1, (int)std::ceil(ax1)), Y1 = std::min(H - 1, (int)std::ceil(ay1));
	B.aabb[0] = X0; B.aabb[1] = Y0; B.aabb[2] = X1; B.aabb[3] = Y1;
	int n = 0, skip = 0;
	for (int y = Y0; y <= Y1; y++) for (int x = X0; x <= X1; x++) {
		const double dx = x + 0.5 - px, dy = y + 0.5 - py; const int gx = (int)std::floor(c * dx + s * dy + B.ox), gy = (int)std::floor(-s * dx + c * dy + B.oy);
		if (gx < 0 || gy < 0 || gx >= B.gw || gy >= B.gh) continue;
		const int gg = gy * B.gw + gx; if (B.m[gg] == EMPTY) continue;
		const int i = y * W + x; if (owner[i]) continue; if (K[mat[i]] == 3) { skip++; continue; }
		if ((size_t)(n * 2 + 2) > tmp.size()) tmp.resize(tmp.size() * 2);
		tmp[n * 2] = i; tmp[n * 2 + 1] = gg; n++; owner[i] = (uint16_t)B.id;
	}
	size_t vi = 0;
	const double bvx = B.vx * SC / 60, bvy = B.vy * SC / 60, spd = std::hypot(bvx, bvy), splashP = spd > 0.6 ? std::min(0.85, (spd - 0.6) * 0.6) : 0;
	auto put = [&](int i, int gg) { mat[i] = B.m[gg]; burn[i] = B.bu[gg]; S->life[i] = 0; S->elec[i] = 0; S->shade[i] = B.sh[gg]; if (permanent) owner[i] = 0; };
	for (int k = 0; k < n; k++) {
		const int i = tmp[k * 2], m0 = mat[i], kk = K[m0];
		if (kk == 2 && splashP && rand01() < splashP && (int)S->particles.size() < 6000 * RES * RES) {
			int j = i - W; for (int d = 0; d < 40 && j >= 0; d++, j -= W) { if (owner[j]) continue; const int k2 = K[mat[j]]; if (k2 == 3) { j = -1; break; } if (k2 == 0 || k2 == 4) break; }
			if (j >= 0 && (K[mat[j]] == 0 || K[mat[j]] == 4)) {
				const double a = (rand01() - 0.5) * 2.4, sp = std::min(4.0, spd) * (0.6 + rand01() * 0.8);
				S->particles.push_back({ j % W + 0.5, j / W + 0.5, std::sin(a) * sp * 0.8 + bvx * 0.3, -std::abs(std::cos(a)) * sp, m0, burn[i], S->conc[i] }); stats["splash"]++;
				put(i, tmp[k * 2 + 1]); continue;
			}
		}
		if (kk == 1) {
			const int y = i / W, x = i % W; bool placed = false;
			for (int d = 1; d <= 60 && !placed; d++) for (int sd = -1; sd <= 1 && !placed; sd += 2) {
				const int xx = x + sd * d; if (xx < 0 || xx >= W) continue;
				const int jj0 = y * W + xx; if (owner[jj0]) continue; if (K[mat[jj0]] == 3) continue;
				for (int yy = y, jj = jj0, h = 0; yy >= 0 && h < 40; yy--, jj -= W, h++) {
					if (owner[jj]) break; const int k2 = K[mat[jj]]; if (k2 == 3) break;
					if (k2 == 0 || k2 == 4) { mat[jj] = (uint8_t)m0; burn[jj] = burn[i]; S->wake(xx, yy); placed = true; break; }
				}
			}
			if (placed) { put(i, tmp[k * 2 + 1]); continue; }
		}
		if (kk == 1 || kk == 2) {
			int j = i - W; bool placed = false;
			while (vi < B.prev.size()) { const int v = B.prev[vi++]; if (!owner[v] && mat[v] == S->AIR) { mat[v] = (uint8_t)m0; S->conc[v] = S->conc[i]; burn[v] = burn[i]; S->wake(v % W, v / W); placed = true; break; } }
			if (!placed) for (int d = 0; d < 40 && j >= 0 && !placed; d++, j -= W) { if (owner[j]) continue; const int k2 = K[mat[j]]; if (k2 == 3) break; if (k2 == 0 || k2 == 4) { mat[j] = (uint8_t)m0; S->conc[j] = S->conc[i]; burn[j] = burn[i]; S->wake(j % W, j / W); placed = true; break; } }
			if (!placed) { const int y = i / W, x = i % W; for (int d = 1; d < 10 && !placed; d++) for (int xx : { x - d, x + d }) { if (xx < 0 || xx >= W) continue; const int jj = y * W + xx; if (!owner[jj] && (K[mat[jj]] == 0 || K[mat[jj]] == 4)) { mat[jj] = (uint8_t)m0; S->wake(xx, y); placed = true; break; } } }
		}
		put(i, tmp[k * 2 + 1]);
	}
	B.skip = skip;
	B.st.assign(tmp.begin(), tmp.begin() + n * 2); B.stN = n;
	S->markRect(X0 - 2, Y0 - 2, X1 + 2, Y1 + 2);
	// 찍은 칸은 고정 물질로 바뀌므로 지형 타일 모양을 다시 만들지 않게(덩어리는 owner로 구분됨) tileDirty는 건드리지 않는다
}
int SandBodies::unstamp(SBody &B) {
	uint8_t *mat = S->mat; const int n = B.stN; int lost = 0;
	if (lostG.size() < B.m.size()) lostG.assign(B.m.size() * 2, 0);
	for (int k = 0; k < n; k++) { const int i = B.st[k * 2], gg = B.st[k * 2 + 1]; if (mat[i] != B.m[gg]) { if (!lostG[gg]) { lostG[gg] = 1; lost++; } } }
	B.rows.clear();
	for (int k = 0; k < n; k++) {
		const int i = B.st[k * 2], gg = B.st[k * 2 + 1];
		if (mat[i] == B.m[gg]) { B.bu[gg] = S->burn[i]; mat[i] = (uint8_t)S->AIR; S->burn[i] = 0; }
		owner[i] = 0;
		const int y = i / W, x = i % W; auto it = B.rows.find(y); if (it == B.rows.end()) B.rows[y] = { x, x, 1 }; else { auto &r = it->second; if (x < r[0]) r[0] = x; if (x > r[1]) r[1] = x; r[2]++; }
	}
	B.prev.resize(n); for (int k = 0; k < n; k++) B.prev[k] = B.st[k * 2];
	if (lost) { for (int k = 0; k < n; k++) { const int gg = B.st[k * 2 + 1]; if (lostG[gg]) { B.m[gg] = EMPTY; lostG[gg] = 0; } } B.lost += lost; B.n -= lost; }
	B.stN = 0;
	return lost;
}

// ---- 4) 잃은 칸 → 모양 다시 계산·쪼개기 ----
void SandBodies::reshape(SBody *B) {
	B->lost = 0;
	if (B->hasBoom) { if (B->boom.fuse < 0) B->boom.fuse = 2; return; }
	if (B->content) {
		std::vector<std::array<double, 2>> list;
		for (size_t gg = 0; gg < B->m.size(); gg++) if (B->inner[gg] && B->m[gg] != EMPTY) { double x, y; worldOf(*B, (int)gg % B->gw, (int)gg / B->gw, x, y); list.push_back({ x, y }); B->m[gg] = EMPTY; B->n--; }
		for (auto &q : list) { const int ix = (int)q[0], iy = (int)q[1]; if (ix >= 0 && iy >= 0 && ix < W && iy < H && (S->M.kindOf[S->mat[iy * W + ix]] == 0 || S->M.kindOf[S->mat[iy * W + ix]] == 4)) S->setCell(ix, iy, B->content); else if (S->M.kindOf[B->content] != 0) S->particles.push_back({ q[0], q[1], B->vx * SC / 60, B->vy * SC / 60 - 0.4, B->content, 0, -1 }); }
		B->content = 0; B->circle = false; B->inner.clear(); stats["ruptured"]++;
	}
	std::vector<int> seen(B->m.size(), -1); std::vector<std::vector<int>> comps;
	for (int gg = 0; gg < (int)B->m.size(); gg++) {
		if (B->m[gg] == EMPTY || seen[gg] >= 0) continue;
		const int id = (int)comps.size(); std::vector<int> list{ gg }; seen[gg] = id;
		for (size_t q = 0; q < list.size(); q++) {
			const int h = list[q], x = h % B->gw, y = h / B->gw; const int nb[4][2] = { { x - 1, y }, { x + 1, y }, { x, y - 1 }, { x, y + 1 } };
			for (auto &p : nb) { if (p[0] < 0 || p[1] < 0 || p[0] >= B->gw || p[1] >= B->gh) continue; const int k = p[1] * B->gw + p[0]; if (B->m[k] != EMPTY && seen[k] < 0) { seen[k] = id; list.push_back(k); } }
		}
		comps.push_back(list);
	}
	if (comps.empty()) { removeBody(B); return; }
	int total = 0; for (auto &c : comps) total += (int)c.size();
	const double n0 = B->n0;
	std::sort(comps.begin(), comps.end(), [](const std::vector<int> &a, const std::vector<int> &b) { return a.size() > b.size(); });
	std::vector<std::vector<int>> big, small; for (auto &c : comps) ((int)c.size() >= 6 * RES ? big : small).push_back(c);
	for (auto &c : small) { std::vector<std::array<double, 3>> l; for (int gg : c) { double x, y; worldOf(*B, gg % B->gw, gg / B->gw, x, y); l.push_back({ x, y, (double)B->m[gg] }); } toDust(l, B->vx * SC / 60, B->vy * SC / 60); for (int gg : c) B->m[gg] = EMPTY; }
	if (big.empty()) { removeBody(B); return; }
	if (big.size() == 1) { B->n = (int)big[0].size(); if (!small.empty()) B->circle = false; fixtures(*B); shatterCheck(B); return; }
	std::vector<SBody *> made;
	for (size_t ci = 1; ci < big.size(); ci++) {
		auto &c = big[ci]; int gx0 = B->gw, gy0 = B->gh, gx1 = 0, gy1 = 0;
		for (int gg : c) { const int x = gg % B->gw, y = gg / B->gw; gx0 = std::min(gx0, x); gy0 = std::min(gy0, y); gx1 = std::max(gx1, x); gy1 = std::max(gy1, y); }
		SBody *NB = new SBody(); NB->gw = gx1 - gx0 + 1; NB->gh = gy1 - gy0 + 1; NB->m.assign(NB->gw * NB->gh, EMPTY); NB->bu.assign(NB->m.size(), 0); NB->sh.assign(NB->m.size(), 0);
		for (int gg : c) { const int x = gg % B->gw - gx0, y = gg / B->gw - gy0, k = y * NB->gw + x; NB->m[k] = B->m[gg]; NB->bu[k] = B->bu[gg]; NB->sh[k] = B->sh[gg]; B->m[gg] = EMPTY;
			for (auto &J : joints) { if (J.A == B && J.gA == gg) { J.A = NB; J.gA = k; PS()->free_rid(J.j); J.j = RID(); } if (J.B == B && J.gB == gg) { J.B = NB; J.gB = k; PS()->free_rid(J.j); J.j = RID(); } } }
		NB->ox = B->ox - gx0; NB->oy = B->oy - gy0; NB->kind = B->kind; NB->n0 = n0 * c.size() / total;
		newBody(NB, B->px, B->py, B->ang);
		double vx, vy; const double cc = std::cos(NB->ang), ss = std::sin(NB->ang); velAt(*B, NB->px + cc * NB->comx - ss * NB->comy, NB->py + ss * NB->comx + cc * NB->comy, vx, vy);
		setVel(*NB, vx, vy); setAngVel(*NB, B->w);
		made.push_back(NB); stats["split"]++;
	}
	B->n = (int)big[0].size(); B->n0 = n0 * B->n / total; B->circle = false; fixtures(*B);
	for (auto &J : joints) if (!J.j.is_valid()) makeJoint(J);
	setJointMass(B); for (SBody *NB : made) setJointMass(NB);
	for (SBody *NB : made) shatterCheck(NB);
	shatterCheck(B);
}
void SandBodies::shatterCheck(SBody *B) {
	if (!byId.count(B->id) || B->kind == "barrel" || B->n >= B->n0 * 0.3 || B->n > 400 * RES * RES) return;
	// 가루가 남지 않는 물질(나무처럼 부서지면 공기)로 된 덩어리는 가루로 바꾸면 통째로 '뿅' 사라진다.
	// 그런 덩어리는 멈춰 있으면 그 자리에 굳혀(타는 칸은 계속 타며 줄어듦) 남기고, 움직이는 중이면 그대로 둔다
	{
		int none = 0, tot = 0;
		for (uint8_t m : B->m) { if (m == EMPTY) continue; tot++; if (S->M.kindOf[m] == 3 && (S->M.looseOf[m] < 0 || S->M.looseOf[m] == S->AIR)) none++; }
		if (tot && none * 2 > tot) {
			if (B->still > 20 && restsOnTerrain(*B)) freezeBody(B);
			return;
		}
	}
	std::vector<std::array<double, 3>> l;
	for (size_t gg = 0; gg < B->m.size(); gg++) if (B->m[gg] != EMPTY) { double x, y; worldOf(*B, (int)gg % B->gw, (int)gg / B->gw, x, y); l.push_back({ x, y, (double)B->m[gg] }); }
	toDust(l, B->vx * SC / 60, B->vy * SC / 60); removeBody(B); stats["shattered"]++;
}

// ---- 5) 힘: 물·모래 속 뜨는 힘과 끌림, 옆 수압 ----
void SandBodies::fluidForces(SBody &B) {
	if (B.rows.empty()) return;
	auto &K = S->M.kindOf; const uint8_t *mat = S->mat;
	auto fluidAt = [&](int x, int y) -> int { if (x < 0 || y < 0 || x >= W || y >= H) return -1; const int i = y * W + x; if (owner[i]) return -1; const int m = mat[i]; return FD[m] > 0 ? m : -1; };
	const double area = 1 / (SC * SC); double sub = 0, tot = 0, pow = 0, powLift = 0, powDrag = 0, liqLift = 0;
	const double PSUP = 40, PDRAG = 4;
	for (auto &kv : B.rows) {
		const int y = kv.first; const auto &r = kv.second; tot += r[2];
		const int fl = fluidAt(r[0] - 1, y), fr = fluidAt(r[1] + 1, y), fu = fluidAt((r[0] + r[1]) / 2, y - 1);
		int f = fl; if (fr >= 0 && (f < 0 || FD[fr] > FD[f])) f = fr; if (f < 0 && fu >= 0 && fl >= 0) f = fu;
		if (f < 0) continue;
		sub += r[2];
		const double ptx = (r[0] + r[1] + 1) / 2.0, pty = y + 0.5, A = r[2] * area;
		if (K[f] == 1) { pow += r[2]; powLift += FD[f] * GRAV * A * 3; powDrag += DRAG[f] * A; continue; }
		applyForce(B, 0, -FD[f] * GRAV * A, ptx, pty); wakeBody(B);
		liqLift += FD[f] * GRAV * A;
		double vx, vy; velAt(B, ptx, pty, vx, vy);
		applyForce(B, -vx * DRAG[f] * A, -vy * DRAG[f] * A, ptx, pty);
	}
	if (sub > 0 && tot > 0) { const double fr = sub / tot, ky = 1 / (1 + 0.12 * fr), kx = 1 / (1 + 0.03 * fr); setVel(B, B.vx * kx, B.vy * ky); setAngVel(B, B.w / (1 + 0.03 * fr)); }
	const double c = std::cos(B.ang), s = std::sin(B.ang), wcx = B.px + c * B.comx - s * B.comy, wcy = B.py + s * B.comx + c * B.comy;
	if (sub > 0 && tot > 0 && liqLift > 0) {
		const double el = (double)std::max(B.gw, B.gh) / std::max(1, std::min(B.gw, B.gh));
		if (el > 1.6) {
			// 원본: 돌림힘 = -sin(2θ)·I·6·k. Godot에서는 각가속도로 직접 준다(관성 단위가 달라도 같은 효과)
			const double th = B.ang + (B.gh > B.gw ? M_PI / 2 : 0), k = std::min(1.0, (el - 1.6) / 2) * (sub / tot);
			const double alpha = -std::sin(2 * th) * 6 * k - (std::abs(std::cos(th)) < 0.05 ? (rand01() - 0.5) : 0);
			setAngVel(B, B.w + alpha / 60.0);
		}
	}
	auto depth = [&](int x, int y) { if (x < 0 || x >= W) return 0; int h = 0; for (int yy = y; yy >= 0 && h < 160 * RES; yy--) { const int i = yy * W + x; if (owner[i]) continue; if (K[mat[i]] != 2) break; h++; } return h; };
	for (auto &kv : B.rows) {
		const int y = kv.first; const auto &r = kv.second;
		const int lf = fluidAt(r[0] - 1, y), rf = fluidAt(r[1] + 1, y);
		const int dL = lf >= 0 && K[lf] == 2 ? depth(r[0] - 1, y) : 0, dR = rf >= 0 && K[rf] == 2 ? depth(r[1] + 1, y) : 0;
		if (dL == dR) continue;
		const double rho = std::max(dL ? (double)FD[lf] : 0.0, dR ? (double)FD[rf] : 0.0), F = (dL - dR) * rho * GRAV * area;
		applyForce(B, F, 0, wcx, wcy);
	}
	int cont = 0; double cFD = 0, cDR = 0;
	for (int j0 : B.prev) { const int j = j0 + W; if (j < S->S && !owner[j] && K[mat[j]] == 1 && FD[mat[j]] > 0) { cont++; cFD += FD[mat[j]]; cDR += DRAG[mat[j]]; } }
	if (cont > 0) { pow += cont; powLift += cFD * GRAV * area * PSUP; powDrag += cDR * area * PDRAG; }
	if (pow > 0) {
		const double wgt = B.mass * GRAV, rest = std::max(0.0, wgt - liqLift);
		const double lift = B.vy > 0 ? std::min(powLift, rest + B.mass * B.vy * 60) : std::min(powLift, rest);
		if (lift > 0) applyForce(B, 0, -lift, wcx, wcy);
		const double kd = 1 / (1 + powDrag / 60 / B.mass); setVel(B, B.vx * kd, B.vy * kd);
		setAngVel(B, B.w * std::max(0.0, 1 - pow / tot * 0.5));
	}
	B.sub = tot ? sub / tot : 0; B.buried = tot ? pow / tot : 0;
	PS()->body_set_param(B.rid, PhysicsServer2D::BODY_PARAM_ANGULAR_DAMP, 0.05 + B.sub * 3);
}

void SandBodies::hit(int x, int y, double vx, double vy, double dmg) {
	if (x < 0 || y < 0 || x >= W || y >= H) return;
	SBody *B = bodyAtGeom(x, y); if (!B) return;   // 틱 사이(덩어리가 지워진 때)에 GDScript에서 불러도 맞게 모양으로 찾음
	double L = std::hypot(vx, vy); if (!L) L = 1; const double J = 0.03 * std::max(2.0, dmg);
	applyImpulse(*B, vx / L * J, vy / L * J, x + 0.5, y + 0.5);
	if (B->hasBoom && B->boom.fuse < 0) { B->boom.hp -= dmg; if (B->boom.hp <= 0) B->boom.fuse = 2; }
}
void SandBodies::press(double x, double y, double kg) { SBody *B = bodyAtGeom((int)x, (int)y); if (!B) return; applyForce(*B, 0, kg * GRAV, x + 0.5, y + 0.5); wakeBody(*B); }
SBody *SandBodies::bodyAtGeom(int x, int y, int *matOut) {
	if (SBody *B = bodyAt(x, y)) { if (matOut) *matOut = S->mat[y * W + x]; return B; }
	for (SBody *B : bodies) {
		const double c = std::cos(B->ang), s = std::sin(B->ang), dx = x + 0.5 - B->px, dy = y + 0.5 - B->py;
		const int gx = (int)std::floor(c * dx + s * dy + B->ox), gy = (int)std::floor(-s * dx + c * dy + B->oy);
		if (gx < 0 || gy < 0 || gx >= B->gw || gy >= B->gh) continue;
		const uint8_t m = B->m[gy * B->gw + gx]; if (m == EMPTY) continue;
		if (matOut) *matOut = m; return B;
	}
	return nullptr;
}
SBody *SandBodies::bodyAt(int x, int y) { if (x < 0 || y < 0 || x >= W || y >= H) return nullptr; const int id = owner[y * W + x]; if (!id) return nullptr; auto it = byId.find(id); return it == byId.end() ? nullptr : it->second; }
void SandBodies::onExplode(int cx, int cy, int r, double p) {
	const double reach = r * 3.0;
	for (SBody *B : bodies) {
		const double c = std::cos(B->ang), s = std::sin(B->ang), wx = B->px + c * B->comx - s * B->comy, wy = B->py + s * B->comx + c * B->comy;
		const double dx = wx - cx, dy = wy - cy, d = std::hypot(dx, dy), rad = std::sqrt((double)B->n) / 2;
		if (d - rad > reach) continue;
		const double k = std::max(0.0, 1 - std::max(0.0, d - rad) / reach), dv = (p * r / RES) * 0.3 * k, m = B->mass;
		const double L = d ? d : 1, J = dv * m / (1 + m * 0.3);
		applyImpulse(*B, dx / L * J, dy / L * J - J * 0.3, wx - dx / L * rad * 0.5, wy - dy / L * rad * 0.5);
		if (B->hasBoom && B->boom.fuse < 0 && d - rad < r * 1.6) B->boom.fuse = 5 + (int)(rand01() * 8);
	}
}

// ---- 5-1) 터지는 통·폭탄 상자 ----
bool SandBodies::fireTouch(SBody &B) {
	if (B.prev.empty()) return false;
	for (size_t gg = 0; gg < B.bu.size(); gg += 2) if (B.bu[gg] > 0 && B.m[gg] != EMPTY) return true;
	for (size_t k = 0; k < B.prev.size(); k += 3) {
		const int i = B.prev[k]; const int ds[4] = { -1, 1, -W, W };
		for (int d : ds) { const int j = i + d; if (j < 0 || j >= S->S || owner[j]) continue; const int m = S->mat[j]; if (m == S->FIRE || S->M.hotOf[m] || S->burn[j] > 0) return true; }
	}
	return false;
}
void SandBodies::detonate(SBody *B) {
	const double c = std::cos(B->ang), s = std::sin(B->ang), x = B->px + c * B->comx - s * B->comy, y = B->py + s * B->comx + c * B->comy;
	SBoom b = B->boom; const double bvx = B->vx, bvy = B->vy;
	if (!b.spill.empty()) {
		const int m = MID(b.spill.c_str()), n = (int)std::round(B->n * b.amount);
		for (int k = 0; k < n && (int)S->particles.size() < 6000 * RES * RES; k++) { const double a = rand01() * M_PI * 2, sp = (0.6 + rand01() * 1.8) * RES; S->particles.push_back({ x + std::cos(a) * 2, y + std::sin(a) * 2, std::cos(a) * sp + bvx * SC / 60, std::sin(a) * sp - 0.8 * RES, m, b.burn ? 40 + (int)(rand01() * 60) : 0, -1 }); }
	}
	removeBody(B);
	S->explode((int)x, (int)y, (int)(b.r * RES), b.p, b.name, true, true);
	stats["booms"]++;
}
void SandBodies::updateBooms() {
	std::vector<SBody *> list = bodies;
	for (SBody *B : list) {
		if (!byId.count(B->id) || !B->hasBoom) continue;
		auto &b = B->boom;
		if (b.fuse < 0 && (tick + B->id) % 4 == 0 && fireTouch(*B)) b.fuse = 45;
		if (b.fuse > 0 && --b.fuse == 0) detonate(B);
	}
}

// ---- 5-2) 이음(흔들다리) ----
void SandBodies::makeJoint(SJoint &J) {
	double wx, wy; worldOf(*J.B, J.gB % J.B->gw, J.gB / J.B->gw, wx, wy);
	J.j = PS()->joint_create();
	PS()->joint_make_pin(J.j, g(wx, wy), J.A ? J.A->rid : ground, J.B->rid);
	PS()->joint_disable_collisions_between_bodies(J.j, true);
	PS()->joint_set_param(J.j, PhysicsServer2D::JOINT_PARAM_BIAS, 0.3);   // Godot 핀은 Box2D보다 무르다: 사슬이 늘어나지 않게 단단히
	{ const Vector2 P = g(wx, wy);
	  J.lb = ((Transform2D)PS()->body_get_state(J.B->rid, PhysicsServer2D::BODY_STATE_TRANSFORM)).affine_inverse().xform(P);
	  J.la = J.A ? ((Transform2D)PS()->body_get_state(J.A->rid, PhysicsServer2D::BODY_STATE_TRANSFORM)).affine_inverse().xform(P) : P; }
	if (!J.A) { J.ax = wx; J.ay = wy; J.d0 = 0; }
	else { double ax, ay; worldOf(*J.A, J.gA % J.A->gw, J.gA / J.A->gw, ax, ay); J.d0 = std::hypot(ax - wx, ay - wy); }
}
std::vector<SBody *> SandBodies::addBridge(int x0, int x1, int y, double bd) {
	const int len = x1 - x0 + 1, n = std::max(2, (int)std::round(len / (6.0 * RES))), h = std::max(2, (int)std::round(1.5 * RES));
	std::vector<SBody *> planks; const int wood = MID("wood");
	for (int k = 0; k < n; k++) {
		const int a = x0 + (int)std::round((double)k * len / n), b = x0 + (int)std::round((double)(k + 1) * len / n) - 1;
		SBody *B = new SBody(); B->kind = "plank"; B->gw = b - a + 1; B->gh = h; B->m.assign(B->gw * h, (uint8_t)wood); B->bu.assign(B->m.size(), 0); B->sh.assign(B->m.size(), 0);
		for (auto &v : B->sh) v = (uint8_t)(rand01() * 255);
		B->ox = B->gw / 2.0; B->oy = h / 2.0;
		newBody(B, a + B->gw / 2.0, y + h / 2.0, 0); planks.push_back(B);
		// 흔들거림을 줄이는 감쇠(Godot 핀 사슬이 덜 떨게)
		PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_ANGULAR_DAMP, 3.0); PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_LINEAR_DAMP, 0.9);
	}
	if (bd < 0) bd = 2.5 * RES;
	auto J = [&](SBody *A, int gA, SBody *B, int gB, int wall) { SJoint j; j.A = A; j.gA = gA; j.B = B; j.gB = gB; j.wall = wall; j.bd = bd; makeJoint(j); joints.push_back(j); };
	J(nullptr, 0, planks[0], 0, y * W + x0 - 1);
	for (int k = 0; k + 1 < n; k++) J(planks[k], planks[k]->gw - 1, planks[k + 1], 0, -1);
	SBody *L = planks[n - 1]; J(nullptr, 0, L, L->gw - 1, y * W + x1 + 1);
	for (SBody *P : planks) setJointMass(P);
	return planks;
}
// Godot 핀 사슬은 무거운 짐을 올리면 고무줄처럼 늘어난다. 물리 한 걸음 뒤에 핀 두 점을 위치로 다시 맞춰 준다(위치 보정, 여러 번 반복).
void SandBodies::solveJoints() {
	if (joints.empty()) return;
	std::unordered_map<SBody *, Transform2D> xf;
	auto T = [&](SBody *B) -> Transform2D & { auto it = xf.find(B); if (it == xf.end()) it = xf.emplace(B, (Transform2D)PS()->body_get_state(B->rid, PhysicsServer2D::BODY_STATE_TRANSFORM)).first; return it->second; };
	for (int it = 0; it < 20; it++) {
		for (SJoint &J : joints) {
			Transform2D &TB = T(J.B); const Vector2 pb = TB.xform(J.lb);
			const Vector2 pa = J.A ? T(J.A).xform(J.la) : J.la;
			const Vector2 d = pb - pa; if (d.length_squared() < 0.04f) continue;
			const double wA = J.A ? 1.0 / std::max(0.01, J.A->mass * J.A->mk) : 0, wB = 1.0 / std::max(0.01, J.B->mass * J.B->mk), k = 1.0 / (wA + wB);
			TB.set_origin(TB.get_origin() - d * (real_t)(wB * k));
			if (J.A) { Transform2D &TA = T(J.A); TA.set_origin(TA.get_origin() + d * (real_t)(wA * k)); }
		}
	}
	for (auto &kv : xf) {
		const Vector2 o0 = ((Transform2D)PS()->body_get_state(kv.first->rid, PhysicsServer2D::BODY_STATE_TRANSFORM)).get_origin();
		const Vector2 dv = (kv.second.get_origin() - o0) * (real_t)60.0;   // 위치를 옮긴 만큼 속도도 고쳐야 다음 걸음에 다시 늘어나지 않는다
		PS()->body_set_state(kv.first->rid, PhysicsServer2D::BODY_STATE_TRANSFORM, kv.second);
		const Vector2 lv = PS()->body_get_state(kv.first->rid, PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
		PS()->body_set_state(kv.first->rid, PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY, lv + dv);
	}
}
// Godot 반복 풀이는 가벼운 판자 사슬 위에 무거운 바위가 오면 판자가 밀려나 뚫린다. 이음이 붙어 있는 동안만 판자를 6배 무겁게 계산한다.
void SandBodies::setJointMass(SBody *B) {
	if (!B || !byId.count(B->id)) return;
	const double k = (B->kind == "plank" && jointed(B)) ? 6.0 : 1.0;
	if (k == B->mk) return;
	B->mk = k; PS()->body_set_param(B->rid, PhysicsServer2D::BODY_PARAM_MASS, B->mass * B->mk);
}
void SandBodies::checkJoints() {
	for (size_t k = 0; k < joints.size();) {
		SJoint &J = joints[k]; const char *why = nullptr;
		if ((J.A && J.A->m[J.gA] == EMPTY) || J.B->m[J.gB] == EMPTY) why = "붙은 칸이 사라짐";
		else if (J.wall >= 0 && !(S->M.kindOf[S->mat[J.wall]] == 3 && !owner[J.wall])) why = "벽이 무너짐";
		else {
			double ax, ay, bx, by; worldOf(*J.B, J.gB % J.B->gw, J.gB / J.B->gw, bx, by);
			if (J.A) worldOf(*J.A, J.gA % J.A->gw, J.gA / J.A->gw, ax, ay); else { ax = J.ax; ay = J.ay; }
			const double dd = std::hypot(ax - bx, ay - by);
			// Godot 핀은 순간적으로 늘어났다 돌아오므로: 크게 벌어지면 바로, 조금 벌어진 채 30틱 넘게 버티면 끊는다
			if (dd > J.bd + J.d0) J.over++; else if (J.over) J.over--;
			if (dd > 3 * J.bd + J.d0 || J.over > 30) why = "너무 벌어짐";
		}
		if (why) { SBody *a = J.A, *b = J.B; PS()->free_rid(J.j); joints.erase(joints.begin() + k); setJointMass(a); setJointMass(b); stats["jointsBroken"]++; stats[std::string("이음 끊김: ") + why]++; continue; }
		k++;
	}
}

// ---- 6) 굳히기·다시 뜨기·충격 ----
void SandBodies::freezeBody(SBody *B) {
	stamp(*B, true); markDirty(B->aabb[0], B->aabb[1], B->aabb[2], B->aabb[3]);
	int light = 0, tot = 0; for (uint8_t m : B->m) { if (m == EMPTY) continue; tot++; if (RD[m] < 1) light++; }
	if (tot && light * 2 > tot && B->stN && floaters.size() < 200) { Floater F; for (int k = 0; k < B->stN; k++) F.cells.push_back(B->st[k * 2]); floaters.push_back(F); }
	removeBody(B); stats["frozen"]++;
}
void SandBodies::checkFloaters() {
	auto &K = S->M.kindOf;
	for (int q = (int)floaters.size() - 1; q >= 0; q--) {
		Floater &F = floaters[q]; std::vector<int> keep; double dmin = 1e9; int wetN = 0;
		for (int i : F.cells) { const int m = S->mat[i]; if (owner[i] || K[m] != 3 || RD[m] >= 1) continue; keep.push_back(i); dmin = std::min(dmin, (double)RD[m]); }
		if (keep.size() < F.cells.size() * 0.5 || (int)keep.size() < 6 * RES) { floaters.erase(floaters.begin() + q); continue; }
		for (int i : keep) { const int ds[4] = { -1, 1, -W, W }; for (int d : ds) { const int j = i + d; if (j < 0 || j >= S->S || owner[j]) continue; const int f = S->mat[j]; if (K[f] == 2 && FD[f] > dmin) { wetN++; break; } } if (wetN > keep.size() * 0.04 + 3) break; }
		if (wetN > keep.size() * 0.04 + 3) { floaters.erase(floaters.begin() + q); if (fromCells(keep)) stats["refloated"]++; }
	}
}
void SandBodies::impactBreak(SBody &B) {
	const double IMPACT_K = 14 * std::sqrt((double)RES);
	double dl = std::hypot(B.hitDx, B.hitDy); if (!dl) dl = 1; const double ux = B.hitDx / dl, uy = B.hitDy / dl;
	int budget = std::min(10 * RES, (int)std::floor((B.hit - IMPACT_K) / 4) + 1), broke = 0;
	for (int k = 0; k < B.stN && budget > 0; k += 1 + (int)(rand01() * 3)) {
		const int i = B.st[k * 2], x = i % W, y = i / W;
		for (int d = 1; d <= 2 * RES && budget > 0; d++) {
			const int xx = (int)std::round(x + ux * d), yy = (int)std::round(y + uy * d); if (xx < 0 || yy < 0 || xx >= W || yy >= H) break;
			const int j = yy * W + xx; if (owner[j]) continue; const int m = S->mat[j]; if (S->M.kindOf[m] != 3) { if (S->M.kindOf[m] == 0) continue; break; }
			if (!S->M.crackOf[m] || B.hit < IMPACT_K * S->M.durOf[m] / 2) break;
			S->setCell(xx, yy, S->AIR); budget--; broke++;
			if (S->M.looseOf[m] > 0 && rand01() < 0.5) S->particles.push_back({ xx + 0.5, yy + 0.5, (rand01() - 0.5) * 1.5 + ux * 0.5, (rand01() - 0.5) * 1.5 + uy * 0.5, S->M.looseOf[m], 0, -1 });
			break;
		}
	}
	if (broke) stats["impactBreak"] += broke;
}
bool SandBodies::restsOnTerrain(SBody &B) {
	int c = 0;
	for (size_t gg = 0; gg < B.m.size() && c < 3; gg++) {
		if (B.m[gg] == EMPTY) continue; double x, y; worldOf(B, (int)gg % B.gw, (int)gg / B.gw, x, y);
		const int ix = (int)x, iy = (int)(y + 1); if (iy >= H || (ix >= 0 && ix < W && S->M.kindOf[S->mat[iy * W + ix]] == 3 && !owner[iy * W + ix])) c++;
	}
	return c >= 3;
}

// ---- 무너짐: 고정 물질이 사라진 자리 둘레에서 맵 끝과 이어지지 않은 덩어리를 찾아 강체로 ----
void SandBodies::collapse() {
	if (S->broken.empty()) return;
	const size_t take = std::min<size_t>(300, S->broken.size());
	std::vector<int> seeds(S->broken.begin(), S->broken.begin() + take); S->broken.erase(S->broken.begin(), S->broken.begin() + take);
	visitId++;
	const int LIMIT = 2200 * RES * RES;
	auto isStatic = [&](int i) { return i >= 0 && i < S->S && S->M.kindOf[S->mat[i]] == 3 && !owner[i]; };
	for (int i0 : seeds) {
		const int ds[4] = { -1, 1, -W, W };
		for (int d : ds) {
			const int j0 = i0 + d; if (!isStatic(j0) || visit[j0] == visitId) continue;
			std::vector<int> stack{ j0 }, comp; visit[j0] = visitId; bool anchored = false;
			while (!stack.empty()) {
				const int j = stack.back(); stack.pop_back(); comp.push_back(j);
				const int x = j % W, y = j / W;
				if (x <= 1 || x >= W - 2 || y <= 1 || y >= H - 2 || (int)comp.size() > LIMIT) { anchored = true; break; }
				for (int dd : ds) { const int k = j + dd; if (!isStatic(k)) continue; if (visit[k] == visitId) { if (anch[k] == visitId) { anchored = true; break; } continue; } visit[k] = visitId; stack.push_back(k); }
				if (anchored) break;
			}
			if (anchored) { for (int j : comp) anch[j] = visitId; for (int j : stack) anch[j] = visitId; }
			else if ((int)comp.size() >= RES * RES) {
				// 새 덩어리는 바로 찍어 둔다: 안 찍으면 이번 틱 그림(물질 그림 포함)에서 그 자리가 한 프레임 비어서
				// 나무·횃불이 통째로 사라졌다 나타나고, 그 빈자리에 불꽃이 번쩍 솟는다
				if (!S->shatterSmall(comp)) { SBody *nb = fromCells(comp); if (nb) stamp(*nb, false); }
			}
		}
	}
	weightBreak(seeds);
}

// ---- 무게로 부러짐: 버팀 거리(span)가 있는 물질(나무 등)은 받침에서 옆으로 멀어질수록 버팀이 줄어 0이 되면 떨어진다 ----
// 받침 = span이 없는 고정 물질(땅·바위)이나 맵 끝. 아래에 받친 칸은 그대로 이어받고, 옆·위(매달림)로 갈 때마다 깎인다.
// 두꺼운(위아래로 이어진) 부분은 덜 깎이고, 타는 칸은 많이 깎인다 → 타서 가늘어진 가지는 무게를 못 견디고 부러진다
void SandBodies::weightBreak(const std::vector<int> &seeds) {
	if (breakStrength <= 0.0) return;
	visit2Id++;
	const int LIMIT = 12000 * RES * RES;   // 이보다 큰 덩어리(지형급)는 보지 않음
	auto st = [&](int x, int y) { if (x < 0 || y < 0 || x >= W || y >= H) return false; const int i = y * W + x; return S->M.kindOf[S->mat[i]] == 3 && !owner[i]; };
	const double sk = breakStrength / 30.0;
	auto spanAt = [&](int i) { return (double)S->M.spanOf[S->mat[i]] * sk; };
	const int ds[4] = { -1, 1, -W, W };
	int done = 0;
	std::unordered_set<int> seen;
	for (int i0 : seeds) {
		const int sx = i0 % W, sy = i0 / W;
		for (int oy = -1; oy <= 1; oy++) for (int ox = -1; ox <= 1; ox++) {
			const int x0 = sx + ox, y0 = sy + oy;
			if (!st(x0, y0)) continue;
			const int j0 = y0 * W + x0;
			if (seen.count(j0) || spanAt(j0) <= 0) continue;
			// 1) 버팀 거리가 있는 칸 덩어리 모으기. 닿는 받침 칸·맵 끝을 시작 버팀으로
			const uint32_t cid = ++visit2Id;
			std::vector<int> stack{ j0 }, comp; visit2[j0] = cid;
			bool big = false;
			std::priority_queue<std::pair<double, int>> pq;
			while (!stack.empty()) {
				const int j = stack.back(); stack.pop_back(); comp.push_back(j);
				if ((int)comp.size() > LIMIT) { big = true; break; }
				const int x = j % W, y = j / W;
				if (x <= 1 || x >= W - 2 || y <= 1 || y >= H - 2) pq.push({ spanAt(j) * RES, j });
				for (int dd : ds) {
					const int kx = x + (dd == -1 ? -1 : dd == 1 ? 1 : 0), ky = y + (dd == -W ? -1 : dd == W ? 1 : 0);
					if (!st(kx, ky)) continue;
					const int k = ky * W + kx;
					if (spanAt(k) <= 0) { pq.push({ spanAt(j) * RES, j }); continue; }   // 받침에 붙은 칸
					if (visit2[k] == cid) continue;
					visit2[k] = cid; stack.push_back(k);
				}
			}
			for (int j : comp) seen.insert(j);
			if (big) { for (int j : stack) seen.insert(j); continue; }
			// 2) 버팀 퍼뜨리기(큰 값부터): 아래 받침은 그대로, 옆·위는 깎임. 칸마다 누구에게 기대는지(부모) 기록
			std::unordered_map<int, int> li; li.reserve(comp.size() * 2);
			for (int q = 0; q < (int)comp.size(); q++) li[comp[q]] = q;
			const int nC = (int)comp.size();
			std::vector<double> r(nC, -1.0); std::vector<int> par(nC, -1), order; std::vector<uint8_t> side(nC, 0);
			order.reserve(nC);
			{
				std::priority_queue<std::tuple<double, int, int, int>> q2;
				while (!pq.empty()) { q2.push({ pq.top().first, li[pq.top().second], -1, 0 }); pq.pop(); }
				while (!q2.empty()) {
					auto [v, a, p, sd] = q2.top(); q2.pop();
					if (r[a] >= 0) continue;
					r[a] = v; par[a] = p; side[a] = (uint8_t)sd; order.push_back(a);
					const int j = comp[a], x = j % W, y = j / W;
					for (int dd : ds) {
						const int kx = x + (dd == -1 ? -1 : dd == 1 ? 1 : 0), ky = y + (dd == -W ? -1 : dd == W ? 1 : 0);
						if (!st(kx, ky)) continue;
						const int k = ky * W + kx; if (spanAt(k) <= 0 || visit2[k] != cid) continue;
						const int b2 = li[k]; if (r[b2] >= 0) continue;
						double nv; int sd2 = 0;
						if (dd == -W) nv = v;   // k가 j 위에 얹힘: 아래에서 받침
						else {
							int th = 1; for (int q = 1; q <= 3 && st(kx, ky - q); q++) th++; for (int q = 1; q <= 3 && st(kx, ky + q); q++) th++;
							double cost = 1.0 / (1.0 + 0.6 * (th - 1));                 // 두꺼울수록 덜 깎임
							if (dd == W) cost *= 1.5;                                    // 매달림
							if (S->burn[k] > 0 || S->burn[j] > 0) cost += 1.5;   // 타는 칸은 약하다
							nv = std::min(v - cost, spanAt(k) * RES); sd2 = 1;
						}
						if (nv <= 0) continue;
						q2.push({ nv, b2, a, sd2 });
					}
				}
			}
			// 3) 무게: 칸마다 자기에게 기댄 칸들의 무게를 모은다(받침에서 먼 칸부터). 옆·매달림으로 기댄 이음새가
			//    그 무게를 못 견디면(두께² × 단단함) 거기서 끊긴다 → 굵은 나뭇잎 덩어리가 가는 가지 끝에 매달려 있지 못한다
			std::vector<double> load(nC, 0.0); std::vector<uint8_t> fail(nC, 0);
			const double rr = (double)RES * RES;
			for (int q = (int)order.size() - 1; q >= 0; q--) {
				const int a = order[q]; const int j = comp[a];
				load[a] += S->M.densOf[S->mat[j]] / 6.0 / rr;
				if (side[a]) {
					const int x = j % W, y = j / W;
					int th = 1; for (int t2 = 1; t2 <= 3 && st(x, y - t2); t2++) th++; for (int t2 = 1; t2 <= 3 && st(x, y + t2); t2++) th++;
					const double tr = th / (double)RES;
					double cap = breakStrength * 0.4 * tr * tr * (1.0 + 0.25 * S->M.durOf[S->mat[j]]);
					if (S->burn[j] > 0) cap *= 0.3;
					if (load[a] > cap) { fail[a] = 1; continue; }   // 끊김: 무게를 부모에게 넘기지 않음
				}
				if (par[a] >= 0) load[par[a]] += load[a];
			}
			for (int a : order) if (!fail[a] && par[a] >= 0 && fail[par[a]]) fail[a] = 1;
			// 4) 버팀이 닿지 않았거나 끊긴 칸들을 이어진 덩어리로 묶어 떨어뜨린다
			const uint32_t lose = ++visit2Id;
			for (int a = 0; a < nC; a++) if (r[a] < 0 || fail[a]) visit2[comp[a]] = lose;
			++visit2Id;
			for (int j : comp) {
				if (visit2[j] != lose) continue;
				std::vector<int> st2{ j }, piece; visit2[j] = visit2Id;
				while (!st2.empty()) { const int a = st2.back(); st2.pop_back(); piece.push_back(a); for (int dd : ds) { const int k = a + dd; if (k >= 0 && k < S->S && visit2[k] == lose) { visit2[k] = visit2Id; st2.push_back(k); } } }
				if ((int)piece.size() < RES * RES * 2) continue;
				if (!S->shatterSmall(piece)) { SBody *nb = fromCells(piece); if (nb) stamp(*nb, false); }
				stats["weightBreak"]++;
				if (++done >= 4) return;
			}
		}
	}
}

// ---- 한 틱 ----
void SandBodies::preStep() {
	if (!floaters.empty() && tick % 10 == 0) checkFloaters();
	std::vector<SBody *> list = bodies;
	for (SBody *B : list) unstamp(*B);
	for (SBody *B : list) { if (!byId.count(B->id)) continue; B->age++; if (B->lost && (B->content || B->age % 3 == 0 || B->lost > 8)) reshape(B); }
	buildBudget = 4;
	for (SBody *B : bodies) {
		const double rad = std::max(B->gw, B->gh) + 24 + std::abs(B->vx * SC / 60) + std::abs(B->vy * SC / 60);
		ensureTiles(B->px - rad, B->py - rad, B->px + rad, B->py + rad);
		fluidForces(*B);
	}
	{ const int nb = (int)bodies.size(); for (int k = tick % 30; k < nb; k += 30) wakeBody(*bodies[k]); }
	checkJoints();
	updateBooms();
}
void SandBodies::postStep() {
	const double IMPACT_K = 14 * std::sqrt((double)RES);
	solveJoints();
	std::vector<SBody *> list = bodies;
	for (SBody *B : list) {
		readState(*B);
		if (B->py > H + 50 || B->px < -50 || B->px > W + 50 || B->py < -80) { removeBody(B); continue; }
		const double sp = std::hypot(B->vx, B->vy) + std::abs(B->w) * 0.5;
		B->speed = sp * SC / 60;
		B->hit = B->hasImpV ? std::hypot(B->vx - B->impV.x, B->vy - B->impV.y) * SC / 60 * std::sqrt((double)B->n) : 0;
		B->hitDx = B->hasImpV ? B->impV.x : 0; B->hitDy = B->hasImpV ? B->impV.y : 0; B->impV = Vector2((real_t)B->vx, (real_t)B->vy); B->hasImpV = true;
		B->still = sp < 0.06 ? B->still + 1 : 0;
		if (B->skip > std::max(3.0, B->n * 0.03) && !jointed(B)) {   // 이음 달린 판자는 들어올리지 않는다(사슬이 튐)
			B->liftN++; B->py -= 1; PS()->body_set_state(B->rid, PhysicsServer2D::BODY_STATE_TRANSFORM, Transform2D((real_t)B->ang, g(B->px, B->py)));
			if (B->vy > 0) setVel(*B, B->vx, 0); stats["lifted"]++;
		} else if (B->liftN) B->liftN--;
		if ((B->liftN > 24 || (B->liftN > 4 && B->skip > B->n * 0.05)) && B->kind == "chunk" && !jointed(B)) { freezeBody(B); stats["unwedged"]++; continue; }
		if (B->still > 90 && (B->kind == "chunk" || B->kind == "plank") && !jointed(B) && (restsOnTerrain(*B) || B->buried > 0.9)) { freezeBody(B); continue; }
		stamp(*B, false);
		if (B->hit > IMPACT_K) impactBreak(*B);
	}
	tick++;
}
void SandBodies::clear() {
	for (auto &J : joints) PS()->free_rid(J.j); joints.clear();
	std::vector<SBody *> list = bodies;
	for (SBody *B : list) { unstamp(*B); removeBody(B); }
	floaters.clear();
}

// ---- 시간 되감기: 저장·복원 ----
namespace {
struct BW {
	std::vector<uint8_t> &o;
	template <class T> void v(const T &x) { const uint8_t *p = (const uint8_t *)&x; o.insert(o.end(), p, p + sizeof(T)); }
	template <class T> void vec(const std::vector<T> &a) { v((uint32_t)a.size()); if (!a.empty()) { const uint8_t *p = (const uint8_t *)a.data(); o.insert(o.end(), p, p + a.size() * sizeof(T)); } }
	void str(const std::string &s) { v((uint32_t)s.size()); o.insert(o.end(), s.begin(), s.end()); }
};
struct BR {
	const uint8_t *&p; const uint8_t *e; bool ok = true;
	template <class T> void v(T &x) { if (p + sizeof(T) > e) { ok = false; return; } memcpy(&x, p, sizeof(T)); p += sizeof(T); }
	template <class T> void vec(std::vector<T> &a) { uint32_t n = 0; v(n); if (!ok || p + (size_t)n * sizeof(T) > e) { ok = false; a.clear(); return; } a.resize(n); if (n) memcpy(a.data(), p, (size_t)n * sizeof(T)); p += (size_t)n * sizeof(T); }
	void str(std::string &s) { uint32_t n = 0; v(n); if (!ok || p + n > e) { ok = false; return; } s.assign((const char *)p, n); p += n; }
};
} // namespace

void SandBodies::save(std::vector<uint8_t> &out) {
	BW w{ out };
	w.v((uint32_t)0x424f4431);   // 'BOD1'
	w.v((uint32_t)bodies.size());
	for (SBody *B : bodies) {
		readState(*B);
		w.str(B->kind); w.v(B->gw); w.v(B->gh); w.vec(B->m); w.vec(B->bu); w.vec(B->sh); w.vec(B->inner);
		w.v(B->content); w.v(B->ox); w.v(B->oy); w.v(B->circle); w.v(B->ccx); w.v(B->ccy); w.v(B->cr); w.v(B->dens); w.v(B->fric); w.v(B->mk);
		w.v(B->hasBoom); w.v(B->boom.r); w.v(B->boom.p); w.v(B->boom.hp); w.str(B->boom.name); w.str(B->boom.spill); w.v(B->boom.burn); w.v(B->boom.amount); w.v(B->boom.fuse);
		w.v(B->n0); w.v(B->still); w.v(B->age); w.v(B->liftN); w.v(B->buried);
		w.v(B->px); w.v(B->py); w.v(B->ang); w.v(B->vx); w.v(B->vy); w.v(B->w);
	}
}

bool SandBodies::load(const uint8_t *&p, const uint8_t *end) {
	// 지금 몸체를 모두 지우고(이음 포함) 저장된 것으로 다시 만든다
	for (auto &J : joints) PS()->free_rid(J.j); joints.clear();
	std::vector<SBody *> list = bodies;
	for (SBody *B : list) { for (int k = 0; k < B->stN; k++) owner[B->st[k * 2]] = 0; B->stN = 0; removeBody(B); }
	floaters.clear();
	BR r{ p, end };
	uint32_t tag = 0, n = 0; r.v(tag); if (tag != 0x424f4431) return false;
	r.v(n);
	for (uint32_t q = 0; q < n && r.ok; q++) {
		SBody *B = new SBody();
		r.str(B->kind); r.v(B->gw); r.v(B->gh); r.vec(B->m); r.vec(B->bu); r.vec(B->sh); r.vec(B->inner);
		r.v(B->content); r.v(B->ox); r.v(B->oy); r.v(B->circle); r.v(B->ccx); r.v(B->ccy); r.v(B->cr); r.v(B->dens); r.v(B->fric); r.v(B->mk);
		r.v(B->hasBoom); r.v(B->boom.r); r.v(B->boom.p); r.v(B->boom.hp); r.str(B->boom.name); r.str(B->boom.spill); r.v(B->boom.burn); r.v(B->boom.amount); r.v(B->boom.fuse);
		r.v(B->n0); int still = 0, age = 0, liftN = 0; double buried = 0; r.v(still); r.v(age); r.v(liftN); r.v(buried);
		double px = 0, py = 0, ang = 0, vx = 0, vy = 0, w = 0; r.v(px); r.v(py); r.v(ang); r.v(vx); r.v(vy); r.v(w);
		if (!r.ok || B->m.size() != (size_t)B->gw * B->gh) { delete B; break; }
		newBody(B, px, py, ang);
		B->still = still; B->age = age; B->liftN = liftN; B->buried = buried; B->hasImpV = false;
		setVel(*B, vx, vy); setAngVel(*B, w);
	}
	std::fill(tileBuilt.begin(), tileBuilt.end(), 0);
	return r.ok;
}

void SandBodies::paint(uint8_t *rgba, uint8_t *view) {
	for (SBody *B : bodies) {
		const double c = std::cos(B->ang), s = std::sin(B->ang), r = std::hypot((double)B->gw, (double)B->gh) * 0.5 + std::hypot(B->ox - B->gw * 0.5, B->oy - B->gh * 0.5) + 2;
		const int X0 = std::max(0, (int)(B->px - r)), X1 = std::min(W - 1, (int)(B->px + r)), Y0 = std::max(0, (int)(B->py - r)), Y1 = std::min(H - 1, (int)(B->py + r));
		for (int y = Y0; y <= Y1; y++) for (int x = X0; x <= X1; x++) {
			const double dx = x + 0.5 - B->px, dy = y + 0.5 - B->py; const int gx = (int)std::floor(c * dx + s * dy + B->ox), gy = (int)std::floor(-s * dx + c * dy + B->oy);
			if (gx < 0 || gy < 0 || gx >= B->gw || gy >= B->gh) continue;
			const int gg = gy * B->gw + gx, m = B->m[gg]; if (m == EMPTY) continue;
			const auto &col = S->M.color[m]; const double k = 0.86 + B->sh[gg] / 255.0 * 0.28;
			if (view) { uint8_t *v = view + ((size_t)y * W + x) * 4; v[0] = (uint8_t)m; v[1] = B->sh[gg]; v[2] = B->bu[gg] ? 200 : 0; v[3] = 255; }
			if (!rgba) continue;
			uint8_t *q = rgba + ((size_t)y * W + x) * 4;
			q[0] = (uint8_t)std::min(255.0, col[0] * k); q[1] = (uint8_t)std::min(255.0, col[1] * k); q[2] = (uint8_t)std::min(255.0, col[2] * k); q[3] = 255;
		}
	}
}
void SandBodies::stampAll() { for (SBody *B : bodies) stamp(*B, false); }
void SandBodies::dropStamps() { for (SBody *B : bodies) { for (int k = 0; k < B->stN; k++) owner[B->st[k * 2]] = 0; B->stN = 0; } }
void SandBodies::setActive(bool on) { PS()->space_set_active(space, on); }
