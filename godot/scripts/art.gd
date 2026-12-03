# TopHop 3D — building blocks for the look: materials, meshes, the brick texture and particle bursts.
# Everything is made in code, so the project needs no imported models or textures.
extends RefCounted

const Conf := preload("res://scripts/conf.gd")

static var _mats := {}

# A soft, slightly glossy material (cached per colour)
static func mat(c: Color, rough := 0.55, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

# A material whose colour comes from the particles / vertices (for particle meshes)
static func vertex_mat(unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.6
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func box(size: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	return mi

static func sphere(r: float, m: Material) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = m
	return mi

static func cylinder(r: float, h: float, m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	return mi

# A spike: a little pyramid-ish prism pointing up
static func spike(w: float, h: float, d: float, m: Material) -> MeshInstance3D:
	var p := PrismMesh.new()
	p.size = Vector3(w, h, d)
	p.left_to_right = 0.5
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.material_override = m
	return mi

# The walls' soft rounded blocks in staggered courses, as a tiling texture (light face, darker joints)
static func brick_texture(face: Color, joint: Color, shine: Color) -> ImageTexture:
	var w := 256
	var h := 128
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(joint)
	var bw := 128
	var bh := 64
	var gap := 10
	for row in range(2):
		var off := 0 if row == 0 else -bw / 2
		for k in range(-1, 3):
			var x0 := off + k * bw + gap / 2
			var y0 := row * bh + gap / 2
			_round_rect(img, x0, y0, bw - gap, bh - gap, 16, face)
			_round_rect(img, x0 + 12, y0 + 7, bw - gap - 24, 8, 4, shine)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _round_rect(img: Image, x: int, y: int, w: int, h: int, r: int, c: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for yy in range(h):
		for xx in range(w):
			var dx := 0
			var dy := 0
			if xx < r: dx = r - xx
			elif xx > w - 1 - r: dx = xx - (w - 1 - r)
			if yy < r: dy = r - yy
			elif yy > h - 1 - r: dy = yy - (h - 1 - r)
			if dx * dx + dy * dy > r * r:
				continue
			var px := posmod(x + xx, iw)
			var py := y + yy
			if py >= 0 and py < ih:
				img.set_pixel(px, py, c)

# A one-shot burst of little shapes (landing puffs, knock-outs, sparks). It frees itself when done.
static func burst(parent: Node, pos: Vector3, colors: Array, amount := 24, speed := 6.0, size := 0.18, life := 0.8, gravity := -12.0, spread := 180.0, dir := Vector3.UP) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.local_coords = false
	var shapes := [BoxMesh.new(), SphereMesh.new(), PrismMesh.new()]
	var mesh: PrimitiveMesh = shapes[randi() % shapes.size()]
	if mesh is BoxMesh: (mesh as BoxMesh).size = Vector3.ONE * size
	elif mesh is SphereMesh:
		(mesh as SphereMesh).radius = size * 0.55
		(mesh as SphereMesh).height = size * 1.1
		(mesh as SphereMesh).radial_segments = 8
		(mesh as SphereMesh).rings = 4
	else: (mesh as PrismMesh).size = Vector3.ONE * size
	mesh.material = vertex_mat()
	p.mesh = mesh
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	var ramp := Gradient.new()        # fade out at the end
	ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	var cg := Gradient.new()          # each particle a random colour from the list
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in range(colors.size()):
		offs.append(float(i) / max(1, colors.size() - 1))
		cols.append(colors[i])
	cg.offsets = offs
	cg.colors = cols
	cg.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = cg
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
