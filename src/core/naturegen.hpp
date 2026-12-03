// 자연물 생성기: 바닥·절벽·바위·나무·물을 칸 세상에 바로 그린다.
// Godot와 무관한 C++17. 게임 중 실시간으로 부를 수 있게 가볍게 만든다(나무·바위 하나 ≈ 1ms 이하).
// - 같은 씨앗·같은 값이면 같은 모양(세상 난수는 쓰지 않음)
// - 바닥은 세상 가로 좌표(ox + x) 기준 잡음이라 열 범위를 나눠 여러 번 불러도 이음매가 없다
// - 나무는 grow(0~1)로 부분만 그릴 수 있다: 같은 값으로 grow를 올려 가며 부르면 자라난다(칸을 더하기만 함)
#pragma once
#include <map>
#include <string>
#include <vector>

namespace sandsim {
struct World;
namespace nature {

struct ParamDef {
	const char *key, *label;
	double lo, hi, step, def;
	const char *opts;   // "가|나|다" 이면 고르기(값 = 번호), 아니면 nullptr
};

// 생성기 하나(바닥·절벽 …)의 설명과 값 목록
struct KindDef { const char *id, *name; std::vector<ParamDef> params; };
const std::vector<KindDef> &kinds();
const KindDef *kind(const std::string &id);

using Params = std::map<std::string, double>;

// 칸을 읽고 쓰는 대상(세상 또는 따로 둔 칸 배열)
struct Canvas {
	int W = 0, H = 0;
	virtual ~Canvas() {}
	virtual int get(int x, int y) const = 0;   // 밖이면 -1
	virtual void put(int x, int y, int m) = 0;
	virtual void shade(int, int, int) {}      // 칸 밝기(0~255, 128 = 그대로). 그림 칸은 무작위 얼룩 없이 깔끔하게
};

struct Rect { int x0 = 1 << 30, y0 = 1 << 30, x1 = -1, y1 = -1; void add(int x, int y) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; } bool empty() const { return x1 < x0; } };

// 쓰는 물질 번호(물질 표에 없으면 비슷한 것으로 대신)
struct Mats {
	int air = 0, rock = -1, dirtwall = -1, dirt = -1, grass = -1, leaf = -1, moss = -1, sandstone = -1, darkrock = -1, gravel = -1, sand = -1, wood = -1, lavarock = -1;
	int leafT[5] = {-1, -1, -1, -1, -1};   // 잎 밝기 단계: 가장 밝음 … 그늘 (없으면 leaf)
	int barkT[3] = {-1, -1, -1};           // 줄기: 밝은 쪽, 가운데(wood), 그늘
	int grassT[3] = {-1, -1, -1};          // 풀: 밝음, 가운데, 어두움
	int rockLt = -1;
	std::vector<unsigned char> leafy, woody;   // 잎 단계·줄기 단계 물질인지
	std::vector<int> liquids;              // 물 고르기 순서: 물 기름 산 용암 점액 독
	std::vector<unsigned char> ground;     // 땅으로 치는 물질(고정·가루, 나무·잎 제외)
	std::vector<unsigned char> soft;       // 뿌리가 뚫고 들어갈 수 있는 물질(흙·풀·모래)
};

// 세상 하나를 대상으로 하는 생성기
class Gen {
public:
	explicit Gen(World *w);
	// kind: "ground" "cliff" "rock" "tree" "water". 빠진 값은 기본값. 그린 범위를 돌려줌
	Rect generate(const std::string &kind, const Params &p);
	int surface(int x) const;
	const std::vector<int> &lastCells() const { return last; }   // 방금 generate가 그린 칸(y*W+x)
	Rect erase(const std::vector<int> &cells, int baseY);        // 그 칸들 중 아직 나무·풀인 것을 되돌림(자라는 나무를 다시 그리기 전에)   // 그 열에서 위에서부터 처음 만나는 땅 칸의 y (없으면 H)
	const Mats &mats() const { return M; }
	Canvas &canvas() { return *cv; }
	~Gen();
private:
	World *w; Canvas *cv; Mats M; std::vector<int> last;
};

}   // namespace nature
}   // namespace sandsim
