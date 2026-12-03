// Godot 노드: 칸 시뮬 코어(sandsim::World)를 감싼다.
#pragma once
#include <vector>
#include <algorithm>
#include "core/sandsim.hpp"
#include "core/history.hpp"
#include "sand_bodies.h"
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <memory>

namespace godot {

class SandWorld : public Node2D {
	GDCLASS(SandWorld, Node2D)

public:
	SandWorld();
	~SandWorld();

	void _ready() override;
	void _process(double delta) override;
	void _physics_process(double delta) override;
	void _notification(int what);
	void _draw() override;

	// 설정 (setup() 전에 바꾼다)
	void set_grid_width(int v) { grid_width = v; }
	int get_grid_width() const { return grid_width; }
	void set_grid_height(int v) { grid_height = v; }
	int get_grid_height() const { return grid_height; }
	void set_res(int v) { res = v < 1 ? 1 : v; }
	int get_res() const { return res; }
	void set_materials_path(const String &p) { materials_path = p; }
	String get_materials_path() const { return materials_path; }
	void set_reactions_path(const String &p) { reactions_path = p; }
	String get_reactions_path() const { return reactions_path; }
	void set_weapons_path(const String &p) { weapons_path = p; }
	String get_weapons_path() const { return weapons_path; }
	void set_bounce_path(const String &p) { bounce_path = p; }
	String get_bounce_path() const { return bounce_path; }
	void set_running(bool v) { running = v; }
	bool is_running() const { return running; }
	void set_auto_draw(bool v) { auto_draw = v; queue_redraw(); }
	bool get_auto_draw() const { return auto_draw; }
	void set_cell_size(float v) { cell_size = v; queue_redraw(); }
	float get_cell_size() const { return cell_size; }
	void set_physics_scale(double v) { physics_scale = v > 0.5 ? v : 0.5; }
	double get_physics_scale() const { return physics_scale; }
	void set_rigid_bodies(bool v) { rigid = v; }
	bool get_rigid_bodies() const { return rigid; }
	// 강체
	int add_barrel(int x, int y, int content, int radius = -1);
	int add_crate(int x, int y, int size = -1);
	int add_boulder(int x, int y, int radius = -1, int material = -1);
	int add_bridge(int x0, int x1, int y);
	void hit(int x, int y, double vx, double vy, double damage);
	void press(double x, double y, double kg);
	int get_body_count() const { return bodies ? (int)bodies->bodies.size() : 0; }
	int body_id_at(int x, int y) { SBody *B = bodies && in_bounds(x, y) ? bodies->bodyAtGeom(x, y) : nullptr; return B ? B->id : 0; }
	Dictionary rigid_stats() const;
	Array get_bodies() const;
	Vector2 cell_to_global(Vector2 cell) const;
	Vector2 global_to_cell(Vector2 pos) const;
	// 그릴 범위(칸). 크기가 0이면 전체. 큰 맵에서 화면에 보이는 곳만 그려 빠르게
	void set_view_rect(const Rect2i &r) { view_rect = r; }
	Rect2i get_view_rect() const { return view_rect; }
	void set_seed(int64_t s);
	int64_t get_seed() const;

	// 시뮬 조작
	bool setup();
	bool is_ready_world() const { return (bool)world; }
	void step(int n = 1);
	void clear();
	void set_cell(int x, int y, int m);
	int get_cell(int x, int y) const;
	void paint(int x, int y, int r, int m, double prob = 1.0);
	void fill_rect(int x0, int y0, int x1, int y1, int m, double prob = 1.0);
	void explode(int x, int y, int r, double power);
	void ignite(int x, int y, int r);
	int zap(int x, int y);
	// 튕김(반동)
	void shoot(double x, double y, double vx, double vy, int material, int max_bounces = -1, int burn = 0);
	void set_bounce(int material, double e, double f);
	void set_stain_bounce(int material, double e, double f);
	Dictionary get_bounce(int material) const;
	void set_bounce_enabled(bool on);
	// 무기
	Array weapon_list() const;
	bool fire(const String &weapon, double x, double y, double dx, double dy, double power = 1.0, double size = 1.0);
	int get_projectile_count() const;
	String set_weapons_json(const String &json);   // 무기 표를 통째로 바꿈(실험장에서 값 조절). 오류 글 또는 빈 글
	String set_bounce_json(const String &json);    // 튕김 표를 통째로 바꿈
	PackedFloat32Array get_projectiles() const;    // 탄마다 x, y, vx, vy, 반지름, 남은 튕김, 남은 수명, 박힘(0/1), 무기 번호
	void clear_projectiles();
	void set_collapse_enabled(bool v) { collapse_on = v; }   // 끄면 떠 있는 벽이 덩어리로 떨어지지 않음(반동 실험장)
	bool get_collapse_enabled() const { return collapse_on; }
	void stain(int x, int y, int radius, int material, int amount = 255);   // 벽(단단한 칸)에 물·기름·점액 등을 묻힘
	bool is_bounce_enabled() const;
	void wake_all();

