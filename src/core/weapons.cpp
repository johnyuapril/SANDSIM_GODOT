// 무기: 날아가는 탄(튕김·박힘·파기·바르기·터짐)과 광선(반사). 원본 웹판에 없는 기능이라 원본 비교 시험과는 상관없다.
// 벽의 탄성·마찰은 튕김 표(bounce.json)의 물질 값과 벽 상태(불탐·묻은 것)를 그대로 쓴다.
#include "sandsim.hpp"
#include "json_mini.hpp"
#include <algorithm>
#include <cmath>
#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

namespace sandsim {

static inline int jr(double v) { return (int)std::floor(v + 0.5); }

int World::weaponIndex(const std::string &id) const { for (size_t i = 0; i < weapons.size(); i++) if (weapons[i].id == id) return (int)i; return -1; }

bool World::loadWeapons(const std::string &json, std::string &err) {
	JVal d = parse_json(json, &err); if (!err.empty()) return false;
	if (d.type != JVal::ARR) { err = "무기 표는 [ ] 이어야 함"; return false; }
	std::vector<Weapon> out;
	for (const JVal &o : d.a) {
		if (o.type != JVal::OBJ || (!o.get("id") && o.get("_설명"))) continue;
		Weapon w;
		auto num = [&](const char *k, double &v) { if (const JVal *q = o.get(k)) if (q->type == JVal::NUM) v = q->n; };
		auto inum = [&](const char *k, int &v) { if (const JVal *q = o.get(k)) if (q->type == JVal::NUM) v = (int)q->n; };
		auto flag = [&](const char *k, bool &v) { if (const JVal *q = o.get(k)) v = q->type == JVal::BOOL ? q->b : q->n != 0; };
		auto matOf = [&](const char *k, int &v) { if (const JVal *q = o.get(k)) if (q->type == JVal::STR) { v = M.id(q->s); if (v < 0) err = std::string("무기 표에 없는 물질: ") + q->s; } };
		if (const JVal *q = o.get("id")) w.id = q->s; else { err = "무기에 id가 없음"; return false; }
		w.name = w.id; if (const JVal *q = o.get("name")) w.name = q->s;
		if (const JVal *q = o.get("kind")) w.kind = q->s == "grain" ? 0 : q->s == "beam" ? 2 : 1;
		num("speed", w.speed); num("spread", w.spread); inum("pellets", w.pellets); num("grav", w.grav); num("drag", w.drag);
		num("size", w.size); num("e", w.e); num("f", w.f); inum("bounces", w.bounces); inum("life", w.life);
		num("ricochet", w.ricochet); num("stickDur", w.stickDur); inum("stuckLife", w.stuckLife);
		num("dig", w.dig); num("digR", w.digR); num("digLoss", w.digLoss);
		matOf("mat", w.mat); num("splatR", w.splatR);
		num("explodeR", w.explodeR); num("explodeP", w.explodeP); flag("explodeOnHit", w.explodeOnHit); inum("fuse", w.fuse);
		flag("zapOnEnd", w.zapOnEnd); flag("ignite", w.ignite); matOf("trail", w.trail); num("trailP", w.trailP);
		num("damage", w.damage); num("beamLen", w.beamLen); inum("reflect", w.reflect); num("heat", w.heat); num("cut", w.cut);
		num("rate", w.rate); num("power", w.power);
		if (const JVal *q = o.get("shape")) w.shape = q->s == "star" ? 1 : q->s == "saw" ? 2 : q->s == "streak" ? 3 : 0;
		if (const JVal *q = o.get("color")) if (q->a.size() >= 3) for (int k = 0; k < 3; k++) w.color[k] = (int)q->a[k].n;
		if (const JVal *q = o.get("mirrors")) for (const JVal &v : q->a) { const int m = M.id(v.s); if (m < 0) { err = "무기 표에 없는 물질: " + v.s; return false; } w.mirrors.push_back(m); }
		if (!err.empty()) return false;
		out.push_back(w);
	}
	weapons = out; return true;
}

// 탄이 막히는 칸: 단단한 칸과 가루(액체·기체·불꽃은 지나감)
bool World::projSolid(int x, int y) {
	if (x < 0 || x >= W || y >= H) return true;
	if (y < 0) return false;
	const int k = M.kindOf[mat[y * W + x]];
	return k == 3 || k == 1;
}

// 몸(반지름 r)과 겹치는 막힌 칸이 있나. 있으면 nx, ny = 벽에서 몸 쪽(밖)으로 향하는 방향(겹친 깊이로 가중),
// hx, hy = 몸 가운데에 가장 가까운 막힌 칸. 가운데가 칸 속에 박혀 방향을 못 정하면 nx = ny = 0
bool World::projOverlap(double x, double y, double r, double &nx, double &ny, int &hx, int &hy) {
	const double rr = std::max(0.45, r * 0.9);
	nx = 0; ny = 0; hx = -1; hy = -1; bool hit = false; double best = 1e9;
	const int x0 = (int)std::floor(x - rr), x1 = (int)std::floor(x + rr), y0 = (int)std::floor(y - rr), y1 = (int)std::floor(y + rr);
	for (int cy = y0; cy <= y1; cy++) for (int cx = x0; cx <= x1; cx++) {
		if (!projSolid(cx, cy)) continue;
		const double px = std::min(std::max(x, (double)cx), cx + 1.0), py = std::min(std::max(y, (double)cy), cy + 1.0);
		const double dx = x - px, dy = y - py, d = std::hypot(dx, dy);
		if (d >= rr) continue;
		hit = true;
		if (d < best) { best = d; hx = cx; hy = cy; }
		if (d > 1e-6) { const double w = rr - d; nx += dx / d * w; ny += dy / d * w; }
	}
	const double l = std::hypot(nx, ny);
	if (l > 1e-6) { nx /= l; ny /= l; } else { nx = 0; ny = 0; }
	return hit;
}

double World::wallE(int j) {
	const int m = mat[j]; double e = BT.e[m] > 0 ? BT.e[m] : (M.kindOf[m] == 3 ? 0.3 : 0.08);
	if (burn[j] > 0) e *= BT.burnE;
	if (stainA[j] > 40) e *= BT.stainE[stainM[j]];
	return e;
}
double World::wallF(int j) {
	const int m = mat[j]; double f = BT.f[m];
	if (burn[j] > 0) f *= BT.burnF;
	if (stainA[j] > 40) f *= BT.stainF[stainM[j]];
	return f;
}

// 맞은 칸 둘레 5×5에서 막힌 칸들의 반대쪽 평균 = 벽 면이 바라보는 방향
bool World::surfaceNormal(int ix, int iy, double vx, double vy, double &nx, double &ny) {
	nx = 0; ny = 0;
	for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) if (projSolid(ix + dx, iy + dy)) { nx -= dx; ny -= dy; }
	double l = std::hypot(nx, ny);
	if (l < 1e-6) { const double s = std::hypot(vx, vy); if (s < 1e-9) return false; nx = -vx / s; ny = -vy / s; return true; }
	nx /= l; ny /= l; return true;
}

