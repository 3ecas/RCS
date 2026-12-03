# TopHop 3D — the game: a pastel tower in 3D, climbed in the screen's plane like the web game.
# Start scene: walk around on the floor (player 2 joins with the arrow keys); climb to start the run.
# The screen climbs faster and faster; fall below it, or touch an obstacle, and you're out.
extends Node3D

const Conf := preload("res://scripts/conf.gd")
const Art := preload("res://scripts/art.gd")
const Obs := preload("res://scripts/obstacles.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SfxScript := preload("res://scripts/sfx.gd")

enum State { MENU, PLAY, PAUSED, OVER }
var state := State.MENU

# The world
var world: Node3D
var plats: Array = []
var obstacles: Array = []       # shurikens and zappers (Node3D with step / hits)
var fireballs: Array = []
var players: Array = []
var sfx: Node

# The tower's generation
var row_k := 1
var last_cx := Conf.MID
var prev_haz := false
var next_marker := 25.0
var fire_t := 4.0

# The screen
var scroll_y := -1.5            # the bottom of the screen (world y)
var scroll_speed := 0.0
var climb_wait := true          # the screen holds still until someone climbs to its middle
var height := 0.0
var best := 0.0
var run_record := false
var next_milestone := 50.0
var shake := 0.0
var over_t := 0.0
var p2_joined := false

# Scene pieces
var cam: Camera3D
var cam_rig: Node3D
var env: Environment
var back_wall: MeshInstance3D
var side_walls: Array = []
var bg_shapes: CPUParticles3D
var danger_fx: CPUParticles3D
var best_line: Node3D

# HUD
var font: Font
var hud: CanvasLayer
var lbl_height: Label
var lbl_best: Label
var lbl_hint: Label
var panel: Control
var lbl_title: Label
var lbl_sub: Label
var lbl_msg: Label

func _ready() -> void:
	randomize()
	_setup_input()
	_load_best()
	sfx = SfxScript.new()
	add_child(sfx)
	var f = load("res://fonts/Fredoka.woff2")
	font = f if f is Font else null
	_build_scene()
	_build_hud()
	_new_tower()
	_set_state(State.MENU)

# ---------------- input ----------------

func _setup_input() -> void:
	var map := {
		"p1_left": [KEY_A], "p1_right": [KEY_D], "p1_jump": [KEY_W, KEY_SPACE], "p1_down": [KEY_S],
		"p2_left": [KEY_LEFT], "p2_right": [KEY_RIGHT], "p2_jump": [KEY_UP], "p2_down": [KEY_DOWN],
		"pause": [KEY_ESCAPE, KEY_P], "restart": [KEY_R, KEY_ENTER], "mute": [KEY_M],
	}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	# gamepads: left stick / d-pad and A for player 1
	var pads := {"p1_left": JOY_BUTTON_DPAD_LEFT, "p1_right": JOY_BUTTON_DPAD_RIGHT, "p1_jump": JOY_BUTTON_A, "p1_down": JOY_BUTTON_DPAD_DOWN, "pause": JOY_BUTTON_START}
	for a in pads:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pads[a]
		InputMap.action_add_event(a, jb)
	for pair in [["p1_left", -1.0], ["p1_right", 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_LEFT_X
		jm.axis_value = pair[1]
		InputMap.action_add_event(pair[0], jm)

# ---------------- the scene: light, air, camera, walls ----------------

func _build_scene() -> void:
	# The air: soft pastel, bright, with a gentle glow on light things
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("fff8f1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f3ecff")
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("f6efff")
	env.fog_density = 0.006
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -28, 0)
	sun.light_energy = 1.15
	sun.light_color = Color("fff6ec")
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color("d9cbf5")
	add_child(fill)

	world = Node3D.new()
	add_child(world)

	# The camera rig follows the screen up the tower
	cam_rig = Node3D.new()
	add_child(cam_rig)
	cam = Camera3D.new()
	cam.fov = 40.0
	var dist := Conf.VIEW_H / (2.0 * tan(deg_to_rad(cam.fov / 2.0)))
	cam.position = Vector3(0, -1.6, dist)
	cam.rotation.x = atan2(1.6, dist)      # looking a little up at the middle of the screen
	cam_rig.add_child(cam)
	cam.current = true

	# The walls: the tower's back and its two sides, built of soft blocks (the texture is fixed in the world,
	# so the walls themselves just follow the camera)
	var back_tex := Art.brick_texture(Color("f4eefb"), Color("e3d9f3"), Color("fbf8fe"))
	var back_m := StandardMaterial3D.new()
	back_m.albedo_texture = back_tex
	back_m.uv1_triplanar = true
	back_m.uv1_world_triplanar = true
	back_m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	back_m.roughness = 0.9
	back_wall = Art.box(Vector3(Conf.TOWER_W + 0.2, Conf.VIEW_H * 3.0, 0.4), back_m)
	back_wall.position = Vector3(Conf.MID, 0, -1.8)
	add_child(back_wall)
	var side_tex := Art.brick_texture(Color("ece4f7"), Color("d3c5ec"), Color("f6f2fc"))
	var side_m := StandardMaterial3D.new()
	side_m.albedo_texture = side_tex
	side_m.uv1_triplanar = true
	side_m.uv1_world_triplanar = true
	side_m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	side_m.roughness = 0.85
	for sx in [Conf.L - 6.0, Conf.R + 6.0]:
		var sw := Art.box(Vector3(12.0, Conf.VIEW_H * 3.0, 4.0), side_m)
		sw.position = Vector3(sx, 0, 0)
		add_child(sw)
		side_walls.append(sw)
		var edge := Art.box(Vector3(0.12, Conf.VIEW_H * 3.0, 4.02), Art.mat(Color("c3b2ea"), 0.6))
		edge.position = Vector3((Conf.L if sx < Conf.MID else Conf.R) - sx, 0, 0)
		sw.add_child(edge)

	# Little pastel shapes rising through the air behind the platforms
	bg_shapes = CPUParticles3D.new()
	bg_shapes.amount = 70
	bg_shapes.lifetime = 14.0
	bg_shapes.preprocess = 14.0
	bg_shapes.local_coords = false
	bg_shapes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bg_shapes.emission_box_extents = Vector3(Conf.TOWER_W / 2.0, Conf.VIEW_H * 0.7, 0.2)
	var shape_mesh := PrismMesh.new()
	shape_mesh.size = Vector3(0.28, 0.28, 0.06)
	shape_mesh.material = Art.vertex_mat(true)
	bg_shapes.mesh = shape_mesh
	bg_shapes.direction = Vector3.UP
	bg_shapes.spread = 15.0
	bg_shapes.initial_velocity_min = 0.3
	bg_shapes.initial_velocity_max = 0.8
	bg_shapes.gravity = Vector3.ZERO
	bg_shapes.angular_velocity_min = -40.0
	bg_shapes.angular_velocity_max = 40.0
	bg_shapes.scale_amount_min = 0.6
	bg_shapes.scale_amount_max = 1.6
	bg_shapes.color_initial_ramp = _pastel_gradient(0.55)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	bg_shapes.color_ramp = fade
	bg_shapes.position = Vector3(0, 0, -1.05)
	cam_rig.add_child(bg_shapes)

	# The danger zone: a band of shapes along the bottom of the screen when someone's about to fall behind
	danger_fx = CPUParticles3D.new()
	danger_fx.amount = 160
	danger_fx.lifetime = 1.1
	danger_fx.local_coords = true
	danger_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	danger_fx.emission_box_extents = Vector3(Conf.TOWER_W / 2.0, 0.25, 0.8)
	var dm := BoxMesh.new()
	dm.size = Vector3(0.22, 0.22, 0.22)
	dm.material = Art.vertex_mat(true)
	danger_fx.mesh = dm
	danger_fx.direction = Vector3.UP
	danger_fx.spread = 30.0
	danger_fx.initial_velocity_min = 0.6
	danger_fx.initial_velocity_max = 2.2
	danger_fx.gravity = Vector3.ZERO
	danger_fx.angular_velocity_min = -200.0
	danger_fx.angular_velocity_max = 200.0
	danger_fx.scale_amount_min = 0.5
	danger_fx.scale_amount_max = 1.4
	var dg := Gradient.new()
	dg.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	dg.colors = PackedColorArray([Color("e86a98"), Color("f7a8c4"), Color("ff9a78"), Color("ffe7a0")])
	dg.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	danger_fx.color_initial_ramp = dg
	danger_fx.color_ramp = fade
	danger_fx.emitting = false
	cam_rig.add_child(danger_fx)

func _pastel_gradient(alpha: float) -> Gradient:
	var g := Gradient.new()
	var cols := PackedColorArray()
	var offs := PackedFloat32Array()
	var keys := Conf.SOFT.keys()
	for i in range(keys.size()):
		var c: Color = Conf.SOFT[keys[i]][1]
		c.a = alpha
		cols.append(c)
		offs.append(float(i) / (keys.size() - 1))
	g.offsets = offs
	g.colors = cols
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return g

# ---------------- HUD ----------------

func _label(size: int, color: Color, outline := 10) -> Label:
	var l := Label.new()
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.95))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	lbl_height = _label(56, Conf.INK, 14)
	_place(lbl_height, Vector4(0.5, 0, 0.5, 0), Vector4(-200, 14, 200, 94))
	hud.add_child(lbl_height)
	lbl_best = _label(22, Conf.GOOD, 8)
	lbl_best.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl_best.position = Vector2(28, 24)
	lbl_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(lbl_best)
	lbl_hint = _label(20, Conf.INK_SOFT, 6)
	_place(lbl_hint, Vector4(0.5, 1, 0.5, 1), Vector4(-500, -64, 500, -20))
	hud.add_child(lbl_hint)

	# The middle panel: title in the start scene, results when the run is over, PAUSED
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(1.0, 0.98, 0.97, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(veil)
	var box := VBoxContainer.new()
	_place(box, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-450, -190, 450, 190))
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	lbl_title = _label(120, Conf.INK, 26)
	box.add_child(lbl_title)
	lbl_sub = _label(40, Conf.INK, 12)
	box.add_child(lbl_sub)
	lbl_msg = _label(24, Conf.INK_SOFT, 8)
	box.add_child(lbl_msg)

