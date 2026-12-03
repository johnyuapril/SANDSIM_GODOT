#include "sand_world.h"
#include <algorithm>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/world2d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;

SandWorld::SandWorld() {}
SandWorld::~SandWorld() {}

void SandWorld::_ready() {
	if (Engine::get_singleton()->is_editor_hint()) return;
	if (!world) setup();
}

bool SandWorld::setup() {
	String mj = FileAccess::get_file_as_string(materials_path), rj = FileAccess::get_file_as_string(reactions_path);
	if (mj.is_empty()) { UtilityFunctions::push_error("SandWorld: 물질 파일을 못 읽음: ", materials_path); return false; }
	CharString a = mj.utf8(), b = rj.utf8();
	world = std::make_unique<sandsim::World>(std::string(a.get_data()), rj.is_empty() ? std::string("[]") : std::string(b.get_data()), res, grid_width, grid_height);
	if (!world->error.empty()) {
		UtilityFunctions::push_error("SandWorld: ", String::utf8(world->error.c_str()));
		world.reset();
		return false;
	}
	if (!bounce_path.is_empty()) {
		String bj = FileAccess::get_file_as_string(bounce_path);
		if (bj.is_empty()) UtilityFunctions::push_warning("SandWorld: 튕김 표를 못 읽음(튕김 없이 진행): ", bounce_path);
		else { std::string err; CharString c = bj.utf8(); if (!world->loadBounce(std::string(c.get_data()), err)) UtilityFunctions::push_error("SandWorld: 튕김 표 오류: ", String::utf8(err.c_str())); }
	}
	if (!weapons_path.is_empty()) {
		String wj = FileAccess::get_file_as_string(weapons_path);
		if (!wj.is_empty()) { std::string err; CharString c = wj.utf8(); if (!world->loadWeapons(std::string(c.get_data()), err)) UtilityFunctions::push_error("SandWorld: 무기 표 오류: ", String::utf8(err.c_str())); }
	}
	if (pending_seed) world->reseed(pending_seed);
	bodies.reset();
	if (rigid) bodies = std::make_unique<SandBodies>(world.get(), physics_scale);
	world->hookProjHit = [this](int x, int y, double vx, double vy, double dmg) { if (bodies) bodies->hit(x, y, vx, vy, dmg); };
	world->hookExplode = [this](int x, int y, int r, double p) { if (bodies) bodies->onExplode(x, y, r, p); emit_signal("exploded", x, y, r, p); };
	img_w = img_h = 0; image.unref();
	view.resize((int64_t)world->W * world->H * 4);
	view_img = Image::create_empty(world->W, world->H, false, Image::FORMAT_RGBA8);
	view_tex = ImageTexture::create_from_image(view_img);
	hist.clear(); origin.clear(); frozen = false;
	upload();
	return true;
}

void SandWorld::set_seed(int64_t s) { pending_seed = (uint32_t)s; if (world) world->reseed((uint32_t)s); }
int64_t SandWorld::get_seed() const { return world ? (int64_t)world->seed : (int64_t)pending_seed; }

void SandWorld::_process(double) {}
void SandWorld::_physics_process(double) {
	if (Engine::get_singleton()->is_editor_hint() || !world) return;
	tick();
}
// 한 틱: 덩어리 찍기 → 시뮬 RES번 → 무너짐 검사 → 그리기(덩어리가 찍힌 상태) → 덩어리 지우기·힘 → (Godot 물리 진행)
void SandWorld::tick() {
	if (frozen) return;
	if (bodies) bodies->postStep();
	if (running) for (int k = 0; k < world->RES; k++) world->step();
	if (bodies) { if (collapse_on) bodies->collapse(); else world->broken.clear(); }
	if (auto_draw) upload(); else if (view_on) update_view(false);   // auto_draw를 끄면 셰이더용 칸 정보만 갱신
	if (bodies) bodies->preStep();
	if (hist_on) record();
}
void SandWorld::_notification(int what) {
	if (what == NOTIFICATION_EXIT_TREE) bodies.reset();
}