	// 정보
	int material_id(const String &id) const;
	PackedStringArray material_ids() const;
	Dictionary material_info(int m) const;
	Dictionary counts() const;
	int get_frame() const;
	int get_active_cells() const;
	int get_active_chunks() const;
	int get_particle_count() const;
	int get_width() const;
	int get_height() const;
	bool is_burning(int x, int y) const;
	PackedInt32Array fire_grid(Rect2i r, int g, int fire_id) const;

	// 그리기용 자료
	Ref<ImageTexture> get_texture() const { return texture; }
	// 물질 그림: 보이는 영역과 같은 크기, 칸마다 R = 물질 번호, G = 타는 칸이면 불 세기(40~240, 아니면 0), B = 남은 수명(불·연기 등). 셰이더가 색 대신 물질로 그리게 할 때
	void set_material_texture_on(bool v) { mat_tex_on = v; }
	bool get_material_texture_on() const { return mat_tex_on; }
	Ref<ImageTexture> get_material_texture() const { return mtexture; }
	// 불꽃 바탕(물질 그림의 A): 불·타는 칸을 가로로 넓게 모은 값(가까운 불은 한 덩어리), 앞 프레임과 섞어 부드럽게 이어짐
	void set_fire_field_id(int v) { ff_id = v; }
	int get_fire_field_id() const { return ff_id; }
	// 기체 바탕: RGBA8, RGB = 둘레 기체의 평균 색, A = 둘레 기체 밀도(흐리게 모아 앞 프레임과 섞음)
	Ref<ImageTexture> get_gas_field_texture() const { return gtexture; }
	void set_gas_field_radius(int v) { gf_r = std::max(0, std::min(8, v)); }
	int get_gas_field_radius() const { return gf_r; }
	void set_gas_field_keep(float v) { gf_keep = std::max(0.0f, std::min(0.95f, v)); }
	float get_gas_field_keep() const { return gf_keep; }
	Ref<ImageTexture> get_fire_field_texture() const { return ftexture; }   // RGBA8: R = 불 바탕, G = 아래·옆 가까운 가장 센 바탕, B = 이 줄 불 덩어리 폭(칸), A = 덩어리 왼쪽 끝에서 거리(칸)
	void set_fire_field_radius(int v) { ff_r = std::max(0, std::min(16, v)); }
	int get_fire_field_radius() const { return ff_r; }
	void set_fire_field_min(float v) { ff_min = std::max(0.0f, std::min(0.95f, v)); }   // 덩어리로 칠 바탕 세기(셰이더 pf_min과 같게)
	float get_fire_field_min() const { return ff_min; }
	void set_fire_field_keep(float v) { ff_keep = std::max(0.0f, std::min(0.95f, v)); }
	float ff_run_keep = 0.8f;      // 불 덩어리 폭·위치를 앞 프레임과 섞는 비율
	std::vector<float> rsmooth;
	std::vector<float> fuelmem;     // 칸마다 최근에 탔는지(몇 프레임 기억)     // 칸마다 섞인 덩어리 폭·왼쪽 끝
	float get_fire_field_keep() const { return ff_keep; }
	Ref<Image> render_image();
	PackedByteArray get_material_bytes() const;   // 칸마다 물질 번호 1바이트 (셰이더용)

