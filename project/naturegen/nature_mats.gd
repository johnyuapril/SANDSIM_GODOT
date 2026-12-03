extends RefCounted
# 자연물 생성기가 쓰는 물질(풀·잎·이끼·사암·짙은 바위)을 기존 물질표에 덧붙인 표를 만든다.
# 원래 표 파일은 고치지 않는다: user://에 합친 사본을 쓰고 그 경로를 돌려준다.
#   sim.materials_path = preload("res://naturegen/nature_mats.gd").merged_path("res://sandsim/data/materials_lab.json")
# 표에 이미 같은 id가 있으면 원래 것을 둔다. 이 물질이 없어도 생성기는 비슷한 물질로 대신 그린다.

const EXTRA := "res://naturegen/nature_materials.json"

static func merged_path(base: String, extra: String = EXTRA) -> String:
	var a = JSON.parse_string(FileAccess.get_file_as_string(base))
	var b = JSON.parse_string(FileAccess.get_file_as_string(extra))
	if not (a is Array) or not (b is Array): return base
	var have := {}
	for m in a: have[m.get("id", "")] = true
	for m in b:
		if not have.has(m.get("id", "")): a.append(m)
	var out := "user://nature_" + base.get_file()
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return base
	f.store_string(JSON.stringify(a))
	f.close()
	return out
