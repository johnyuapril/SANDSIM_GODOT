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
	float riseOf[MAXM];   // 0보다 크면 기포: 액체 속에서 이 확률(프레임당)로 한 칸씩 떠오르고, 다른 액체가 이 칸으로 떨어져 들어오지 않음
	float spanOf[MAXM];   // 고정 물질이 옆으로 혼자 버티는 거리(칸). 0 = 받침(땅·바위처럼 무너지지 않음)
	float cohOf[MAXM], tensOf[MAXM], viscOf[MAXM], stickOf[MAXM], gripOf[MAXM], slideOf[MAXM], crackOf[MAXM];
	uint8_t needsO2[MAXM], durOf[MAXM], conductOf[MAXM], hotOf[MAXM], fireTOf[MAXM];
	int16_t looseOf[MAXM], heatToOf[MAXM], coolToOf[MAXM], burnToOf[MAXM], expireToOf[MAXM];
	float heatPOf[MAXM], quenchOf[MAXM], igniteOf[MAXM], smokeOf[MAXM], expirePOf[MAXM];
	uint8_t ignCOf[MAXM], sweepOf[MAXM], explR[MAXM], explP[MAXM];
	uint16_t burnMin[MAXM], burnMax[MAXM], lifeMin[MAXM], lifeMax[MAXM];
	uint16_t baseLifeMin[MAXM], baseLifeMax[MAXM], baseBurnMin[MAXM], baseBurnMax[MAXM]; uint8_t baseExplR[MAXM];
	float lifeK[MAXM]; uint8_t boomC[MAXM];
	uint8_t SOLU[MAXM], MIXG[MAXM], SMOKY[MAXM], hasFast[MAXM], ANYA[MAXM];
	// 기체 표 (원본 GASC/GLIFT/GJIT/GFLW/GSPD/GLAT/GSPL/GPROB). has* = 원본에서 undefined가 아님
	double gascD[MAXM], gascF[MAXM]; uint8_t hasGasc[MAXM];
	double glift[MAXM], gjit[MAXM], gflw[MAXM], gspd[MAXM], glat[MAXM], gspl[MAXM];
	uint8_t hasGlift[MAXM], hasGjit[MAXM], hasGflw[MAXM], hasGspd[MAXM], hasGlat[MAXM], hasGspl[MAXM];
	double gprob[MAXM][4]; uint8_t hasGprob[MAXM];
	std::vector<std::vector<Reaction>> RX; std::vector<uint8_t> RXA;
	int id(const std::string &s) const { for (int i = 0; i < N; i++) if (ids[i] == s) return i; return -1; }
};

// 조절값 (원본 SOOT_DEF / FG_DEF / TOX_DEF)
struct SootTune { double gs = 50, gu = 100, gh = 100, gd = 90, rate = 0.045, endRate = 0.01, life = 0.25, fade = 0, lift = 0.35, lat = 0.25, jit = 0.7, heat = 0.05, burnHeat = 0.02, upMax = 1.3, swirl = 2.2, press = 5, scatter = 0.15, cap = 4000; };
struct FgasTune { double lift = 0.2, flow = 0.25, jit = 0.5, speed = 2.5, split = 0.04, fade = 0.04, life = 0.25, ignite = 0.9, sweep = 5, boomConc = 96; };
struct ToxTune { double move = 0.5, scan = 8, split = 0.025, fade = 0.03, life = 1, ignite = 0.5, minConc = 150, sweep = 2, poison = 1; };