	// 조절값: group = "soot" | "smoke" | "fgas" | "tox" | "mode"
	void set_tune(const String &group, const String &key, double value);
	double get_tune(const String &group, const String &key) const;
	void set_record_events(bool v);
	Dictionary take_events();

	// ---- 시간 기록 (되감기·빨리감기·갈래·복원 붓) ----
	void set_history_enabled(bool v);
	bool get_history_enabled() const { return hist_on; }
	void set_history_max_mb(int v) { hist.maxBytes = (size_t)(v < 8 ? 8 : v) << 20; }
	int get_history_max_mb() const { return (int)(hist.maxBytes >> 20); }
	int get_history_length() const { return hist.length(); }
	int get_history_index() const { return hist.index(); }
	int get_history_dropped() const { return hist.base(); }
	int64_t get_history_bytes() const { return (int64_t)hist.bytes(); }
	int history_seek(int index);        // 그 프레임으로 이동하고 멈춤
	int history_step(int frames);       // 음수면 되감기
	void history_resume();              // 멈춘 곳에서 다시 흐름(그 뒤 기록은 버려짐 = 갈래)
	void history_clear();
	void set_time_frozen(bool v);
	bool is_time_frozen() const { return frozen; }
	void history_mark_origin();         // 지금 지형을 복원 붓의 기준으로
	void history_origin_from(int index);   // 기록의 그 프레임을 기준으로
	bool has_origin() const { return !origin.empty(); }
	int restore_area(int x, int y, int r, double prob = 1.0);   // 원 안 칸을 기준 지형으로 되돌림
	Ref<ImageTexture> get_view_texture() { if (!view_on) { view_on = true; update_view(false); } return view_tex; }   // R=물질 G=명암 B=불 A=몸체 (셰이더용)

	sandsim::World *core() { return world.get(); }

protected:
	static void _bind_methods();

private:
	std::unique_ptr<sandsim::World> world;
	std::unique_ptr<SandBodies> bodies;
	bool rigid = true;
	double physics_scale = 8.0;
	void tick();
	int grid_width = 600, grid_height = 340, res = 1;
	String materials_path = "res://sandsim/data/materials.json";
	String reactions_path = "res://sandsim/data/reactions.json";
	String bounce_path = "res://sandsim/data/bounce.json";
	bool collapse_on = true;
	String weapons_path = "res://sandsim/data/weapons.json";   // 비우면 튕김 없음(원본과 같은 움직임)
	bool running = true, auto_draw = true;
	float cell_size = 1.0f;
	uint32_t pending_seed = 0;
	PackedByteArray pixels;
	Rect2i view_rect;
	int img_x = 0, img_y = 0, img_w = 0, img_h = 0;
	Ref<Image> image;
	Ref<ImageTexture> texture;
	bool mat_tex_on = false;
	int ff_id = -1, ff_r = 5;
	float ff_min = 0.3f;
	float ff_keep = 0.6f;
	std::vector<float> ffield;   // 월드 크기, 앞 프레임 값
	std::vector<uint8_t> fmask, fcol;
	int gf_r = 3; float gf_keep = 0.5f;
	std::vector<float> gfield, gtmp;   // 월드 크기×4(밀도, 색×밀도), 가로 흐림 임시
	Ref<Image> gimage; Ref<ImageTexture> gtexture; PackedByteArray gpixels;
	Ref<Image> fimage; Ref<ImageTexture> ftexture; PackedByteArray fpixels;
	Ref<Image> mimage;
	Ref<ImageTexture> mtexture;
	PackedByteArray mpixels;
	bool in_bounds(int x, int y) const { return world && x >= 0 && y >= 0 && x < world->W && y < world->H; }
	bool valid_mat(int m) const { return world && m >= 0 && m < world->M.N; }
	void upload();
	// 시간 기록
	sandsim::History hist; bool hist_on = false, frozen = false, view_on = false;
	std::vector<uint8_t> scratch, origin;
	PackedByteArray view; Ref<Image> view_img; Ref<ImageTexture> view_tex;
	void record();
	void load_current();
	void touch() { if (frozen) history_resume(); }
	void update_view(bool bodies_painted);
};

} // namespace godot