# Anchor a control (anchors: left, top, right, bottom) and set its edges' offsets from them
func _place(c: Control, anchors: Vector4, offs: Vector4) -> void:
	c.anchor_left = anchors.x; c.anchor_top = anchors.y; c.anchor_right = anchors.z; c.anchor_bottom = anchors.w
	c.offset_left = offs.x; c.offset_top = offs.y; c.offset_right = offs.z; c.offset_bottom = offs.w

func _show_panel(title: String, sub: String, msg: String, veil_a: float, title_col := Conf.INK) -> void:
	panel.visible = true
	lbl_title.text = title
	lbl_title.add_theme_color_override("font_color", title_col)
	lbl_sub.text = sub
	lbl_msg.text = msg
	lbl_msg.add_theme_color_override("font_color", Conf.INK_SOFT)
	(panel.get_node("Veil") as ColorRect).color.a = veil_a

# ---------------- states ----------------

func _set_state(s: State) -> void:
	state = s
	match s:
		State.MENU:
			_show_panel("TOPHOP", "", "Climb to start  ·  W A S D / Space\nPlayer 2: press an arrow key to join", 0.0)
			lbl_hint.text = "M: sound   ·   Esc: pause"
		State.PLAY:
			panel.visible = false
			lbl_hint.text = ""
		State.PAUSED:
			_show_panel("PAUSED", "", "Esc: carry on   ·   R: start over", 0.6)
		State.OVER:
			over_t = 0.0
			var who := ""
			if players.size() > 1:
				who = "Both cubes are out!"
			else:
				who = (players[0] as Node).get_meta("why", "")
			var sub := "%d m" % int(height)
			var msg := "NEW BEST!" if run_record else "BEST %d m" % int(best)
			_show_panel(sub, who, msg + "\n\nR / Enter: play again   ·   Esc: start scene", 0.72, Conf.INK)
			lbl_msg.add_theme_color_override("font_color", Conf.GOOD)