struct Particle { double x, y, vx, vy; int m; int burn; int c; int nb = 0; int nbMax = -1; };   // nb = 튕긴 횟수, nbMax = 이 입자만의 최대 튕김(-1이면 표의 값)
// 튕김(반동): 원본에 없는 기능. 꺼져 있으면(기본) 원본과 똑같이 움직인다. loadBounce(JSON)로 켠다
struct BounceTune {
	bool on = false;
	double minSpeed = 0.6;      // 튕긴 뒤 이보다 느리면 그 자리에 쌓임(칸/단계)
	int maxBounces = 6;
	double burnE = 0.6, burnF = 1.2;   // 불타는 벽: 덜 튀고 더 붙잡음
	double skipSlope = 0.35, skipSpeed = 2.5, skipE = 0.55;   // 물수제비: 액체 면에 얕게(기울기 이하) 빠르게 닿으면 튐
	double e[256], f[256];      // 물질별 탄성(0~1)·마찰(0~). 쏘는 물질과 벽 물질 값을 곱해(탄성) / 평균내(마찰) 씀
	double stainE[256], stainF[256];   // 벽에 묻은 것(물·기름·점액·피·불)별 배수
	BounceTune() { for (int i = 0; i < 256; i++) { e[i] = 0; f[i] = 0.5; stainE[i] = 1; stainF[i] = 1; } }
};
// ---- 무기(쏘는 것) ----  weapons.json에서 읽는다. 모양: 0 알갱이(물질 입자) 1 탄(날아가며 튕기는 물체) 2 광선
struct Weapon {
	std::string id, name; int kind = 1;
	double speed = 6, spread = 0.03; int pellets = 1; double grav = 1, drag = 0;
	double size = 0.5; double e = 0.5, f = 0.3; int bounces = 3; int life = 300;
	double ricochet = 90;        // 벽에 닿는 각(벽 면 기준, 도)이 이 값 이하일 때만 튕김. 그보다 수직이면 박히거나 멈춤
	double stickDur = -1;        // 단단함이 이 값 이하인 벽에는 박힘(표창 등). -1이면 안 박힘
	int stuckLife = 600;
	double dig = -1; double digR = 0; double digLoss = 0.1;   // 단단함 ≤ dig인 칸은 파고 지나감(digR 반경), 팔 때마다 속도 손실
	int mat = -1; double splatR = 0;   // 끈끈이: 닿으면 이 물질을 splatR 반경으로 바르고 사라짐
	double explodeR = 0, explodeP = 0; bool explodeOnHit = false; int fuse = -1;
	bool zapOnEnd = false, ignite = false; int trail = -1; double trailP = 0;
	double damage = 1;
	int color[3] = { 255, 255, 255 }; int shape = 0;   // 0 동그라미 1 별(표창) 2 톱니 3 줄(총알)
	// 광선
	double beamLen = 400; int reflect = 6; std::vector<int> mirrors; double heat = 0.5; double cut = -1;
	double rate = 8, power = 1;
};
struct Proj { double x, y, vx, vy, r; int w, bounces, life, fuse; bool stuck; double ang; };
struct BeamSeg { double x0, y0, x1, y1; int w, ttl; };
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
	bool loadBounce(const std::string &json, std::string &err);
	bool loadWeapons(const std::string &json, std::string &err);
	int weaponIndex(const std::string &id) const;
	void fire(int w, double x, double y, double dx, double dy, double power, double size);   // 무기 하나를 한 번 쏨(dx,dy = 방향)
	std::vector<Weapon> weapons; std::vector<Proj> projs; std::vector<BeamSeg> beams;
	std::function<void(int, int, double, double, double)> hookProjHit;   // 탄이 강체 등에 맞음(x, y, vx, vy, 피해)   // 튕김 표 읽기(성공하면 켜짐)
	void shoot(double x, double y, double vx, double vy, int m, int maxBounces = -1, int burnT = 0);   // 물질 한 알을 쏨(입자로 날아가 튕기거나 쌓임)
	bool ignite(int x, int y);
	void clear();
	void wake(int x, int y);
	void markRect(int x0, int y0, int x1, int y1);
	void wakeAll() { markRect(0, 0, W - 1, H - 1); }
	void reseed(uint32_t s) { seed = s ? s : 1; }
	void render(uint8_t *rgba) ; // W*H*4 바이트
	void renderRegion(uint8_t *rgba, int rx, int ry, int rw, int rh);   // rw*rh*4 바이트, 칸 (rx,ry)부터
	bool shatterSmall(const std::vector<int> &comp);
	std::vector<int> counts() const;

	// ---- 상태 저장·복원 (시간 되감기용, state.cpp) ----
	// 고정 부분: 칸마다 같은 크기라 프레임끼리 XOR 차분이 잘 된다. 가변 부분: 입자·탄·폭발 대기열 등
	size_t fixedSize() const;
	void saveFixed(uint8_t *out) const;            // fixedSize() 바이트
	void loadFixed(const uint8_t *in);
	void saveVar(std::vector<uint8_t> &out) const;
	bool loadVar(const uint8_t *&p, const uint8_t *end);
	// 저장해 둔 고정 부분(ref)에서 원 안의 칸만 되돌림. 되돌린 칸 수
	int restoreCells(const uint8_t *ref, int cx, int cy, int r, double prob = 1.0);

	double rnd() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return seed / 4294967296.0; }
	int rint(int a, int b) { return a + (int)std::floor(rnd() * (b - a + 1)); }

	// ---- 상태 (원본과 같은 이름) ----
	MatTable M;
	std::string error;   // 비어 있지 않으면 JSON을 못 읽은 것(공기만 있는 세계로 만들어짐)
	int RES, W, H, S, CW, CHN, NC;
	uint32_t seed = 2463534242u;
	int frame = 0;
	int AIR, FIRE, SMOKE, SOOT, WATER_ID, LAVA_ID, STEAM, TOXGAS, FGAS, FGAS2;
	uint8_t *mat; uint16_t *life, *burn; uint8_t *elec, *shade, *stamp, *conc, *stainM, *stainA, *fallN, *fireT; int8_t *dir;   // fireT: 타는 칸의 불 세기(0~100)
	float *vel, *hv, *creep;
	std::vector<Particle> particles;
	std::vector<int> broken, crackFx, boltFx;   // boltFx: 전기 줄기가 지나간 칸(칸, 남은 프레임) 쌍
	std::vector<uint8_t> tileDirty; int TSZ = 64, TW;
	std::map<std::string, int> events; bool recordEvents = false;
	std::function<void(int, int, int, double)> hookExplode;
	bool ALT_FIRE = true, RAY_EXPL = true, BOLTS = true;   // v39: 불 세기·산소, 광선식 폭발 구멍, 가지 치는 전기·금
	bool ALT_LIQ = false, ALT_GAS = false, HALF_GAS = true, MERGE_GAS = true;
	SootTune ST; SootTune SMK; FgasTune FGT; ToxTune TXT;
	BounceTune BT;
	int lastActiveCells = 0, lastActiveChunks = 0;
	// 청크 영역
	std::vector<int16_t> cx0, cy0, cx1, cy1, nx0, ny0, nx1, ny1;