void SandWorld::upload() {
	if (!world) return;
	int rx = 0, ry = 0, rw = world->W, rh = world->H;
	if (view_rect.size.x > 0 && view_rect.size.y > 0) {
		rx = std::max(0, view_rect.position.x); ry = std::max(0, view_rect.position.y);
		rw = std::min(world->W, view_rect.position.x + view_rect.size.x) - rx; rh = std::min(world->H, view_rect.position.y + view_rect.size.y) - ry;
		if (rw <= 0 || rh <= 0) return;
	}
	if (rw != img_w || rh != img_h || image.is_null()) {
		img_w = rw; img_h = rh;
		pixels.resize((int64_t)rw * rh * 4);
		image = Image::create_empty(rw, rh, false, Image::FORMAT_RGBA8);
		texture = ImageTexture::create_from_image(image);
	}
	img_x = rx; img_y = ry;
	world->renderRegion(pixels.ptrw(), rx, ry, rw, rh);
	image->set_data(rw, rh, false, Image::FORMAT_RGBA8, pixels);
	texture->update(image);
	if (mat_tex_on) {
		const bool fresh = mimage.is_null() || mimage->get_width() != rw || mimage->get_height() != rh;
		mpixels.resize((int64_t)rw * rh * 3);
		fpixels.resize((int64_t)rw * rh * 4);
		uint8_t *fd = fpixels.ptrw();
		uint8_t *d = mpixels.ptrw();
		const size_t wsz = (size_t)world->W * world->H;
		if (ffield.size() != wsz) ffield.assign(wsz, 0.0f);
		fmask.resize((size_t)rw * rh);
		float wsum = 0.0f;
		for (int k = -ff_r; k <= ff_r; k++) wsum += (float)(ff_r + 1 - std::abs(k));
		float vsum = 0.0f;
		for (int k = 0; k <= ff_r; k++) vsum += (float)(ff_r + 1 - k);
		for (int y = 0; y < rh; y++) {
			const int row = (ry + y) * world->W + rx;
			for (int x = 0; x < rw; x++) {
				const int i = row + x;
				uint8_t *o = d + ((int64_t)y * rw + x) * 3;
				o[0] = world->mat[i];
				o[1] = world->burn[i] > 0 ? (uint8_t)std::min(255, 40 + world->fireT[i] * 2) : 0;   // 타는 칸: 40~240
				// B: 녹는 액체(피·산·독)는 진하기(물에 섞여 옅어진 정도, 셰이더가 물색과 섞어 희석을 그림), 다른 액체는 255, 나머지는 수명
				{ const int m = world->mat[i]; o[2] = world->M.SOLU[m] ? world->conc[i] : (world->M.riseOf[m] > 0 ? (uint8_t)std::min<int>(255, world->life[i]) : (world->M.kindOf[m] == 2 ? 255 : (uint8_t)std::min<int>(255, world->life[i]))); }   // 기포(rise > 0)는 고정 번호
				fmask[(size_t)y * rw + x] = world->burn[i] > 0 ? 4 : ((ff_id >= 0 && world->mat[i] == ff_id) ? 1 : 0);   // 타는 연료 4, 날리는 불 1(불꽃 뿌리는 연료에서만 서도록)
			}
		}
		// 불 바탕: 가로로 넓게 이어진 불(삼각 가중 합)과, 세로로 쌓인 불(타는 막대 — 아래쪽으로 이어진 양) 중 큰 것
		for (int y = 0; y < rh; y++) {
			const int row = (ry + y) * world->W + rx;
			const uint8_t *m = fmask.data() + (size_t)y * rw;
			for (int x = 0; x < rw; x++) {
				float s = 0.0f;
				for (int k = -ff_r; k <= ff_r; k++) {
					const int xx = x + k;
					if (xx >= 0 && xx < rw) s += (float)(m[xx] * (ff_r + 1 - std::abs(k)));
				}
				float v = 0.0f;
				if (m[x]) {
					for (int k = 0; k <= ff_r && y + k < rh; k++)
						v += (float)(fmask[(size_t)(y + k) * rw + x] * (ff_r + 1 - k));
				}
				float val = std::min(1.0f, std::max(s / wsum * 0.4f, v / vsum * 0.2f));
				float &p = ffield[(size_t)row + x];
				p = p * ff_keep + val * (1.0f - ff_keep);
				fd[((int64_t)y * rw + x) * 4] = (uint8_t)std::min(255.0f, p * 255.0f + 0.5f);
			}
		}
		// G: 아래쪽 32칸·좌우 6칸 안의 가장 센 불 바탕(셰이더가 불 없는 곳을 바로 건너뛰게)
		fcol.resize((size_t)rw * rh);
		for (int x = 0; x < rw; x++) {
			uint8_t mx = 0;
			for (int y = rh - 1; y >= 0; y--) {
				// 32칸 창의 최댓값: 간단히 다시 훑는다(작은 창)
				mx = 0;
				for (int k = 0; k < 32 && y + k < rh; k++) mx = std::max(mx, fd[((int64_t)(y + k) * rw + x) * 4]);
				fcol[(size_t)y * rw + x] = mx;
			}
		}
		for (int y = 0; y < rh; y++) {
			for (int x = 0; x < rw; x++) {
				uint8_t mx = 0;
				for (int k = -6; k <= 6; k++) { const int xx = x + k; if (xx >= 0 && xx < rw) mx = std::max(mx, fcol[(size_t)y * rw + xx]); }
				fd[((int64_t)y * rw + x) * 4 + 1] = mx;
			}
		}
		// B, A: 이 줄에서 불 바탕이 이어진 덩어리(바탕 > ff_min)의 폭과, 덩어리 왼쪽 끝에서 이 칸까지 거리(칸).
		// 셰이더가 덩어리 크기에 맞춰 혀 개수·크기를 고른다(작은 불은 가는 혀 한두 개, 넓은 불은 큰 몸통 + 여러 혀)
		{
			const uint8_t th = (uint8_t)(ff_min * 255.0f);
			// 아래 줄부터 올라가며: 위쪽 조각(흩날리는 불·꼭대기)은 바로 아래(두 줄까지) 더 넓은 덩어리를 물려받는다
			std::vector<int> runL((size_t)rw * rh, 0), runW((size_t)rw * rh, 0);
			std::vector<int> ownL((size_t)rw * rh, 0), ownW((size_t)rw * rh, 0);
			if (rsmooth.size() != wsz * 2) rsmooth.assign(wsz * 2, 0.0f);
			if (fuelmem.size() != wsz) fuelmem.assign(wsz, 0.0f);
			// 덩어리는 실제로 타는 칸(연료)으로만 잡는다: 흐린 불 바탕은 연료 바깥 몇 칸까지 번져 있어서,
			// 그걸로 잡으면 불 밑동이 타는 물체를 벗어나 공중에 일자로 뜬다. 두 칸 이하 틈은 이어 준다
			std::vector<uint8_t> fuel(rw);
			for (int y = rh - 1; y >= 0; y--) {
				uint8_t *rowp = fd + (int64_t)y * rw * 4;
				const uint8_t *m = fmask.data() + (size_t)y * rw;
				// 연료는 몇 프레임 기억한다: 타는 칸이 한 프레임 비어도(불이 옮겨 붙는 순간 등) 불꽃이 통째로 꺼졌다 켜지지 않게
				for (int x = 0; x < rw; x++) {
					float &fm = fuelmem[(size_t)(ry + y) * world->W + rx + x];
					fm = m[x] >= 4 ? std::min(1.0f, fm + 0.25f) : fm * 0.8f;   // 새로 붙은 불은 두 프레임 넘게 타야 연료로(한 프레임 반짝 불 무시)
					fuel[x] = fm > 0.3f ? 1 : 0;
				}
				for (int x = 1; x < rw - 1; x++) {
					if (fuel[x]) continue;
					bool l = false, r = false;
					const float *fr = fuelmem.data() + (size_t)(ry + y) * world->W + rx;
					for (int k = 1; k <= 2; k++) { if (x - k >= 0 && fr[x - k] > 0.3f) l = true; if (x + k < rw && fr[x + k] > 0.3f) r = true; }
					if (l && r) fuel[x] = 1;
				}
				int x = 0;
				while (x < rw) {
					if (!fuel[x] || rowp[x * 4] <= th) { rowp[x * 4 + 2] = 0; rowp[x * 4 + 3] = 0; rsmooth[((size_t)(ry + y) * world->W + rx + x) * 2] = 0.0f; x++; continue; }
					int e = x;
					while (e < rw && fuel[e] && rowp[e * 4] > th) e++;
					int bl = x, bw = e - x;
					for (int dy = 1; dy <= 2 && y + dy < rh; dy++)
						for (int k = x; k < e; k++) {
							const size_t j = (size_t)(y + dy) * rw + k;
							// 바로 아래 두 줄의 '제 덩어리'만 물려받는다(물려받은 값을 또 물려주지 않음). 사슬처럼 이어 받으면
							// 바닥 불 위에 선 나무 기둥 꼭대기까지 바닥 불 폭이 올라가 공중에 네모 불덩이가 생긴다
							if (ownW[j] > bw) { bw = ownW[j]; bl = ownL[j]; }
						}
					for (int k = x; k < e; k++) {
						const size_t j = (size_t)y * rw + k;
						runL[j] = bl; runW[j] = bw; ownL[j] = x; ownW[j] = e - x;
						// 폭·왼쪽 끝은 앞 프레임과 섞는다: 덩어리가 갑자기 합쳐지거나 갈라져도 혀 배치가 몇 프레임에 걸쳐 바뀌게
						const size_t g = (size_t)(ry + y) * world->W + rx + k;
						float &sw = rsmooth[g * 2], &sl = rsmooth[g * 2 + 1];
						if (sw <= 0.0f) { sw = (float)bw; sl = (float)bl; }
						else { sw = sw * ff_run_keep + (float)bw * (1.0f - ff_run_keep); sl = sl * ff_run_keep + (float)bl * (1.0f - ff_run_keep); }
						rowp[k * 4 + 2] = (uint8_t)std::min(255, (int)(sw + 0.5f));
						rowp[k * 4 + 3] = (uint8_t)std::min(255, std::max(0, (int)((float)k - sl + 0.5f)));
					}
					x = e;
				}
			}
		}
		// 기체 바탕: 기체 칸(밀도 1, 그 색)을 가로·세로 상자로 흐리게 모으고 앞 프레임과 섞는다
		{
			const int R = gf_r; const float inv = 1.0f / (float)((2 * R + 1) * (2 * R + 1));
			if (gfield.size() != wsz * 4) gfield.assign(wsz * 4, 0.0f);
			gtmp.assign((size_t)rw * rh * 4, 0.0f);
			for (int y = 0; y < rh; y++) {
				const int row = (ry + y) * world->W + rx;
				for (int x = 0; x < rw; x++) {
					float s[4] = { 0, 0, 0, 0 };
					for (int k = -R; k <= R; k++) {
						const int xx = x + k; if (xx < 0 || xx >= rw) continue;
						const int m = world->mat[row + xx];
						if (world->M.kindOf[m] == 0 && m != world->AIR) {
							const auto &cc = world->M.color[m];
							s[0] += 1.0f; s[1] += cc[0]; s[2] += cc[1]; s[3] += cc[2];
						}
					}
					float *o = gtmp.data() + ((size_t)y * rw + x) * 4;
					o[0] = s[0]; o[1] = s[1]; o[2] = s[2]; o[3] = s[3];
				}
			}
			gpixels.resize((int64_t)rw * rh * 4);
			uint8_t *gd = gpixels.ptrw();
			for (int y = 0; y < rh; y++) {
				const int row = (ry + y) * world->W + rx;
				for (int x = 0; x < rw; x++) {
					float s[4] = { 0, 0, 0, 0 };
					for (int k = -R; k <= R; k++) {
						const int yy = y + k; if (yy < 0 || yy >= rh) continue;
						const float *t = gtmp.data() + ((size_t)yy * rw + x) * 4;
						s[0] += t[0]; s[1] += t[1]; s[2] += t[2]; s[3] += t[3];
					}
					float *p = gfield.data() + ((size_t)row + x) * 4;
					for (int j = 0; j < 4; j++) p[j] = p[j] * gf_keep + s[j] * inv * (1.0f - gf_keep);
					uint8_t *o = gd + ((int64_t)y * rw + x) * 4;
					if (p[0] > 0.001f) {
						o[0] = (uint8_t)std::min(255.0f, p[1] / p[0]); o[1] = (uint8_t)std::min(255.0f, p[2] / p[0]); o[2] = (uint8_t)std::min(255.0f, p[3] / p[0]);
					} else { o[0] = o[1] = o[2] = 128; }
					o[3] = (uint8_t)std::min(255.0f, p[0] * 255.0f + 0.5f);
				}
			}
			if (fresh) {
				gimage = Image::create_from_data(rw, rh, false, Image::FORMAT_RGBA8, gpixels);
				gtexture = ImageTexture::create_from_image(gimage);
			} else {
				gimage->set_data(rw, rh, false, Image::FORMAT_RGBA8, gpixels);
				gtexture->update(gimage);
			}
		}
		if (fresh) {
			mimage = Image::create_from_data(rw, rh, false, Image::FORMAT_RGB8, mpixels);
			mtexture = ImageTexture::create_from_image(mimage);
			fimage = Image::create_from_data(rw, rh, false, Image::FORMAT_RGBA8, fpixels);
			fimage->generate_mipmaps();   // 넓은 불빛을 셰이더가 싸게 읽도록(작은 그림일수록 넓게 퍼진 빛)
			ftexture = ImageTexture::create_from_image(fimage);
		} else {
			mimage->set_data(rw, rh, false, Image::FORMAT_RGB8, mpixels);
			mtexture->update(mimage);
			fimage->set_data(rw, rh, false, Image::FORMAT_RGBA8, fpixels);
			fimage->generate_mipmaps();
			ftexture->update(fimage);
		}
	}
	if (view_on) update_view(false);
	queue_redraw();
}

