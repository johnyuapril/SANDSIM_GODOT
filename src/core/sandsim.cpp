// 칸 시뮬레이션 본체. 원본(총기파츠_동굴서바이벌.html, SIM-BEGIN~SIM-END)의 createSim을 같은 순서로 옮겼다.
// 주석의 번호·이름은 원본과 같게 두어 서로 찾아보기 쉽게 했다.
#include "sandsim.hpp"
#include "json_mini.hpp"
#include <algorithm>
#include <cmath>
#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif
#include <cstring>
#include <unordered_map>

namespace sandsim {

#define kindOf M.kindOf
#define densOf M.densOf
#define riseOf M.riseOf
#define gravOf M.gravOf
#define flowSpdOf M.flowSpdOf
#define dampOf M.dampOf
#define spreadOf M.spreadOf
#define cohOf M.cohOf
#define tensOf M.tensOf
#define viscOf M.viscOf
#define stickOf M.stickOf
#define gripOf M.gripOf
#define slideOf M.slideOf
#define crackOf M.crackOf
#define needsO2 M.needsO2
#define durOf M.durOf
#define fireTOf M.fireTOf
#define looseOf M.looseOf
#define heatToOf M.heatToOf
#define heatPOf M.heatPOf
#define quenchOf M.quenchOf
#define conductOf M.conductOf
#define hotOf M.hotOf
#define coolToOf M.coolToOf
#define ignCOf M.ignCOf
#define sweepOf M.sweepOf
#define igniteOf M.igniteOf
#define burnMin M.burnMin
#define burnMax M.burnMax
#define burnToOf M.burnToOf
#define smokeOf M.smokeOf
#define explR M.explR
#define explP M.explP
#define lifeMin M.lifeMin
#define lifeMax M.lifeMax
#define expireToOf M.expireToOf
#define expirePOf M.expirePOf
#define lifeK M.lifeK
#define boomC M.boomC
#define SOLU M.SOLU
#define MIXG M.MIXG
#define SMOKY M.SMOKY
#define hasFast M.hasFast
#define ANYA M.ANYA

static const int CMIN = 40, CTH = 20, COH_R = 4, CREEP_K = 3;
static const double SAG = 0.25, NECK = 0, S_DIAG = 0.5, S_SIDE = 0.25, S_LEVEL = 0.2, LIQ_VMAX = 3;
static const int DX8[8] = { -1, 0, 1, -1, 1, -1, 0, 1 }, DY8[8] = { -1, -1, -1, 0, 0, 1, 1, 1 };
static const double PI = 3.141592653589793;
static inline int trunc32(double v) { return (int)v; } // 원본 `| 0` (값이 작아 int 범위 안)

void World::applyTunes() {
	if (SOOT >= 0) { M.gascF[SOOT] = ST.fade; lifeK[SOOT] = (float)ST.life; M.hasGprob[SOOT] = 1; M.gprob[SOOT][0] = ST.gs; M.gprob[SOOT][1] = ST.gu; M.gprob[SOOT][2] = ST.gh; M.gprob[SOOT][3] = ST.gd; }
	if (SMOKE >= 0) { M.gascF[SMOKE] = SMK.fade; lifeK[SMOKE] = (float)SMK.life; M.hasGprob[SMOKE] = 1; M.gprob[SMOKE][0] = ST.gs; M.gprob[SMOKE][1] = ST.gu; M.gprob[SMOKE][2] = ST.gh; M.gprob[SMOKE][3] = ST.gd; }
	if (FGAS >= 0) {
		const int FG = FGAS;
		M.hasGlift[FG] = 1; M.glift[FG] = FGT.lift; M.hasGflw[FG] = 1; M.gflw[FG] = FGT.flow; M.hasGjit[FG] = 1; M.gjit[FG] = FGT.jit ? FGT.jit : 1e-4;
		M.hasGspd[FG] = 1; M.gspd[FG] = FGT.speed; M.hasGspl[FG] = 1; M.gspl[FG] = FGT.split; M.hasGasc[FG] = 1; M.gascD[FG] = FGT.split; M.gascF[FG] = FGT.fade; lifeK[FG] = (float)FGT.life;
		igniteOf[FG] = (float)FGT.ignite; sweepOf[FG] = (uint8_t)FGT.sweep; boomC[FG] = (uint8_t)FGT.boomConc;
	}
	if (TOXGAS >= 0) {
		const int TX = TOXGAS;
		M.hasGasc[TX] = 1; M.gascD[TX] = TXT.split; M.gascF[TX] = TXT.fade; lifeK[TX] = (float)TXT.life; igniteOf[TX] = (float)TXT.ignite; ignCOf[TX] = (uint8_t)TXT.minConc; sweepOf[TX] = (uint8_t)TXT.sweep;
	}
}

void World::markRect(int x0, int y0, int x1, int y1) {
	if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 >= W) x1 = W - 1; if (y1 >= H) y1 = H - 1;
	const int cxa = x0 / 32, cxb = x1 / 32, cya = y0 / 32, cyb = y1 / 32;
	for (int cy = cya; cy <= cyb; cy++) for (int cx = cxa; cx <= cxb; cx++) {
		const int c = cy * CW + cx; if (c < 0 || c >= NC) continue; // 원본: 배열 밖 쓰기는 무시됨
		const int bx0 = cx * 32, by0 = cy * 32, bx1 = bx0 + 31, by1 = by0 + 31;
		const int a = x0 > bx0 ? x0 : bx0, b = y0 > by0 ? y0 : by0, d = x1 < bx1 ? x1 : bx1, e = y1 < by1 ? y1 : by1;
		if (a < nx0[c]) nx0[c] = (int16_t)a; if (b < ny0[c]) ny0[c] = (int16_t)b;
		if (d > nx1[c]) nx1[c] = (int16_t)d; if (e > ny1[c]) ny1[c] = (int16_t)e;
	}
}

void World::wake(int x, int y) {
	const int x0 = x - 1, y0 = y - 1, x1 = x + 1, y1 = y + 1;
	if (x0 >= 0 && y0 >= 0 && x1 < W && y1 < H) {
		const int cx = x0 >> 5, cy = y0 >> 5;
		if ((x1 >> 5) == cx && (y1 >> 5) == cy) {
			const int c = cy * CW + cx;
			if (x0 < nx0[c]) nx0[c] = (int16_t)x0; if (y0 < ny0[c]) ny0[c] = (int16_t)y0;
			if (x1 > nx1[c]) nx1[c] = (int16_t)x1; if (y1 > ny1[c]) ny1[c] = (int16_t)y1;
			return;
		}
	}
	markRect(x0, y0, x1, y1);
}

void World::setCell(int x, int y, int m, int c) {
	const int i = y * W + x;
	const bool o3 = kindOf[mat[i]] == 3, n3 = kindOf[m] == 3;
	if (o3 && !n3 && broken.size() < 4000) broken.push_back(i);
	if (!crackCarve && crackOf[mat[i]] && m != mat[i] && cracks.size() < 2000) { cracks.push_back(i); cracks.push_back(mat[i]); }
	if (o3 != n3) tileDirty[(y >> 6) * TW + (x >> 6)] = 1;
	stainA[i] = 0; fallN[i] = 0; creep[i] = 0;
	rowVer[y]++; mat[i] = (uint8_t)m; burn[i] = 0; fireT[i] = 0; elec[i] = 0; vel[i] = 0; dir[i] = 0; hv[i] = 0; shade[i] = (uint8_t)trunc32(rnd() * 255);
	if (lifeMax[m]) {
		if (lifeK[m] != 1) { int v = std::min(65535, trunc32(rint(lifeMin[m], lifeMax[m]) * (double)lifeK[m])); life[i] = (uint16_t)(v ? v : 1); }
		else life[i] = (uint16_t)rint(lifeMin[m], lifeMax[m]);
	} else life[i] = 0;
	conc[i] = (uint8_t)(c >= 0 && SOLU[m] ? c : ((kindOf[m] == 0 && m != AIR) || SOLU[m]) ? 255 : 0);
	stamp[i] = (uint8_t)curStamp;
	wake(x, y);
}

void World::swapc(int i, int j, int xi, int yi, int xj, int yj) {
	rowVer[yi]++; rowVer[yj]++;
	std::swap(mat[i], mat[j]); std::swap(life[i], life[j]); std::swap(conc[i], conc[j]); std::swap(burn[i], burn[j]); std::swap(fireT[i], fireT[j]);
	std::swap(elec[i], elec[j]); std::swap(shade[i], shade[j]); std::swap(vel[i], vel[j]); std::swap(dir[i], dir[j]);
	std::swap(hv[i], hv[j]); std::swap(fallN[i], fallN[j]); std::swap(creep[i], creep[j]);
	stamp[i] = (uint8_t)curStamp; stamp[j] = (uint8_t)curStamp;
	wake(xi, yi); wake(xj, yj);
}

static inline bool o2kind(const World &w, int t) { return (w.kindOf[t] == 0 && !w.SMOKY[t]) || w.kindOf[t] == 4; }

bool World::ignite(int x, int y) {
	const int i = y * W + x, m = mat[i];
	if (stainA[i] > 40 && stainM[i] == WATER_ID) return false;
	if (needsO2[m]) {
		bool o2 = false; const int ds[4] = { -1, 1, -W, W };
		for (int d : ds) { const int jj = i + d; if (jj >= 0 && jj < S && o2kind(*this, mat[jj])) { o2 = true; break; } }
		if (!o2) return false;
	}
	if (igniteOf[m] > 0 && burn[i] == 0 && conc[i] >= ignCOf[m]) { burn[i] = (uint16_t)rint(burnMin[m], burnMax[m]); fireT[i] = fireTOf[m]; wake(x, y); if (recordEvents) ev("불붙음: " + nm(m)); return true; }
	return false;
}

bool World::heatNeighbor(int x, int y, bool isFlame) {
	const int nx = x + rint(-1, 1), ny = y + rint(-1, 1);
	if (nx < 0 || ny < 0 || nx >= W || ny >= H || (nx == x && ny == y)) return false;
	const int j = ny * W + nx, nmv = mat[j];
	if (quenchOf[nmv] > 0 && rnd() < quenchOf[nmv] * (isFlame ? 1 : 0.6)) {
		if (heatToOf[nmv] >= 0 && rnd() < (isFlame ? 0.6 : 0.25)) { setCell(nx, ny, heatToOf[nmv]); if (recordEvents) ev(nm(nmv) + "이(가) 끓어 " + nm(heatToOf[nmv])); }
		ev(isFlame ? "물이 불꽃을 끔" : "물이 타는 것을 끔");
		return true;
	}
	if (igniteOf[nmv] > 0 && burn[j] == 0) { if (rnd() < igniteOf[nmv]) ignite(nx, ny); return false; }
	if (heatToOf[nmv] >= 0 && quenchOf[nmv] == 0 && rnd() < heatPOf[nmv]) {
		if (recordEvents) ev(nm(nmv) + " → " + nm(heatToOf[nmv]) + " (열)");
		setCell(nx, ny, heatToOf[nmv]);
	}
	return false;
}

bool World::liqPocket(int b, int bx) {
	if (b + W >= S) return false;
	auto o = [&](int c) { return kindOf[c] == 0 || kindOf[c] == 2 || kindOf[c] == 4; };
	return !(o(mat[b + W]) || (bx > 0 && o(mat[b - 1])) || (bx + 1 < W && o(mat[b + 1])));
}

bool World::canFallInto(int m, int d) {
	const int kd = kindOf[d];
	if (riseOf[d] > 0) return false;   // 기포 칸으로는 떨어져 들어가지 않는다(기포는 스스로 정한 빠르기로만 떠오름)
	if (kd == 0 || kd == 4) return true;
	if (kd == 2 && densOf[m] > densOf[d] && !(MIXG[m] && MIXG[d])) return rnd() < 0.26;
	return false;
}

bool World::near(int x, int y, int m, int r) {
	for (int yy = y - r; yy <= y + r; yy++) for (int xx = x - r; xx <= x + r; xx++) if (xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] == m) return true;
	return false;
}
void World::blobSet(int cx, int cy, int r, int from, int to) {
	for (int yy = cy - r; yy <= cy + r; yy++) for (int xx = cx - r; xx <= cx + r; xx++) {
		if (xx < 0 || yy < 0 || xx >= W || yy >= H || (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) > r * r + r) continue;
		if (mat[yy * W + xx] == from) setCell(xx, yy, to);
	}
}

bool World::tryReact(int i, int x, int y, int nx, int ny, bool fastOnly) {
	const int m = mat[i], j = ny * W + nx, mb = mat[j];
	if (mb >= M.N || m >= M.N) return false;
	const std::vector<Reaction> &list = M.RX[(size_t)m * M.N + mb];
	if (list.empty()) return false;
	for (size_t q = 0; q < list.size(); q++) {
		const Reaction &r = list[q];
		if (fastOnly && !r.fast) continue;
		if (r.dir) { const bool bBelow = ny > y; if ((r.dir == 1) != (r.flip ? !bBelow : bBelow) || ny == y) continue; }
		if (r.minAge && lifeMax[m] && life[i] > lifeMax[m] * (1 - r.minAge)) continue;
		if (r.cat >= 0 && !near(x, y, r.cat, 2 * RES) && !near(nx, ny, r.cat, 2 * RES)) continue;
		wake(x, y);
		if (rnd() >= (r.swap ? r.p : r.p * (SOLU[m] ? conc[i] / 255.0 : 1) * (SOLU[mb] ? conc[j] / 255.0 : 1))) continue;
		if (r.swap) { swapc(i, j, x, y, nx, ny); ev(r.name); return true; }
		if (r.hasBlob) { const int R1 = r.blob0 * RES, R2 = r.blob1 * RES; if (R1) blobSet(x, y, R1, m, r.oa); if (R2) blobSet(nx, ny, R2, mb, r.ob); }
		if (r.oa != m && mat[i] == m) setCell(x, y, r.oa);
		if (r.ob != mb && mat[j] == mb) setCell(nx, ny, r.ob);
		if (r.lonely && kindOf[r.ob] == 3) { const bool L = nx > 0 && mat[j - 1] == r.ob, Rr = nx + 1 < W && mat[j + 1] == r.ob; if (!L && !Rr) setCell(nx, ny, mb); }
		ev(r.name);
		return mat[i] != m;
	}
	return false;
}

