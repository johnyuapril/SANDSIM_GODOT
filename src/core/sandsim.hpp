// 칸 시뮬레이션 코어 (동굴 서바이벌 v36의 JS 시뮬을 한 줄씩 옮김).
// Godot에 의존하지 않는다: 테스트 프로그램과 GDExtension이 같은 코드를 쓴다.
// 같은 씨앗(seed)이면 원본 JS와 같은 결과가 나오도록 계산 순서·자료형(Float32/Uint8 등)을 그대로 따른다.
#pragma once
#include <array>
#include <cmath>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <string>
#include <vector>

namespace sandsim {

enum Kind : uint8_t { K_GAS = 0, K_POWDER = 1, K_LIQUID = 2, K_STATIC = 3, K_FIRE = 4, K_NONE = 255 };
static const int MAXM = 256;      // 물질 번호 칸 수(255 = 맵 밖)
static const uint8_t OUT = 255;   // 맵 밖을 읽으면 나오는 물질 번호

struct Reaction {
	double p; int oa, ob; std::string name; bool flip;
	bool fast; int blob0, blob1; bool hasBlob; int dir; // dir: 0 없음, 1 down, 2 up
	int cat; double minAge; bool lonely, swap;
};

// 물질 표: JSON에서 읽어 숫자 배열로 펼친다 (원본 MATDEF 펼치기와 같은 자료형)
struct MatTable {
	int N = 0;
	std::vector<std::string> ids, names;
	std::vector<std::vector<std::string>> tags;
	std::vector<std::array<int, 3>> color;
	uint8_t kindOf[MAXM]; float densOf[MAXM]; uint8_t flowOf[MAXM]; float gravOf[MAXM], flowSpdOf[MAXM], dampOf[MAXM], spreadOf[MAXM];
	float cohOf[MAXM], tensOf[MAXM], viscOf[MAXM], stickOf[MAXM], gripOf[MAXM], slideOf[MAXM], crackOf[MAXM];
	uint8_t needsO2[MAXM], durOf[MAXM], conductOf[MAXM], hotOf[MAXM];
	int16_t looseOf[MAXM], heatToOf[MAXM], coolToOf[MAXM], burnToOf[MAXM], expireToOf[MAXM];
	float heatPOf[MAXM], quenchOf[MAXM], igniteOf[MAXM], smokeOf[MAXM], expirePOf[MAXM];
	uint8_t ignCOf[MAXM], sweepOf[MAXM], explR[MAXM], explP[MAXM];
	uint16_t burnMin[MAXM], burnMax[MAXM], lifeMin[MAXM], lifeMax[MAXM];
	uint16_t baseLifeMin[MAXM], baseLifeMax[MAXM], baseBurnMin[MAXM], baseBurnMax[MAXM]; uint8_t baseExplR[MAXM];
	float lifeK[MAXM]; uint8_t boomC[MAXM];
	uint8_t SOLU[MAXM], MIXG[MAXM], SMOKY[MAXM], hasFast[MAXM], ANYA[MAXM];
	// 기체 표 (원본 GASC/GLIFT/GJIT/GFLW/GSPD/GLAT/GSPL/GNOI). has* = 원본에서 undefined가 아님
	double gascD[MAXM], gascF[MAXM]; uint8_t hasGasc[MAXM];
	double glift[MAXM], gjit[MAXM], gflw[MAXM], gspd[MAXM], glat[MAXM], gspl[MAXM];
	uint8_t hasGlift[MAXM], hasGjit[MAXM], hasGflw[MAXM], hasGspd[MAXM], hasGlat[MAXM], hasGspl[MAXM];
	double gnoi[MAXM][4]; uint8_t hasGnoi[MAXM];
	std::vector<std::vector<Reaction>> RX; std::vector<uint8_t> RXA;
	int id(const std::string &s) const { for (int i = 0; i < N; i++) if (ids[i] == s) return i; return -1; }
};

// 조절값 (원본 SOOT_DEF / FG_DEF / TOX_DEF)
struct SootTune { double gs = 50, gu = 100, gh = 100, gd = 90, rate = 0.045, endRate = 0.01, life = 0.25, fade = 0, lift = 0.35, lat = 0.25, jit = 0.7, heat = 0.05, burnHeat = 0.02, upMax = 1.3, swirl = 2.2, press = 5, scatter = 0.15, cap = 4000; };
struct FgasTune { double lift = 0.2, flow = 0.25, jit = 0.5, speed = 2.5, split = 0.04, fade = 0.04, life = 0.25, ignite = 0.9, sweep = 5, boomConc = 96; };
struct ToxTune { double move = 0.5, scan = 8, split = 0.025, fade = 0.03, life = 1, ignite = 0.5, minConc = 150, sweep = 2, poison = 1; };

struct Particle { double x, y, vx, vy; int m; int burn; int c; };
struct ExplReq { int x, y; double r, p; std::string by; };

class World {
public:
	// materials_json / reactions_json: 원본 MATDEF / REACTIONS 형식의 JSON 글자열
	World(const std::string &materials_json, const std::string &reactions_json, int res = 1, int bw = 600, int bh = 340);