// 셰이더용 칸 정보 그림 (덩어리가 찍혀 있을 때 부름)
void SandWorld::update_view(bool) {
	if (!world || view_img.is_null()) return;
	uint8_t *v = view.ptrw(); const int S = world->S;
	for (int i = 0; i < S; i++) {
		uint8_t *q = v + (size_t)i * 4;
		q[0] = world->mat[i]; q[1] = world->shade[i];
		q[2] = (uint8_t)(world->burn[i] ? std::min(255, 140 + (int)world->fireT[i]) : 0);
		q[3] = bodies && bodies->owner[i] ? 255 : 0;
	}
	for (auto &pt : world->particles) {   // 날아가는 알갱이(파편)도: A=128
		const int x = (int)pt.x, y = (int)pt.y; if (x < 0 || y < 0 || x >= world->W || y >= world->H) continue;
		uint8_t *q = v + ((size_t)y * world->W + x) * 4; q[0] = (uint8_t)pt.m; q[2] = pt.burn ? 200 : 0; q[3] = 128;
	}
	view_img->set_data(world->W, world->H, false, Image::FORMAT_RGBA8, view);
	view_tex->update(view_img);
}

// ---- 시간 기록 ----
void SandWorld::record() {
	scratch.resize(world->fixedSize());
	world->saveFixed(scratch.data());
	std::vector<uint8_t> var; var.reserve(4096);
	world->saveVar(var);
	if (bodies) bodies->save(var);
	hist.record(scratch.data(), scratch.size(), std::move(var));
	if (origin.empty()) origin = scratch;
}
void SandWorld::load_current() {
	if (hist.empty()) return;
	world->loadFixed(hist.fixed());
	const std::vector<uint8_t> &v = hist.var(); const uint8_t *p = v.data(), *e = p + v.size();
	world->loadVar(p, e);
	if (bodies) bodies->load(p, e);
	// 보여 주기: 몸체를 잠깐 찍고 평소처럼 그린 뒤(엔진 자체 그림·효과 그대로), 찍기 전 상태로 되돌림
	if (bodies) bodies->stampAll();
	if (auto_draw) upload(); else if (view_on) update_view(false);
	if (bodies) {
		bodies->dropStamps();
		world->loadFixed(hist.fixed());
		const uint8_t *p2 = v.data(), *e2 = p2 + v.size();
		world->loadVar(p2, e2);
	}
	queue_redraw();
}
void SandWorld::set_history_enabled(bool v) { hist_on = v; if (!v) { hist.clear(); if (frozen) set_time_frozen(false); } }
int SandWorld::history_seek(int index) {
	if (!world || hist.empty()) return -1;
	if (!frozen) { frozen = true; if (bodies) bodies->setActive(false); }
	if (index != hist.index()) { hist.seek(index); load_current(); }
	return hist.index();
}
int SandWorld::history_step(int frames) { return hist.empty() ? -1 : history_seek(hist.index() + frames); }
void SandWorld::history_resume() {
	if (!frozen) return;
	frozen = false; hist.truncate();
	if (bodies) bodies->setActive(true);
}
void SandWorld::history_clear() { hist.clear(); if (frozen) { frozen = false; if (bodies) bodies->setActive(true); } }
void SandWorld::set_time_frozen(bool v) {
	if (v == frozen) return;
	if (v) { frozen = true; if (bodies) bodies->setActive(false); }
	else history_resume();
}
void SandWorld::history_mark_origin() { if (!world) return; origin.resize(world->fixedSize()); world->saveFixed(origin.data()); }
void SandWorld::history_origin_from(int index) { if (hist.empty()) return; hist.fixedAt(index, origin); }
int SandWorld::restore_area(int x, int y, int r, double prob) {
	if (!world || origin.size() != world->fixedSize()) return 0;
	touch();
	return world->restoreCells(origin.data(), x, y, r, prob);
}

