#include "nature_gen.h"
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;
namespace N = sandsim::nature;

void NatureGen::attach(SandWorld *s) { sim = s; core = nullptr; gen.reset(); ensure(); }
bool NatureGen::ensure() {
	if (!sim) return false;
	sandsim::World *w = sim->core();
	if (!w) return false;
	if (w != core || !gen) { core = w; gen = std::make_unique<N::Gen>(w); }   // 세상을 다시 만들었으면(setup) 따라감
	return true;
}
Rect2i NatureGen::generate(const String &kind, const Dictionary &params) {
	if (!ensure()) { UtilityFunctions::push_error("NatureGen: attach(sim) 먼저, 그리고 sim이 준비된 뒤에"); return Rect2i(); }
	N::Params p; Array ks = params.keys();
	for (int i = 0; i < ks.size(); i++) { const Variant &v = params[ks[i]]; if (v.get_type() == Variant::INT || v.get_type() == Variant::FLOAT || v.get_type() == Variant::BOOL) p[std::string(String(ks[i]).utf8().get_data())] = (double)v; }
	const uint64_t t0 = Time::get_singleton()->get_ticks_usec();
	N::Rect r = gen->generate(std::string(kind.utf8().get_data()), p);
	ms = (Time::get_singleton()->get_ticks_usec() - t0) / 1000.0;
	if (r.empty()) return Rect2i();
	return Rect2i(r.x0, r.y0, r.x1 - r.x0 + 1, r.y1 - r.y0 + 1);
}
PackedStringArray NatureGen::kinds() const { PackedStringArray a; for (auto &k : N::kinds()) a.push_back(k.id); return a; }
String NatureGen::kind_name(const String &kind) const { const N::KindDef *k = N::kind(std::string(kind.utf8().get_data())); return k ? String::utf8(k->name) : String(); }
Array NatureGen::params_info(const String &kind) const {
	Array a; const N::KindDef *k = N::kind(std::string(kind.utf8().get_data())); if (!k) return a;
	for (auto &d : k->params) {
		Dictionary e; e["key"] = d.key; e["label"] = String::utf8(d.label); e["min"] = d.lo; e["max"] = d.hi; e["step"] = d.step; e["default"] = d.def;
		if (d.opts) e["options"] = String::utf8(d.opts).split("|");
		a.push_back(e);
	}
	return a;
}
Dictionary NatureGen::defaults(const String &kind) const {
	Dictionary r; const N::KindDef *k = N::kind(std::string(kind.utf8().get_data())); if (!k) return r;
	for (auto &d : k->params) r[d.key] = d.def;
	return r;
}
int NatureGen::surface_y(int x) { return ensure() ? gen->surface(x) : -1; }
PackedInt32Array NatureGen::last_cells() const { PackedInt32Array a; if (!gen) return a; const auto &v = gen->lastCells(); a.resize((int64_t)v.size()); for (size_t i = 0; i < v.size(); i++) a.set((int64_t)i, v[i]); return a; }
Rect2i NatureGen::erase_cells(const PackedInt32Array &cells, int base_y) {
	if (!ensure()) return Rect2i();
	std::vector<int> v((size_t)cells.size()); for (int64_t i = 0; i < cells.size(); i++) v[(size_t)i] = cells[i];
	N::Rect r = gen->erase(v, base_y);
	return r.empty() ? Rect2i() : Rect2i(r.x0, r.y0, r.x1 - r.x0 + 1, r.y1 - r.y0 + 1);
}

void NatureGen::_bind_methods() {
	ClassDB::bind_method(D_METHOD("attach", "sim"), &NatureGen::attach);
	ClassDB::bind_method(D_METHOD("generate", "kind", "params"), &NatureGen::generate);
	ClassDB::bind_method(D_METHOD("kinds"), &NatureGen::kinds);
	ClassDB::bind_method(D_METHOD("kind_name", "kind"), &NatureGen::kind_name);
	ClassDB::bind_method(D_METHOD("params_info", "kind"), &NatureGen::params_info);
	ClassDB::bind_method(D_METHOD("defaults", "kind"), &NatureGen::defaults);
	ClassDB::bind_method(D_METHOD("surface_y", "x"), &NatureGen::surface_y);
	ClassDB::bind_method(D_METHOD("last_ms"), &NatureGen::last_ms);
	ClassDB::bind_method(D_METHOD("last_cells"), &NatureGen::last_cells);
	ClassDB::bind_method(D_METHOD("erase_cells", "cells", "base_y"), &NatureGen::erase_cells);
}
