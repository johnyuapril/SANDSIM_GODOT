class_name Player
extends Mover
# 플레이어: A/D 달리기, W·스페이스 점프(코요테·입력 버퍼·짧게 누르면 낮게), 물속에서 W로 헤엄, S로 잠수

const RUN := 2.1
const ACC_GROUND := 0.45
const ACC_AIR := 0.28
const JUMP := 4.4
var coyote := 0
var jump_buf := 0
var jump_held := false
var aim := Vector2.RIGHT
var invuln := 0
var weapon := 0
var cooldown := 0.0
var air_time := 0

func _init(t: Terrain, px: float, py: float) -> void:
	super(t, px, py, 6, 14)
	hp = 100; max_hp = 100

func control(left: bool, right: bool, up: bool, down: bool, jump_pressed: bool, jump_down: bool) -> void:
	if not alive:
		vx *= 0.9
		return
	var dir := (1 if right else 0) - (1 if left else 0)
	var acc := ACC_GROUND if on_ground else ACC_AIR
	if dir != 0:
		vx = move_toward(vx, dir * RUN, acc)
	else:
		vx = move_toward(vx, 0.0, 0.5 if on_ground else 0.06)
	if on_ground: coyote = 7
	elif coyote > 0: coyote -= 1
	if jump_pressed: jump_buf = 7
	elif jump_buf > 0: jump_buf -= 1
	if swim > 0.3:
		# 헤엄: 위로 저어 올라가고, 물 위로 머리가 나오면 점프로 뛰어나간다
		if up or jump_down:
			vy = maxf(vy - 0.55, -2.3)
			if swim < 0.6 and jump_pressed: vy = -JUMP * 0.85
		elif down:
			vy = minf(vy + 0.3, 1.6)
	elif jump_buf > 0 and coyote > 0:
		vy = -JUMP
		jump_buf = 0; coyote = 0
		jump_held = true
	if jump_held and not jump_down and vy < -1.4:
		vy *= 0.5
		jump_held = false
	if vy >= 0: jump_held = false
	if invuln > 0: invuln -= 1

func hurt(amount: float, kx := 0.0, ky := 0.0) -> void:
	if invuln > 0 or not alive: return
	damage(amount, kx, ky)
	invuln = 12