# A fresh tower: clear everything and build the start scene's floor
func _new_tower() -> void:
	for c in world.get_children():
		c.queue_free()
	plats.clear(); obstacles.clear(); fireballs.clear(); players.clear()
	row_k = 1; last_cx = Conf.MID; prev_haz = false; next_marker = 25.0; fire_t = 4.0
	scroll_y = -1.5; scroll_speed = 0.0; climb_wait = true; height = 0.0
	run_record = false; next_milestone = 50.0; shake = 0.0
	var reg: Dictionary = Conf.REGIONS[0]
	var floor_p = _make_plat(Conf.MID, 0.0, Conf.TOWER_W, "ground", reg.plat[0], reg.plat[1])
	floor_p.set_meta("is_floor", true)
	_add_player(0)
	if p2_joined:
		_add_player(1)
	_gen_rows()
	_make_best_line()

func _add_player(i: int) -> void:
	var p := PlayerScript.new()
	world.add_child(p)
	var col := 0 if i == 0 else 7
	var acts := {"left": "p%d_left" % (i + 1), "right": "p%d_right" % (i + 1), "jump": "p%d_jump" % (i + 1), "down": "p%d_down" % (i + 1)}
	p.setup(i, col, Conf.MID - 3.0 + i * 6.0, 0.0, acts)
	p.jumped.connect(_on_jumped)
	p.landed.connect(_on_landed)
	p.wall_jumped.connect(_on_wall_jumped)
	p.sprung.connect(_on_sprung)
	players.append(p)

