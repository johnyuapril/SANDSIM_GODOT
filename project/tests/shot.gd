extends SceneTree
# 실험 장면을 띄워 장면 번호(인자)를 고르고 몇 프레임 뒤 화면을 저장: godot --path . -s res://tests/shot.gd -- 3 300 /tmp/out.png
var n := 0
var frames := 240
var out := "/tmp/shot.png"
var main: Node
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	if a.size() > 1: frames = int(a[1])
	if a.size() > 2: out = a[2]
	if a.size() > 0: main.call_deferred("load_scene", int(a[0]))
func _process(_d: float) -> bool:
	n += 1
	if n == frames:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