void World::fire(int wi, double x, double y, double dx, double dy, double power, double size) {
	if (wi < 0 || wi >= (int)weapons.size()) return;
	const Weapon &w = weapons[wi];
	double L = std::hypot(dx, dy); if (L < 1e-9) { dx = 1; dy = 0; L = 1; }
	dx /= L; dy /= L;
	if (w.kind == 2) { beam(wi, x, y, dx, dy, power); return; }
	const int n = std::max(1, w.pellets);
	for (int k = 0; k < n; k++) {
		const double a = std::atan2(dy, dx) + (rnd() - 0.5) * 2 * w.spread, sp = w.speed * power * (n > 1 ? 0.85 + rnd() * 0.3 : 1);
		const double vx = std::cos(a) * sp, vy = std::sin(a) * sp;
		if (w.kind == 0) { shoot(x, y, vx, vy, w.mat >= 0 ? w.mat : M.id("gravel"), -1, w.ignite ? 60 : 0); continue; }
		if (projs.size() >= 3000) return;
		Proj p{ x, y, vx, vy, std::max(0.5, w.size * size), wi, w.bounces, w.life, w.fuse, false, a };
		projs.push_back(p);
	}
}

// 광선: 곧게 나아가다 거울 물질(강철·유리·얼음 등)에 닿으면 반사되고, 다른 칸에 닿으면 데우거나(불붙임·녹임) 자른다
void World::beam(int wi, double x, double y, double dx, double dy, double power) {
	const Weapon &w = weapons[wi];
	double len = w.beamLen * power; int refl = w.reflect;
	double sx = x, sy = y;
	while (len > 0) {
		int hx = -1, hy = -1; double t = 0;
		for (; t < len; t += 0.5) {
			const int cx = (int)std::floor(x + dx * t), cy = (int)std::floor(y + dy * t);
			if (cx < 0 || cy < 0 || cx >= W || cy >= H) { t = len; break; }
			const int j = cy * W + cx, k = M.kindOf[mat[j]];
			if (k == 3 || k == 1) { hx = cx; hy = cy; break; }
			if (k == 2 && w.heat > 0 && M.heatToOf[mat[j]] >= 0 && rnd() < w.heat * 0.05) { setCell(cx, cy, M.heatToOf[mat[j]]); }   // 액체를 지나가며 조금 끓임
		}
		const double ex = x + dx * t, ey = y + dy * t;
		if (beams.size() < 400) beams.push_back({ sx, sy, ex, ey, wi, 2 });
		if (hx < 0) break;
		const int j = hy * W + hx, m = mat[j];
		const bool mirror = std::find(w.mirrors.begin(), w.mirrors.end(), m) != w.mirrors.end();
		if (mirror && refl > 0) {
			double nx, ny; surfaceNormal(hx, hy, dx, dy, nx, ny);
			const double vn = dx * nx + dy * ny;
			if (vn < 0) { dx -= 2 * vn * nx; dy -= 2 * vn * ny; }
			else { dx = -dx; dy = -dy; }
			const double l = std::hypot(dx, dy); dx /= l; dy /= l;
			refl--; len -= t; x = ex - dx * 0.0 + nx * 0.6; y = ey + ny * 0.6; sx = x; sy = y;
			if (refl == w.reflect - 1) ev("광선 반사");
			continue;
		}
		// 맞은 칸: 불붙이고, 열에 녹는 것은 녹이고, 무른 칸은 잘라냄
		if (w.heat > 0) {
			if (M.igniteOf[m] > 0 && burn[j] == 0 && rnd() < w.heat) ignite(hx, hy);
			else if (M.heatToOf[m] >= 0 && rnd() < w.heat * 0.3) setCell(hx, hy, M.heatToOf[m]);
		}
		if (w.cut >= 0 && M.durOf[m] <= w.cut && rnd() < 0.5) setCell(hx, hy, AIR);
		if (hookProjHit) hookProjHit(hx, hy, dx, dy, w.damage);
		break;
	}
}