Ref<Image> SandWorld::render_image() { upload(); return image; }

void SandWorld::_draw() {
	if (!auto_draw || texture.is_null() || !world) return;
	const float s = cell_size / (float)world->RES;
	draw_texture_rect(texture, Rect2(img_x * s, img_y * s, img_w * s, img_h * s), false);
}

void SandWorld::step(int n) { if (world) for (int k = 0; k < n; k++) world->step(); }
void SandWorld::clear() { touch(); if (bodies) bodies->clear(); if (world) world->clear(); }
void SandWorld::set_cell(int x, int y, int m) { touch(); if (in_bounds(x, y) && valid_mat(m)) world->setCell(x, y, m); }
int SandWorld::get_cell(int x, int y) const {
	if (!in_bounds(x, y)) return -1;
	const int m = world->mat[y * world->W + x];
	if (bodies && m == world->AIR) { int bm = -1; if (bodies->bodyAtGeom(x, y, &bm)) return bm; }   // 틱 사이에는 덩어리가 지워져 있으므로 모양으로 찾음
	return m;
}
void SandWorld::paint(int x, int y, int r, int m, double prob) { touch(); if (world && valid_mat(m)) world->paint(x, y, r, m, prob); }
void SandWorld::fill_rect(int x0, int y0, int x1, int y1, int m, double prob) { touch(); if (world && valid_mat(m)) world->rect(x0, y0, x1, y1, m, prob); }
void SandWorld::explode(int x, int y, int r, double power) { touch(); if (world) world->explode(x, y, r, power); }
void SandWorld::ignite(int x, int y, int r) { touch(); if (world) world->igniteArea(x, y, r); }
int SandWorld::zap(int x, int y) { touch(); return world ? world->zap(x, y) : 0; }
void SandWorld::shoot(double x, double y, double vx, double vy, int material, int max_bounces, int burn) { touch(); if (world && valid_mat(material)) world->shoot(x, y, vx, vy, material, max_bounces, burn); }
void SandWorld::set_bounce(int m, double e, double f) { if (world && valid_mat(m)) { world->BT.e[m] = e; world->BT.f[m] = f; } }
void SandWorld::set_stain_bounce(int m, double e, double f) { if (world && valid_mat(m)) { world->BT.stainE[m] = e; world->BT.stainF[m] = f; } }
Dictionary SandWorld::get_bounce(int m) const { Dictionary d; if (world && m >= 0 && m < world->M.N) { d["e"] = world->BT.e[m]; d["f"] = world->BT.f[m]; d["stain_e"] = world->BT.stainE[m]; d["stain_f"] = world->BT.stainF[m]; } return d; }
void SandWorld::stain(int x, int y, int r, int m, int amount) {
	if (!world || !valid_mat(m)) return;
	for (int yy = y - r; yy <= y + r; yy++) for (int xx = x - r; xx <= x + r; xx++) {
		if (xx < 0 || yy < 0 || xx >= world->W || yy >= world->H || (xx - x) * (xx - x) + (yy - y) * (yy - y) > r * r) continue;
		const int j = yy * world->W + xx; if (world->M.kindOf[world->mat[j]] != 3) continue;
		world->stainM[j] = (uint8_t)m; world->stainA[j] = (uint8_t)std::max(0, std::min(255, amount));
	}
	world->markRect(x - r, y - r, x + r, y + r);
}
Array SandWorld::weapon_list() const {
	Array a; if (!world) return a;
	for (auto &w : world->weapons) {
		Dictionary d; d["id"] = String::utf8(w.id.c_str()); d["name"] = String::utf8(w.name.c_str()); d["kind"] = w.kind == 0 ? "grain" : w.kind == 2 ? "beam" : "proj";
		d["rate"] = w.rate; d["power"] = w.power; d["size"] = w.size; d["color"] = Color(w.color[0] / 255.0, w.color[1] / 255.0, w.color[2] / 255.0);
		a.push_back(d);
	}
	return a;
}
bool SandWorld::fire(const String &weapon, double x, double y, double dx, double dy, double power, double size) { touch();
	if (!world) return false; CharString c = weapon.utf8(); const int wi = world->weaponIndex(std::string(c.get_data())); if (wi < 0) return false;
	world->fire(wi, x, y, dx, dy, power, size); return true;
}
int SandWorld::get_projectile_count() const { return world ? (int)world->projs.size() : 0; }
String SandWorld::set_weapons_json(const String &json) {
	if (!world) return "세계가 없음";
	std::string err; CharString c = json.utf8();
	const size_t n0 = world->weapons.size();
	if (!world->loadWeapons(std::string(c.get_data()), err)) return String::utf8(err.c_str());
	if (world->weapons.size() != n0) { world->projs.clear(); world->beams.clear(); }   // 탄은 무기 번호를 들고 있음. 수가 같으면 날아가는 탄도 새 값을 바로 씀
	return "";
}
String SandWorld::set_bounce_json(const String &json) {
	if (!world) return "세계가 없음";
	std::string err; CharString c = json.utf8();
	if (!world->loadBounce(std::string(c.get_data()), err)) return String::utf8(err.c_str());
	return "";
}
PackedFloat32Array SandWorld::get_projectiles() const {
	PackedFloat32Array a; if (!world) return a;
	for (auto &p : world->projs) { a.push_back(p.x); a.push_back(p.y); a.push_back(p.vx); a.push_back(p.vy); a.push_back(p.r); a.push_back(p.bounces); a.push_back(p.life); a.push_back(p.stuck ? 1 : 0); a.push_back(p.w); }
	return a;
}
void SandWorld::clear_projectiles() { if (world) { world->projs.clear(); world->beams.clear(); } }
void SandWorld::set_bounce_enabled(bool on) { if (world) world->BT.on = on; }
bool SandWorld::is_bounce_enabled() const { return world && world->BT.on; }
void SandWorld::wake_all() { if (world) world->wakeAll(); }