void World::dilute(int i, int x, int y, int m) {
	const int q = trunc32(rnd() * 4), nx = x + (q == 0 ? -1 : q == 1 ? 1 : 0), ny = y + (q == 2 ? -1 : q == 3 ? 1 : 0);
	if (nx < 0 || ny < 0 || nx >= W || ny >= H) return;
	const int j = ny * W + nx, d = mat[j], c = conc[i];
	if (d == WATER_ID) {
		if (c >= 2 * CTH) { if (rnd() < 0.06) { const int h = c >> 1; setCell(nx, ny, m, h); conc[i] = (uint8_t)(c - h); wake(x, y); } }
		else if (c < CTH && rnd() < 0.004) { setCell(x, y, WATER_ID); }
	} else if (d == m && conc[j] != c) {
		if (c < CTH && c + conc[j] <= 255 && rnd() < 0.3) { conc[j] = (uint8_t)(conc[j] + c); setCell(x, y, WATER_ID); return; }
		if (rnd() < 0.3) { const int t = c + conc[j], h = t >> 1; conc[i] = (uint8_t)(t - h); conc[j] = (uint8_t)h; wake(x, y); }
	}
}

// 기체 한 칸 (원본 stepCell의 `if (k === 0)` 부분)
void World::stepGas(int i, int x, int y, int m, int K) {
	wake(x, y);
	if (lifeMax[m]) {
		bool die;
		if (K == 1) { life[i] = (uint16_t)(life[i] - 1); die = life[i] == 0 && true; if (life[i] == 65535) die = false; }
		else { if (life[i] <= 2) { life[i] = 0; die = true; } else { life[i] -= 2; die = false; } }
		if (die) {
			setCell(x, y, rnd() < expirePOf[m] * conc[i] / 255.0 ? expireToOf[m] : AIR);
			if (mat[i] != AIR && recordEvents) ev(nm(m) + "이(가) 식어 " + nm(mat[i]));
			return;
		}
	}
	if (ALT_GAS) { altGas(i, x, y, m); return; }
	if (burn[i] == 0) {
		const double gD = M.hasGasc[m] ? M.gascD[m] : M.gascD[AIR], gF = M.hasGasc[m] ? M.gascF[m] : M.gascF[AIR];
		const int r = trunc32(rnd() * 4), nx = x + (r == 0 ? -1 : r == 1 ? 1 : 0), ny = y + (r == 2 ? -1 : r == 3 ? 1 : 0);
		if (gF > 0 && rnd() < gF * K) { if (conc[i] <= 1) { setCell(x, y, AIR); return; } conc[i]--; }
		if (nx >= 0 && ny >= 0 && nx < W && ny < H) {
			const int j = ny * W + nx, d = mat[j];
			if (d == AIR && conc[i] >= 2 * CMIN && rnd() < gD * K * (m == SOOT ? smokeK * smokeK : 1)) { const int c = conc[i]; const uint16_t lf = life[i]; setCell(nx, ny, m); conc[j] = (uint8_t)(c >> 1); conc[i] = (uint8_t)(c - (c >> 1)); life[j] = lf; return; }
			if (d == m) {
				if (conc[i] < CMIN && conc[i] + conc[j] <= 255) { conc[j] = (uint8_t)(conc[j] + conc[i]); setCell(x, y, AIR); return; }
				const int t = conc[i] + conc[j]; conc[i] = (uint8_t)(t >> 1); conc[j] = (uint8_t)(t - (t >> 1));
			}
		}
	}
	if (M.hasGlift[m]) {
		velUsed = frame;
		if (m == SOOT) { smokeCnt++; if (smokeK < 1 && rnd() < (1 - smokeK) * 0.012 * K) { setCell(x, y, AIR); return; } }
		const int gi = trunc32(y / (double)VS) * VGW + trunc32(x / (double)VS);
		GDA[gi] = (float)(GDA[gi] + (double)conc[i] * K);
		const double hot = lifeMax[m] ? std::min(1.0, life[i] / (lifeMax[m] * (double)lifeK[m])) : 0;
		const double fx = x / (double)VS - 0.5, fy = y / (double)VS - 0.5;
		const int ix = fx < 0 ? 0 : trunc32(fx), iy = fy < 0 ? 0 : trunc32(fy);
		const double tx = fx - ix < 0 ? 0 : fx - ix, ty = fy - iy < 0 ? 0 : fy - iy;
		const int g0 = iy * VGW + ix;
		const double fu = ((double)VU[g0] * (1 - tx) + (double)VU[g0 + 1] * tx) * (1 - ty) + ((double)VU[g0 + VGW] * (1 - tx) + (double)VU[g0 + VGW + 1] * tx) * ty;
		const double fv = ((double)VV[g0] * (1 - tx) + (double)VV[g0 + 1] * tx) * (1 - ty) + ((double)VV[g0 + VGW] * (1 - tx) + (double)VV[g0 + VGW + 1] * tx) * ty;
		const double jt = M.gjit[m] ? M.gjit[m] : 0.7, fl = M.gflw[m] ? M.gflw[m] : 1;
		const double sp = M.gspd[m] ? M.gspd[m] : 1;
		const double SQ = K == 2 ? 1.4142 : 1;
		if (M.glat[m]) {
			const SootTune &SP = m == SOOT ? ST : SMK; const double lt = SP.lat, sj = SP.jit, dv = DV[gi];
			double bx = hv[i] + K * fu * lt + (rnd() - 0.5) * sj * lt * SQ;
			double by = vel[i] + K * ((fv - dv) * lt + dv - SP.lift * hot * hot) + (rnd() - 0.5) * sj * lt * SQ;
			hv[i] = (float)bx; vel[i] = (float)by;
		}
		const double dm = jt > 1 ? (K == 2 ? 0.36 : 0.6) : 1;
		double ax, ay;
		if (M.glat[m]) ax = hv[i]; else { ax = hv[i] * dm + (K * fu * fl + (rnd() - 0.5) * jt * SQ) * sp; }
		if (M.glat[m]) ay = vel[i]; else { ay = vel[i] * dm + (K * (fv * fl - (SMOKY[m] ? 0.35 * hot * hot : M.glift[m])) + (rnd() - 0.5) * jt * SQ) * sp; }
		const double CAP = 2 + K; if (ax > CAP) ax = CAP; else if (ax < -CAP) ax = -CAP; if (ay > CAP) ay = CAP; else if (ay < -CAP) ay = -CAP;
		int ci = i, cx = x, cy = y;
		for (int n = 0; n < K; n++) {
			int mx = 0, my = 0; if (ax >= 1) { mx = 1; ax -= 1; } else if (ax <= -1) { mx = -1; ax += 1; } if (ay >= 1) { my = 1; ay -= 1; } else if (ay <= -1) { my = -1; ay += 1; }
			if (!mx && !my) break;
			int nx = cx + mx, ny = cy + my;
			if (!gFree(nx, ny)) {
				if (my && gFree(cx + (mx ? mx : (rnd() < 0.5 ? -1 : 1)), cy)) { nx = cx + (mx ? mx : (nx == cx ? (rnd() < 0.5 ? -1 : 1) : mx)); ny = cy; }
				else if (mx && gFree(cx, ny)) { nx = cx; }
				else { nx = -1; }
			}
			if (nx < 0 && SMOKY[m] && rnd() < (m == SOOT ? ST : SMK).scatter) {
				const int r0 = trunc32(rnd() * 8); for (int q = 0; q < 8; q++) { const int d = (r0 + q) & 7, tx2 = cx + DX8[d], ty2 = cy + DY8[d]; if (gFree(tx2, ty2)) { nx = tx2; ny = ty2; break; } }
			}
			if (nx < 0 && MERGE_GAS && rnd() < 0.5) {
				const int tx2 = cx + mx, ty2 = cy + my;
				if (tx2 >= 0 && ty2 >= 0 && tx2 < W && ty2 < H) { const int j = ty2 * W + tx2; if (mat[j] == m && burn[j] == 0 && conc[j] + conc[ci] <= 255) { const int cs = conc[j] + conc[ci]; int lv = trunc32(((double)life[j] * conc[j] + (double)life[ci] * conc[ci]) / cs); life[j] = (uint16_t)(lv ? lv : 1); conc[j] = (uint8_t)cs; setCell(cx, cy, AIR); return; } }
			}
			if (nx < 0 && M.gjit[m]) {
				int tx2 = cx + mx, ty2 = cy + my, kk = 0; while (kk < 6 && tx2 >= 0 && ty2 >= 0 && tx2 < W && ty2 < H && mat[ty2 * W + tx2] == m) { tx2 += mx; ty2 += my; kk++; }
				if (kk > 0 && gFree(tx2, ty2)) { nx = tx2; ny = ty2; }
			}
			if (nx >= 0 && gFree(nx, ny)) {
				const int j = ny * W + nx;
				if (conc[ci] >= 2 * CMIN && M.hasGspl[m] && rnd() < M.gspl[m]) { const int c = conc[ci]; const uint16_t lf = life[ci]; setCell(nx, ny, m); conc[j] = (uint8_t)(c >> 1); conc[ci] = (uint8_t)(c - (c >> 1)); life[j] = lf; hv[j] = (float)ax; vel[j] = (float)ay; fallN[j] = fallN[ci]; }
				else if (conc[ci] >= 2 * CMIN && !M.hasGspl[m]) { rnd(); swapc(ci, j, cx, cy, nx, ny); ci = j; cx = nx; cy = ny; } // 원본: rnd() < undefined 는 거짓(난수는 소비)
				else { swapc(ci, j, cx, cy, nx, ny); ci = j; cx = nx; cy = ny; }
			} else { ax *= 0.5; ay *= 0.5; break; }
		}
		hv[ci] = (float)ax; vel[ci] = (float)ay;
		return;
	}
	if (M.hasGprob[m]) {
		if (m == SOOT) { smokeCnt++; if (smokeK < 1 && rnd() < (1 - smokeK) * 0.012) { setCell(x, y, AIR); return; } }
		const double *q = M.gprob[m]; if (rnd() * 101 >= q[0]) return;
		auto can = [&](int xx, int yy) -> bool {
			if (xx < 0 || yy < 0 || xx >= W || yy >= H) return false; const int t = mat[yy * W + xx]; if (t == AIR) return true;
			if (kindOf[t] != 0 || t == m) return false; return rnd() * 101 > 74 && densOf[t] > densOf[m];
		};
		if (rnd() * 101 < q[1] && can(x, y - 1)) { swapc(i, i - W, x, y, x, y - 1); return; }
		if (rnd() * 101 < q[2]) {
			const int d = dir[i] ? dir[i] : (rnd() < 0.5 ? -1 : 1);
			if (can(x + d, y)) { swapc(i, i + d, x, y, x + d, y); dir[i + d] = (int8_t)d; return; }
			if (can(x - d, y)) { swapc(i, i - d, x, y, x - d, y); dir[i - d] = (int8_t)-d; return; }
		}
		if (rnd() * 101 < q[3] && y + 1 < H && mat[i + W] == AIR) { swapc(i, i + W, x, y, x, y + 1); return; }
		return;
	}
	const bool lightG = densOf[m] < 0.8;
	if (rnd() >= (lightG ? 1 : m == TOXGAS ? TXT.move : 0.5)) return;
	const int up = densOf[m] > densOf[AIR] ? 1 : -1;
	if (lightG && y > 1 && rnd() < 0.5) {
		const int sx = rnd() < 0.6 ? (rnd() < 0.5 ? -1 : 1) : 0, nx = x + sx;
		if (nx >= 0 && nx < W && mat[(y - 1) * W + nx] == AIR && (sx == 0 || mat[i + sx] == AIR)) { swapc(i, i - W + sx, x, y, nx, y - 1); return; }
	}
	gM = m; gUp = up;
	if (gasInto(x, y + up)) { swapc(i, i + up * W, x, y, x, y + up); return; }
	int d = dir[i] ? dir[i] : (rnd() < 0.5 ? -1 : 1);
	if (gasInto(x + d, y)) { swapc(i, i + d, x, y, x + d, y); dir[i + d] = (int8_t)d; return; }
	if (gasInto(x - d, y)) { swapc(i, i - d, x, y, x - d, y); dir[i - d] = (int8_t)-d; return; }
	if (up > 0) {
		for (int s : { d, -d }) {
			int nx = x + s, k = 1;
			const double KM = m == TOXGAS ? TXT.scan : 8; while (k <= KM && nx >= 0 && nx < W && mat[y * W + nx] == m) { nx += s; k++; }
			if (k > 1 && k <= KM && nx >= 0 && nx < W && mat[y * W + nx] == AIR) { swapc(i, y * W + nx, x, y, nx, y); dir[y * W + nx] = (int8_t)s; return; }
		}
	}
	dir[i] = (int8_t)d;
	const int dn = y - up; if (dn >= 0 && dn < H && mat[dn * W + x] == AIR && rnd() < (up < 0 ? 0.9 : 0.12)) swapc(i, i - up * W, x, y, x, dn);
}