# Dust when a cube jumps / lands / kicks off a wall; sparkles and BOING! on a spring
func _on_jumped(pl) -> void:
	sfx.play("jump", randf_range(0.95, 1.08))
	Art.burst(world, Vector3(pl.cx, pl.feet, 0), [Color.WHITE, Color(1, 1, 1, 0.8)], 10, 3.0, 0.14, 0.4, -4.0, 70.0, Vector3.DOWN)

func _on_landed(pl, hard: float) -> void:
	sfx.play("land", 1.0 + hard * 0.2)
	Art.burst(world, Vector3(pl.cx, pl.feet, 0), [Color.WHITE, pl.face.lightened(0.5)], int(6 + hard * 14), 2.0 + hard * 4.0, 0.14, 0.45, -6.0, 75.0, Vector3.UP)

func _on_wall_jumped(pl, side: int) -> void:
	sfx.play("walljump")
	Art.burst(world, Vector3(pl.cx + side * Conf.PS / 2.0, pl.feet + 0.4, 0), [Color.WHITE], 10, 3.5, 0.12, 0.4, -6.0, 50.0, Vector3(-side, 0.3, 0))

func _on_sprung(pl) -> void:
	sfx.play("spring")
	Art.burst(world, Vector3(pl.cx, pl.feet, 0), [Color("ffe7a0"), Color("d9b85c"), Color.WHITE], 22, 7.0, 0.16, 0.7, -10.0, 60.0, Vector3.UP)
	_float_text("BOING!", Vector3(pl.cx, pl.feet + 1.4, 0.5), Color("d9b85c"))

func _on_zapped(z) -> void:
	if z.position.y > scroll_y and z.position.y < scroll_y + Conf.VIEW_H:
		sfx.play("zap")

