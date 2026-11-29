// 물질·반응 JSON → 숫자 표 (원본 MATDEF.forEach / REACTIONS.forEach / setGridScale 과 같은 결과)
#include "sandsim.hpp"
#include "json_mini.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <limits>

namespace sandsim {

static bool build_table(MatTable &T, const JVal &mats, const JVal &rx, int RES, std::string &err) {
	const float NaN = std::numeric_limits<float>::quiet_NaN();
	if (mats.type != JVal::ARR) { err = "materials.json은 배열이어야 함"; return false; }
	int N = (int)mats.a.size();
	if (N >= 255) { err = "물질은 254개까지"; return false; }
	if (N == 0) { err = "물질이 없음"; return false; }
	T.N = N;
	// 맵 밖(255)을 포함한 모든 칸을 '원본에서 undefined를 읽었을 때'처럼 둔다: 비교가 모두 거짓이 되게 NaN·없는 종류
	for (int i = 0; i < MAXM; i++) {
		T.kindOf[i] = K_NONE; T.densOf[i] = NaN; T.flowOf[i] = 0; T.gravOf[i] = NaN; T.flowSpdOf[i] = NaN; T.dampOf[i] = NaN; T.spreadOf[i] = NaN;
		T.cohOf[i] = NaN; T.tensOf[i] = NaN; T.viscOf[i] = NaN; T.stickOf[i] = NaN; T.gripOf[i] = NaN; T.slideOf[i] = NaN; T.crackOf[i] = NaN;
		T.needsO2[i] = 0; T.durOf[i] = 0; T.spanOf[i] = 0; T.riseOf[i] = 0; T.conductOf[i] = 0; T.hotOf[i] = 0; T.fireTOf[i] = 70;
		T.looseOf[i] = -1; T.heatToOf[i] = -1; T.coolToOf[i] = -1; T.burnToOf[i] = -1; T.expireToOf[i] = -1;
		T.heatPOf[i] = NaN; T.quenchOf[i] = NaN; T.igniteOf[i] = NaN; T.smokeOf[i] = NaN; T.expirePOf[i] = NaN;
		T.ignCOf[i] = 0; T.sweepOf[i] = 5; T.explR[i] = 0; T.explP[i] = 0;
		T.burnMin[i] = T.burnMax[i] = T.lifeMin[i] = T.lifeMax[i] = 0;
		T.baseLifeMin[i] = T.baseLifeMax[i] = T.baseBurnMin[i] = T.baseBurnMax[i] = 0; T.baseExplR[i] = 0;
		T.lifeK[i] = 1; T.boomC[i] = 96;
		T.SOLU[i] = T.MIXG[i] = T.SMOKY[i] = T.hasFast[i] = T.ANYA[i] = 0;
		T.gascD[i] = T.gascF[i] = 0; T.hasGasc[i] = 0;
		T.glift[i] = T.gjit[i] = T.gflw[i] = T.gspd[i] = T.glat[i] = T.gspl[i] = 0;
		T.hasGlift[i] = T.hasGjit[i] = T.hasGflw[i] = T.hasGspd[i] = T.hasGlat[i] = T.hasGspl[i] = 0;
		T.hasGprob[i] = 0; for (int k = 0; k < 4; k++) T.gprob[i][k] = 0;
	}
	T.ids.clear(); T.names.clear(); T.tags.clear(); T.color.clear();
	for (auto &m : mats.a) {
		T.ids.push_back(m.str("id")); T.names.push_back(m.str("name", m.str("id")));
		std::vector<std::string> tg; if (const JVal *t = m.get("tags")) for (auto &q : t->a) tg.push_back(q.s);
		T.tags.push_back(tg);
		std::array<int, 3> c{ 0, 0, 0 }; if (const JVal *cv = m.get("color")) for (int k = 0; k < 3 && k < (int)cv->a.size(); k++) c[k] = (int)cv->a[k].n;
		T.color.push_back(c);
	}
	auto MID = [&](const std::string &s) -> int { int k = T.id(s); if (k < 0) { if (err.empty()) err = "모르는 물질: " + s; return 0; } return k; };
	const int AIR = T.id("air") >= 0 ? T.id("air") : 0;
	for (int i = 0; i < N; i++) {
		const JVal &m = mats.a[i];
		std::string kind = m.str("kind");
		T.kindOf[i] = kind == "gas" ? K_GAS : kind == "powder" ? K_POWDER : kind == "liquid" ? K_LIQUID : kind == "static" ? K_STATIC : K_FIRE;
		T.densOf[i] = (float)m.num("dens", 0); T.flowOf[i] = (uint8_t)m.num("flow", 0);
		T.gravOf[i] = (float)m.num("grav", 1);
		T.flowSpdOf[i] = (float)m.num("flowF", 0.9); T.dampOf[i] = (float)m.num("damp", 0.8);
		T.spreadOf[i] = (float)jsround(m.num("spread", 30) * 1); // 원본: 읽을 때 RES는 늘 1
		bool liq = kind == "liquid";
		T.cohOf[i] = (float)m.num("coh", liq ? 0.25 : 0); T.tensOf[i] = (float)m.num("tens", liq ? 0.35 : 0); T.viscOf[i] = (float)m.num("visc", liq ? 0.12 : 0);
		T.stickOf[i] = (float)m.num("stick", 0); T.gripOf[i] = (float)m.num("grip", 1);
		T.slideOf[i] = (float)m.num("slide", 0.5);
		const JVal *burn = m.get("burn");
		T.needsO2[i] = burn && !burn->has("explode") ? 1 : 0;
		{   // 불의 세기(v39): 산소가 있으면 이 값으로 다시 채워지고, 클수록 잘 번진다. 물질 JSON에 "fireT"를 주면 그 값
			static const std::pair<const char *, int> FT[] = { { "oil", 95 }, { "wood", 55 }, { "gunpowder", 80 }, { "fgas", 70 }, { "fgas2", 70 }, { "toxgas", 60 }, { "acidgas", 60 }, { "slime", 50 } };
			const std::string id = m.str("id"); for (auto &q : FT) if (id == q.first) T.fireTOf[i] = (uint8_t)q.second;
			if (m.has("fireT")) T.fireTOf[i] = (uint8_t)m.num("fireT", 70);
		}
		T.crackOf[i] = (float)m.num("crack", 0); T.spanOf[i] = (float)m.num("span", 0); T.riseOf[i] = (float)m.num("rise", 0);
		T.durOf[i] = (uint8_t)m.num("dur", 0); T.looseOf[i] = m.has("loose") ? MID(m.str("loose")) : -1;
		T.heatToOf[i] = m.has("heatTo") ? MID(m.str("heatTo")) : -1; T.heatPOf[i] = (float)m.num("heatP", 0);
		T.quenchOf[i] = (float)m.num("quench", 0); T.conductOf[i] = m.flag("conduct"); T.hotOf[i] = m.flag("hot"); T.coolToOf[i] = m.has("coolTo") ? MID(m.str("coolTo")) : -1;
		T.igniteOf[i] = 0; T.smokeOf[i] = 0;
		if (burn) {
			T.ignCOf[i] = (uint8_t)burn->num("minConc", 0); T.sweepOf[i] = (uint8_t)(burn->num("sweep", 0) ? burn->num("sweep", 0) : 5);
			T.igniteOf[i] = (float)burn->num("ignite", 0);
			const JVal *hp = burn->get("hp"); if (!hp || hp->a.size() < 2) { err = "burn.hp는 [최소, 최대]: " + T.ids[i]; return false; } T.baseBurnMin[i] = (uint16_t)hp->a[0].n; T.baseBurnMax[i] = (uint16_t)hp->a[1].n;
			T.burnToOf[i] = MID(burn->str("to", "air")); T.smokeOf[i] = (float)burn->num("smoke", 0);
			if (const JVal *ex = burn->get("explode")) { T.baseExplR[i] = (uint8_t)ex->num("r", 0); T.explP[i] = (uint8_t)ex->num("p", 0); }
		} else T.burnToOf[i] = -1;
		if (const JVal *lf = m.get("life")) { if (lf->a.size() < 2) { err = "life는 [최소, 최대]: " + T.ids[i]; return false; } T.baseLifeMin[i] = (uint16_t)lf->a[0].n; T.baseLifeMax[i] = (uint16_t)lf->a[1].n; }
		T.expireToOf[i] = m.has("expireTo") ? MID(m.str("expireTo")) : AIR; T.expirePOf[i] = (float)m.num("expireP", 0);
		// 기체 표
		if (const JVal *g = m.get("gas")) {
			if (g->has("diffuse") || g->has("fade")) { T.hasGasc[i] = 1; T.gascD[i] = g->num("diffuse", 0); T.gascF[i] = g->num("fade", 0); }
			if (g->has("lift")) { T.hasGlift[i] = 1; T.glift[i] = g->num("lift", 0); }
			if (g->has("jitter")) { T.hasGjit[i] = 1; T.gjit[i] = g->num("jitter", 0); }
			if (g->has("follow")) { T.hasGflw[i] = 1; T.gflw[i] = g->num("follow", 0); }
			if (g->has("speed")) { T.hasGspd[i] = 1; T.gspd[i] = g->num("speed", 0); }
			if (g->has("lateral")) { T.hasGlat[i] = 1; T.glat[i] = g->num("lateral", 0); }
			if (g->has("split")) { T.hasGspl[i] = 1; T.gspl[i] = g->num("split", 0); }
			if (const JVal *q = g->get("prob")) { if (q->a.size() < 4) { err = "gas.prob는 4개: " + T.ids[i]; return false; } T.hasGprob[i] = 1; for (int k = 0; k < 4; k++) T.gprob[i][k] = q->a[k].n; }
		}
		if (m.flag("soluble")) T.SOLU[i] = 1;
		if (m.flag("mixes")) T.MIXG[i] = 1;
		if (m.flag("smoky")) T.SMOKY[i] = 1;
	}
	// 원본은 이름으로 정해 둔 무리. JSON에 soluble/mixes/smoky를 안 적었으면 원본 이름 목록을 쓴다
	auto setIf = [&](uint8_t *arr, const char *id) { int k = T.id(id); if (k >= 0) arr[k] = 1; };
	bool anyS = false, anyM = false, anyK = false; for (int i = 0; i < N; i++) { anyS |= T.SOLU[i]; anyM |= T.MIXG[i]; anyK |= T.SMOKY[i]; }
	if (!anyS) for (const char *id : { "acid", "blood", "poison" }) setIf(T.SOLU, id);
	if (!anyM) for (const char *id : { "water", "acid", "blood", "poison" }) setIf(T.MIXG, id);
	if (!anyK) for (const char *id : { "smoke", "soot" }) setIf(T.SMOKY, id);
	// setGridScale
	for (int i = 0; i < N; i++) {
		T.lifeMin[i] = (uint16_t)(T.baseLifeMin[i] * RES); T.lifeMax[i] = (uint16_t)(T.baseLifeMax[i] * RES);
		T.burnMin[i] = (uint16_t)(T.baseBurnMin[i] * RES); T.burnMax[i] = (uint16_t)(T.baseBurnMax[i] * RES); T.explR[i] = (uint8_t)(T.baseExplR[i] * RES);
	}
	// 반응 표
	auto matchSet = [&](const std::string &sel) {
		std::vector<int> r;
		if (!sel.empty() && sel[0] == '[') { std::string t = sel.substr(1, sel.size() - 2); for (int i = 0; i < N; i++) if (std::find(T.tags[i].begin(), T.tags[i].end(), t) != T.tags[i].end()) r.push_back(i); }
		else r.push_back(MID(sel));
		return r;
	};
	T.RX.assign((size_t)N * N, {}); T.RXA.assign((size_t)N * N, 0);
	if (rx.type == JVal::ARR) for (auto &r : rx.a) {
		std::string dirS = r.str("dir");
		int dirv = dirS == "down" ? 1 : dirS == "up" ? 2 : 0;
		const JVal *blob = r.get("blob");
		for (int a : matchSet(r.str("a"))) for (int b : matchSet(r.str("b"))) {
			int oa = MID(r.str("oa")), ob = MID(r.str("ob"));
			if (r.flag("fast")) { T.hasFast[a] = 1; T.hasFast[b] = 1; }
			Reaction e{};
			e.p = r.num("p", 0); e.name = r.str("name"); e.fast = r.flag("fast"); e.dir = dirv;
			e.cat = r.has("cat") ? MID(r.str("cat")) : -1; e.minAge = r.num("minAge", 0); e.lonely = r.flag("lonely"); e.swap = r.flag("swap");
			e.hasBlob = blob != nullptr && blob->a.size() >= 2; e.blob0 = e.hasBlob ? (int)blob->a[0].n : 0; e.blob1 = e.hasBlob ? (int)blob->a[1].n : 0;
			Reaction f = e; f.oa = oa; f.ob = ob; f.flip = false;
			T.RX[(size_t)a * N + b].push_back(f);
			if (a != b) { Reaction g = e; g.oa = ob; g.ob = oa; g.flip = true; std::swap(g.blob0, g.blob1); T.RX[(size_t)b * N + a].push_back(g); }
		}
	}
	for (size_t q = 0; q < T.RX.size(); q++) { T.RXA[q] = T.RX[q].empty() ? 0 : 1; if (!T.RX[q].empty()) T.ANYA[q / N] = 1; }
	return err.empty();
}

static std::vector<uint8_t> *dummy = nullptr;

World::World(const std::string &materials_json, const std::string &reactions_json, int res, int bw, int bh) {
	std::string e1, e2;
	JVal mats = parse_json(materials_json, &e1), rx = parse_json(reactions_json, &e2);
	RES = res; W = bw * res; H = bh * res; S = W * H;
	if (!e1.empty()) error = "materials.json " + e1; else if (!e2.empty()) error = "reactions.json " + e2;
	else build_table(M, mats, rx, RES, error);
	if (!error.empty()) { const char *fb = "[{\"id\":\"air\",\"kind\":\"gas\",\"dens\":1,\"color\":[0,0,0]}]"; std::string e3; JVal a = parse_json(fb), b = parse_json("[]"); build_table(M, a, b, RES, e3); }
	auto opt = [&](const char *id) { return M.id(id); };
	AIR = std::max(0, opt("air")); FIRE = opt("fire"); SMOKE = opt("smoke"); SOOT = opt("soot"); WATER_ID = opt("water"); LAVA_ID = opt("lava");
	STEAM = opt("steam"); TOXGAS = opt("toxgas"); FGAS = opt("fgas"); FGAS2 = opt("fgas2");
	CW = (W + 31) / 32; CHN = (H + 31) / 32; NC = CW * CHN;
	// 칸 배열: 앞뒤로 여유 줄을 두어, 원본이 배열 밖을 읽던 곳(undefined)이 '없는 물질'로 읽히게 한다
	const int G = 8 * W;
	const float NaN = std::numeric_limits<float>::quiet_NaN();
	matBuf.assign(S + 2 * G, OUT); mat = matBuf.data() + G;
	for (int i = 0; i < S; i++) mat[i] = (uint8_t)AIR;
	lifeBuf.assign(S + 2 * G, 0); life = lifeBuf.data() + G;
	burnBuf.assign(S + 2 * G, 0); burn = burnBuf.data() + G;
	elecBuf.assign(S + 2 * G, 0); elec = elecBuf.data() + G;
	shadeBuf.assign(S + 2 * G, 0); shade = shadeBuf.data() + G;
	stampBuf.assign(S + 2 * G, 0); stamp = stampBuf.data() + G;
	concBuf.assign(S + 2 * G, 0); conc = concBuf.data() + G;
	fireTBuf.assign(S + 2 * G, 0); fireT = fireTBuf.data() + G;
	stainMBuf.assign(S + 2 * G, 0); stainM = stainMBuf.data() + G;
	stainABuf.assign(S + 2 * G, 0); stainA = stainABuf.data() + G;
	fallNBuf.assign(S + 2 * G, 0); fallN = fallNBuf.data() + G;
	dirBuf.assign(S + 2 * G, 0); dir = dirBuf.data() + G;
	velBuf.assign(S + 2 * G, NaN); vel = velBuf.data() + G; for (int i = 0; i < S; i++) vel[i] = 0;
	hvBuf.assign(S + 2 * G, NaN); hv = hvBuf.data() + G; for (int i = 0; i < S; i++) hv[i] = 0;
	creepBuf.assign(S + 2 * G, NaN); creep = creepBuf.data() + G; for (int i = 0; i < S; i++) creep[i] = 0;
	cx0.assign(NC, 32767); cy0.assign(NC, 32767); cx1.assign(NC, -1); cy1.assign(NC, -1);
	nx0.assign(NC, 32767); ny0.assign(NC, 32767); nx1.assign(NC, -1); ny1.assign(NC, -1);
	TW = (W + TSZ - 1) / TSZ; tileDirty.assign((size_t)TW * ((H + TSZ - 1) / TSZ), 1);
	rowVer.assign(H, 0); lvF.assign(H * 2, -1); lvV.assign(H * 2, 0); lvM.assign(H * 2, 0); lvLo.assign(H * 2, 0); lvHi.assign(H * 2, 0);
	CQ.assign(4096, 0); CD.assign(4096, 0); CV.assign(4096, 0); noAnc.assign(S, 0);
	TLIM = 160 * RES;
	VS = 4 * RES; VGW = (int)std::ceil((double)W / VS) + 2; VGH = (int)std::ceil((double)H / VS) + 2;
	size_t VN = (size_t)VGW * VGH;
	VU.assign(VN, 0); VV.assign(VN, 0); VP.assign(VN, 0); DU.assign(VN, 0); DV.assign(VN, 0); DT.assign(VN, 0); GD.assign(VN, 0); GDA.assign(VN, 0); VSOL.assign(VN, 0);
	VNZ.assign(64 * 64, 0);
	{ // 원본: sd = (sd * 1103515245 + 12345) & 0x7fffffff — 곱은 실수(double)로 계산된 뒤 32비트로 잘림
		double sd = 4242;
		for (int q = 0; q < 64 * 64; q++) {
			double prod = sd * 1103515245.0 + 12345.0;
			double md = std::fmod(prod, 4294967296.0); if (md < 0) md += 4294967296.0;
			uint32_t u = (uint32_t)md; sd = (double)(u & 0x7fffffffu);
			VNZ[q] = (float)(sd / 2147483647.0);
		}
	}
	SMK.life = 0.125;
	(void)dummy;
}

} // namespace sandsim