int SandWorld::material_id(const String &id) const { return world ? world->M.id(std::string(id.utf8().get_data())) : -1; }
PackedStringArray SandWorld::material_ids() const {
	PackedStringArray r; if (!world) return r;
	for (auto &s : world->M.ids) r.push_back(String::utf8(s.c_str()));
	return r;
}
Dictionary SandWorld::material_info(int m) const {
	Dictionary d; if (!valid_mat(m)) return d;
	const auto &T = world->M;
	static const char *kinds[] = { "gas", "powder", "liquid", "static", "fire" };
	d["id"] = String::utf8(T.ids[m].c_str()); d["name"] = String::utf8(T.names[m].c_str());
	d["kind"] = kinds[T.kindOf[m] < 5 ? T.kindOf[m] : 0];
	d["color"] = Color(T.color[m][0] / 255.0, T.color[m][1] / 255.0, T.color[m][2] / 255.0);
	d["density"] = T.densOf[m];
	return d;
}
Dictionary SandWorld::counts() const {
	Dictionary d; if (!world) return d;
	std::vector<int> c = world->counts();
	for (int i = 0; i < world->M.N; i++) if (c[i]) d[String::utf8(world->M.ids[i].c_str())] = c[i];
	return d;
}
int SandWorld::get_frame() const { return world ? world->frame : 0; }
int SandWorld::get_active_cells() const { return world ? world->lastActiveCells : 0; }
int SandWorld::get_active_chunks() const { return world ? world->lastActiveChunks : 0; }
int SandWorld::get_particle_count() const { return world ? (int)world->particles.size() : 0; }
int SandWorld::get_width() const { return world ? world->W : grid_width * res; }
int SandWorld::get_height() const { return world ? world->H : grid_height * res; }
bool SandWorld::is_burning(int x, int y) const { return in_bounds(x, y) && world->burn[y * world->W + x] > 0; }

// 불 격자: 영역 r을 g칸 네모로 나눠, 타는 칸이나 불 칸(fire_id)이 있는 네모마다 [네모x, 네모y, 타는 칸 수, 불 칸 수]를 돌려준다.
// 게임 쪽에서 불꽃 그림을 얹을 자리를 찾는 데 쓴다 (칸마다 get_cell을 부르면 너무 느림)
PackedInt32Array SandWorld::fire_grid(Rect2i r, int g, int fire_id) const {
	PackedInt32Array out;
	if (!world || g < 1) return out;
	const int W = world->W, H = world->H;
	int x0 = r.position.x < 0 ? 0 : r.position.x, y0 = r.position.y < 0 ? 0 : r.position.y;
	int x1 = r.position.x + r.size.x; if (x1 > W) x1 = W;
	int y1 = r.position.y + r.size.y; if (y1 > H) y1 = H;
	x0 -= x0 % g; y0 -= y0 % g;
	for (int by = y0; by < y1; by += g) {
		for (int bx = x0; bx < x1; bx += g) {
			int nb = 0, nf = 0;
			for (int y = by; y < by + g && y < H; y++) {
				const int row = y * W;
				for (int x = bx; x < bx + g && x < W; x++) {
					if (world->burn[row + x] > 0) nb++;
					else if (world->mat[row + x] == fire_id) nf++;
				}
			}
			if (nb + nf > 0) { out.push_back(bx / g); out.push_back(by / g); out.push_back(nb); out.push_back(nf); }
		}
	}
	return out;
}

PackedByteArray SandWorld::get_material_bytes() const {
	PackedByteArray b; if (!world) return b;
	b.resize(world->S); memcpy(b.ptrw(), world->mat, world->S);
	return b;
}

static double *tune_ptr(sandsim::World *w, const String &g, const String &k) {
	if (!w) return nullptr;
	std::string key = k.utf8().get_data();
	auto soot = [&](sandsim::SootTune &t) -> double * {
		if (key == "gs") return &t.gs; if (key == "gu") return &t.gu; if (key == "gh") return &t.gh; if (key == "gd") return &t.gd;
		if (key == "rate") return &t.rate; if (key == "endRate") return &t.endRate; if (key == "life") return &t.life; if (key == "fade") return &t.fade;
		if (key == "lift") return &t.lift; if (key == "lat") return &t.lat; if (key == "jit") return &t.jit; if (key == "heat") return &t.heat;
		if (key == "burnHeat") return &t.burnHeat; if (key == "upMax") return &t.upMax; if (key == "swirl") return &t.swirl; if (key == "press") return &t.press;
		if (key == "scatter") return &t.scatter; if (key == "cap") return &t.cap; return nullptr;
	};
	if (g == "soot") return soot(w->ST);
	if (g == "smoke") return soot(w->SMK);
	if (g == "fgas") {
		auto &t = w->FGT;
		if (key == "lift") return &t.lift; if (key == "flow") return &t.flow; if (key == "jit") return &t.jit; if (key == "speed") return &t.speed; if (key == "split") return &t.split;
		if (key == "fade") return &t.fade; if (key == "life") return &t.life; if (key == "ignite") return &t.ignite; if (key == "sweep") return &t.sweep; if (key == "boomConc") return &t.boomConc;
	}
	if (g == "tox") {
		auto &t = w->TXT;
		if (key == "move") return &t.move; if (key == "scan") return &t.scan; if (key == "split") return &t.split; if (key == "fade") return &t.fade; if (key == "life") return &t.life;
		if (key == "ignite") return &t.ignite; if (key == "minConc") return &t.minConc; if (key == "sweep") return &t.sweep;
	}
	return nullptr;
}
void SandWorld::set_tune(const String &group, const String &key, double value) {
	if (!world) return;
	if (group == "mode") {
		bool v = value != 0;
		if (key == "alt_liquid") world->ALT_LIQ = v; else if (key == "alt_gas") world->ALT_GAS = v;
		else if (key == "half_gas") world->HALF_GAS = v; else if (key == "merge_gas") world->MERGE_GAS = v;
		return;
	}
	if (double *p = tune_ptr(world.get(), group, key)) *p = value;
	else UtilityFunctions::push_warning("SandWorld.set_tune: 모르는 값 ", group, ".", key);
}
double SandWorld::get_tune(const String &group, const String &key) const {
	if (!world) return 0;
	if (group == "mode") {
		if (key == "alt_liquid") return world->ALT_LIQ; if (key == "alt_gas") return world->ALT_GAS;
		if (key == "half_gas") return world->HALF_GAS; if (key == "merge_gas") return world->MERGE_GAS; return 0;
	}
	double *p = tune_ptr(world.get(), group, key); return p ? *p : 0;
}
void SandWorld::set_record_events(bool v) { if (world) world->recordEvents = v; }
Dictionary SandWorld::take_events() {
	Dictionary d; if (!world) return d;
	for (auto &kv : world->events) d[String::utf8(kv.first.c_str())] = kv.second;
	world->events.clear();
	return d;
}