func _make_plat(cx: float, top: float, w: float, kind: String, face: Color, deep: Color):
	var p := PlatformScript.new()
	world.add_child(p)
	p.setup(cx, w, top, kind, face, deep)
	plats.append(p)
	return p

# ---------------- the tower ----------------

func _heat(m: float) -> float:
	return clampf((m - 40.0) / 500.0, 0.0, 1.0)

func _gen_rows() -> void:
	while row_k * Conf.ROW_GAP < scroll_y + Conf.VIEW_H + 9.0:
		_gen_row(row_k * Conf.ROW_GAP + randf_range(-0.25, 0.25))
		row_k += 1

func _gen_row(y: float) -> void:
	var m := y
	var d := Conf.diff(m)
	var heat := _heat(m)
	var reg := Conf.region_at(m)
	var w := lerpf(4.4, 2.2, d) * randf_range(0.85, 1.2)
	# The path: always within jumping reach of the last step
	var reach := lerpf(5.0, 6.8, d)
	var lo := Conf.L + w / 2.0 + 0.1
	var hi := Conf.R - w / 2.0 - 0.1
	var nx := last_cx
	for tries in range(30):
		nx = clampf(last_cx + randf_range(-reach, reach), lo, hi)
		if absf(nx - last_cx) >= 1.2:
			break
	var kind := "normal"
	var r := randf()
	if m > 10.0 and r < 0.07:
		kind = "spring"
		w = 2.0
	elif m > 15.0 and r < 0.07 + lerpf(0.12, 0.3, d):
		kind = "move"
	var p = _make_plat(nx, y, w, kind, reg.plat[0], reg.plat[1])
	if kind == "move":
		var amp := minf(randf_range(1.2, 3.0), minf(nx - lo, hi - nx))
		if amp >= 0.6:
			p.set_move(amp, randf_range(0.8, 1.4) * (1.0 + d * 0.5))
		else:
			p.kind = "normal"
	var row_haz := false
	# Spikes on part of it (never all of it: there's always room to land), away from where you arrive
	if not prev_haz and m > 25.0 and p.kind != "spring" and w >= 2.6 and randf() < lerpf(0.25, 0.5, d):
		var slen := randf_range(0.7, w * 0.42)
		var arrive_left := last_cx < nx
		var far_end := randf() < 0.7
		var at_right := arrive_left == far_end
		p.add_spikes(w - slen if at_right else 0.0, w if at_right else slen)
		row_haz = true
	# Sometimes another platform beside the path: another way up
	if randf() < lerpf(0.5, 0.25, d):
		var ew := randf_range(2.0, 3.4)
		for tries in range(12):
			var ex := randf_range(Conf.L + ew / 2.0 + 0.1, Conf.R - ew / 2.0 - 0.1)
			if absf(ex - nx) >= (w + ew) / 2.0 + 1.2:
				_make_plat(ex, y + randf_range(-0.2, 0.2), ew, "normal", reg.plat[0], reg.plat[1])
				break
	# One obstacle in the air above this row (never two rows running)
	if not prev_haz and not row_haz:
		var pr := randf()
		if m > 40.0 and pr < lerpf(0.25, 0.45, heat):
			var s := Obs.Shuriken.new()
			world.add_child(s)
			s.setup(maxf(Conf.L + 0.5, p.left() - 1.2), minf(Conf.R - 0.5, p.right() + 1.2), y + 1.55, lerpf(1.75, 3.75, heat))
			obstacles.append(s)
			row_haz = true
		elif m > 70.0 and pr < lerpf(0.25, 0.45, heat) + 0.3:
			var a := maxf(Conf.L + 0.4, p.left() - 0.8)
			var b := minf(Conf.R - 0.4, p.right() + 0.8)
			if b - a < 4.5:
				var c := clampf((a + b) / 2.0, Conf.L + 2.65, Conf.R - 2.65)
				a = c - 2.25; b = c + 2.25
			var z := Obs.Zapper.new()
			world.add_child(z)
			z.setup(a, b, y + 1.55, heat)
			z.zapped.connect(_on_zapped.bind(z))
			obstacles.append(z)
			row_haz = true
	prev_haz = row_haz
	last_cx = nx
	# Height markers on the side walls every 25 m
	while next_marker <= y:
		for sx in [Conf.L - 0.9, Conf.R + 0.9]:
			var lb := Label3D.new()
			lb.text = "%d m" % int(next_marker)
			lb.font_size = 64
			lb.pixel_size = 0.006
			lb.modulate = Color(0.29, 0.23, 0.39, 0.55)
			lb.outline_size = 0
			if font: lb.font = font
			lb.position = Vector3(sx, next_marker + 0.3, 2.05)
			world.add_child(lb)
			var bar := Art.box(Vector3(1.4, 0.08, 0.05), Art.mat(Color("c3b2ea"), 0.6))
			bar.position = Vector3(sx, next_marker, 2.03)
			world.add_child(bar)
		next_marker += 25.0