void World::stepCell(int x, int y) {
	const int i = y * W + x;
	int m = mat[i];
	if (m == AIR) return;
	const int k = kindOf[m];
	if (k == 3 && !ANYA[m] && !burn[i] && !elec[i] && !hotOf[m]) return;
	int K = 1;
	if (k == 0 && HALF_GAS && M.hasGlift[m] && burn[i] == 0 && !elec[i] && !ALT_GAS) { fallN[i] ^= 1; if (fallN[i]) { wake(x, y); if (m == SOOT) smokeCnt++; return; } K = 2; }

	if (SOLU[m]) { dilute(i, x, y, m); if (mat[i] != m) return; }
	// 1) 반응 표
	{
		const int nx = x + rint(-1, 1), ny = y + rint(-1, 1);
		if (nx >= 0 && ny >= 0 && nx < W && ny < H && (nx != x || ny != y)) {
			if (tryReact(i, x, y, nx, ny)) return;
		}
		if (hasFast[m]) for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
			const int ax = x + dx, ay = y + dy;
			if ((dx || dy) && ax >= 0 && ay >= 0 && ax < W && ay < H && M.RXA[(size_t)m * M.N + mat[ay * W + ax]] && tryReact(i, x, y, ax, ay, true)) return;
		}
	}
	// 2) 전기
	if (elec[i] > 0) {
		elec[i]--; wake(x, y);
		const int nx = x + rint(-1, 1), ny = y + rint(-1, 1);
		if (nx >= 0 && ny >= 0 && nx < W && ny < H) {
			const int nmv = mat[ny * W + nx];
			if (igniteOf[nmv] > 0 && rnd() < 0.25) { if (ignite(nx, ny)) ev("감전으로 불붙음"); }
		}
		if (heatToOf[m] >= 0 && rnd() < 0.003) { setCell(x, y, heatToOf[m]); if (recordEvents) ev("감전된 " + nm(m) + "이(가) 끓음"); return; }
	}
	// 3) 타는 중
	if (burn[i] > 0) {
		wake(x, y);
		if (ALT_FIRE) {   // v39 산소: 바로 위 세 칸 중 빈 곳(공기·기체·불꽃)이 있으면 불 세기를 다시 채우고, 막혔으면 1씩 줄어 0이 되면 꺼짐
			if (!fireT[i]) fireT[i] = fireTOf[m];
			if (needsO2[m]) {
				bool o2 = false;
				if (y > 0) for (int dx = -1; dx <= 1; dx++) { const int xx = x + dx; if (xx < 0 || xx >= W) continue; if (o2kind(*this, mat[i - W + dx])) { o2 = true; break; } }
				if (o2) fireT[i] = fireTOf[m]; else if (--fireT[i] == 0) { burn[i] = 0; ev("산소가 없어 꺼짐"); return; }
			}
		}
		else if (needsO2[m] && (frame + i) % 4 == 0) {
			bool o2 = false; const int ds[4] = { -1, 1, -W, W };
			for (int d : ds) { const int jj = i + d; if (jj >= 0 && jj < S && o2kind(*this, mat[jj])) { o2 = true; break; } }
			if (!o2 && rnd() < 0.35) { burn[i] = 0; ev("산소가 없어 꺼짐"); return; }
		}
		if (stainA[i] > 40 && stainM[i] == WATER_ID) { burn[i] = 0; ev("젖어서 꺼짐"); return; }
		if (ALT_FIRE) { const double pt = fireT[i] / 100.0; if ((rnd() < pt && heatNeighbor(x, y, false)) || (rnd() < pt && heatNeighbor(x, y, false))) { burn[i] = 0; return; } }   // 불 세기만큼 옆으로 번짐
		else if (heatNeighbor(x, y, false) || heatNeighbor(x, y, false)) { burn[i] = 0; return; }
		if (k == 3 && rnd() < 0.6) {
			const int R3 = 3 * RES, dx = trunc32(rnd() * (2 * R3 + 1)) - R3, dy = trunc32(rnd() * (2 * R3 + 1)) - R3, nx = x + dx, ny = y + dy, dd = std::max(std::abs(dx), std::abs(dy));
			const int j = ny * W + nx;
			if (nx >= 0 && ny >= 0 && nx < W && ny < H && kindOf[mat[j]] == 3 && burn[j] == 0 && !(stainM[j] == WATER_ID && stainA[j] > 0)) { const int cap = 255 - dd * 40; if (cap > 0) { stainA[j] = (uint8_t)std::min(cap, (stainM[j] == FIRE ? stainA[j] : 0) + 70); stainM[j] = (uint8_t)FIRE; } }
		}
		{ const int gk = trunc32(y / (double)VS) * VGW + trunc32(x / (double)VS); DV[gk] = (float)(DV[gk] - ST.burnHeat); }
		if (k == 0) {
			const int R = sweepOf[m] * RES;
			for (int q = 0; q < 14; q++) {
				const int nx = x + trunc32(rnd() * (2 * R + 1)) - R, ny = y + trunc32(rnd() * (2 * R + 1)) - R;
				if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue; const int j = ny * W + nx;
				if (kindOf[mat[j]] == 0 && igniteOf[mat[j]] > 0 && burn[j] == 0 && conc[j] >= ignCOf[mat[j]]) { burn[j] = (uint16_t)rint(burnMin[mat[j]], burnMax[mat[j]]); wake(nx, ny); }
			}
		}
		if (y > 0 && rnd() < 0.35) {
			const int a = mat[i - W];
			if (a == AIR) setCell(x, y - 1, FIRE);
			else if (kindOf[a] == 0 && (igniteOf[a] == 0 || conc[i - W] < ignCOf[a])) { if (y > 1 && mat[i - 2 * W] == AIR) swapc(i - W, i - 2 * W, x, y - 1, x, y - 2); else if (rnd() < 0.3) setCell(x, y - 1, AIR); if (mat[i - W] == AIR) setCell(x, y - 1, FIRE); }
		}
		if (smokeOf[m] > 0 && y > 1 && rnd() < smokeOf[m] * smokeK * ST.rate) {
			const int sx = x + trunc32(rnd() * 3) - 1;
			if (sx >= 0 && sx < W) { const int j = i - W + sx - x; if (mat[j] == AIR) setCell(sx, y - 1, SOOT); else if (kindOf[mat[j]] == 4 && y > 2 && mat[j - W] == AIR) setCell(sx, y - 2, SOOT); }
		}
		burn[i]--;
		if (burn[i] == 0) {
			if (explR[m] && (k != 0 || conc[i] >= boomC[m])) explQueue.push_back({ x, y, (double)explR[m], (double)explP[m], nm(m) });
			else if (k == 0) { setCell(x, y, FIRE); return; }
			if (recordEvents) ev("다 탐: " + nm(m));
			setCell(x, y, burnToOf[m]);
			return;
		}
	}
	// 3-1) 늘 뜨거운 물질
	if (hotOf[m]) {
		{
			auto busy = [&](int c) { return c != m && (kindOf[c] != 3 || heatToOf[c] >= 0 || igniteOf[c] > 0); };
			if ((y > 0 && busy(mat[i - W])) || (y + 1 < H && busy(mat[i + W])) || (x > 0 && busy(mat[i - 1])) || (x + 1 < W && busy(mat[i + 1]))) wake(x, y);
		}
		if (heatNeighbor(x, y, true) && coolToOf[m] >= 0 && rnd() < 0.3) { setCell(x, y, coolToOf[m]); if (recordEvents) ev(nm(m) + "이(가) 식어 " + nm(coolToOf[m])); return; }
		if (y > 0 && mat[i - W] == AIR && rnd() < 0.02) setCell(x, y - 1, FIRE);
	}
	// 4) 움직임
	if (k == 3) return;
	if (k == 4) {
		wake(x, y);
		if (heatNeighbor(x, y, true)) { setCell(x, y, rnd() < 0.5 ? STEAM : AIR); return; }
		if (ALT_GAS) { altFire(i, x, y, m); return; }
		life[i] = (uint16_t)(life[i] - 1);
		if (life[i] == 0) { setCell(x, y, rnd() < ST.endRate * smokeK ? SOOT : AIR); return; }
		{ const int gk = trunc32(y / (double)VS) * VGW + trunc32(x / (double)VS); DV[gk] = (float)(DV[gk] - ST.heat); velUsed = frame; }
		const int fgk = trunc32(y / (double)VS) * VGW + trunc32(x / (double)VS); const double fu = VU[fgk];
		int nx;
		if (fu > 0.4 && rnd() < 0.5) nx = x + 1;
		else if (fu < -0.4 && rnd() < 0.5) nx = x - 1;
		else nx = x + rint(-1, 1);
		const int ny = y - (rnd() < 0.7 ? 1 : 0);
		if (nx >= 0 && ny >= 0 && nx < W) { const int j = ny * W + nx; if (j != i && kindOf[mat[j]] == 0 && mat[j] == AIR) swapc(i, j, x, y, nx, ny); }
		return;
	}
	if (k == 0) { stepGas(i, x, y, m, K); return; }
	if (k == 2 && riseOf[m] > 0) { bubbleStep(i, x, y, m); return; }
	// 가루·액체
	if (k == 2 && m != LAVA_ID && rnd() < 0.08) {
		const int r4 = trunc32(rnd() * 3), j = r4 == 0 ? (y + 1 < H ? i + W : -1) : r4 == 1 ? (x > 0 ? i - 1 : -1) : (x + 1 < W ? i + 1 : -1);
		if (j >= 0 && kindOf[mat[j]] == 3) { stainM[j] = (uint8_t)m; stainA[j] = 255; }
	}
	if (k == 2) { liquidStep(i, x, y, m); return; }
	if (k == 1 && y > 0) { const int a = mat[i - W]; if (kindOf[a] == 2 && densOf[a] > densOf[m]) { if (rnd() < 0.35) swapc(i, i - W, x, y, x, y - 1); else wake(x, y); return; } }
	const bool pocket = k == 1 && y + 2 < H && kindOf[mat[i + W]] == 2 && (liqPocket(i + W, x) || !underSurface(i + W));
	// 수면 위 더미 속 물 위에 얹힌 가루: 물을 위로 밀어 올리지 않고, 같은 줄 더미 바깥으로 빼낸다. 그 뒤 가루가 그 자리로 내려앉음
	if (pocket && usExit >= 0 && densOf[m] > densOf[mat[i + W]] && rnd() < 0.2) { const int ex = usExit % W, ey = usExit / W; swapc(i + W, usExit, x, y + 1, ex, ey); swapc(i, i + W, x, y, x, y + 1); return; }
	if (!pocket && y + 1 < H && canFallInto(m, mat[i + W])) {
		if (stickOf[m] > 0 && vel[i] == 0 && ((y > 0 && kindOf[mat[i - W]] == 3) || (x > 0 && kindOf[mat[i - 1]] == 3) || (x + 1 < W && kindOf[mat[i + 1]] == 3)) && rnd() < stickOf[m]) return;
		double v = vel[i];
		if (k == 1 && v < 1 && rnd() < 0.05) { wake(x, y); return; }
		v += 0.25 * gravOf[m]; if (v > 12) v = 12;
		int ci = i + W, cy = y + 1, cx = x;
		if (kindOf[mat[ci]] == 2) { swapc(i, ci, x, y, x, cy); vel[ci] = 0.3f; return; }
		swapc(i, ci, x, y, x, cy); vel[ci] = (float)v;
		if (k == 2) dir[ci] = 0;
		int dx = 0;
		for (double extra = v - 1; extra > 0 && cy + 1 < H; extra -= 2) {
			const double h = hv[ci];
			if (h >= 1 || h <= -1) dx = h > 0 ? 1 : -1;
			else if (rnd() < 0.5) { const double r = rnd(); dx = r < 0.125 ? -1 : r < 0.25 ? 1 : 0; }
			const int nx = cx + dx; if (nx < 0 || nx >= W) break;
			const int j = (cy + 1) * W + nx;
			if (!canFallInto(m, mat[j]) || kindOf[mat[j]] == 2 || (dx && kindOf[mat[cy * W + nx]] == 3)) break;
			swapc(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
		}
		return;
	}
	if (k == 1 && !pocket && y + 1 < H && kindOf[mat[i + W]] == 2 && densOf[m] > densOf[mat[i + W]]) wake(x, y);   // 물 위 가루는 확률로 못 가라앉았을 뿐 → 다음에 다시
	const double vHit = vel[i]; vel[i] = 0;
	const int below = y + 1 < H ? mat[i + W] : -1; const bool belowFalling = below >= 0 && kindOf[below] == 2 && vel[i + W] > 0;
	if (k == 2 && vHit >= 0.25 * gravOf[m] && belowFalling && (int)particles.size() < 6000 * RES * RES) {
		const double a = (rnd() - 0.5) * 2.6, vh = std::min(vHit, 4.5);
		const double pvx = std::sin(a) * vh * 0.35 + hv[i] * 0.5; const double r2 = rnd();
		particles.push_back({ x + 0.5, y + 0.5, pvx, -vh * (0.1 + r2 * 0.25), m, burn[i], conc[i] }); setCell(x, y, AIR); return;
	}
	auto open = [&](int nx) { return nx >= 0 && nx < W && (kindOf[mat[y * W + nx]] == 0 || kindOf[mat[y * W + nx]] == 4); };
	if (k == 2 && !belowFalling) {
		const bool L = open(x - 1), Rr = open(x + 1); const double fl = flowSpdOf[m], dmp = dampOf[m];
		double h = hv[i]; int ci = i, cx = x;
		if (Rr && !L) { h += fl; if (h >= 1) { swapc(ci, ci + 1, cx, y, cx + 1, y); ci++; cx++; h *= dmp; } }
		else if (L && !Rr) { h -= fl; if (h <= -1) { swapc(ci, ci - 1, cx, y, cx - 1, y); ci--; cx--; h *= dmp; } }
		if (h >= 1 || h <= -1) { const int sdx = h > 0 ? 1 : -1; while ((h >= 1 || h <= -1) && open(cx + sdx)) { swapc(ci, ci + sdx, cx, y, cx + sdx, y); ci += sdx; cx += sdx; h *= dmp; if (y + 1 < H && kindOf[mat[ci + W]] == 0) break; } }
		hv[ci] = (float)h;
		if (ci != i) { dir[ci] = 0; return; }
		if (h >= 1 || h <= -1) return;
	}
	if (y + 1 < H && (k == 2 || rnd() < slideOf[m])) {
		const int s0 = rnd() < 0.5 ? -1 : 1;
		for (int t = 0; t < 2; t++) {
			const int dx = t == 0 ? s0 : -s0, nx = x + dx;
			if (nx < 0 || nx >= W) continue;
			const int jj = i + W + dx;
			if (canFallInto(m, mat[jj]) && kindOf[mat[i + dx]] != 3 && !(k == 1 && kindOf[mat[jj]] == 2 && (liqPocket(jj, nx) || !underSurface(jj)))) { swapc(i, jj, x, y, nx, y + 1); if (k == 2) { hv[jj] = (float)dx; dir[jj] = 0; } return; }
		}
	} else if (k == 1 && y + 1 < H && ((x > 0 && canFallInto(m, mat[i + W - 1])) || (x + 1 < W && canFallInto(m, mat[i + W + 1])))) wake(x, y);
	if (k == 2 && dir[i] < 4) { dir[i]++; wake(x, y); }
}

