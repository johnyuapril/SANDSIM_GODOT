// 강체: 받침을 잃은 지형 덩어리·통·상자·바위·흔들다리. 원본 createRigid(planck.js)를 Godot 물리(PhysicsServer2D)로 옮김.
//  1) 지형 충돌 모양: 64칸 타일마다 고정 칸 경계를 선으로 잇고 단순화해 얇은 사각형들로 만든 정적 몸체 (Godot 캐릭터도 이걸 밟음)
//  2) 덩어리는 자기 칸 그림을 들고 다니며, 매 틱 칸 세계에 찍었다가(시뮬이 그 칸과 반응) 지운다
//  3) 잃은 칸이 생기면 모양을 다시 만들고, 떨어진 조각은 나누고, 아주 작은 조각은 가루가 된다
//  4) 물·모래 속에서 뜨는 힘·끌림·옆 수압, 오래 멈추면 다시 지형으로 굳음
#pragma once
#include "core/sandsim.hpp"
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/transform2d.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <map>
#include <random>
#include <string>
#include <unordered_map>
#include <vector>

namespace godot {

struct SBoom { double r = 0, p = 0, hp = 0; std::string name, spill; bool burn = false; double amount = 0.3; int fuse = -1; };

struct SBody {
	int id = 0; RID rid; std::vector<RID> shapes;
	double mk = 1;   // 물리 계산용 무게 배수(이음 달린 판자만 >1). 힘·충격도 같은 배수로 곱해 가속은 원본과 같다
	int gw = 0, gh = 0; std::vector<uint8_t> m; std::vector<uint16_t> bu; std::vector<uint8_t> sh; double ox = 0, oy = 0;
	std::vector<uint8_t> inner; int content = 0; std::string kind = "chunk";
	bool circle = false; double ccx = 0, ccy = 0, cr = 0; double dens = 0, fric = 0;
	bool hasBoom = false; SBoom boom;
	std::vector<int> st; int stN = 0; std::vector<int> prev;
	int still = 0, lost = 0, age = 0, n = 0, skip = 0, liftN = 0; double n0 = -1;
	double speed = 0, hit = 0, hitDx = 0, hitDy = 0, sub = 0, buried = 0, mass = 1;
	bool hasImpV = false; Vector2 impV;
	std::map<int, std::array<int, 3>> rows;
	int aabb[4] = { 0, 0, 0, 0 };
	// 이번 틱 상태(칸 단위)
	double px = 0, py = 0, ang = 0, vx = 0, vy = 0, w = 0; double comx = 0, comy = 0; // 무게중심(몸체 원점 기준, 칸)
};

struct SJoint { SBody *A = nullptr; int gA = 0; SBody *B = nullptr; int gB = 0; int wall = -1; double bd = 1e9, d0 = 0; int over = 0; RID j; Vector2 la, lb; /* 핀 위치(각 몸체 기준, 픽셀) */ double ax = 0, ay = 0; /* A가 없을 때 벽 고정점(칸) */ };

class SandBodies {
public:
	// 물리는 전용 공간(space)에서 칸 1개 = phys_px 픽셀 크기로 계산한다(Godot 2D 물리는 너무 작은 몸체에서 불안정하므로 키워서 계산)
	SandBodies(sandsim::World *w, double phys_px);
	~SandBodies();

	// 한 틱: postStep(찍기) → [시뮬 진행] → collapse() → preStep(지우기·힘) → Godot 물리 진행
	void postStep();
	void collapse();
	void preStep();
	void clear();

	SBody *fromCells(const std::vector<int> &cells, const std::string &kind = "chunk");
	SBody *addBarrel(int cx, int cy, int content, int r = -1);
	SBody *addCrate(int cx, int cy, int s = -1);
	SBody *addBoulder(int cx, int cy, int r = -1, int m0 = -1);
	std::vector<SBody *> addBridge(int x0, int x1, int y, double bd = -1);
	void hit(int x, int y, double vx, double vy, double dmg);
	void press(double x, double y, double kg);
	SBody *bodyAt(int x, int y);
	SBody *bodyAtGeom(int x, int y, int *matOut = nullptr);   // 찍혀 있지 않을 때도 모양으로 찾음
	void onExplode(int cx, int cy, int r, double p);
	// 시간 되감기: 몸체 상태 저장·복원(이음은 저장하지 않음), 보여 주기용 찍기
	void save(std::vector<uint8_t> &out);
	bool load(const uint8_t *&p, const uint8_t *end);
	void paint(uint8_t *rgba, uint8_t *view = nullptr);   // 찍지 않고 그림에만 몸체를 그림(되감기 중 보여 주기)
	void setActive(bool on);
	void stampAll();      // 보여 주기용 찍기(뒤에 dropStamps와 상태 되돌리기를 함께)
	void dropStamps();