# Your best height: a dashed green line across the tower
func _make_best_line() -> void:
	if best <= 0.0:
		return
	best_line = Node3D.new()
	world.add_child(best_line)
	var m := Art.mat(Color(0.3, 0.7, 0.54, 0.75), 0.5, 0.3)
	var x := Conf.L + 0.2
	while x < Conf.R - 0.2:
		var dash := Art.box(Vector3(0.4, 0.06, 0.06), m)
		dash.position = Vector3(x + 0.2, 0, 1.0)
		best_line.add_child(dash)
		x += 0.75
	var lb := Label3D.new()
	lb.text = "BEST %d m" % int(best)
	lb.font_size = 56
	lb.pixel_size = 0.006
	lb.modulate = Conf.GOOD
	if font: lb.font = font
	lb.position = Vector3(Conf.L + 1.6, 0.3, 1.0)
	best_line.add_child(lb)
	best_line.position.y = best

# ---------------- each step ----------------

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("mute"):
		sfx.muted = not sfx.muted
	match state:
		State.MENU: _step_menu(dt)
		State.PLAY: _step_play(dt)
		State.PAUSED:
			if Input.is_action_just_pressed("pause"): _set_state(State.PLAY)
			elif Input.is_action_just_pressed("restart"): _restart()
		State.OVER: _step_over(dt)
	_update_camera_rig(dt)

func _step_menu(dt: float) -> void:
	# Player 2 joins with the arrow keys
	if not p2_joined and (Input.is_action_just_pressed("p2_left") or Input.is_action_just_pressed("p2_right") or Input.is_action_just_pressed("p2_jump")):
		p2_joined = true
		_add_player(1)
		sfx.play("count")
	_step_world(dt)
	for p in players:
		p.step(dt, plats)
	# Climb up off the floor to start the run
	for p in players:
		if p.feet > 4.5:
			sfx.play("go")
			_float_text("GO!", Vector3(Conf.MID, scroll_y + Conf.VIEW_H * 0.62, 1.0), Conf.GOOD, 1.6)
			_set_state(State.PLAY)
			break
	var title_a := 1.0
	for p in players:
		title_a = minf(title_a, 1.0 - clampf((p.feet - 0.5) / 3.5, 0.0, 1.0))
	panel.modulate.a = title_a