bool World::tryParticle(bool wasFalling, int j, int ci, int cx, int cy, double v, int m) {
	if (wasFalling && !stickOf[m] && kindOf[mat[j]] == 2 && stamp[j] != curStamp && vel[j] > 0 && (int)particles.size() < 6000 * RES * RES) {
		particles.push_back({ cx + 0.5, cy + 0.5, (double)hv[ci], v, m, burn[ci], conc[ci] });
		setCell(cx, cy, AIR); return true;
	}
	return false;
}
bool World::canSide(int m, int nx, int cy) { return nx >= 0 && nx < W && canFallInto(m, mat[cy * W + nx]); }
bool World::sideOK(int m, int nx, int cy) {
	if (!canSide(m, nx, cy)) return false; if (!stickOf[m] || cy + 1 >= H) return true;
	const int j = cy * W + nx; return !canFallInto(m, mat[j + W]) || touchesSolid(j, nx);
}
int World::sameN(int m, int x, int y, int skip1, int skip2) {
	int n = 0;
	for (int dy = -1; dy <= 1; dy++) {
		const int yy = y + dy; if (yy < 0 || yy >= H) continue;
		for (int dx = -1; dx <= 1; dx++) { const int xx = x + dx; if ((!dx && !dy) || xx < 0 || xx >= W) continue; const int q = yy * W + xx; if (q != skip1 && q != skip2 && mat[q] == m) n++; }
	}
	return n;
}
bool World::cohOK(int m, int j, int nx, int ny, int from) {
	if (stickOf[m] > 0) return true;
	const int fx = from % W, fy = from / W, before = sameN(m, fx, fy, j, -1);
	if (before == 0) return true;
	const int after = sameN(m, nx, ny, from, -1), sd = nx > fx ? 1 : -1;
	if (after >= before - 1) {
		if (ny > 0 && mat[from - W] != m && ny + 1 < H && mat[j + W] == m) {
			const bool l = nx > 0 && j - 1 != from && mat[j - 1] == m, r = nx + 1 < W && j + 1 != from && mat[j + 1] == m;
			if (l || r || downhill(m, nx, ny, sd)) return true;
			return rnd() >= std::min(0.97, tensOf[m] * 2.7);
		}
		return true;
	}
	if (downhill(m, nx, ny, sd)) return true;
	const double loss = (double)(before - after) / before;
	return rnd() >= std::min(0.97, tensOf[m] * 2.7 * (after == 0 ? 1 : loss));
}
bool World::cohPull(int i, int x, int y, int m) {
	if (stickOf[m] > 0 || rnd() >= cohOf[m] * 2) return false;
	if (y > 0 && y + 1 < H && mat[i - W] != m && mat[i + W] == m && !(x > 0 && mat[i - 1] == m) && !(x + 1 < W && mat[i + 1] == m) && !downhill(m, x, y, -1) && !downhill(m, x, y, 1)) {
		const int R = COH_R * 2 * RES, s0 = rnd() < 0.5 ? -1 : 1;
		for (int d = 2; d <= R; d++) for (int t = 0; t < 2; t++) {
			const int s = t ? -s0 : s0, xx = x + s * d; if (xx < 0 || xx >= W) continue;
			const int q = y * W + xx; if (mat[q] != m) continue;
			const int a = i + s; if (canFallInto(m, mat[a]) && mat[a + W] == m) { swapc(i, a, x, y, x + s, y); return true; }
			return false;
		}
		return false;
	}
	int n = 0;
	for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) { if (!dx && !dy) continue; const int xx = x + dx, yy = y + dy; if (xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] == m && ++n > 1) return false; }
	const int R = COH_R * RES, s0 = rnd() < 0.5 ? -1 : 1;
	for (int d = 2; d <= R; d++) for (int t = 0; t < 2; t++) {
		const int s = t ? -s0 : s0, xx = x + s * d; if (xx < 0 || xx >= W) continue;
		if (mat[y * W + xx] == m || (y + 1 < H && mat[(y + 1) * W + xx] == m) || (y > 0 && mat[(y - 1) * W + xx] == m)) {
			const int nx = x + s; if (nx < 0 || nx >= W) return false; const int a = y * W + nx;
			if (y + 1 < H && canFallInto(m, mat[a + W])) { if (canFallInto(m, mat[a])) { swapc(i, a + W, x, y, nx, y + 1); return true; } return false; }
			if (canFallInto(m, mat[a])) { swapc(i, a, x, y, nx, y); return true; }
			return false;
		}
	}
	return false;
}
bool World::pTop(int a, int m) { return kindOf[a] == 0 || (kindOf[a] == 1 && densOf[a] < densOf[m]); }
bool World::pLiq(int t, bool lava) { return kindOf[t] == 2 && !stickOf[t] && ((t == LAVA_ID) == lava); }

int World::pressLevel(int i0, int m) {
	if (pMark.empty()) { pMark.assign(S, 0); PQ.assign(PMAX, 0); sMark.assign(S, 0); }
	const bool lava = m == LAVA_ID;
	pStamp++; int qh = 0, qt = 0; PQ[qt++] = i0; pMark[i0] = pStamp; pSrc.clear(); pTgt.clear(); pDeep = i0;
	while (qh < qt) {
		const int q = PQ[qh++], qx = q % W, qy = q / W, qm = mat[q]; sMark[q] = sGen; if (q > pDeep) pDeep = q;
		if (qy > 0 && pTop(mat[q - W], qm)) pSrc.push_back(q);
		for (int k = 0; k < 4; k++) {
			const int nx = k == 0 ? qx - 1 : k == 1 ? qx + 1 : qx, ny = k == 2 ? qy - 1 : k == 3 ? qy + 1 : qy;
			if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue; const int j = ny * W + nx; if (pMark[j] == pStamp) continue;
			const int t = mat[j];
			if (pLiq(t, lava)) { pMark[j] = pStamp; if (qt < PMAX) PQ[qt++] = j; continue; }
			if (k != 3 && kindOf[t] == 0 && ny + 1 < H) {
				const int u = mat[j + W], ku = kindOf[u];
				if (ku == 1 || ku == 3 || (ku == 2 && vel[j + W] <= 0)) { pMark[j] = pStamp; pTgt.push_back(j); }
			}
		}
	}
	if (pSrc.empty() || pTgt.empty()) return 0;
	std::sort(pSrc.begin(), pSrc.end());
	pTgtO.clear(); pTgtP.clear(); for (int t : pTgt) (t >= W && kindOf[mat[t - W]] == 0 ? pTgtO : pTgtP).push_back(t);
	std::sort(pTgtO.begin(), pTgtO.end(), std::greater<int>()); std::sort(pTgtP.begin(), pTgtP.end(), std::greater<int>());
	const int mx = std::max(pTgtO.empty() ? 0 : pTgtO[0], pTgtP.empty() ? 0 : pTgtP[0]);
	const int head = mx / W - pSrc[0] / W, lim = std::max(1, std::min(PMOVE, head));
	int n = 0, a = 0, bo = 0, bp = 0, turn = 0;
	const int nO = (int)pTgtO.size(), nP = (int)pTgtP.size(), nS = (int)pSrc.size();
	while (a < nS && n < lim && (bo < nO || bp < nP)) {
		const bool useO = bp >= nP || (bo < nO && (turn & 1) == 0); turn++;
		const int tI = useO ? pTgtO[bo] : pTgtP[bp], sI = pSrc[a], sy = sI / W, ty = tI / W;
		if (ty < sy + 2) { if (useO) bo = nO; else bp = nP; continue; }
		if (!pLiq(mat[sI], lava) || !pTop(mat[sI - W], mat[sI])) { a++; turn--; continue; }
		if (kindOf[mat[tI]] != 0) { if (useO) bo++; else bp++; turn--; continue; }
		swapc(sI, tI, sI % W, sy, tI % W, ty); vel[tI] = 0; hv[tI] = 0; dir[tI] = 0; wake(sI % W, sy); pLast = tI; n++; a++; if (useO) bo++; else bp++;
	}
	return n;
}

void World::pressSweep() {
	if (pMark.empty()) { pMark.assign(S, 0); PQ.assign(PMAX, 0); sMark.assign(S, 0); }
	int calls = 0; const int rows = std::max(8, H / 10);
	for (int k = (int)pAgain.size() - 1; k >= 0 && calls < 4; k--) {
		if (pAgain.empty()) break;
		const std::pair<int, int> e = pAgain.back(); pAgain.pop_back();
		int i = e.first, m = mat[i];
		if (kindOf[m] != 2 || stickOf[m]) { i = e.second; m = mat[i]; if (kindOf[m] != 2 || stickOf[m]) continue; }
		if (pMark[i] > pStep0) continue;
		calls++; pLast = -1; if (pressLevel(i, m) && pLast >= 0) pAgain.push_front({ pLast, pDeep });
	}
	calls = std::min(calls, 2);
	for (int r = 0; r < rows && calls < 3; r++) {
		const int y = sRow; sRow++; if (sRow >= H) { sRow = 1; sGen++; }
		if (y < 1 || y + 1 >= H) continue; const int b = y * W;
		for (int x = 0; x < W && calls < 3; x++) {
			const int i = b + x, m = mat[i];
			if (kindOf[m] != 2 || stickOf[m] || sMark[i] == sGen || pMark[i] > pStep0 || !pTop(mat[i - W], m)) continue;
			calls++; pLast = -1; if (pressLevel(i, m) && pLast >= 0 && pAgain.size() < 8) pAgain.push_back({ pLast, pDeep });
		}
	}
}

bool World::downhill(int m, int cx, int cy, int s) {
	if (cy + 1 >= H) return false; const double R = spreadOf[m] * 6.0;
	int d = 1, x = cx + s;
	for (; d <= R && x >= 0 && x < W; d++, x += s) {
		const int t = mat[cy * W + x]; if (t == m) continue; const int kk = kindOf[t]; if (kk != 0 && kk != 4) return false; if (canFallInto(m, mat[(cy + 1) * W + x])) return true;
	}
	return false;
}
bool World::sideStep(int m, int nx, int cy, int fx) { if (sideOK(m, nx, cy)) return true; return stickOf[m] > 0 && canSide(m, nx, cy) && cy + 1 < H && mat[(cy + 1) * W + fx] == m; }

double World::cohesion(int i0, int x0, int y0, int m) {
	if (noAnc[i0] == (uint32_t)frame) return 0;
	const int R = COH_LAYERS * RES, SW = 2 * R + 1; int head = 0, tail = 0; cGen++;
	auto vis = [&](int x, int y) { return (y - y0 + R) * SW + (x - x0 + R); };
	if ((int)CV.size() < SW * SW) CV.resize(SW * SW, 0);
	CQ[tail] = i0; CD[tail++] = 0; CV[vis(x0, y0)] = cGen;
	while (head < tail) {
		const int i = CQ[head], d = CD[head++], x = i % W, y = i / W;
		double grip = 0;
		for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
			if (!dx && !dy) continue; const int nx = x + dx, ny = y + dy; if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue;
			const int j = ny * W + nx, t = mat[j], kt = kindOf[t];
			if (kt == 1 || kt == 3) { if (gripOf[t] > grip && !(i == i0 && dy == 1 && dx == 0)) grip = gripOf[t]; }
			else if (t == m && d < R && (dx == 0 || dy == 0) && nx - x0 <= R && x0 - nx <= R && ny - y0 <= R && y0 - ny <= R) {
				const int vv = vis(nx, ny); if (CV[vv] != cGen && tail < 4096) { CV[vv] = cGen; CQ[tail] = j; CD[tail++] = (uint8_t)(d + 1); }
			}
		}
		if (grip > 0) return stickOf[m] * grip * std::pow(0.96, d / (double)RES);
	}
	for (int k = 0; k < tail; k++) noAnc[CQ[k]] = (uint32_t)frame;
	return 0;
}
bool World::isAnchor(int j, int x) {
	const int a = kindOf[mat[j - W]], b = j + W < S ? kindOf[mat[j + W]] : 1, l = x > 0 ? kindOf[mat[j - 1]] : 1, r = x + 1 < W ? kindOf[mat[j + 1]] : 1;
	return a == 1 || a == 3 || b == 1 || b == 3 || l == 1 || l == 3 || r == 1 || r == 3;
}
bool World::solidAt(int j) { const int k = kindOf[mat[j]]; return k == 1 || k == 3; }
bool World::touchesSolid(int j, int x) { return solidAt(j - W) || solidAt(j + W) || (x > 0 && solidAt(j - 1)) || (x + 1 < W && solidAt(j + 1)); }

