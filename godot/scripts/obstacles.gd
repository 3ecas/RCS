# TopHop 3D — the obstacles: shurikens sliding along a track, lightning between two posts (on and off), and
# fireballs falling from the top (a warning blinks first). Each one is a Node3D with step(dt) and hits(rect).
extends RefCounted

const Conf := preload("res://scripts/conf.gd")
const Art := preload("res://scripts/art.gd")


# A shuriken: a spinning four-pointed star going back and forth between lo and hi, at height y
class Shuriken extends Node3D:
	var lo := 0.0
	var hi := 0.0
	var y := 0.0
	var vx := 2.0
	var r := 0.45
	var _spin: Node3D

	func setup(_lo: float, _hi: float, _y: float, speed: float) -> void:
		lo = _lo; hi = _hi; y = _y
		vx = speed * (1.0 if randf() < 0.5 else -1.0)
		position = Vector3(randf_range(lo, hi), y, 0.2)
		_spin = Node3D.new()
		add_child(_spin)
		var m := Art.mat(Color("f7a8c4"), 0.3, 0.15)
		var edge := Art.mat(Color("d0628e"), 0.35)
		for k in range(4):
			var arm := Node3D.new()
			arm.rotation.z = k * PI / 2.0
			_spin.add_child(arm)
			var blade := Art.spike(0.32, 0.5, 0.12, m)
			blade.position = Vector3(0, 0.33, 0)
			arm.add_child(blade)
			var rimb := Art.spike(0.36, 0.54, 0.08, edge)
			rimb.position = Vector3(0, 0.33, -0.03)
			arm.add_child(rimb)
		var hub := Art.cylinder(0.12, 0.16, Art.mat(Color.WHITE, 0.3))
		hub.rotation.x = PI / 2.0
		_spin.add_child(hub)
		# the dotted track it runs on (stays in place)
		var track := Node3D.new()
		track.top_level = true
		add_child(track)
		var dm := Art.mat(Color(0.82, 0.38, 0.56, 0.4), 0.6)
		var x := lo
		while x <= hi:
			var dot := Art.sphere(0.05, dm)
			dot.position = Vector3(x, y, -0.3)
			track.add_child(dot)
			x += 0.35

	func step(dt: float) -> void:
		position.x += vx * dt
		if position.x < lo:
			position.x = lo; vx = -vx
		if position.x > hi:
			position.x = hi; vx = -vx
		_spin.rotation.z -= dt * 9.0 * signf(vx)

	func hits(rc: Rect2) -> String:
		var p := Vector2(position.x, position.y)
		var nx := clampf(p.x, rc.position.x + 0.07, rc.end.x - 0.07)
		var ny := clampf(p.y, rc.position.y, rc.end.y - 0.07)
		var rr := r - 0.12
		return "was hit by a shuriken" if Vector2(nx, ny).distance_squared_to(p) < rr * rr else ""


# Lightning between two posts: off, then a flicker as a warning, then on (deadly) for a moment
class Zapper extends Node3D:
	var x1 := 0.0
	var x2 := 0.0
	var y := 0.0
	var period := 3.0
	var on_time := 1.0
	var t := 0.0
	var state := 0              # 0 off, 1 warning, 2 on
	var _beam: Node3D
	var _warn: Node3D
	var _light: OmniLight3D
	signal zapped

	func setup(_x1: float, _x2: float, _y: float, heat: float) -> void:
		x1 = _x1; x2 = _x2; y = _y
		period = randf_range(2.4, 3.4)
		on_time = lerpf(0.9, 1.4, heat)
		t = randf() * period
		var post_m := Art.mat(Color("8e74d0"), 0.4)
		var cap_m := Art.mat(Color("ffd96b"), 0.3, 0.6)
		for px in [x1, x2]:
			var post := Art.cylinder(0.14, 1.0, post_m)
			post.position = Vector3(px - (x1 + x2) / 2.0, -0.5, 0)
			add_child(post)
			var cap := Art.sphere(0.2, cap_m)
			cap.position = Vector3(px - (x1 + x2) / 2.0, 0.02, 0)
			add_child(cap)
		position = Vector3((x1 + x2) / 2.0, y, 0)
		var span := x2 - x1
		_beam = Node3D.new()
		add_child(_beam)
		var core := Art.box(Vector3(span, 0.08, 0.08), Art.mat(Color("fffbe6"), 0.2, 3.0))
		_beam.add_child(core)
		var halo := Art.box(Vector3(span, 0.22, 0.22), Art.mat(Color(1.0, 0.84, 0.25, 0.45), 0.2, 2.0))
		_beam.add_child(halo)
		for k in range(6):          # a few jagged bits on the bolt
			var j := Art.box(Vector3(span / 7.0, 0.07, 0.07), Art.mat(Color("ffd23c"), 0.2, 2.5))
			j.position = Vector3(-span / 2.0 + (k + 0.8) * span / 6.5, randf_range(-0.12, 0.12), 0)
			j.rotation.z = randf_range(-0.5, 0.5)
			_beam.add_child(j)
		_warn = Node3D.new()
		add_child(_warn)
		var dm := Art.mat(Color("ffd96b"), 0.3, 1.5)
		var n := int(span / 0.4)
		for k in range(1, n):
			var d := Art.sphere(0.06, dm)
			d.position = Vector3(-span / 2.0 + k * span / n, 0, 0)
			_warn.add_child(d)
		_light = OmniLight3D.new()
		_light.light_color = Color("ffd96b")
		_light.omni_range = 4.0
		_light.light_energy = 0.0
		add_child(_light)

	func step(dt: float) -> void:
		t += dt
		var ph := fposmod(t, period)
		var s := 0
		if ph >= period - on_time: s = 2
		elif ph >= period - on_time - 0.6: s = 1
		if s == 2 and state != 2:
			zapped.emit()
		state = s
		_beam.visible = s == 2
		_warn.visible = s == 1 and int(t * 14.0) % 2 == 0
		_light.light_energy = 2.5 if s == 2 else 0.0
		if s == 2:
			for c in _beam.get_children():
				c.position.y = randf_range(-0.03, 0.03)

	func hits(rc: Rect2) -> String:
		if state != 2:
			return ""
		var overlap_x := rc.end.x - 0.07 > x1 and rc.position.x + 0.07 < x2
		var overlap_y := rc.position.y + 0.07 < y and rc.end.y - 0.07 > y
		return "got zapped" if overlap_x and overlap_y else ""