func _step_play(dt: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_set_state(State.PAUSED)
		return
	panel.modulate.a = 1.0
	_step_world(dt)
	for p in players:
		p.step(dt, plats)
	_update_scroll(dt)
	_gen_rows()
	# Obstacles and fireballs
	for o in obstacles:
		o.step(dt)
	_step_fireballs(dt)
	# Who's hit, and who's fallen behind
	for p in players:
		if p.dead:
			continue
		var rc: Rect2 = p.rect()
		var why := ""
		for pl in plats:
			if pl.has_spikes() and why == "":
				var x0: float = pl.left() + pl.spikes.x + 0.08
				var x1: float = pl.left() + pl.spikes.y - 0.08
				if rc.end.x - 0.1 > x0 and rc.position.x + 0.1 < x1 and rc.position.y < pl.top + 0.25 and rc.end.y > pl.top:
					why = "got spiked"
		for o in obstacles:
			if why == "":
				why = o.hits(rc)
		for f in fireballs:
			if why == "":
				why = f.hits(rc)
		if why == "" and p.feet + Conf.PS < scroll_y - 0.2:
			why = "fell off the tower"
		if why != "":
			_knock_out(p, why)
	# Height, records, milestones
	for p in players:
		if not p.dead:
			height = maxf(height, p.feet)
	lbl_height.text = "%d m" % int(height)
	if not run_record and best > 0.0 and height > best:
		run_record = true
		sfx.play("record")
		_float_text("NEW BEST!", Vector3(Conf.MID, scroll_y + Conf.VIEW_H * 0.72, 1.0), Conf.GOOD, 1.4)
	if height >= next_milestone:
		_float_text("%d m!" % int(next_milestone), Vector3(Conf.MID, scroll_y + Conf.VIEW_H * 0.72, 1.0), Conf.INK, 1.2)
		sfx.play("milestone")
		next_milestone += 50.0
	if run_record:
		lbl_height.add_theme_color_override("font_color", Conf.GOOD)
		var k := 1.0 + sin(Time.get_ticks_msec() / 1000.0 * 10.0) * 0.06
		lbl_height.scale = Vector2(k, k)
		lbl_height.pivot_offset = lbl_height.size / 2.0
	# Air colour by region
	var reg := Conf.region_at(scroll_y + Conf.VIEW_H / 2.0)
	env.background_color = env.background_color.lerp(reg.bg[0], minf(1.0, dt * 1.5))
	# Everyone out?
	var alive := 0
	for p in players:
		if not p.dead: alive += 1
	if alive == 0:
		if height > best:
			best = height
			_save_best()
		sfx.play("over")
		_set_state(State.OVER)

func _step_over(dt: float) -> void:
	over_t += dt
	_step_world(dt)
	for o in obstacles:
		o.step(dt)
	_step_fireballs(dt)
	if over_t > 0.6:
		if Input.is_action_just_pressed("restart") or Input.is_action_just_pressed("p1_jump"):
			_restart()
		elif Input.is_action_just_pressed("pause"):
			_new_tower()
			_set_state(State.MENU)

func _restart() -> void:
	# A clean tower with no start scene in the way: off straight away, the screen waits until you climb
	_new_tower()
	lbl_height.add_theme_color_override("font_color", Conf.INK)
	lbl_height.scale = Vector2.ONE
	_set_state(State.PLAY)

func _step_world(dt: float) -> void:
	for pl in plats:
		pl.step(dt)
	# Throw away what's scrolled far below the screen
	var cut := scroll_y - 6.0
	for i in range(plats.size() - 1, -1, -1):
		var pl = plats[i]
		if pl.top < cut and not pl.has_meta("is_floor"):
			pl.queue_free()
			plats.remove_at(i)
	for i in range(obstacles.size() - 1, -1, -1):
		var o = obstacles[i]
		if o.position.y < cut:
			o.queue_free()
			obstacles.remove_at(i)

func _step_fireballs(dt: float) -> void:
	var top := scroll_y + Conf.VIEW_H
	if state == State.PLAY and height > 100.0:
		fire_t -= dt
		if fire_t <= 0.0:
			var heat := _heat(height)
			fire_t = randf_range(2.5, 5.0) / (1.0 + heat)
			var f := Obs.Fireball.new()
			world.add_child(f)
			f.setup(randf_range(Conf.L + 0.8, Conf.R - 0.8), top, lerpf(6.0, 10.0, heat))
			fireballs.append(f)
	for i in range(fireballs.size() - 1, -1, -1):
		var f = fireballs[i]
		var was_falling: bool = f.falling()
		f.step(dt, top)
		if not was_falling and f.falling():
			sfx.play("fire")
		if f.position.y < scroll_y - 3.0:
			f.queue_free()
			fireballs.remove_at(i)

# The screen climbs at a speed that rises with height, and catches up when players climb fast
func _update_scroll(dt: float) -> void:
	var top_y := -INF
	for p in players:
		if not p.dead:
			top_y = maxf(top_y, p.feet + Conf.PS)
	if climb_wait and top_y > scroll_y + Conf.VIEW_H * 0.5:
		climb_wait = false
	if not climb_wait:
		scroll_speed = minf(0.95 + maxf(0.0, scroll_y) * 0.01, 5.0)
		scroll_y += scroll_speed * dt
	var target := top_y - Conf.VIEW_H * 0.62
	if target > scroll_y:
		scroll_y += (target - scroll_y) * minf(1.0, 5.0 * dt)

func _update_camera_rig(dt: float) -> void:
	var cy := scroll_y + Conf.VIEW_H / 2.0
	var jitter := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - dt)
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.5
	cam_rig.position = Vector3(Conf.MID, cy, 0) + jitter
	back_wall.position.y = cy
	for sw in side_walls:
		sw.position.y = cy
	# The danger line: shapes along the bottom when someone's near it
	var danger := 0.0
	for p in players:
		if not p.dead:
			danger = maxf(danger, 1.0 - (p.feet - scroll_y) / (Conf.VIEW_H * 0.28))
	danger_fx.emitting = state == State.PLAY and danger > 0.0
	danger_fx.position = Vector3(0, -Conf.VIEW_H / 2.0 + 0.3, 0.6)
	danger_fx.speed_scale = 0.6 + clampf(danger, 0.0, 1.0)