void World::threadFall(int i, int x, int y, int m, bool held) {
	int k = 0, j = i - W, nA = 0, pq = -1, pd = 0;
	bool root = false;
	while (k < TLIM && j >= W && mat[j] == m) {
		if (isAnchor(j, x)) { root = true; break; }
		else {
			const int s0 = rnd() < 0.5 ? -1 : 1;
			for (int q = 0; q < 2; q++) { const int sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const int c = j + sd; if (pq < 0 && mat[c] == m && stamp[c] != curStamp && !isAnchor(c, nx)) { pq = k + 1; pd = sd; break; } }
		}
		j -= W; k++;
	}
	if (root) {
		bool lip = false;
		for (int sd : { -1, 1 }) {
			for (int d = 1, c = i + sd; d <= 10 * RES && x + d * sd >= 0 && x + d * sd < W && mat[c] == m; d++, c += sd) if (solidAt(c + W)) { lip = true; break; }
			if (lip) break;
		}
		const bool heavy = lip || k >= 8 * RES;
		const bool mL = x > 0 && mat[i - 1] == m, mR = x + 1 < W && mat[i + 1] == m;
		const bool wide = mL ? (x > 1 && mat[i - 2] == m) : (mR && x + 2 < W && mat[i + 2] == m);
		if (!heavy && mL != mR && wide) { vel[i] = 0; wake(x, y); return; }
		if (!heavy) for (int d = 1, b = i + W; d <= 2 * RES; d++) {
			if ((x - d >= 0 && mat[b - d] == m) || (x + d < W && mat[b + d] == m)) { vel[i] = 0; wake(x, y); return; }
		}
		if (rnd() >= std::max(lip ? 0.3 : 0.0, std::min(1.0, (double)(k - 3 * RES) / (12 * RES)))) { vel[i] = 0; wake(x, y); return; }
	} else if (held) {
		if (creep[i] < 1) { wake(x, y); return; } creep[i] -= 1;
	}
	if (nA > 0 && rnd() * (1 + nA * 0.08) > 1) { vel[i] = 0; wake(x, y); return; }
	const bool fre = j >= 0 && k < TLIM && canFallInto(m, mat[j]);
	int cut = k; bool snap = false;
	if (!fre) { if (pq > 0) cut = pq; else { cut = (int)std::floor(k * 0.6); snap = k > 2; } }
	swapc(i, i + W, x, y, x, y + 1);
	for (int q = 1, c = i - W; q <= cut; q++, c -= W) swapc(c, c + W, x, y - q, x, y - q + 1);
	if (!fre && pq > 0) {
		const int t = i - pq * W, ty = y - pq; int c = t, cx = x;
		while (true) {
			const int nx = cx + pd; if (nx < 0 || nx >= W) break; const int n = c + pd;
			if (mat[n] != m || (isAnchor(n, nx) && cx != x)) break; swapc(n, c, nx, ty, cx, ty); c = n; cx = nx; if (std::abs(cx - x) > 24 * RES) break;
		}
	} else if (snap) { const int r = i - (cut + 1) * W; creep[r] = -1; wake(x, y - cut - 1); }
	else if (fre && k >= 2 && !held && nA == 0) {
		for (int n = 0; n < 3 && k - n >= 2; n++) {
			const int t = i - (k - 1 - n) * W, ty = y - k + 1 + n;
			if (mat[t] == m && !(x > 0 && mat[t - 1] == m) && !(x + 1 < W && mat[t + 1] == m)) {
				const int s0 = rnd() < 0.5 ? -1 : 1; bool done = false;
				for (int r = 0, b = i + W; r < k - n - 1 && !done && r < 4 * RES; r++, b -= W)
					for (int q = 0; q < 2; q++) {
						const int sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
						if (mat[b + sd] == AIR && (r == 0 || mat[b + sd + W] == m)) { const uint8_t sh = shade[t], tc = conc[t]; setCell(x, ty, AIR); setCell(nx, y + 1 - r, m, tc); shade[b + sd] = sh; done = true; break; }
					}
				if (!done) break;
			} else break;
		}
	}
	vel[i + W] = 0;
}
void World::recoil(int i, int x, int y, int m) {
	int b = i, by = y;
	for (int n = 0; n < 2; n++) {
		if (by < 1 || mat[b - W] != m || !(by + 1 < H && canFallInto(m, mat[b + W]))) { creep[b] = 0; return; }
		int t = b - W, ty = by - 1; while (ty > 0 && mat[t - W] == m && !isAnchor(t, x)) { t -= W; ty--; }
		int dst = -1, dx = 0, dy = 0; const int s0 = rnd() < 0.5 ? -1 : 1;
		for (int q = 0; q < 4 && dst < 0; q++) {
			const int sd = (q & 1) ? -s0 : s0, oy = q < 2 ? 0 : 1, nx = x + sd, ny = ty + oy;
			if (nx < 0 || nx >= W || ny >= by) continue; const int c = ny * W + nx; if (mat[c] == AIR) { dst = c; dx = nx; dy = ny; }
		}
		if (dst < 0) { creep[b] = 0; return; }
		const uint8_t sh = shade[b], bc = conc[b]; setCell(x, by, AIR); setCell(dx, dy, m, bc); shade[dst] = sh;
		b -= W; by--; creep[b] = -1; stamp[b] = (uint8_t)curStamp;
	}
	wake(x, by);
}
double World::gripAround(int i, int x) {
	double gmax = 0;
	for (int q = 0; q < 4; q++) {
		const int j = q == 0 ? i - W : q == 1 ? i + W : q == 2 ? (x > 0 ? i - 1 : -1) : (x + 1 < W ? i + 1 : -1);
		if (j < 0 || j >= S) continue; const int t = mat[j], k = kindOf[t]; if ((k == 1 || k == 3) && gripOf[t] > gmax) gmax = gripOf[t];
	}
	return gmax;
}
bool World::supportedBelow(int i, int m) {
	int j = i + W, k = 0; while (k < 64 && j < S && mat[j] == m) { j += W; k++; }
	return k >= 64 || j >= S || (kindOf[mat[j]] != 0 && kindOf[mat[j]] != 4);
}
bool World::gasInto(int nx, int ny) {
	if (nx < 0 || ny < 0 || nx >= W || ny >= H) return false; const int d = mat[ny * W + nx], kd = kindOf[d], m = gM, up = gUp;
	if (d == AIR) return true; if (kd == 0) return rnd() < 0.26 && (up < 0 ? densOf[d] > densOf[m] : densOf[d] < densOf[m]); if (kd == 2 && up < 0) return rnd() < 0.15; return false;
}
void World::slimeStep(int i, int x, int y, int m) {
	if (creep[i] < 0) { recoil(i, x, y, m); return; }
	const double grip = gripAround(i, x), st = stickOf[m];
	if (grip == 0 && rnd() < 0.15) {
		const int s0 = rnd() < 0.5 ? -1 : 1;
		for (int q = 0; q < 5; q++) {
			const int sd = q == 0 ? 0 : ((q & 1) ? s0 : -s0), dy = q < 3 ? 1 : 0, nx = x + sd, ny = y + dy;
			if (nx < 0 || nx >= W || ny >= H) continue; const int c = ny * W + nx;
			if (kindOf[mat[c]] == 0 && touchesSolid(c, nx)) { swapc(i, c, x, y, nx, ny); vel[c] = 0; return; }
		}
	}
	if (y + 1 < H && canFallInto(m, mat[i + W])) {
		if (grip > 0) {
			if (rnd() >= 0.25 * (1 - st * grip) + 0.01) { wake(x, y); return; }
			if (y + 2 < H && !touchesSolid(i + W, x)) {
				const bool sL = x > 0 && solidAt(i - 1), sR = x + 1 < W && solidAt(i + 1); const int s0 = sL && !sR ? -1 : sR && !sL ? 1 : (rnd() < 0.5 ? -1 : 1);
				for (int q = 0; q < 2; q++) { const int sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const int d = i + W + sd; if (kindOf[mat[d]] == 0 && touchesSolid(d, nx)) { swapc(i, d, x, y, nx, y + 1); return; } }
			}
		}
		if (y > 0 && mat[i - W] == m) { threadFall(i, x, y, m, false); return; }
		swapc(i, i + W, x, y, x, y + 1); vel[i + W] = 0; return;
	}
	if (y + 1 >= H) return;
	const bool sup = supportedBelow(i, m); const int s0 = rnd() < 0.5 ? -1 : 1; bool could = false;
	if (!sup && !(y > 0 && kindOf[mat[i - W]] == 0)) { wake(x, y); return; }
	for (int q = 0; q < 2; q++) {
		const int sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
		const int d = i + W + sd; if (kindOf[mat[d]] == 0 && kindOf[mat[i + sd]] == 0) { could = true; if (rnd() < (sup ? S_DIAG : S_DIAG * 0.3)) { swapc(i, d, x, y, nx, y + 1); return; } }
	}
	if (!sup) { wake(x, y); return; }
	for (int q = 0; q < 2; q++) { const int sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue; if (kindOf[mat[i + sd]] == 0) { could = true; if (rnd() < S_SIDE) { swapc(i, i + sd, x, y, nx, y); return; } } }
	if (rnd() < S_LEVEL) {
		const double D = spreadOf[m] + 3;
		for (int q = 0; q < 2; q++) {
			const int sd = q ? -s0 : s0; int nx = x + sd, k = 1;
			while (k <= D && nx >= 0 && nx < W && mat[y * W + nx] == m) { nx += sd; k++; }
			if (k > 1 && k <= D && nx >= 0 && nx < W && kindOf[mat[y * W + nx]] == 0) {
				could = true;
				const int j = y * W + nx; if (y + 1 < H && kindOf[mat[j + W]] != 0) { swapc(i, j, x, y, nx, y); return; }
			}
		}
	}
	if (could) wake(x, y);
	else if (dir[i] < 4) { dir[i]++; wake(x, y); }
}
bool World::gFree(int xx, int yy) { return xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] == AIR; }
bool World::gasCan(int m, int j) { const int d = mat[j]; if (d == AIR) return true; if (kindOf[d] != 0 || d == m) return false; return rnd() < 0.26 && densOf[m] < densOf[d]; }
void World::altGas(int i, int x, int y, int m) {
	if (rnd() * 101 >= 51) { wake(x, y); return; }
	if (y > 0 && gasCan(m, i - W)) { swapc(i, i - W, x, y, x, y - 1); fallN[i - W] = 0; return; }
	int d = dir[i] == 1 ? 1 : (rnd() < 0.5 ? 1 : -1); // 원본의 `dir[i] === 255`는 Int8Array라 늘 거짓
	for (int t = 0; t < 2; t++, d = -d) { const int nx = x + d; if (nx < 0 || nx >= W) continue; const int j = i + d; if (gasCan(m, j)) { swapc(i, j, x, y, nx, y); dir[j] = (int8_t)(d > 0 ? 1 : -1); fallN[j] = 0; return; } }
	if (y + 1 < H && rnd() < 0.9 && mat[i + W] == AIR) { swapc(i, i + W, x, y, x, y + 1); fallN[i + W] = 0; return; }
	if (fallN[i] < 100) { fallN[i]++; wake(x, y); }
}
void World::altFire(int i, int x, int y, int m) {
	(void)m; int ci = i, cx = x, cy = y;
	if (rnd() < 0.35) {
		if (cy > 0 && mat[ci - W] == AIR) { swapc(ci, ci - W, cx, cy, cx, cy - 1); ci -= W; cy--; }
		else if (rnd() >= 0.35) { const int s0 = rnd() < 0.5 ? -1 : 1; for (int s : { s0, -s0 }) { const int nx = cx + s; if (nx >= 0 && nx < W && mat[ci + s] == AIR) { swapc(ci, ci + s, cx, cy, nx, cy); ci += s; cx = nx; break; } } }
	}
	if (rnd() < 1.0 / 16) setCell(cx, cy, rnd() < ST.endRate * smokeK ? SOOT : AIR);
}

// 수면 고르기(원본 liquidStep / altLiquid에 똑같이 있는 부분)
void World::levelScan(int &ci, int &cx, int cy, double &h, bool &moved, int m, double fl, bool &died) {
	const int D = (int)spreadOf[m]; const int s0 = h > 0 ? 1 : h < 0 ? -1 : (rnd() < 0.5 ? -1 : 1);
	for (int si = 0; si < 2; si++) {
		const int s = si == 0 ? s0 : -s0, mk = cy * 2 + (s > 0 ? 1 : 0);
		if (lvF[mk] == frame && lvV[mk] == rowVer[cy] && lvM[mk] == m && cx >= lvLo[mk] && cx <= lvHi[mk]) continue;
		int k = 1, nx = cx + s; bool blocked = false;
		for (; k <= D && nx >= 0 && nx < W; k++, nx += s) {
			const int t = mat[cy * W + nx];
			if (t == m) { if (cy + 1 < H && kindOf[mat[(cy + 1) * W + nx]] == 0) { k = D + 1; break; } continue; }
			if (kindOf[t] == 0 || kindOf[t] == 4) break;
			blocked = true; k = D + 1; break;
		}
		if (blocked || (k <= D && (nx < 0 || nx >= W))) {
			lvF[mk] = frame; lvV[mk] = rowVer[cy]; lvM[mk] = (uint8_t)m;
			if (s > 0) { lvLo[mk] = cx; lvHi[mk] = nx - 1; } else { lvLo[mk] = nx + 1; lvHi[mk] = cx; }
			continue;
		}
		if (k <= D && nx >= 0 && nx < W && sideOK(m, nx, cy) && (k > 1 || cohOK(m, cy * W + nx, nx, cy, ci)) && (stickOf[m] > 0 || (cy > 0 && mat[ci - W] == m) || downhill(m, nx - s, cy, s))) {
			int depth = 0; for (int yy = cy - 1; yy >= 0 && depth < 60 * RES && mat[yy * W + cx] == m; yy--) depth++;
			const double push = std::min(5.0, depth / (double)RES * 0.12) * std::min(1.0, fl / 0.9);
			const int j = cy * W + nx; swapc(ci, j, cx, cy, nx, cy); ci = j; cx = nx; moved = true;
			h = s * std::max(fl, push);
			if (push > 1.5 && cy + 1 < H && kindOf[mat[ci + W]] == 0 && (int)particles.size() < 6000 * RES * RES && rnd() < 0.5) {
				const double r1 = rnd(), r2 = rnd();
				particles.push_back({ cx + 0.5, cy + 0.5, s * push * (0.6 + r1 * 0.5), -push * r2 * 0.4, m, burn[ci], conc[ci] }); setCell(cx, cy, AIR); died = true; return;
			}
			break;
		}
	}
}

void World::altLiquid(int i, int x, int y, int m) {
	const double g = 0.25 * gravOf[m], fl = flowSpdOf[m], dmp = dampOf[m];
	int ci = i, cx = x, cy = y; bool fell = false, moved = false; double v = vel[i], h = hv[i];
	const bool fast = g <= v;
	if (cy + 1 < H && canFallInto(m, mat[ci + W])) {
		if (cy > 0) wake(cx, cy - 1);
		swapc(ci, ci + W, cx, cy, cx, cy + 1); ci += W; cy++; fell = true;
		v += g; int dx = 0;
		const bool sideL = x > 0 && (kindOf[mat[i - 1]] == 2 || stamp[i - 1] == curStamp), sideR = x + 1 < W && (kindOf[mat[i + 1]] == 2 || stamp[i + 1] == curStamp);
		for (double f = v - 1; f > 0; f -= 2) {
			if (rnd() < 0.5) { if (h > -1 && h < 1) { const int r = trunc32(rnd() * 64); dx = sideL && sideR ? 0 : r == 1 ? -1 : r == 2 ? 1 : 0; } else dx = h >= 0 ? 1 : -1; }
			const int nx = cx + dx; if (cy + 1 >= H || nx < 0 || nx >= W) break;
			const int j = (cy + 1) * W + nx;
			if (!canFallInto(m, mat[j])) { if (mat[j] != AIR) { if (tryParticle(fast, j, ci, cx, cy, v, m)) return; v = 0; } break; }
			swapc(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
		}
		if (fallN[ci] < 250) fallN[ci]++;
	} else if (cy + 1 < H) {
		if (fast && MIXG[m] && MIXG[mat[i + W]] && mat[i + W] != m) {
			const int D = std::max(2, std::min(12 * RES, (int)std::ceil(v * 4))), dd = 1 + trunc32(rnd() * D); int j = i + W, ny = y + 1;
			for (int d = 1; d < dd && ny + 1 < H && MIXG[mat[j + W]]; d++) { j += W; ny++; }
			if (MIXG[mat[j]] && mat[j] != m) { swapc(i, j, x, y, x, ny); vel[j] = 0; hv[j] = 0; dir[j] = 0; wake(x, y); return; }
		}
		if (tryParticle(fast, i + W, ci, cx, cy, v, m)) return;
		v = 0; fallN[i] = 0;
	}
	if (cy + 1 < H && !canFallInto(m, mat[ci + W])) {
		const int b = ci + W;
		if (kindOf[mat[b]] != 2 || vel[b] <= 0) {
			const bool L = cx > 0 && canFallInto(m, mat[ci - 1]), Rr = cx + 1 < W && canFallInto(m, mat[ci + 1]);
			if (Rr && !L) { if (cx > 0) wake(cx - 1, cy); h += fl; if (h >= 1) { swapc(ci, ci + 1, cx, cy, cx + 1, cy); ci++; cx++; moved = true; h *= dmp; } }
			else if (L && !Rr) { if (cx + 1 < W) wake(cx + 1, cy); h -= fl; if (h <= -1) { swapc(ci, ci - 1, cx, cy, cx - 1, cy); ci--; cx--; moved = true; h *= dmp; } }
		}
	}
	if (h >= 1 || h <= -1) {
		const int s = h > 0 ? 1 : -1;
		while ((h >= 1 || h <= -1) && cx + s >= 0 && cx + s < W && canFallInto(m, mat[ci + s])) { swapc(ci, ci + s, cx, cy, cx + s, cy); ci += s; cx += s; moved = true; h *= dmp; }
	} else if (!fell && !moved && cy + 1 < H && !canFallInto(m, mat[ci + W])) {
		const int s0 = rnd() < 0.5 ? -1 : 1;
		for (int s : { s0, -s0 }) {
			const int nx = cx + s; if (nx < 0 || nx >= W) continue;
			if (canFallInto(m, mat[ci + W + s])) { if (cy > 0) wake(cx - s, cy - 1); swapc(ci, ci + W + s, cx, cy, nx, cy + 1); ci += W + s; cx = nx; cy++; h = s; fell = true; break; }
		}
	}
	const bool wasFalling = fast;
	if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && (kindOf[mat[ci + W]] != 2 || vel[ci + W] <= 0)) {
		bool died = false; levelScan(ci, cx, cy, h, moved, m, fl, died); if (died) return;
	}
	vel[ci] = (float)(fell ? v : 0); hv[ci] = (float)h;
	if (fell || moved) { dir[ci] = 0; return; }
	if (!stickOf[m] && cy > 0 && pTop(mat[ci - W], m) && cy + 1 < H && mat[ci + W] == m && pBudget > 0 && rnd() < 0.25) {
		if (!pMark.empty() && pMark[ci] > pStep0) {} else { pBudget--; pLast = -1; if (pressLevel(ci, m)) { if (pLast >= 0 && pAgain.size() < 8) pAgain.push_back({ pLast, pDeep }); wake(cx, cy); return; } }
	}
	if (dir[ci] < 5) { dir[ci]++; wake(cx, cy); }
}