int SandWorld::add_barrel(int x, int y, int content, int radius) { touch(); if (!bodies || !valid_mat(content)) return 0; SBody *B = bodies->addBarrel(x, y, content, radius); return B ? B->id : 0; }
int SandWorld::add_crate(int x, int y, int size) { touch(); if (!bodies) return 0; SBody *B = bodies->addCrate(x, y, size); return B ? B->id : 0; }
int SandWorld::add_boulder(int x, int y, int radius, int material) { touch(); if (!bodies) return 0; SBody *B = bodies->addBoulder(x, y, radius, material); return B ? B->id : 0; }
int SandWorld::add_bridge(int x0, int x1, int y) { touch(); if (!bodies) return 0; return (int)bodies->addBridge(x0, x1, y).size(); }
void SandWorld::hit(int x, int y, double vx, double vy, double damage) { touch(); if (bodies) bodies->hit(x, y, vx, vy, damage); }
void SandWorld::press(double x, double y, double kg) { if (bodies) bodies->press(x, y, kg); }
Dictionary SandWorld::rigid_stats() const {
	Dictionary d; if (!bodies) return d;
	for (auto &kv : bodies->stats) d[String::utf8(kv.first.c_str())] = kv.second;
	d["bodies"] = (int)bodies->bodies.size(); d["joints"] = (int)bodies->joints.size();
	return d;
}
Array SandWorld::get_bodies() const {
	Array a; if (!bodies) return a;
	for (SBody *B : bodies->bodies) {
		Dictionary d; d["id"] = B->id; d["kind"] = String::utf8(B->kind.c_str()); d["cell"] = Vector2((real_t)B->px, (real_t)B->py); d["angle"] = B->ang;
		d["cells"] = B->n; d["speed"] = B->speed; d["still"] = B->still; d["skip"] = B->skip; d["submerged"] = B->sub;
		a.push_back(d);
	}
	return a;
}
Vector2 SandWorld::cell_to_global(Vector2 c) const { const float s = cell_size / (float)(world ? world->RES : res); return get_global_transform().xform(c * s); }
Vector2 SandWorld::global_to_cell(Vector2 p) const { const float s = cell_size / (float)(world ? world->RES : res); return get_global_transform().affine_inverse().xform(p) / s; }