void World::updateProjs() {
	const double G = 0.12 / RES;
	const double REST_VN = 0.35;   // 벽 쪽 속도가 이보다 작으면 튕김이 아니라 닿아 있음(중력 한 프레임 0.12의 약 3배)
	for (int n = (int)projs.size() - 1; n >= 0; n--) {
		Proj &p = projs[n]; const Weapon &w = weapons[p.w];
		bool dead = false, boom = false;
		if (--p.life <= 0) { dead = true; boom = w.explodeR > 0 || w.zapOnEnd; }
		if (p.fuse > 0 && --p.fuse == 0) { dead = true; boom = true; }
		if (p.stuck) {   // 박힌 채로: 받친 칸이 사라지면 다시 떨어진다
			const int cx = (int)std::floor(p.x + p.vx), cy = (int)std::floor(p.y + p.vy);
			if (!projSolid(cx, cy)) { p.stuck = false; p.vx = 0; p.vy = 0; }
		} else if (!dead) {
			p.vy += G * w.grav;
			if (w.drag > 0) { p.vx *= 1 - w.drag; p.vy *= 1 - w.drag; }
			// 끼임 풀기: 지금 자리에서 이미 벽과 겹쳐 있으면(벽이 새로 생겼거나 거친 면에 파묻힘) 밖으로 밀어낸다. 튕김 수는 안 줄임
			if (w.dig < 0) for (int k = 0; k < 4; k++) {
				double ox, oy; int ex, ey;
				if (!projOverlap(p.x, p.y, p.r, ox, oy, ex, ey)) break;
				if (ox == 0 && oy == 0 && !surfaceNormal(ex, ey, p.vx, p.vy, ox, oy)) break;
				p.x += ox * 0.35; p.y += oy * 0.35;
				const double vn = p.vx * ox + p.vy * oy; if (vn < 0) { p.vx -= vn * ox; p.vy -= vn * oy; }
			}
			const double sp = std::hypot(p.vx, p.vy);
			const int steps = std::max(1, (int)std::ceil(sp / 0.5));
			for (int s = 0; s < steps && !dead && !p.stuck; s++) {
				const double nx = p.x + p.vx / steps, ny = p.y + p.vy / steps;
				// 몸(반지름 r)과 겹치는 막힌 칸을 찾음
				int hx = -1, hy = -1; double onx = 0, ony = 0;
				const int cx = (int)std::floor(nx), cy = (int)std::floor(ny);
				if (!projOverlap(nx, ny, p.r, onx, ony, hx, hy)) {
					p.x = nx; p.y = ny;
					if (cy >= 0 && cy < H && cx >= 0 && cx < W) {
						const int j = cy * W + cx;
						if (M.kindOf[mat[j]] == 2) { p.vx *= 0.97; p.vy *= 0.97; }   // 액체 속은 느려짐
						if (w.trail >= 0 && mat[j] == AIR && rnd() < w.trailP) setCell(cx, cy, w.trail);
					}
					if (p.y > H + 20 || p.x < -20 || p.x > W + 20) dead = true;
					continue;
				}
				// ---- 맞음 ----
				if (hx < 0 || hy < 0 || hx >= W || hy >= H) {   // 화면 가장자리: 그냥 튕김
					if (hx < 0 || hx >= W) p.vx = -p.vx * w.e; else p.vy = -p.vy * w.e;
					if (--p.bounces < 0) dead = true; break;
				}
				const int j = hy * W + hx, m = mat[j];
				// 벽 면 방향: 큰 탄은 몸과 겹친 칸들로, 작은 탄(또는 못 정했을 때)은 맞은 칸 둘레 5×5로
				double nxn = onx, nyn = ony;
				if (p.r < 1 || (nxn == 0 && nyn == 0)) surfaceNormal(hx, hy, p.vx, p.vy, nxn, nyn);
				const double vn = p.vx * nxn + p.vy * nyn, v = std::hypot(p.vx, p.vy);
				if (vn >= 0) { p.x += nxn * 0.2; p.y += nyn * 0.2; continue; }   // 벽에서 멀어지는 중: 밖으로 조금 밀고 계속
				if (hookProjHit && -vn > REST_VN) hookProjHit(hx, hy, p.vx, p.vy, w.damage);   // 놓여 있는 탄은 매 프레임 때리지 않음
				if (w.explodeOnHit) { dead = true; boom = true; break; }
				if (w.splatR > 0 && w.mat >= 0) {   // 끈끈이: 바르고 사라짐
					const int R = (int)std::ceil(w.splatR * std::max(1.0, p.r)), bx = (int)std::floor(p.x), by = (int)std::floor(p.y);
					for (int yy = by - R; yy <= by + R; yy++) for (int xx = bx - R; xx <= bx + R; xx++) {
						if (xx < 0 || yy < 0 || xx >= W || yy >= H || (xx - bx) * (xx - bx) + (yy - by) * (yy - by) > R * R) continue;
						const int c = yy * W + xx;
						if (mat[c] == AIR && rnd() < 0.7) setCell(xx, yy, w.mat);
						else if (M.kindOf[mat[c]] == 3) { stainM[c] = (uint8_t)w.mat; stainA[c] = 255; }
					}
					ev("끈끈이 붙음"); dead = true; break;
				}
				if (w.dig >= 0 && (M.kindOf[m] == 1 || (M.kindOf[m] == 3 && M.durOf[m] <= w.dig))) {   // 파고 지나감(가루는 늘 팜)
					const int R = (int)std::max(0.0, std::ceil(w.digR));
					for (int yy = hy - R; yy <= hy + R; yy++) for (int xx = hx - R; xx <= hx + R; xx++) {
						if (xx < 0 || yy < 0 || xx >= W || yy >= H || (xx - hx) * (xx - hx) + (yy - hy) * (yy - hy) > R * R) continue;
						const int c = yy * W + xx, mm = mat[c]; if (!(M.kindOf[mm] == 1 || (M.kindOf[mm] == 3 && M.durOf[mm] <= w.dig))) continue;
						const int debris = M.kindOf[mm] == 1 ? mm : M.looseOf[mm];
						setCell(xx, yy, AIR);
						if (debris >= 0 && rnd() < 0.3 && (int)particles.size() < 6000 * RES * RES) particles.push_back({ xx + 0.5, yy + 0.5, -p.vx * 0.3 + (rnd() - 0.5), -p.vy * 0.3 - rnd() * 0.8, debris, 0, -1 });   // 파낸 부스러기가 튐
					}
					p.vx *= 1 - w.digLoss; p.vy *= 1 - w.digLoss; ev("파고 지나감");
					if (std::hypot(p.vx, p.vy) < 0.3) dead = true;
					continue;
				}
				const double angle = v > 1e-9 ? std::asin(std::min(1.0, std::abs(vn) / v)) * 180 / M_PI : 90;   // 벽 면과 이루는 각
				if (w.stickDur >= 0 && M.kindOf[m] == 3 && M.durOf[m] <= w.stickDur && angle > 20 && -vn > REST_VN) {   // 무른 벽에 박힘
					p.stuck = true; p.life = std::min(p.life, w.stuckLife); p.vx = (hx + 0.5 - p.x) * 0.9; p.vy = (hy + 0.5 - p.y) * 0.9; ev("박힘"); break;
				}
				const double e = std::min(0.98, w.e * wallE(j)), f = (w.f + wallF(j)) * 0.5;   // 무기 탄성 × 벽 탄성(재질·상태)
				double tx = p.vx - vn * nxn, ty = p.vy - vn * nyn; const double tl = std::hypot(tx, ty);
				if (-vn <= REST_VN && p.bounces > 0) {   // 살짝 닿음(굴러가거나 놓여 있음): 튕김으로 세지 않고 벽 쪽 속도만 없앤다
					const double kf = tl > 1e-9 ? std::max(0.0, 1 - f * 0.15 * -vn / tl) : 0; p.vx = tx * kf; p.vy = ty * kf;
					if (std::hypot(p.vx, p.vy) < 0.02) { p.stuck = true; p.vx = -nxn * (p.r * 0.9 + 0.6); p.vy = -nyn * (p.r * 0.9 + 0.6); p.life = std::min(p.life, 200); }   // 멈춤(벽 쪽을 가리켜 둠: 받친 칸이 사라지면 다시 떨어짐)
					break;
				}
				if (angle > w.ricochet || p.bounces <= 0) {   // 너무 수직으로 맞았거나 튕길 횟수가 다함: 멈춤
					if (w.explodeR > 0 || w.zapOnEnd) boom = true;
					if (w.shape == 2 || w.shape == 1) { p.stuck = true; p.life = std::min(p.life, 120); p.vx = -nxn * (p.r * 0.9 + 0.6); p.vy = -nyn * (p.r * 0.9 + 0.6); break; }
					dead = true; break;
				}
				if (tl > 1e-9) { const double kf = std::max(0.0, 1 - f * (1 + e) * -vn / tl); tx *= kf; ty *= kf; }
				p.vx = tx - e * vn * nxn; p.vy = ty - e * vn * nyn; p.bounces--;
				p.x += nxn * 0.3; p.y += nyn * 0.3;
				ev("도탄");
				break;
			}
		}
		p.ang += std::hypot(p.vx, p.vy) * 0.3;
		if (dead) {
			const int bx = (int)std::floor(p.x), by = (int)std::floor(p.y);
			if (boom && bx >= 0 && by >= 0 && bx < W && by < H) {
				if (w.explodeR > 0) explQueue.push_back({ bx, by, w.explodeR * RES, w.explodeP, w.name });
				if (w.zapOnEnd) zap(bx, by);
			}
			projs.erase(projs.begin() + n);
		}
	}
}

} // namespace sandsim