	// ---- 원본 sim 객체와 같은 기능 ----
	void step();
	void setCell(int x, int y, int m, int c = -1);
	void paint(int cx, int cy, int r, int m, double prob = 1);
	void rect(int x0, int y0, int x1, int y1, int m, double prob = 1);
	void igniteArea(int cx, int cy, int r);
	void explode(int cx, int cy, int r, double p, const std::string &by = "", bool absorb = true, bool fire = true);
	int zap(int cx, int cy, int maxCells = -1);
	bool ignite(int x, int y);
	void clear();
	void wake(int x, int y);
	void markRect(int x0, int y0, int x1, int y1);
	void wakeAll() { markRect(0, 0, W - 1, H - 1); }
	void reseed(uint32_t s) { seed = s ? s : 1; }
	void render(uint8_t *rgba) ; // W*H*4 바이트
	bool shatterSmall(const std::vector<int> &comp);
	std::vector<int> counts() const;

	double rnd() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return seed / 4294967296.0; }
	int rint(int a, int b) { return a + (int)std::floor(rnd() * (b - a + 1)); }

	// ---- 상태 (원본과 같은 이름) ----
	MatTable M;
	std::string error;   // 비어 있지 않으면 JSON을 못 읽은 것(공기만 있는 세계로 만들어짐)
	int RES, W, H, S, CW, CHN, NC;
	uint32_t seed = 2463534242u;
	int frame = 0;
	int AIR, FIRE, SMOKE, SOOT, WATER_ID, LAVA_ID, STEAM, TOXGAS, FGAS, FGAS2;
	uint8_t *mat; uint16_t *life, *burn; uint8_t *elec, *shade, *stamp, *conc, *stainM, *stainA, *fallN; int8_t *dir;
	float *vel, *hv, *creep;
	std::vector<Particle> particles;
	std::vector<int> broken, crackFx;
	std::vector<uint8_t> tileDirty; int TSZ = 64, TW;
	std::map<std::string, int> events; bool recordEvents = false;
	std::function<void(int, int, int, double)> hookExplode;
	bool NOITA_LIQ = false, NOITA_GAS = false, HALF_GAS = true, MERGE_GAS = true;
	SootTune ST; SootTune SMK; FgasTune FGT; ToxTune TXT;
	int lastActiveCells = 0, lastActiveChunks = 0;
	// 청크 영역
	std::vector<int16_t> cx0, cy0, cx1, cy1, nx0, ny0, nx1, ny1;

private:
	std::vector<uint8_t> matBuf, elecBuf, shadeBuf, stampBuf, concBuf, stainMBuf, stainABuf, fallNBuf; std::vector<int8_t> dirBuf;
	std::vector<uint16_t> lifeBuf, burnBuf; std::vector<float> velBuf, hvBuf, creepBuf;
	int curStamp = 1;
	std::deque<int> cracks; bool crackCarve = false;
	std::vector<ExplReq> explQueue;
	std::vector<uint32_t> rowVer, lvV; std::vector<int32_t> lvF, lvLo, lvHi; std::vector<uint8_t> lvM;
	// 수압
	int pBudget = 0; std::vector<uint32_t> pMark, sMark; std::vector<int32_t> PQ; uint32_t pStamp = 0; int PMAX = 40000, PMOVE = 48;
	std::vector<int> pSrc, pTgt, pTgtO, pTgtP; uint32_t sGen = 1; int sRow = 0, pLast = -1, pDeep = -1; uint32_t pStep0 = 0;
	std::deque<std::pair<int, int>> pAgain;
	// 응집
	std::vector<int32_t> CQ; std::vector<uint8_t> CD; std::vector<uint32_t> CV, noAnc; uint32_t cGen = 0;
	int COH_LAYERS = 8, TLIM;
	// 흐름장
	int VS, VGW, VGH; std::vector<float> VU, VV, VP, DU, DV, DT, GD, GDA, VNZ; std::vector<uint8_t> VSOL;
	int smokeCnt = 0; double smokeK = 1; int velUsed = -1000, GDN = 0;
	int gM = 0, gUp = -1;