private:
	std::vector<uint8_t> matBuf, elecBuf, shadeBuf, stampBuf, concBuf, stainMBuf, stainABuf, fallNBuf, fireTBuf; std::vector<int8_t> dirBuf;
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
	int usExit = -1;   // underSurface가 false일 때 찾은 더미 바깥 빈 칸
	bool underSurface(int j);
	struct Bolt { int x, y; double a, E; int k, sp; double dur; int spd; };
	std::vector<Bolt> bolts;
	void spawnBolt(double x, double y, double a, double E, int k, int splits, double dur);
	void stepBolts();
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
	void altGas(int i, int x, int y, int m);
	bool bounceOff(Particle &pt, int ix, int iy);
	bool surfaceNormal(int ix, int iy, double vx, double vy, double &nx, double &ny);
	double wallE(int j);   // 벽 칸의 탄성(재질·상태)
	double wallF(int j);
	void updateProjs();
	void beam(int w, double x, double y, double dx, double dy, double power);
	bool projSolid(int x, int y);
	bool projOverlap(double x, double y, double r, double &nx, double &ny, int &hx, int &hy);
	void altFire(int i, int x, int y, int m);
	void altLiquid(int i, int x, int y, int m);
	void liquidStep(int i, int x, int y, int m);
	void bubbleStep(int i, int x, int y, int m);
	void levelScan(int &ci, int &cx, int cy, double &h, bool &moved, int m, double fl, bool &died);
	void updateParticles();
	void updateVel();
	double vnz(double u, double v);
	void stepGas(int i, int x, int y, int m, int K);
};

// 원본 JS의 Math.round (반은 위로)
inline double jsround(double x) { return std::floor(x + 0.5); }

} // namespace sandsim