// 이 칸의 줄이 수면 아래인가: 같은 줄을 좌우로 가루·액체를 지나 훑어, 어느 쪽이든 빈 칸이 나오면 수면 위(물 밖 더미)다
bool World::underSurface(int j) {
	const int y0 = j / W, x0 = j - y0 * W, L = 64 * RES; usExit = -1;
	for (int s = -1; s <= 1; s += 2) for (int d = 1, x = x0 + s; d <= L && x >= 0 && x < W; d++, x += s) {
		const int c = y0 * W + x, k = kindOf[mat[c]]; if (k == 1 || k == 2) continue;
		if ((k == 0 || k == 4) && !(y0 + 1 < H && kindOf[mat[c + W]] == 2)) { usExit = c; return false; }
		break;
	}
	return true;
}

// 기포: 위가 다른 액체(또는 기체)면 riseOf 확률로 한 칸 떠오른다. 위가 막혔으면(바위 밑 등) 옆 위·옆 액체로 비켜 가서
// 갇혀 멈추지 않는다. 가끔 옆으로 흔들린다. 수면 밖 공기와 만나면 반응표가 연기로 바꾼다
void World::bubbleStep(int i, int x, int y, int m) {
	wake(x, y);
	if (life[i] == 0) life[i] = (uint16_t)(1 + trunc32(rnd() * 254.0));   // 기포마다 고정 번호(1~255): 셰이더가 크기·보일지(수 < 1)를 깜빡임 없이 정하게(자리를 바꿔도 따라감)
	if (y == 0) { setCell(x, y, AIR); return; }
	if (rnd() >= riseOf[m]) return;
	const int s0 = rnd() < 0.5 ? -1 : 1;
	auto open = [&](int t) { return (kindOf[t] == 2 && riseOf[t] == 0) || kindOf[t] == 0; };
	if (rnd() < 0.2) { const int nx = x + s0; if (nx >= 0 && nx < W && kindOf[mat[i + s0]] == 2 && riseOf[mat[i + s0]] == 0) { swapc(i, i + s0, x, y, nx, y); return; } }
	if (open(mat[i - W])) { swapc(i, i - W, x, y, x, y - 1); return; }
	for (int q = 0; q < 4; q++) {
		const int sd = (q & 1) ? -s0 : s0, dy = q < 2 ? -1 : 0, nx = x + sd, ny = y + dy;
		if (nx < 0 || nx >= W) continue;
		const int j = ny * W + nx;
		if (open(mat[j])) { swapc(i, j, x, y, nx, ny); return; }
	}
}
void World::liquidStep(int i, int x, int y, int m) {
	if (stickOf[m] > 0) { slimeStep(i, x, y, m); return; }
	if (ALT_LIQ) { altLiquid(i, x, y, m); return; }
	if (y > 0 && y + 2 < H && (kindOf[mat[i - W]] == 1 || kindOf[mat[i + W]] == 1) && mat[i - W] != m && mat[i + W] != m && !((x > 0 && mat[i - 1] == m) && (x + 1 < W && mat[i + 1] == m)) && rnd() < 0.5) {
		int up = 0;
		for (int yy = y - 1, d = 0; yy >= 0 && d < 60 * RES; yy--, d++) { const int t = mat[yy * W + x]; const int kt = kindOf[t]; if (kt == 1) continue; up = kt == 2 ? 1 : (kt == 0 || kt == 4) ? -1 : 0; break; }
		up = underSurface(i) ? 1 : -1;   // v39: '이 줄이 수면 아래인가'로 정함(아래면 위 가루와 자리를 바꿔 떠오르고, 수면 위 더미 속이면 스며 내려감)
		if (up > 0 && kindOf[mat[i - W]] == 1 && densOf[mat[i - W]] > densOf[m]) { swapc(i, i - W, x, y, x, y - 1); return; }
		if (up < 0 && kindOf[mat[i + W]] == 1) {
			const int s0 = rnd() < 0.5 ? -1 : 1;
			for (int q = 0; q < 3; q++) {
				const int sd = q == 0 ? 0 : q == 1 ? s0 : -s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const int d = i + W + sd, p = mat[d];
				if (kindOf[p] != 1 || densOf[p] <= densOf[m]) continue;
				swapc(i, d, x, y, nx, y + 1); vel[d] = 0; hv[d] = 0; return;
			}
		}
		wake(x, y);
	}
	const double g = 0.25 * gravOf[m], fl = flowSpdOf[m], dmp = dampOf[m];
	int ci = i, cx = x, cy = y; bool fell = false, moved = false; double v = vel[i];
	if (creep[i] < 0) { recoil(i, x, y, m); return; }
	// (원본의 '끈적한 액체' 갈래는 stickOf > 0 일 때만 들어가는데, 그런 물질은 위에서 slimeStep으로 갔으므로 여기서는 늘 건너뜀)
	const bool wasFalling = v >= g;
	if (y + 1 < H && canFallInto(m, mat[i + W])) {
		if (y > 0) wake(x, y - 1);
		if (rnd() < cohOf[m] * 2 && !(x > 0 && mat[i - 1] == m) && !(x + 1 < W && mat[i + 1] == m) && y + 1 < H) {
			const int s0 = rnd() < 0.5 ? -1 : 1; int pull = 0;
			for (int d = 1; d <= 3 && !pull; d++) for (int t = 0; t < 2; t++) { const int sd = t ? -s0 : s0, xx = x + sd * d; if (xx < 0 || xx >= W) continue; if (mat[y * W + xx] == m || mat[(y + 1) * W + xx] == m) { pull = sd; break; } }
			if (pull && x + pull >= 0 && x + pull < W && canFallInto(m, mat[i + W + pull])) { swapc(ci, ci + W + pull, cx, cy, cx + pull, cy + 1); ci += W + pull; cx += pull; cy++; fell = true; }
		}
		if (!fell) { swapc(ci, ci + W, cx, cy, cx, cy + 1); ci += W; cy++; fell = true; }
		v += g; if (v > LIQ_VMAX) v = LIQ_VMAX; int dx = 0;
		const bool sideL = x > 0 && (kindOf[mat[i - 1]] == 2 || stamp[i - 1] == curStamp), sideR = x + 1 < W && (kindOf[mat[i + 1]] == 2 || stamp[i + 1] == curStamp);
		for (double extra = v - 1; extra > 0; extra -= 2) {
			if (rnd() < 0.5) {
				const double h = hv[ci];
				if (h > -1 && h < 1) { const bool inside = sideL && sideR; const int r = trunc32(rnd() * 64); dx = inside ? 0 : r == 1 ? -1 : r == 2 ? 1 : 0; }
				else dx = h > 0 ? 1 : -1;
			}
			const int nx = cx + dx; if (cy + 1 >= H || nx < 0 || nx >= W) break;
			const int j = (cy + 1) * W + nx;
			if (!canFallInto(m, mat[j])) { if (mat[j] != AIR) { if (tryParticle(wasFalling, j, ci, cx, cy, v, m)) return; v = 0; } break; }
			swapc(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
		}
		{
			const double a = viscOf[m];
			if (a > 0) { double sv = 0; int n = 0; if (cx > 0 && mat[ci - 1] == m) { sv += vel[ci - 1]; n++; } if (cx + 1 < W && mat[ci + 1] == m) { sv += vel[ci + 1]; n++; } if (n) v = v * (1 - a) + (sv / n) * a; }
		}
		vel[ci] = (float)v; dir[ci] = 0; if (fallN[ci] < 250) fallN[ci]++;
	} else if (y + 1 < H) {
		if (wasFalling && MIXG[m] && MIXG[mat[i + W]] && mat[i + W] != m) {
			const int D = std::max(2, std::min(12 * RES, (int)std::ceil(v * 4))), dd = 1 + trunc32(rnd() * D); int j = i + W, ny = y + 1;
			for (int d = 1; d < dd && ny + 1 < H && MIXG[mat[j + W]]; d++) { j += W; ny++; }
			const int sx = x + (rnd() < 0.5 ? -1 : 1) * trunc32(rnd() * 2); if (sx >= 0 && sx < W && MIXG[mat[ny * W + sx]]) { j = ny * W + sx; }
			if (MIXG[mat[j]] && mat[j] != m) { swapc(i, j, x, y, j % W, ny); vel[j] = 0; hv[j] = 0; dir[j] = 0; wake(x, y); return; }
		}
		if (tryParticle(wasFalling, i + W, ci, cx, cy, v, m)) return;
		if (fallN[i] > 3 && kindOf[mat[i + W]] == 2 && hv[i] > -1 && hv[i] < 1) {
			const bool lo = x > 0 && canFallInto(m, mat[i - 1]), ro = x + 1 < W && canFallInto(m, mat[i + 1]);
			const int sd = lo && !ro ? -1 : ro && !lo ? 1 : (rnd() < 0.5 ? -1 : 1);
			hv[i] = (float)(sd * std::min(4.0, 1.5 + fallN[i] * 0.1) * std::min(1.0, fl / 0.9));
		}
		fallN[i] = 0;
		v = 0; vel[i] = 0;
	}
	// (원본 HANG 갈래도 stickOf > 0 전용)
	double h = hv[ci];
	{
		const double a = viscOf[m];
		if (a > 0) {
			double sv = 0; int n = 0;
			if (cx > 0 && mat[ci - 1] == m) { sv += hv[ci - 1]; n++; } if (cx + 1 < W && mat[ci + 1] == m) { sv += hv[ci + 1]; n++; }
			if (cy > 0 && mat[ci - W] == m) { sv += hv[ci - W]; n++; } if (cy + 1 < H && mat[ci + W] == m) { sv += hv[ci + W]; n++; }
			if (n) h = h * (1 - a) + (sv / n) * a;
		}
	}
	if (cy + 1 < H && !canFallInto(m, mat[ci + W])) {
		const int b = ci + W;
		if (kindOf[mat[b]] != 2 || vel[b] <= 0) {
			const bool press = cy > 0 && mat[ci - W] == m;
			const bool L = sideStep(m, cx - 1, cy, cx) && (press || downhill(m, cx, cy, -1));
			const bool Rr = sideStep(m, cx + 1, cy, cx) && (press || downhill(m, cx, cy, 1));
			if (Rr && !L) { h += fl; if (h >= 1 && cohOK(m, ci + 1, cx + 1, cy, ci)) { swapc(ci, ci + 1, cx, cy, cx + 1, cy); ci++; cx++; moved = true; h *= dmp; } }
			else if (L && !Rr) { h -= fl; if (h <= -1 && cohOK(m, ci - 1, cx - 1, cy, ci)) { swapc(ci, ci - 1, cx, cy, cx - 1, cy); ci--; cx--; moved = true; h *= dmp; } }
		}
	}
	if (h >= 1 || h <= -1) {
		const int sdx = h > 0 ? 1 : -1;
		while ((h >= 1 || h <= -1) && sideOK(m, cx + sdx, cy) && cohOK(m, ci + sdx, cx + sdx, cy, ci)) { swapc(ci, ci + sdx, cx, cy, cx + sdx, cy); ci += sdx; cx += sdx; moved = true; h *= dmp; if (cy + 1 < H && kindOf[mat[ci + W]] == 0) break; }
	} else if (!fell && !moved && cy + 1 < H && !canFallInto(m, mat[ci + W])) {
		const int s0 = rnd() < 0.5 ? -1 : 1;
		for (int s : { s0, -s0 }) {
			const int nx = cx + s; if (nx < 0 || nx >= W) continue;
			if (canFallInto(m, mat[ci + W + s])) { if (cy > 0) wake(cx - s, cy - 1); swapc(ci, ci + W + s, cx, cy, nx, cy + 1); ci += W + s; cx = nx; cy++; h = s * std::min(1.0, fl / 0.9); fell = true; break; }
		}
	}
	if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && cohPull(ci, cx, cy, m)) return;
	if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && (kindOf[mat[ci + W]] != 2 || vel[ci + W] <= 0)) {
		bool died = false; levelScan(ci, cx, cy, h, moved, m, fl, died); if (died) return;
	}
	hv[ci] = (float)h;
	if (fell || moved) { dir[ci] = 0; return; }
	if (!stickOf[m] && cy > 0 && pTop(mat[ci - W], m) && cy + 1 < H && mat[ci + W] == m && pBudget > 0 && rnd() < 0.25) {
		if (!pMark.empty() && pMark[ci] > pStep0) {} else { pBudget--; pLast = -1; if (pressLevel(ci, m)) { if (pLast >= 0 && pAgain.size() < 8) pAgain.push_back({ pLast, pDeep }); wake(cx, cy); return; } }
	}
	if (dir[ci] < 4) { dir[ci]++; wake(cx, cy); }
}