# ---------------- knock-outs and effects ----------------

func _knock_out(p, why: String) -> void:
	p.dead = true
	p.set_meta("why", "%s %s!" % [p.color_name, why])
	sfx.play("die")
	shake = 0.35
	var at := Vector3(p.cx, maxf(p.feet, scroll_y) + Conf.PS / 2.0, 0.3)
	Art.burst(world, at, [p.face, p.deep, p.face.lightened(0.4), Color.WHITE], 40, 9.0, 0.2, 1.1, -14.0, 180.0)
	Art.burst(world, at, [Color.WHITE, Color("ffe7a0")], 16, 5.0, 0.1, 0.6, -2.0, 180.0)
	p.visible = false
	if players.size() > 1:
		_float_text("%s is out!" % p.color_name, Vector3(Conf.MID, scroll_y + Conf.VIEW_H * 0.5, 1.0), p.deep, 1.3)

# Words that pop up in the tower and float away ("GO!", "50 m!", "BOING!")
func _float_text(text: String, pos: Vector3, color: Color, scale_k := 1.0) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = int(96 * scale_k)
	lb.pixel_size = 0.008
	lb.modulate = color
	lb.outline_modulate = Color.WHITE
	lb.outline_size = int(28 * scale_k)
	lb.no_depth_test = true
	if font: lb.font = font
	lb.position = pos
	world.add_child(lb)
	lb.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.tween_property(lb, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lb, "position:y", pos.y + 1.6, 1.4)
	tw.tween_property(lb, "modulate:a", 0.0, 0.4)
	tw.tween_callback(lb.queue_free)

# ---------------- best height ----------------

func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://tophop.cfg") == OK:
		best = float(cf.get_value("run", "best", 0.0))
	_refresh_best()

func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("run", "best", best)
	cf.save("user://tophop.cfg")
	_refresh_best()

func _refresh_best() -> void:
	if lbl_best:
		lbl_best.text = "BEST %d m" % int(best) if best > 0.0 else ""

func _process(_dt: float) -> void:
	if lbl_best and lbl_best.text == "" and best > 0.0:
		_refresh_best()
	if state == State.MENU:
		lbl_height.text = ""