# A fireball falling from the top of the screen (a warning blinks at the top first)
class Fireball extends Node3D:
	var vy := -6.0
	var warn_t := 1.0
	var r := 0.32
	var _ball: Node3D
	var _warn: Node3D
	var _trail: CPUParticles3D

	func setup(x: float, top_y: float, speed: float) -> void:
		position = Vector3(x, top_y + 1.0, 0.1)
		vy = -speed
		_ball = Node3D.new()
		add_child(_ball)
		_ball.add_child(Art.sphere(r, Art.mat(Color("ff7a3c"), 0.3, 2.0)))
		var core := Art.sphere(r * 0.6, Art.mat(Color("ffd89c"), 0.3, 2.5))
		core.position = Vector3(0, -0.06, 0.12)
		_ball.add_child(core)
		var l := OmniLight3D.new()
		l.light_color = Color("ff9a58"); l.omni_range = 3.5; l.light_energy = 2.0
		_ball.add_child(l)
		_trail = CPUParticles3D.new()
		_trail.amount = 30; _trail.lifetime = 0.5; _trail.local_coords = false
		var m := SphereMesh.new(); m.radius = 0.12; m.height = 0.24; m.radial_segments = 8; m.rings = 4
		m.material = Art.vertex_mat(true)
		_trail.mesh = m
		_trail.direction = Vector3.UP; _trail.spread = 25.0
		_trail.initial_velocity_min = 0.5; _trail.initial_velocity_max = 1.5
		_trail.gravity = Vector3.ZERO
		_trail.scale_amount_min = 0.5; _trail.scale_amount_max = 1.2
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color("ffb347"), Color(1.0, 0.48, 0.24, 0.6), Color(1, 0.9, 0.8, 0.0)])
		_trail.color_ramp = g
		_ball.add_child(_trail)
		_ball.visible = false
		# the warning: a small flame-coloured triangle at the top edge
		_warn = Art.spike(0.5, 0.5, 0.1, Art.mat(Color("ff9a78"), 0.3, 1.5))
		_warn.rotation.z = PI
		add_child(_warn)
		_warn.position = Vector3(0, -1.6, 0)

	# top_y: the top of the screen right now (the warning stays pinned to it)
	func step(dt: float, top_y: float) -> void:
		if warn_t > 0.0:
			warn_t -= dt
			position.y = top_y + 1.0
			_warn.visible = int(warn_t * 10.0) % 2 == 0
			if warn_t <= 0.0:
				_warn.visible = false
				_ball.visible = true
			return
		position.y += vy * dt
		_ball.rotation.z += dt * 4.0

	func falling() -> bool:
		return warn_t <= 0.0

	func hits(rc: Rect2) -> String:
		if warn_t > 0.0:
			return ""
		var p := Vector2(position.x, position.y)
		var nx := clampf(p.x, rc.position.x + 0.07, rc.end.x - 0.07)
		var ny := clampf(p.y, rc.position.y, rc.end.y - 0.07)
		return "was hit by a fireball" if Vector2(nx, ny).distance_squared_to(p) < (r - 0.06) * (r - 0.06) else ""
