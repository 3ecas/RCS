# TopHop 3D — a platform: one-way (you jump up through it and land on top). It can slide from side to side,
# carry spikes on part of it, or be a spring that throws you up. Its top is at `top`, centred on `cx`.
extends Node3D

const Conf := preload("res://scripts/conf.gd")
const Art := preload("res://scripts/art.gd")

var cx := 0.0
var w := 3.0
var top := 0.0
var kind := "normal"           # normal, move, spring, ground
var spikes := Vector2(-1, -1)  # spiked part, from its left end (x0, x1); x0 < 0 = none
var base_cx := 0.0             # (moving) the centre it slides around
var amp := 0.0
var spd := 1.0
var t := 0.0
var dx := 0.0                  # how far it moved this step (cubes standing on it ride along)
var spring_comp := 0.0         # (spring) how far the pad is pressed down, for the look
var _pad: Node3D
var _deep := Color.WHITE

func left() -> float: return cx - w / 2.0
func right() -> float: return cx + w / 2.0
func has_spikes() -> bool: return spikes.x >= 0.0

func setup(_cx: float, _w: float, _top: float, _kind: String, face: Color, deep: Color) -> void:
	cx = _cx; w = _w; top = _top; kind = _kind; base_cx = _cx
	t = randf() * 10.0
	position = Vector3(cx, top, 0)
	var th := Conf.PLAT_H if kind != "ground" else 6.0
	var d := Conf.PLAT_D if kind != "ground" else 6.0
	# the deeper rim underneath, then the face, then a soft shine strip along the front top edge
	var rim := Art.box(Vector3(w, th, d), Art.mat(deep, 0.6))
	rim.position = Vector3(0, -th / 2.0 - 0.04, 0)
	add_child(rim)
	var face_box := Art.box(Vector3(w - 0.08, th * 0.72, d + 0.06), Art.mat(face, 0.45))
	face_box.position = Vector3(0, -th * 0.36 + 0.01, 0)
	add_child(face_box)
	if kind != "ground":
		var shine := Art.box(Vector3(maxf(0.2, w - 0.5), 0.04, 0.06), Art.mat(Color(1, 1, 1, 0.55), 0.3))
		shine.position = Vector3(0, -0.07, d / 2.0 + 0.04)
		add_child(shine)
	_deep = deep
	if kind == "spring":
		_spring()

func add_spikes(x0: float, x1: float) -> void:
	spikes = Vector2(x0, x1)
	var n := maxi(1, int((x1 - x0) / 0.3))
	var sw := (x1 - x0) / n
	var m := Art.mat(Color("e86a98"), 0.35)
	for row_z in [-0.6, 0.0, 0.6]:
		for k in range(n):
			var s := Art.spike(sw * 0.86, 0.32, 0.42, m)
			s.position = Vector3(left() - cx + x0 + (k + 0.5) * sw, 0.16, row_z)
			add_child(s)

# The dots of its track (left behind in the world, they don't slide with it)
func _track(deep: Color) -> void:
	var track := Node3D.new()
	track.name = "Track"
	add_child(track)
	track.top_level = true
	var m := Art.mat(Color(deep.r, deep.g, deep.b, 0.45), 0.6)
	var a := base_cx - amp - w / 2.0
	var b := base_cx + amp + w / 2.0
	var x := a
	while x <= b:
		var dot := Art.sphere(0.06, m)
		dot.position = Vector3(x, top - 0.2, -Conf.PLAT_D / 2.0 - 0.05)
		track.add_child(dot)
		x += 0.6

func _spring() -> void:
	_pad = Node3D.new()
	add_child(_pad)
	var coil_m := Art.mat(Color("d9b85c"), 0.4)
	for i in range(3):
		var c := Art.cylinder(0.32, 0.07, coil_m)
		c.position = Vector3(0, 0.12 + i * 0.16, 0)
		add_child(c)
	var pad := Art.box(Vector3(minf(1.6, w - 0.2), 0.18, 1.2), Art.mat(Color("ffe7a0"), 0.35))
	_pad.add_child(pad)
	var edge := Art.box(Vector3(minf(1.6, w - 0.2) + 0.06, 0.08, 1.26), Art.mat(Color("d9b85c"), 0.4))
	edge.position.y = -0.1
	_pad.add_child(edge)
	_pad.position.y = 0.6

# The top a cube lands on (a spring's pad sits a little higher)
func land_top() -> float:
	return top + (0.69 if kind == "spring" else 0.0)

func step(dt: float) -> void:
	t += dt
	var old := cx
	if kind == "move":
		cx = base_cx + sin(t * spd) * amp
		position.x = cx
	dx = cx - old
	if _pad:
		spring_comp = move_toward(spring_comp, 0.0, dt * 4.0)
		_pad.position.y = 0.6 - spring_comp * 0.35

func set_move(_amp: float, _spd: float) -> void:
	amp = _amp; spd = _spd
	cx = base_cx + sin(t * spd) * amp
	position.x = cx
	_track(_deep)