	std::vector<SBody *> bodies;
	std::vector<SJoint> joints;
	std::vector<uint16_t> owner;
	std::map<std::string, int> stats;
	double SC;           // 원본 물리 단위 1 = SC칸
	double cellPx;       // 칸 1개 = cellPx 픽셀(Godot 좌표)
	Vector2 origin;      // 칸 (0,0)의 Godot 좌표

private:
	sandsim::World *S; RID space; bool ownSpace = true;
	int W, H, RES, TS = 64, TW, TH;
	double GRAV = 54, gravScale = 1;
	std::vector<RID> tiles; std::vector<std::vector<RID>> tileShapes; std::vector<uint8_t> tileBuilt;
	RID ground; std::vector<RID> groundShapes;
	float RD[256], FR[256], RS[256], FD[256], DRAG[256];
	int nextId = 1; std::unordered_map<int, SBody *> byId;
	int buildBudget = 1, tick = 0;
	std::mt19937 rng{ 12345 };
	double rand01() { return std::uniform_real_distribution<double>(0, 1)(rng); }
	struct Floater { std::vector<int> cells; };
	std::vector<Floater> floaters;
	std::vector<uint32_t> visit, anch; uint32_t visitId = 0;
	std::vector<uint32_t> visit2; uint32_t visit2Id = 0;
	double breakStrength = 30.0;   // 버팀 배율(30 = 물질 표의 span 그대로). 0이면 무게로 부러지지 않음
	void weightBreak(const std::vector<int> &seeds);
	std::vector<int> tmp; std::vector<uint8_t> lostG;

	Vector2 g(double cx, double cy) const { return origin + Vector2((real_t)(cx * cellPx), (real_t)(cy * cellPx)); }
	int MID(const char *id) const { return S->M.id(id); }
	bool terrainAt(int x, int y) const;
	void buildTile(int t);
	void ensureTiles(double x0, double y0, double x1, double y1);
	void markDirty(int x0, int y0, int x1, int y1);
	std::vector<std::array<int, 4>> rects(SBody &B, int block);
	void fixtures(SBody &B);
	SBody *newBody(SBody *B, double x, double y, double angle);
	void removeBody(SBody *B);
	void toDust(const std::vector<std::array<double, 3>> &list, double vx, double vy);
	void worldOf(const SBody &B, int gx, int gy, double &x, double &y) const;
	void readState(SBody &B);
	void stamp(SBody &B, bool permanent);
	int unstamp(SBody &B);
	void reshape(SBody *B);
	void shatterCheck(SBody *B);
	void fluidForces(SBody &B);
	void applyForce(SBody &B, double fx, double fy, double wx, double wy);   // 원본 단위 힘, 칸 좌표 작용점
	void applyImpulse(SBody &B, double jx, double jy, double wx, double wy);
	void setVel(SBody &B, double vx, double vy);
	void setAngVel(SBody &B, double w);
	void wakeBody(SBody &B);
	void velAt(const SBody &B, double wx, double wy, double &vx, double &vy) const;
	bool fireTouch(SBody &B);
	void detonate(SBody *B);
	void updateBooms();
	void checkJoints();
	void solveJoints();
	void setJointMass(SBody *B);
	void makeJoint(SJoint &J);
	void freezeBody(SBody *B);
	void checkFloaters();
	void impactBreak(SBody &B);
	bool restsOnTerrain(SBody &B);
	bool jointed(SBody *B) const { for (auto &J : joints) if (J.A == B || J.B == B) return true; return false; }
};

} // namespace godot