void World::explode(int cx, int cy, int r, double p, const std::string &by, bool absorb, bool fire) {
	if (recordEvents) ev("폭발" + (by.empty() ? std::string() : ": " + by));
	velUsed = frame;
	{
		const int gr = std::max(2, (int)std::ceil(r * 2.5 / VS)); const double gcx = cx / (double)VS, gcy = cy / (double)VS; const int sp = rnd() < 0.5 ? -1 : 1; const double pw = std::min(6.0, 1 + p * 0.6);
		for (int gy = std::max(1, (int)std::floor(gcy - gr)); gy <= std::min(VGH - 2, (int)std::ceil(gcy + gr)); gy++) for (int gx = std::max(1, (int)std::floor(gcx - gr)); gx <= std::min(VGW - 2, (int)std::ceil(gcx + gr)); gx++) {
			const double dx = gx + 0.5 - gcx, dy = gy + 0.5 - gcy, d = std::hypot(dx, dy); if (d > gr || d < 0.01) continue; const double f = (1 - d / gr) * pw; const int k = gy * VGW + gx;
			DU[k] = (float)(DU[k] + ((dx / d) * f + (-dy / d) * f * 0.7 * sp)); DV[k] = (float)(DV[k] + ((dy / d) * f + (dx / d) * f * 0.7 * sp - f * 0.3));
		}
	}
	if (hookExplode) hookExplode(cx, cy, r, p);
	const int r2 = r * r;
	int bonus = 0;
	// 광선식 구멍(v39): 사방으로 광선을 쏘고, 광선의 힘이 단단한 칸을 지날 때마다 그 단단함만큼 깎인다(무른 흙은 깊게, 바위 뒤는 얕게)
	std::vector<uint8_t> rayM; const int RD = 2 * r + 1; const bool ray = RAY_EXPL && r >= 2;
	if (ray) {
		rayM.assign(RD * RD, 0); const int nR = (int)std::ceil(2 * M_PI * r * 1.5);
		for (int q = 0; q < nR; q++) {
			const double a = (q + rnd() * 0.6) / nR * 2 * M_PI, ca = std::cos(a), sa = std::sin(a); double E = r * (0.85 + rnd() * 0.35) * 1.3;
			for (double t = 0; t <= r && E > 0; t += 0.5) {
				const int x = (int)jsround(cx + ca * t), y = (int)jsround(cy + sa * t); if (x < 0 || y < 0 || x >= W || y >= H) break; const int m = mat[y * W + x];
				if (kindOf[m] == 3) { if (durOf[m] > p) break; E -= 0.5 * (1 + 2.5 * durOf[m] / std::max(1.0, p)); } else E -= 0.5;
				if (E < 0) break; rayM[(y - cy + r) * RD + x - cx + r] = 1;
			}
		}
	}
	for (int y = cy - r; y <= cy + r; y++) for (int x = cx - r; x <= cx + r; x++) {
		if (x < 0 || y < 0 || x >= W || y >= H) continue;
		const int dd = (x - cx) * (x - cx) + (y - cy) * (y - cy);
		if (dd > r2) continue;
		const int i = y * W + x, m = mat[i], k = kindOf[m]; const double f = std::sqrt((double)dd) / r;
		if (ray && k == 3 && !rayM[(y - cy + r) * RD + x - cx + r]) continue;   // 광선이 닿지 못한 단단한 칸은 그대로
		if (absorb && explR[m] && f < 0.7) { bonus++; setCell(x, y, AIR); continue; }
		if (fire && igniteOf[m] > 0 && burn[i] == 0) { ignite(x, y); continue; }
		if (k == 3) {
			if (durOf[m] <= p) {
				if (f < 0.55 && rnd() < 0.8) setCell(x, y, AIR);
				else if (crackOf[m]) {
					setCell(x, y, AIR);
					if (looseOf[m] > 0 && rnd() < 0.12 && (int)particles.size() < 6000 * RES * RES) { double d = std::hypot((double)(x - cx), (double)(y - cy)); if (!d) d = 1; particles.push_back({ x + 0.5, y + 0.5, (x - cx) / d * p * 0.4, (y - cy) / d * p * 0.4 - 0.5, looseOf[m], 0, -1 }); }
				} else setCell(x, y, looseOf[m] >= 0 ? looseOf[m] : AIR);
			}
		} else if (k == 1 || k == 2) {
			if (f < 0.6 && rnd() < 0.6 && (int)particles.size() < 6000 * RES * RES) {
				const double ang = std::atan2(y - cy + 0.01, x - cx + 0.01), sp = (1 - f) * (1.2 + p * 0.25) * (0.6 + rnd() * 0.8);
				particles.push_back({ x + 0.5, y + 0.5, std::cos(ang) * sp, std::sin(ang) * sp - 0.6, m, burn[i], conc[i] });
				setCell(x, y, AIR);
			}
		} else if (fire && m == AIR && f < 0.75 && rnd() < 0.3) setCell(x, y, FIRE);
	}
	{
		const int R2 = (int)jsround(r * 3.0), R2s = R2 * R2;
		for (int y = cy - R2; y <= cy + R2; y++) for (int x = cx - R2; x <= cx + R2; x++) {
			if (x < 0 || y < 0 || x >= W || y >= H) continue; const int dd = (x - cx) * (x - cx) + (y - cy) * (y - cy); if (dd > R2s) continue;
			const int i = y * W + x, m = mat[i]; if (m == AIR || kindOf[m] != 0 || igniteOf[m] > 0) continue;
			double d = std::sqrt((double)dd); if (!d) d = 1; const double ux = (x - cx) / d, uy = (y - cy) / d; const int c = conc[i]; const uint16_t lf = life[i]; setCell(x, y, AIR);
			for (int t = 0; t < 6; t++) {
				const int rr = R2 + 1 + t + trunc32(rnd() * 3), tx = (int)jsround(cx + ux * rr), ty = (int)jsround(cy + uy * rr); if (tx < 0 || ty < 0 || tx >= W || ty >= H) break;
				const int j = ty * W + tx; if (mat[j] == AIR) { setCell(tx, ty, m); conc[j] = (uint8_t)c; life[j] = lf; break; } if (mat[j] == m && conc[j] + c <= 255) { conc[j] = (uint8_t)(conc[j] + c); break; } if (kindOf[mat[j]] == 3) break;
			}
		}
	}
	if (ray) {   // 그을음 고리: 구멍 둘레의 남은 단단한 칸이 가장자리로 갈수록 옅게 검어짐
		const int R2 = (int)jsround(r * 1.35);
		for (int y = cy - R2; y <= cy + R2; y++) for (int x = cx - R2; x <= cx + R2; x++) {
			if (x < 0 || y < 0 || x >= W || y >= H) continue;
			const double d = std::hypot((double)(x - cx), (double)(y - cy)); if (d > R2 || d < r * 0.5) continue; const int i = y * W + x; if (kindOf[mat[i]] != 3 || burn[i]) continue;
			const double f = std::min(1.0, std::max(0.0, 1 - (d - r * 0.75) / (R2 - r * 0.75))), add = (90 + rnd() * 60) * f; if (add < 8) continue;
			stainA[i] = (uint8_t)trunc32(std::min(220.0, (stainM[i] == FIRE ? stainA[i] : 0) + add)); stainM[i] = (uint8_t)FIRE;
		}
	}
	if (BOLTS && r >= 6 * RES) {   // 큰 폭발은 금을 낸다: 구멍 가장자리에서 바깥으로 가지 치며 달려가는 금
		const int nC = 2 + (r >= 12 * RES ? 2 : 0) + (rnd() < 0.5 ? 1 : 0);
		for (int q = 0; q < nC; q++) { const double a = rnd() * M_PI * 2; spawnBolt(cx + std::cos(a) * r * 0.9, cy + std::sin(a) * r * 0.9, a, r * (1 + p * 0.12), 1, 2, std::max(3.0, p)); }
	}
	markRect(cx - 3 * r - 9, cy - 3 * r - 9, cx + 3 * r + 9, cy + 3 * r + 9);
	if (bonus > 0) explode(cx, cy, std::min(16 * RES, (int)jsround(r + std::sqrt((double)bonus))), p + 1, !by.empty() ? by + "(합쳐짐)" : "합쳐진 폭발", false, fire);
}

// ---- 달려가는 줄기(v39: 전기·금) ----
// 가던 방향을 조금씩 틀며 지나갈 수 있는 칸으로 나아가고, 힘이 다하면 멈춘다. 가끔 둘로 갈라진다
//  k=0 전기: 전기가 통하는 물질만 지나가며 감전시킨다. k=1 금: 단단한 칸(단단함 ≤ dur)을 지나가며 갈라 놓는다
void World::spawnBolt(double x, double y, double a, double E, int k, int splits, double dur) {
	if (bolts.size() < 400) bolts.push_back({ (int)jsround(x), (int)jsround(y), a, E, k, splits, dur, k == 0 ? 8 * RES : 3 * RES });
}
void World::stepBolts() {
	static const double DA[9] = { 0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3 };
	for (int n = (int)bolts.size() - 1; n >= 0; n--) {
		for (int mv = 0; mv < bolts[n].spd && bolts[n].E > 0; mv++) {
			Bolt &b = bolts[n]; bool ok = false;
			b.a += (rnd() - 0.5) * 0.45; const int sg = rnd() < 0.5 ? 1 : -1;
			for (double da : DA) {
				const double a = b.a + da * sg; const int nx = (int)jsround(b.x + std::cos(a) * 1.2), ny = (int)jsround(b.y + std::sin(a) * 1.2);
				if (nx < 0 || ny < 0 || nx >= W || ny >= H || (nx == b.x && ny == b.y)) continue; const int j = ny * W + nx, m = mat[j];
				if (b.k == 0 ? !conductOf[m] : (kindOf[m] != 3 || durOf[m] > b.dur)) continue;
				b.x = nx; b.y = ny; b.a = b.a * 0.5 + a * 0.5; ok = true;
				if (b.k == 0) { elec[j] = (uint8_t)std::max((int)elec[j], 24 * RES); wake(nx, ny); b.E -= 1; if (boltFx.size() < 40000) { boltFx.push_back(j); boltFx.push_back(10); } }
				else { b.E -= 1 + durOf[m] * 0.4; setCell(nx, ny, crackOf[m] && looseOf[m] > 0 && rnd() < 0.4 ? looseOf[m] : AIR); if (crackFx.size() < 30000) { crackFx.push_back(j); crackFx.push_back(40); } }
				break;
			}
			if (!ok) { b.E = 0; break; }
			if (b.sp > 0 && rnd() < (b.k == 0 ? 0.05 : 0.04)) { b.sp--; const double e = b.E * 0.5; b.E -= e; const Bolt nb{ b.x, b.y, b.a + (rnd() < 0.5 ? -0.9 : 0.9), e, b.k, b.sp, b.dur, b.spd }; bolts.push_back(nb); }
		}
		if (bolts[n].E <= 0) bolts.erase(bolts.begin() + n);
	}
}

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

void World::updateParticles() {
	for (int n = (int)particles.size() - 1; n >= 0; n--) {
		Particle &pt = particles[n];
		pt.vy += 0.12 / RES;
		const int steps = (int)std::ceil(std::max(std::abs(pt.vx), std::abs(pt.vy)));
		bool land = false; int lx = trunc32(pt.x), ly = trunc32(pt.y);
		for (int s = 0; s < steps; s++) {
			const double nx = pt.x + pt.vx / steps, ny = pt.y + pt.vy / steps;
			const int ix = trunc32(nx), iy = trunc32(ny);
			if (ix < 0 || ix >= W || iy >= H || nx <= -1) { land = true; break; }
			if (iy >= 0 && kindOf[mat[iy * W + ix]] != 0 && mat[iy * W + ix] != FIRE) {
				if (BT.on && bounceOff(pt, ix, iy)) break;   // 튕겼으면 이번 단계는 여기서 멈춤
				land = true; break;
			}
			pt.x = nx; pt.y = ny; lx = ix; ly = iy;
		}
		if (pt.y < 0) { pt.vy = std::abs(pt.vy) * 0.3; pt.y = 0; }
		if (land) {
			const Particle P = pt;
			particles.erase(particles.begin() + n);
			int x = std::min(W - 1, std::max(0, lx)), y = std::min(H - 1, std::max(0, ly));
			while (y > 0 && mat[y * W + x] != AIR && kindOf[mat[y * W + x]] != 0) y--;
			if (kindOf[mat[y * W + x]] == 0) { setCell(x, y, P.m, P.c); const int j = y * W + x; if (P.burn) burn[j] = (uint16_t)P.burn; if (kindOf[P.m] == 2) hv[j] = (float)std::max(-3.0, std::min(3.0, P.vx * 1.5)); }
		}
	}
}

double World::vnz(double u, double v) {
	const int x0 = (int)std::floor(u), y0 = (int)std::floor(v); const double fx = u - x0, fy = v - y0, sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
	const double a = VNZ[(y0 & 63) * 64 + (x0 & 63)], b = VNZ[(y0 & 63) * 64 + ((x0 + 1) & 63)], c = VNZ[((y0 + 1) & 63) * 64 + (x0 & 63)], d = VNZ[((y0 + 1) & 63) * 64 + ((x0 + 1) & 63)];
	return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy;
}

void World::updateVel() {
	const double t = frame * 0.004, T = frame * 0.0006;
	const double ox = std::sin(T * 1.3) * 40 + T * 9, oy = std::cos(T * 0.9) * 30 + T * 14;
	for (int gy = 0; gy < VGH; gy++) for (int gx = 0; gx < VGW; gx++)
		VP[gy * VGW + gx] = (float)(vnz(gx * 0.22 + t + ox * 0.22, gy * 0.22 - t * 1.7 + oy * 0.22) + 0.5 * vnz(gx * 0.55 - t * 2.3, gy * 0.55 + t * 1.1) + 2.2 * vnz(gx * 0.045 + T * 3, gy * 0.045 - T * 2));
	for (size_t k = 0; k < GD.size(); k++) { GD[k] = (float)((double)GDA[k] / (GDN ? GDN : 1) / ((double)VS * VS * 255)); GDA[k] = 0; } GDN = 0;
	const double A = ST.swirl;
	for (int gy = 0; gy < VGH; gy++) for (int gx = 0; gx < VGW; gx++) { const int cx = std::min(W - 1, gx * VS + (VS >> 1)), cy = std::min(H - 1, gy * VS + (VS >> 1)); VSOL[gy * VGW + gx] = kindOf[mat[cy * W + cx]] == 3 ? 1 : 0; }
	for (int pass = 0; pass < 2; pass++) {
		std::vector<float> &F = pass == 0 ? DU : DV; DT = F; const bool up = pass == 1;
		for (int gy = 1; gy < VGH - 1; gy++) for (int gx = 1; gx < VGW - 1; gx++) {
			const int k = gy * VGW + gx;
			const double f = (up ? ((double)DT[k] * 3 + DT[k - 1] + DT[k + 1] + DT[k - VGW] * 0.5 + DT[k + VGW] * 2.5) : ((double)DT[k] * 4 + DT[k - 1] + DT[k + 1] + DT[k - VGW] + DT[k + VGW])) / 8 * 0.96;
			const double L = up ? ST.upMax : 3; F[k] = (float)(f > L ? L : f < -L ? -L : f);
		}
	}
	for (int gy = 1; gy < VGH - 1; gy++) for (int gx = 1; gx < VGW - 1; gx++) {
		const int k = gy * VGW + gx;
		if (VSOL[k]) { VU[k] = 0; VV[k] = 0; DU[k] = 0; DV[k] = 0; continue; }
		double u = ((double)VP[k + VGW] - VP[k - VGW]) * A + DU[k] - ((double)GD[k + 1] - GD[k - 1]) * ST.press;
		double v = -((double)VP[k + 1] - VP[k - 1]) * A + DV[k] - ((double)GD[k + VGW] - GD[k - VGW]) * ST.press;
		if ((u > 0 && VSOL[k + 1]) || (u < 0 && VSOL[k - 1])) { const double tt = std::abs(u) * 0.6; u = 0; v += v >= 0 ? tt : -tt; }
		if ((v > 0 && VSOL[k + VGW]) || (v < 0 && VSOL[k - VGW])) { const double tt = std::abs(v) * 0.6; v = 0; u += u >= 0 ? tt : -tt; }
		VU[k] = (float)u; VV[k] = (float)v;
	}
}