void SandWorld::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_rigid_bodies", "v"), &SandWorld::set_rigid_bodies);
	ClassDB::bind_method(D_METHOD("get_rigid_bodies"), &SandWorld::get_rigid_bodies);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "rigid_bodies"), "set_rigid_bodies", "get_rigid_bodies");
	ClassDB::bind_method(D_METHOD("set_physics_scale", "v"), &SandWorld::set_physics_scale);
	ClassDB::bind_method(D_METHOD("get_physics_scale"), &SandWorld::get_physics_scale);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "physics_scale"), "set_physics_scale", "get_physics_scale");
	ClassDB::bind_method(D_METHOD("add_barrel", "x", "y", "content", "radius"), &SandWorld::add_barrel, DEFVAL(-1));
	ClassDB::bind_method(D_METHOD("add_crate", "x", "y", "size"), &SandWorld::add_crate, DEFVAL(-1));
	ClassDB::bind_method(D_METHOD("add_boulder", "x", "y", "radius", "material"), &SandWorld::add_boulder, DEFVAL(-1), DEFVAL(-1));
	ClassDB::bind_method(D_METHOD("add_bridge", "x0", "x1", "y"), &SandWorld::add_bridge);
	ClassDB::bind_method(D_METHOD("hit", "x", "y", "vx", "vy", "damage"), &SandWorld::hit);
	ClassDB::bind_method(D_METHOD("press", "x", "y", "kg"), &SandWorld::press);
	ClassDB::bind_method(D_METHOD("get_body_count"), &SandWorld::get_body_count);
	ClassDB::bind_method(D_METHOD("body_id_at", "x", "y"), &SandWorld::body_id_at);
	ClassDB::bind_method(D_METHOD("rigid_stats"), &SandWorld::rigid_stats);
	ClassDB::bind_method(D_METHOD("get_bodies"), &SandWorld::get_bodies);
	ClassDB::bind_method(D_METHOD("cell_to_global", "cell"), &SandWorld::cell_to_global);
	ClassDB::bind_method(D_METHOD("global_to_cell", "pos"), &SandWorld::global_to_cell);
	ClassDB::bind_method(D_METHOD("set_grid_width", "v"), &SandWorld::set_grid_width);
	ClassDB::bind_method(D_METHOD("get_grid_width"), &SandWorld::get_grid_width);
	ClassDB::bind_method(D_METHOD("set_grid_height", "v"), &SandWorld::set_grid_height);
	ClassDB::bind_method(D_METHOD("get_grid_height"), &SandWorld::get_grid_height);
	ClassDB::bind_method(D_METHOD("set_res", "v"), &SandWorld::set_res);
	ClassDB::bind_method(D_METHOD("get_res"), &SandWorld::get_res);
	ClassDB::bind_method(D_METHOD("set_materials_path", "p"), &SandWorld::set_materials_path);
	ClassDB::bind_method(D_METHOD("get_materials_path"), &SandWorld::get_materials_path);
	ClassDB::bind_method(D_METHOD("set_reactions_path", "p"), &SandWorld::set_reactions_path);
	ClassDB::bind_method(D_METHOD("get_reactions_path"), &SandWorld::get_reactions_path);
	ClassDB::bind_method(D_METHOD("set_bounce_path", "p"), &SandWorld::set_bounce_path);
	ClassDB::bind_method(D_METHOD("get_bounce_path"), &SandWorld::get_bounce_path);
	ClassDB::bind_method(D_METHOD("set_running", "v"), &SandWorld::set_running);
	ClassDB::bind_method(D_METHOD("is_running"), &SandWorld::is_running);
	ClassDB::bind_method(D_METHOD("set_auto_draw", "v"), &SandWorld::set_auto_draw);
	ClassDB::bind_method(D_METHOD("get_auto_draw"), &SandWorld::get_auto_draw);
	ClassDB::bind_method(D_METHOD("set_cell_size", "v"), &SandWorld::set_cell_size);
	ClassDB::bind_method(D_METHOD("get_cell_size"), &SandWorld::get_cell_size);
	ClassDB::bind_method(D_METHOD("set_view_rect", "rect"), &SandWorld::set_view_rect);
	ClassDB::bind_method(D_METHOD("get_view_rect"), &SandWorld::get_view_rect);
	ADD_PROPERTY(PropertyInfo(Variant::RECT2I, "view_rect"), "set_view_rect", "get_view_rect");
	ClassDB::bind_method(D_METHOD("set_seed", "s"), &SandWorld::set_seed);
	ClassDB::bind_method(D_METHOD("get_seed"), &SandWorld::get_seed);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "grid_width"), "set_grid_width", "get_grid_width");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "grid_height"), "set_grid_height", "get_grid_height");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "res", PROPERTY_HINT_RANGE, "1,4,1"), "set_res", "get_res");
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "materials_path", PROPERTY_HINT_FILE, "*.json"), "set_materials_path", "get_materials_path");
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "reactions_path", PROPERTY_HINT_FILE, "*.json"), "set_reactions_path", "get_reactions_path");
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "bounce_path", PROPERTY_HINT_FILE, "*.json"), "set_bounce_path", "get_bounce_path");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "running"), "set_running", "is_running");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "auto_draw"), "set_auto_draw", "get_auto_draw");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "cell_size"), "set_cell_size", "get_cell_size");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "seed"), "set_seed", "get_seed");

	ClassDB::bind_method(D_METHOD("setup"), &SandWorld::setup);
	ClassDB::bind_method(D_METHOD("is_ready_world"), &SandWorld::is_ready_world);
	ClassDB::bind_method(D_METHOD("step", "n"), &SandWorld::step, DEFVAL(1));
	ClassDB::bind_method(D_METHOD("clear"), &SandWorld::clear);
	ClassDB::bind_method(D_METHOD("set_cell", "x", "y", "material"), &SandWorld::set_cell);
	ClassDB::bind_method(D_METHOD("get_cell", "x", "y"), &SandWorld::get_cell);
	ClassDB::bind_method(D_METHOD("paint", "x", "y", "radius", "material", "prob"), &SandWorld::paint, DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("fill_rect", "x0", "y0", "x1", "y1", "material", "prob"), &SandWorld::fill_rect, DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("explode", "x", "y", "radius", "power"), &SandWorld::explode);
	ClassDB::bind_method(D_METHOD("ignite", "x", "y", "radius"), &SandWorld::ignite);
	ClassDB::bind_method(D_METHOD("zap", "x", "y"), &SandWorld::zap);
	ClassDB::bind_method(D_METHOD("shoot", "x", "y", "vx", "vy", "material", "max_bounces", "burn"), &SandWorld::shoot, DEFVAL(-1), DEFVAL(0));
	ClassDB::bind_method(D_METHOD("set_bounce", "material", "e", "f"), &SandWorld::set_bounce);
	ClassDB::bind_method(D_METHOD("set_stain_bounce", "material", "e", "f"), &SandWorld::set_stain_bounce);
	ClassDB::bind_method(D_METHOD("get_bounce", "material"), &SandWorld::get_bounce);
	ClassDB::bind_method(D_METHOD("set_bounce_enabled", "on"), &SandWorld::set_bounce_enabled);
	ClassDB::bind_method(D_METHOD("is_bounce_enabled"), &SandWorld::is_bounce_enabled);
	ClassDB::bind_method(D_METHOD("weapon_list"), &SandWorld::weapon_list);
	ClassDB::bind_method(D_METHOD("fire", "weapon", "x", "y", "dx", "dy", "power", "size"), &SandWorld::fire, DEFVAL(1.0), DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("get_projectile_count"), &SandWorld::get_projectile_count);
	ClassDB::bind_method(D_METHOD("set_weapons_json", "json"), &SandWorld::set_weapons_json);
	ClassDB::bind_method(D_METHOD("set_bounce_json", "json"), &SandWorld::set_bounce_json);
	ClassDB::bind_method(D_METHOD("get_projectiles"), &SandWorld::get_projectiles);
	ClassDB::bind_method(D_METHOD("clear_projectiles"), &SandWorld::clear_projectiles);
	ClassDB::bind_method(D_METHOD("set_collapse_enabled", "v"), &SandWorld::set_collapse_enabled);
	ClassDB::bind_method(D_METHOD("get_collapse_enabled"), &SandWorld::get_collapse_enabled);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "collapse_enabled"), "set_collapse_enabled", "get_collapse_enabled");
	ClassDB::bind_method(D_METHOD("set_weapons_path", "p"), &SandWorld::set_weapons_path);
	ClassDB::bind_method(D_METHOD("get_weapons_path"), &SandWorld::get_weapons_path);
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "weapons_path", PROPERTY_HINT_FILE, "*.json"), "set_weapons_path", "get_weapons_path");
	ClassDB::bind_method(D_METHOD("stain", "x", "y", "radius", "material", "amount"), &SandWorld::stain, DEFVAL(255));
	ClassDB::bind_method(D_METHOD("wake_all"), &SandWorld::wake_all);
	ClassDB::bind_method(D_METHOD("material_id", "id"), &SandWorld::material_id);
	ClassDB::bind_method(D_METHOD("material_ids"), &SandWorld::material_ids);
	ClassDB::bind_method(D_METHOD("material_info", "material"), &SandWorld::material_info);
	ClassDB::bind_method(D_METHOD("counts"), &SandWorld::counts);
	ClassDB::bind_method(D_METHOD("get_frame"), &SandWorld::get_frame);
	ClassDB::bind_method(D_METHOD("get_active_cells"), &SandWorld::get_active_cells);
	ClassDB::bind_method(D_METHOD("get_active_chunks"), &SandWorld::get_active_chunks);
	ClassDB::bind_method(D_METHOD("get_particle_count"), &SandWorld::get_particle_count);
	ClassDB::bind_method(D_METHOD("get_width"), &SandWorld::get_width);
	ClassDB::bind_method(D_METHOD("get_height"), &SandWorld::get_height);
	ClassDB::bind_method(D_METHOD("is_burning", "x", "y"), &SandWorld::is_burning);
	ClassDB::bind_method(D_METHOD("fire_grid", "rect", "grid", "fire_id"), &SandWorld::fire_grid);
	ClassDB::bind_method(D_METHOD("set_material_texture_on", "on"), &SandWorld::set_material_texture_on);
	ClassDB::bind_method(D_METHOD("get_material_texture_on"), &SandWorld::get_material_texture_on);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "material_texture_on"), "set_material_texture_on", "get_material_texture_on");
	ClassDB::bind_method(D_METHOD("get_material_texture"), &SandWorld::get_material_texture);
	ClassDB::bind_method(D_METHOD("get_fire_field_texture"), &SandWorld::get_fire_field_texture);
	ClassDB::bind_method(D_METHOD("get_gas_field_texture"), &SandWorld::get_gas_field_texture);
	ClassDB::bind_method(D_METHOD("set_gas_field_radius", "r"), &SandWorld::set_gas_field_radius);
	ClassDB::bind_method(D_METHOD("get_gas_field_radius"), &SandWorld::get_gas_field_radius);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "gas_field_radius"), "set_gas_field_radius", "get_gas_field_radius");
	ClassDB::bind_method(D_METHOD("set_gas_field_keep", "k"), &SandWorld::set_gas_field_keep);
	ClassDB::bind_method(D_METHOD("get_gas_field_keep"), &SandWorld::get_gas_field_keep);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "gas_field_keep"), "set_gas_field_keep", "get_gas_field_keep");
	ClassDB::bind_method(D_METHOD("set_fire_field_id", "id"), &SandWorld::set_fire_field_id);
	ClassDB::bind_method(D_METHOD("get_fire_field_id"), &SandWorld::get_fire_field_id);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "fire_field_id"), "set_fire_field_id", "get_fire_field_id");
	ClassDB::bind_method(D_METHOD("set_fire_field_radius", "r"), &SandWorld::set_fire_field_radius);
	ClassDB::bind_method(D_METHOD("get_fire_field_radius"), &SandWorld::get_fire_field_radius);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "fire_field_radius"), "set_fire_field_radius", "get_fire_field_radius");
	ClassDB::bind_method(D_METHOD("set_fire_field_min", "v"), &SandWorld::set_fire_field_min);
	ClassDB::bind_method(D_METHOD("get_fire_field_min"), &SandWorld::get_fire_field_min);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "fire_field_min"), "set_fire_field_min", "get_fire_field_min");
	ClassDB::bind_method(D_METHOD("set_fire_field_keep", "k"), &SandWorld::set_fire_field_keep);
	ClassDB::bind_method(D_METHOD("get_fire_field_keep"), &SandWorld::get_fire_field_keep);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "fire_field_keep"), "set_fire_field_keep", "get_fire_field_keep");
	ClassDB::bind_method(D_METHOD("get_texture"), &SandWorld::get_texture);
	ClassDB::bind_method(D_METHOD("render_image"), &SandWorld::render_image);
	ClassDB::bind_method(D_METHOD("get_material_bytes"), &SandWorld::get_material_bytes);
	ClassDB::bind_method(D_METHOD("set_tune", "group", "key", "value"), &SandWorld::set_tune);
	ClassDB::bind_method(D_METHOD("get_tune", "group", "key"), &SandWorld::get_tune);
	ClassDB::bind_method(D_METHOD("set_record_events", "on"), &SandWorld::set_record_events);
	ClassDB::bind_method(D_METHOD("take_events"), &SandWorld::take_events);
	ClassDB::bind_method(D_METHOD("set_history_enabled", "on"), &SandWorld::set_history_enabled);
	ClassDB::bind_method(D_METHOD("get_history_enabled"), &SandWorld::get_history_enabled);
	ClassDB::bind_method(D_METHOD("set_history_max_mb", "mb"), &SandWorld::set_history_max_mb);
	ClassDB::bind_method(D_METHOD("get_history_max_mb"), &SandWorld::get_history_max_mb);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "history_enabled"), "set_history_enabled", "get_history_enabled");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "history_max_mb", PROPERTY_HINT_RANGE, "8,4096,1"), "set_history_max_mb", "get_history_max_mb");
	ClassDB::bind_method(D_METHOD("get_history_length"), &SandWorld::get_history_length);
	ClassDB::bind_method(D_METHOD("get_history_index"), &SandWorld::get_history_index);
	ClassDB::bind_method(D_METHOD("get_history_dropped"), &SandWorld::get_history_dropped);
	ClassDB::bind_method(D_METHOD("get_history_bytes"), &SandWorld::get_history_bytes);
	ClassDB::bind_method(D_METHOD("history_seek", "index"), &SandWorld::history_seek);
	ClassDB::bind_method(D_METHOD("history_step", "frames"), &SandWorld::history_step);
	ClassDB::bind_method(D_METHOD("history_resume"), &SandWorld::history_resume);
	ClassDB::bind_method(D_METHOD("history_clear"), &SandWorld::history_clear);
	ClassDB::bind_method(D_METHOD("set_time_frozen", "on"), &SandWorld::set_time_frozen);
	ClassDB::bind_method(D_METHOD("is_time_frozen"), &SandWorld::is_time_frozen);
	ClassDB::bind_method(D_METHOD("history_mark_origin"), &SandWorld::history_mark_origin);
	ClassDB::bind_method(D_METHOD("history_origin_from", "index"), &SandWorld::history_origin_from);
	ClassDB::bind_method(D_METHOD("has_origin"), &SandWorld::has_origin);
	ClassDB::bind_method(D_METHOD("restore_area", "x", "y", "radius", "prob"), &SandWorld::restore_area, DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("get_view_texture"), &SandWorld::get_view_texture);
	ADD_SIGNAL(MethodInfo("exploded", PropertyInfo(Variant::INT, "x"), PropertyInfo(Variant::INT, "y"), PropertyInfo(Variant::INT, "radius"), PropertyInfo(Variant::FLOAT, "power")));
}
