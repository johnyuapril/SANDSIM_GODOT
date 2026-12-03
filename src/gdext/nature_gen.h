// Godot 노드 밖 도구: 자연물 생성기(core/naturegen)를 SandWorld에 붙여 쓴다.
//   var ng := NatureGen.new(); ng.attach(sim)
//   ng.generate("tree", {"x": 120, "height": 50, "seed": 7})   # 그린 범위(Rect2i)를 돌려줌
#pragma once
#include "core/naturegen.hpp"
#include "sand_world.h"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <memory>

namespace godot {

class NatureGen : public RefCounted {
	GDCLASS(NatureGen, RefCounted)
public:
	void attach(SandWorld *sim);
	Rect2i generate(const String &kind, const Dictionary &params);
	PackedStringArray kinds() const;
	String kind_name(const String &kind) const;
	Array params_info(const String &kind) const;
	Dictionary defaults(const String &kind) const;
	int surface_y(int x);
	PackedInt32Array last_cells() const;
	Rect2i erase_cells(const PackedInt32Array &cells, int base_y);
	double last_ms() const { return ms; }
protected:
	static void _bind_methods();
private:
	SandWorld *sim = nullptr; sandsim::World *core = nullptr;
	std::unique_ptr<sandsim::nature::Gen> gen;
	double ms = 0;
	bool ensure();
};

}