	void ev(const std::string &name, int n = 1) { if (recordEvents) events[name] += n; }
	void ev(const char *name, int n = 1) { if (recordEvents) events[name] += n; }
	const std::string &nm(int m) const { return M.names[m]; }
	void applyTunes();
	void swapc(int i, int j, int xi, int yi, int xj, int yj);
	bool heatNeighbor(int x, int y, bool isFlame);
	bool liqPocket(int b, int bx);
	bool canFallInto(int m, int d);
	bool near(int x, int y, int m, int r);
	void blobSet(int cx, int cy, int r, int from, int to);
	bool tryReact(int i, int x, int y, int nx, int ny, bool fastOnly = false);
	void dilute(int i, int x, int y, int m);
	void stepCell(int x, int y);
	bool tryParticle(bool wasFalling, int j, int ci, int cx, int cy, double v, int m);
	bool canSide(int m, int nx, int cy);
	bool sideOK(int m, int nx, int cy);
	int sameN(int m, int x, int y, int skip1, int skip2);
	bool cohOK(int m, int j, int nx, int ny, int from);
	bool cohPull(int i, int x, int y, int m);
	bool pLiq(int t, bool lava);
	bool pTop(int a, int m);
	int pressLevel(int i0, int m);
	void pressSweep();
	bool downhill(int m, int cx, int cy, int s);
	bool sideStep(int m, int nx, int cy, int fx);
	double cohesion(int i0, int x0, int y0, int m);
	bool isAnchor(int j, int x);
	bool solidAt(int j);
	bool touchesSolid(int j, int x);
	void threadFall(int i, int x, int y, int m, bool held);
	void recoil(int i, int x, int y, int m);
	double gripAround(int i, int x);
	bool supportedBelow(int i, int m);
	bool gasInto(int nx, int ny);
	void slimeStep(int i, int x, int y, int m);
	bool gFree(int xx, int yy);
	bool gasCan(int m, int j);
	void noitaGas(int i, int x, int y, int m);
	void noitaFire(int i, int x, int y, int m);
	void noitaLiquid(int i, int x, int y, int m);
	void liquidStep(int i, int x, int y, int m);
	void levelScan(int &ci, int &cx, int cy, double &h, bool &moved, int m, double fl, bool &died);
	void updateParticles();
	void updateVel();
	double vnz(double u, double v);
	void stepGas(int i, int x, int y, int m, int K);
};

// 원본 JS의 Math.round (반은 위로)
inline double jsround(double x) { return std::floor(x + 0.5); }

} // namespace sandsim