void World::step() {
	frame++;
	smokeK = smokeCnt < ST.cap ? 1 : ST.cap / smokeCnt; smokeCnt = 0; pBudget = 2; pStep0 = pStamp;
	applyTunes();
	GDN++; if (((frame & 3) == 0 || frame < 3) && frame - velUsed < 120) updateVel();
	curStamp = (curStamp % 255) + 1;
	cx0 = nx0; cy0 = ny0; cx1 = nx1; cy1 = ny1;
	std::fill(nx0.begin(), nx0.end(), 32767); std::fill(ny0.begin(), ny0.end(), 32767); std::fill(nx1.begin(), nx1.end(), -1); std::fill(ny1.begin(), ny1.end(), -1);
	int cells = 0, chunks = 0;
	for (int c = 0; c < NC; c++) if (cx1[c] >= 0) chunks++;
	for (int cy = CHN - 1; cy >= 0; cy--) {
		const int yTop = cy * 32, yBot = std::min(H - 1, yTop + 31);
		for (int y = yBot; y >= yTop; y--) {
			const bool d = rnd() < 0.5;
			for (int q = 0; q < CW; q++) {
				const int cx = d ? q : CW - 1 - q, c = cy * CW + cx;
				if (cx1[c] < 0 || y < cy0[c] || y > cy1[c]) continue;
				const int x0 = cx0[c], x1 = cx1[c];
				if (d) { for (int x = x0; x <= x1; x++) { const int i = y * W + x; if (mat[i] != AIR && stamp[i] != curStamp) { stepCell(x, y); cells++; } } }
				else { for (int x = x1; x >= x0; x--) { const int i = y * W + x; if (mat[i] != AIR && stamp[i] != curStamp) { stepCell(x, y); cells++; } } }
			}
		}
	}
	pressSweep();
	if (!cracks.empty()) {
		int starts = 0;
		std::vector<std::pair<int, int>> used;
		while (!cracks.empty() && starts < 2) {
			const int i0 = cracks.front(); cracks.pop_front(); const int m0 = cracks.front(); cracks.pop_front();
			const int x0 = i0 % W, y0 = i0 / W;
			bool skip = false; for (auto &u : used) if ((double)(u.first - x0) * (u.first - x0) + (double)(u.second - y0) * (u.second - y0) < (14.0 * RES) * (14.0 * RES)) { skip = true; break; }
			if (skip) continue;
			if (rnd() > crackOf[m0]) continue;
			starts++; used.push_back({ x0, y0 });
			const double a0 = rnd() * PI * 2;
			for (double a1 : { a0, a0 + PI }) {
				double fx = x0 + 0.5, fy = y0 + 0.5, ang = a1; int len = 0; const int maxLen = 400 * RES;
				while (len++ < maxLen) {
					ang += (rnd() - 0.5) * 0.9;
					fx += std::cos(ang); fy += std::sin(ang);
					const int xx = trunc32(fx), yy = trunc32(fy); if (fx <= -1 || fy <= -1 || xx < 0 || yy < 0 || xx >= W || yy >= H) break;
					const int j = yy * W + xx; if (mat[j] != m0) { if (kindOf[mat[j]] != 3) continue; break; }
					crackCarve = true; setCell(xx, yy, AIR); crackCarve = false;
					if (crackFx.size() < 30000) { crackFx.push_back(j); crackFx.push_back(40); }
				}
			}
			if (recordEvents) ev(nm(m0) + "에 금이 감");
		}
		cracks.clear();
	}
	if (explQueue.size() > 1) {
		const int G = 6 * RES;
		struct Grp { double x = 0, y = 0; int n = 0; double r = 0, p = 0; std::string by; };
		std::vector<long long> order; std::unordered_map<long long, Grp> grp;
		for (auto &e : explQueue) {
			const long long key = (long long)(e.x / G) * 65536 + (e.y / G);
			auto it = grp.find(key); if (it == grp.end()) { order.push_back(key); Grp g; g.by = e.by; it = grp.emplace(key, g).first; }
			Grp &g = it->second; g.x += e.x; g.y += e.y; g.n++; if (e.r > g.r) g.r = e.r; if (e.p > g.p) g.p = e.p;
		}
		explQueue.clear();
		for (long long key : order) {
			const Grp &g = grp[key];
			double rr = g.r; if (g.n > 1) { double q = jsround(g.r * std::sqrt((double)g.n) * 0.35); if (!q) q = g.r; rr = std::min(g.r * 2, q); }
			const double pp = g.n > 1 ? std::min(g.p + 2, g.p + std::log2((double)g.n) * 0.5) : g.p;
			explQueue.push_back({ (int)jsround(g.x / g.n), (int)jsround(g.y / g.n), rr, pp, g.by });
		}
	}
	int ne = 0;
	if (!bolts.empty()) stepBolts();
	while (!explQueue.empty() && ne < 40) { const ExplReq e = explQueue.front(); explQueue.erase(explQueue.begin()); explode(e.x, e.y, (int)std::max(e.r, 1.0), jsround(e.p * 10) / 10, e.by); ne++; }
	updateParticles();
	if (!projs.empty()) updateProjs();
	for (int n = (int)beams.size() - 1; n >= 0; n--) if (--beams[n].ttl <= 0) beams.erase(beams.begin() + n);
	if (!boltFx.empty()) { size_t o = 0; for (size_t q = 0; q + 1 < boltFx.size(); q += 2) if (--boltFx[q + 1] > 0) { boltFx[o++] = boltFx[q]; boltFx[o++] = boltFx[q + 1]; } boltFx.resize(o); }
	lastActiveCells = cells; lastActiveChunks = chunks;
}

void World::paint(int cx, int cy, int r, int m, double prob) {
	for (int y = cy - r; y <= cy + r; y++) for (int x = cx - r; x <= cx + r; x++) {
		if (x < 0 || y < 0 || x >= W || y >= H) continue;
		if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r + r) continue;
		if (rnd() > prob) continue;
		if (m != AIR && kindOf[m] != 3 && mat[y * W + x] != AIR) continue;
		setCell(x, y, m);
	}
}
void World::rect(int x0, int y0, int x1, int y1, int m, double prob) {
	for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) if (x >= 0 && y >= 0 && x < W && y < H && rnd() <= prob) setCell(x, y, m);
}
void World::igniteArea(int cx, int cy, int r) {
	for (int y = cy - r; y <= cy + r; y++) for (int x = cx - r; x <= cx + r; x++) {
		if (x < 0 || y < 0 || x >= W || y >= H || (x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
		const int i = y * W + x;
		if (igniteOf[mat[i]] > 0) ignite(x, y);
		else if (mat[i] == AIR && rnd() < 0.4) setCell(x, y, FIRE);
		else if (heatToOf[mat[i]] >= 0 && quenchOf[mat[i]] == 0 && rnd() < 0.5) setCell(x, y, heatToOf[mat[i]]);
	}
}
int World::zap(int cx, int cy, int maxCells) {
	if (maxCells < 0) maxCells = 5000 * RES * RES;
	int start = -1;
	for (int r = 0; r <= 4 * RES && start < 0; r++)
		for (int y = cy - r; y <= cy + r && start < 0; y++) for (int x = cx - r; x <= cx + r; x++) {
			if (x < 0 || y < 0 || x >= W || y >= H) continue;
			if (conductOf[mat[y * W + x]]) { start = y * W + x; break; }
		}
	if (start < 0) {
		const int r = 3 * RES;
		for (int y = cy - r; y <= cy + r; y++) for (int x = cx - r; x <= cx + r; x++) {
			if (x < 0 || y < 0 || x >= W || y >= H || (x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
			const int i = y * W + x;
			if (mat[i] != AIR && rnd() < 0.6) { elec[i] = (uint8_t)(10 * RES); wake(x, y); }
			if (igniteOf[mat[i]] > 0 && rnd() < 0.3) ignite(x, y);
		}
		ev("전기 불꽃 (통하는 물질 없음)"); return 0;
	}
	if (BOLTS) {   // 가지 치는 전기(v39): 통하는 물질 속을 번개 줄기가 달려가며 갈라진다. 지나간 칸만 감전
		const int sx = start % W, sy = start / W, nB = 3 + trunc32(rnd() * 2); const double E = std::min((double)maxCells, 1400.0 * RES) / nB;
		for (int q = 0; q < nB; q++) spawnBolt(sx, sy, rnd() * M_PI * 2, E, 0, 4, 0);
		elec[start] = (uint8_t)(30 * RES); wake(sx, sy); ev("전기 줄기", nB); return (int)jsround(E * nB);
	}
	std::vector<uint8_t> seen(S, 0); std::vector<int> queue{ start }; seen[start] = 1;
	int n = 0; size_t qi = 0;
	while (qi < queue.size() && n < maxCells) {
		const int i = queue[qi++]; n++;
		elec[i] = (uint8_t)(30 * RES); const int x = i % W, y = i / W; wake(x, y);
		const int nb[4] = { x > 0 ? i - 1 : -1, x < W - 1 ? i + 1 : -1, y > 0 ? i - W : -1, y < H - 1 ? i + W : -1 };
		for (int j : nb) if (j >= 0 && !seen[j] && conductOf[mat[j]]) { seen[j] = 1; queue.push_back(j); }
	}
	ev("감전된 칸", n);
	return n;
}
std::vector<int> World::counts() const {
	std::vector<int> c(M.N, 0);
	for (int i = 0; i < S; i++) c[mat[i]]++;
	return c;
}
void World::render(uint8_t *data) { renderRegion(data, 0, 0, W, H); }
// 화면에 보이는 부분만 그린다(큰 맵에서 빠르게). 전체를 그리면 render()와 같은 순서·같은 난수 사용
void World::renderRegion(uint8_t *data, int rx, int ry, int rw, int rh) {
	for (int yy = ry; yy < ry + rh; yy++) for (int xx = rx, i = yy * W + rx, p = (yy - ry) * rw * 4; xx < rx + rw; xx++, i++, p += 4) {
		const int m = mat[i]; const auto &col = M.color[m];
		double r = col[0], g = col[1], b = col[2];
		if (m == FIRE) { const double t = rnd(); r = 255; g = 90 + t * 140; b = 20 + t * 40; }
		else if (m != AIR) { const double s = 0.86 + shade[i] / 255.0 * 0.28; r *= s; g *= s; b *= s; }
		if (burn[i]) { const double t = rnd(); r = r * 0.3 + 255 * 0.7; g = g * 0.3 + (80 + t * 120) * 0.7; b = b * 0.3; }
		if (elec[i] && ((elec[i] + frame) & 3) < 2) { r = 230; g = 245; b = 255; }
		auto cl = [](double v) { return (uint8_t)(v < 0 ? 0 : v > 255 ? 255 : jsround(v)); };
		data[p] = cl(r); data[p + 1] = cl(g); data[p + 2] = cl(b); data[p + 3] = 255;
	}
	for (auto &pt : particles) {
		const int x = trunc32(pt.x), y = trunc32(pt.y); if (x < rx || y < ry || x >= rx + rw || y >= ry + rh) continue;
		const int p = ((y - ry) * rw + x - rx) * 4; const auto &col = M.color[pt.m];
		data[p] = (uint8_t)std::min(255, col[0] + 60); data[p + 1] = (uint8_t)std::min(255, col[1] + 60); data[p + 2] = (uint8_t)std::min(255, col[2] + 60);
	}
	auto put = [&](int x, int y, int r, int g, int b) { if (x < rx || y < ry || x >= rx + rw || y >= ry + rh) return; const int p = ((y - ry) * rw + x - rx) * 4; data[p] = (uint8_t)r; data[p + 1] = (uint8_t)g; data[p + 2] = (uint8_t)b; };
	for (size_t q = 0; q + 1 < boltFx.size(); q += 2) { const int j = boltFx[q]; put(j % W, j / W, 200, 230, 255); }   // 전기 줄기
	for (auto &bm : beams) {   // 광선
		const Weapon &w = weapons[bm.w]; const double L = std::hypot(bm.x1 - bm.x0, bm.y1 - bm.y0);
		for (double t = 0; t <= L; t += 0.5) { const double f = L > 0 ? t / L : 0; const int x = (int)std::floor(bm.x0 + (bm.x1 - bm.x0) * f), y = (int)std::floor(bm.y0 + (bm.y1 - bm.y0) * f); put(x, y, w.color[0], w.color[1], w.color[2]); }
	}
	for (auto &pr : projs) {   // 탄
		const Weapon &w = weapons[pr.w]; const int cx = (int)std::floor(pr.x), cy = (int)std::floor(pr.y), R = (int)std::floor(pr.r);
		const int r0 = w.color[0], g0 = w.color[1], b0 = w.color[2];
		if (w.shape == 3) {   // 총알: 지나온 쪽으로 짧은 줄
			const double v = std::hypot(pr.vx, pr.vy); const int L = std::min(4, (int)std::ceil(v));
			for (int t = 0; t <= L; t++) { const double f = v > 0 ? t / v : 0; put((int)std::floor(pr.x - pr.vx * f), (int)std::floor(pr.y - pr.vy * f), t ? r0 * 2 / 3 : r0, t ? g0 * 2 / 3 : g0, t ? b0 * 2 / 3 : b0); }
			continue;
		}
		for (int dy = -R; dy <= R; dy++) for (int dx = -R; dx <= R; dx++) {
			if (dx * dx + dy * dy > (pr.r + 0.3) * (pr.r + 0.3)) continue;
			bool on = true;
			if (w.shape == 1 && R >= 1) { const double a = std::atan2((double)dy, (double)dx) - pr.ang; on = (dx == 0 && dy == 0) || std::abs(std::cos(2 * a)) > 0.7; }   // 별: 네 갈래
			if (w.shape == 2 && R >= 2) { const double a = std::atan2((double)dy, (double)dx) - pr.ang, d = std::hypot((double)dx, (double)dy); on = d < pr.r - 0.8 || std::sin(6 * a) > 0; }   // 톱니
			if (!on) continue;
			const double sh = (dx + dy) < 0 ? 1.15 : 0.9;
			put(cx + dx, cy + dy, std::min(255, (int)(r0 * sh)), std::min(255, (int)(g0 * sh)), std::min(255, (int)(b0 * sh)));
		}
	}
}
void World::clear() {
	broken.clear(); std::fill(tileDirty.begin(), tileDirty.end(), 1);
	for (int i = 0; i < S; i++) { mat[i] = (uint8_t)AIR; life[i] = 0; burn[i] = 0; elec[i] = 0; fireT[i] = 0; }
	bolts.clear(); projs.clear(); beams.clear(); boltFx.clear(); particles.clear(); explQueue.clear(); markRect(0, 0, W - 1, H - 1);
}
bool World::shatterSmall(const std::vector<int> &comp) {
	if ((int)comp.size() >= 24 * RES * RES) return false;
	for (int i : comp) if (!crackOf[mat[i]]) return false;
	crackCarve = true;
	for (int i : comp) { const int m0 = mat[i]; setCell(i % W, i / W, looseOf[m0] >= 0 ? looseOf[m0] : AIR); }
	crackCarve = false;
	return true;
}

} // namespace sandsim
