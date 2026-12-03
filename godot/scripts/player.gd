# TopHop 3D — a player's cube: the same movement as the web game (run, jump with variable height, coyote time,
# jump buffering, one-way platforms, drop through with down, wall slide and wall jump, springs).
# Its position is its feet: `cx` (centre) and `feet` (bottom). It moves only in the screen's plane (z = 0).
extends Node3D

const Conf := preload("res://scripts/conf.gd")
const Art := preload("res://scripts/art.gd")

signal jumped(p)
signal landed(p, hard: float)
signal wall_jumped(p, side: int)
signal sprung(p)

var index := 0
var color_name := "Pink"
var face := Color.WHITE
var deep := Color.WHITE
var actions := {}              # left / right / jump / down → input action names

var cx := 0.0
var feet := 0.0
var vx := 0.0
var vy := 0.0
var on_ground := false
var ground = null              # the platform stood on
var coyote := 0.0
var buf := 0.0
var drop_t := 0.0
var wall := 0                  # -1 touching the left wall, 1 the right, 0 none
var wall_buf := 0.0
var last_wall := 0
var dead := false
var best := 0.0                # highest point reached (metres)
var dir_face := 1

# The look
var _body: Node3D
var _eyes: Array[MeshInstance3D] = []
var _sq := 1.0                 # squash (< 1) and stretch (> 1)
var _blink := 2.0
var _tilt := 0.0

func setup(i: int, color_index: int, x: float, y: float, acts: Dictionary) -> void:
	index = i
	var c: Array = Conf.COLORS[color_index]
	color_name = c[0]; face = c[1]; deep = c[2]
	actions = acts
	cx = x; feet = y
	_build()
	_sync()

func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var s := Conf.PS
	# the deep outline colour as a slightly bigger shell, the face colour on top of it: the 2D game's
	# "soft face inside a deep edge", in 3D
	var shell := Art.box(Vector3(s, s, s), Art.mat(deep, 0.5))
	_body.add_child(shell)
	var inner := Art.box(Vector3(s * 0.84, s * 0.84, s * 1.02), Art.mat(face, 0.38))
	_body.add_child(inner)
	var side := Art.box(Vector3(s * 1.02, s * 0.84, s * 0.84), Art.mat(face, 0.38))
	_body.add_child(side)
	var lid := Art.box(Vector3(s * 0.84, s * 1.02, s * 0.84), Art.mat(face, 0.38))
	_body.add_child(lid)
	var eye_m := Art.mat(Conf.INK, 0.3)
	for ex in [-0.13, 0.13]:
		var e := Art.box(Vector3(0.085, 0.2, 0.04), eye_m)
		e.position = Vector3(ex, 0.07, s * 0.51 + 0.01)
		_body.add_child(e)
		_eyes.append(e)

func step(dt: float, plats: Array, can_jump := true) -> void:
	if dead:
		return
	var left_p := Input.is_action_pressed(actions.left)
	var right_p := Input.is_action_pressed(actions.right)
	var jump_held := Input.is_action_pressed(actions.jump) and can_jump
	var jump_p := Input.is_action_just_pressed(actions.jump) and can_jump
	var down_p := Input.is_action_just_pressed(actions.down) and can_jump
	var dir := int(right_p) - int(left_p)
	if dir != 0:
		dir_face = dir

	# Ride whatever we stand on
	if on_ground and ground:
		cx += ground.dx

	var accel := Conf.ACCEL_GROUND if on_ground else Conf.ACCEL_AIR
	vx = move_toward(vx, dir * Conf.MAX_VX, accel * dt)

	if jump_p:
		buf = Conf.JUMP_BUFFER
		wall_buf = Conf.WALL_BUFFER
	buf -= dt
	wall_buf -= dt
	coyote = Conf.COYOTE if on_ground else coyote - dt
	if on_ground:
		last_wall = 0

	if buf > 0.0 and coyote > 0.0:
		vy = Conf.JUMP_V; buf = 0.0; coyote = 0.0; on_ground = false; ground = null; _sq = 1.32
		jumped.emit(self)
	elif not on_ground and wall != 0 and wall_buf > 0.0 and dir == -wall and last_wall != wall:
		# Wall jump: jump AND the other way, up and away from the wall (not off the same wall twice running)
		vy = Conf.WALLJUMP_V; vx = -wall * Conf.WALLJUMP_PUSH; buf = 0.0; wall_buf = 0.0; last_wall = wall; _sq = 1.2
		wall_jumped.emit(self, wall)

	if down_p and on_ground and ground and ground.kind != "ground":
		drop_t = 0.2; on_ground = false; ground = null; feet -= 0.05
	drop_t -= dt

	# Gravity, heavier when jump is let go early (variable jump height)
	vy -= Conf.GRAV * dt
	if not jump_held and vy > 0.0:
		vy -= Conf.GRAV * 1.4 * dt
	vy = maxf(vy, -Conf.MAX_FALL)
	if not on_ground and wall != 0 and dir == wall and vy < -Conf.WALL_SLIDE:
		vy = -Conf.WALL_SLIDE        # sliding down a wall you push against

	# Move sideways, kept inside the tower
	cx += vx * dt
	var half := Conf.PS / 2.0
	if cx - half < Conf.L:
		cx = Conf.L + half; vx = 0.0
	if cx + half > Conf.R:
		cx = Conf.R - half; vx = 0.0
	wall = -1 if cx - half <= Conf.L + 0.01 else (1 if cx + half >= Conf.R - 0.01 else 0)

	# Move up / down and land on one-way platforms
	var prev := feet
	feet += vy * dt
	var was := on_ground
	on_ground = false; ground = null
	if vy <= 0.0 and drop_t <= 0.0:
		for pl in plats:
			var top: float = pl.land_top()
			if cx + half - 0.1 > pl.left() and cx - half + 0.1 < pl.right() and prev >= top - 0.03 and feet <= top:
				_land(pl, was)
				break
	_look(dt)

func _land(pl, was: bool) -> void:
	feet = pl.land_top()
	if pl.kind == "spring":
		vy = Conf.SPRING_V; _sq = 1.45; pl.spring_comp = 1.0
		sprung.emit(self)
		return
	on_ground = true; ground = pl
	if not was:
		var hard := clampf((-vy - 4.0) / 25.0, 0.0, 1.0)
		_sq = 0.8 - 0.2 * hard
		landed.emit(self, hard)
	vy = 0.0

# Squash and stretch, a little lean, blinking, eyes looking the way it goes
func _look(dt: float) -> void:
	_sq += (1.0 - _sq) * minf(1.0, dt * 12.0)
	_tilt += (clampf(-vx / Conf.MAX_VX, -1.0, 1.0) * 0.12 * (0.4 if on_ground else 1.0) - _tilt) * minf(1.0, dt * 10.0)
	_blink -= dt
	if _blink < -0.12:
		_blink = randf_range(2.0, 5.0)
	_sync()

func _sync() -> void:
	var sx := 1.0 / sqrt(_sq)
	position = Vector3(cx, feet, 0)
	if _body:
		_body.scale = Vector3(sx, _sq, sx)
		_body.position = Vector3(0, Conf.PS * _sq / 2.0, 0)
		_body.rotation.z = _tilt
		for e in _eyes:
			e.scale.y = 0.15 if _blink < 0.0 else 1.0
			e.position.x = signf(e.position.x) * 0.13 + dir_face * 0.05

# The box it takes up (for obstacles): x0, y0 (bottom), x1, y1
func rect() -> Rect2:
	return Rect2(cx - Conf.PS / 2.0, feet, Conf.PS, Conf.PS)

func height_m() -> float:
	return feet
