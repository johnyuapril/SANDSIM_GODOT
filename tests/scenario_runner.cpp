// 시나리오(JSON)를 C++ 엔진으로 돌려 칸 상태 해시를 찍는다. 같은 시나리오를 ref_runner.js(원본 JS)로 돌린 결과와 비교한다.
#include "../src/core/sandsim.hpp"
#include "../src/core/json_mini.hpp"
#include <chrono>
#include <cstdio>
#include <fstream>
#include <sstream>
using namespace sandsim;
static std::string rd(const char *p) { std::ifstream f(p, std::ios::binary); std::stringstream s; s << f.rdbuf(); return s.str(); }
static uint32_t fnv(const uint8_t *d, size_t n, uint32_t h = 2166136261u) { for (size_t i = 0; i < n; i++) { h ^= d[i]; h *= 16777619u; } return h; }
int main(int argc, char **argv) {
	if (argc < 3) { fprintf(stderr, "usage: runner data_dir scenario.json\n"); return 1; }
	std::string dd = argv[1];
	JVal sc = parse_json(rd(argv[2]));
	World w(rd((dd + "/materials.json").c_str()), rd((dd + "/reactions.json").c_str()), (int)sc.num("res", 1));
	if (sc.has("seed")) w.reseed((uint32_t)sc.num("seed", 1));
	auto M = [&](const JVal &o) { return w.M.id(o.str("m")); };
	double tStep = 0; int nStep = 0;
	for (auto &op : sc.get("ops")->a) {
		std::string t = op.str("op");
		int a = (int)op.num("x", 0), b = (int)op.num("y", 0);
		if (t == "rect") w.rect((int)op.num("x0", 0), (int)op.num("y0", 0), (int)op.num("x1", 0), (int)op.num("y1", 0), M(op), op.num("p", 1));
		else if (t == "paint") w.paint(a, b, (int)op.num("r", 1), M(op), op.num("p", 1));
		else if (t == "set") w.setCell(a, b, M(op));
		else if (t == "explode") w.explode(a, b, (int)op.num("r", 5), op.num("p", 3));
		else if (t == "ignite") w.igniteArea(a, b, (int)op.num("r", 3));
		else if (t == "zap") w.zap(a, b);
		else if (t == "step") { auto t0 = std::chrono::steady_clock::now(); int n = (int)op.num("n", 1); for (int k = 0; k < n; k++) w.step(); tStep += std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count(); nStep += n; }
		else if (t == "hash") {
			uint32_t hm = fnv(w.mat, w.S);
			uint32_t hf = fnv(w.conc, w.S, hm); hf = fnv((const uint8_t *)w.life, w.S * 2, hf); hf = fnv((const uint8_t *)w.burn, w.S * 2, hf);
			hf = fnv((const uint8_t *)w.vel, w.S * 4, hf); hf = fnv((const uint8_t *)w.hv, w.S * 4, hf);
			std::vector<int> c = w.counts();
			printf("frame %d mat %08x full %08x seed %u parts %zu |", w.frame, hm, hf, w.seed, w.particles.size());
			for (int i = 0; i < w.M.N; i++) if (c[i] && i != w.AIR) printf(" %s=%d", w.M.ids[i].c_str(), c[i]);
			printf("\n");
		}
	}
	fprintf(stderr, "steps %d, %.2f ms/step\n", nStep, nStep ? tStep * 1000 / nStep : 0);
}
