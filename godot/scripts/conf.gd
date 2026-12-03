# TopHop 3D — the game's numbers and colours (the web game's, in metres: 1 unit = 1 m = 40 px there).
extends RefCounted

# The tower: its inside runs from x = L to x = R; the floor's top is at y = 0
const L := 1.0
const R := 21.0
const TOWER_W := R - L
const MID := (L + R) / 2.0
const ROW_GAP := 3.0          # every row of platforms sits this far above the last
const VIEW_H := 18.0          # how much of the tower the screen shows (height)
const PLAT_H := 0.4           # platforms' thickness
const PLAT_D := 2.4           # and depth (into the screen)

# The cubes
const PS := 0.85              # cube size
const GRAV := 52.5
const JUMP_V := 21.5
const MAX_VX := 9.0
const ACCEL_GROUND := 80.0
const ACCEL_AIR := 55.0
const MAX_FALL := 32.5
const SPRING_V := 35.0
const WALLJUMP_V := 20.5
const WALLJUMP_PUSH := 10.0
const WALL_SLIDE := 2.25
const COYOTE := 0.1
const JUMP_BUFFER := 0.13
const WALL_BUFFER := 0.16

# Text and outlines
const INK := Color("4a3b63")
const INK_SOFT := Color(0.29, 0.23, 0.39, 0.6)
const GOOD := Color("4cb38a")

# The style's six pastel pairs [soft, deep]
const SOFT := {
	"rose": [Color("f7a8c4"), Color("d97a9f")],
	"apricot": [Color("ffc7a1"), Color("e39a6c")],
	"butter": [Color("ffe7a0"), Color("d9b85c")],
	"mint": [Color("a8e6cf"), Color("6cbf9f")],
	"sky": [Color("a8d4f5"), Color("6fa5d6")],
	"lilac": [Color("c8b6f2"), Color("9a84d6")],
}

# Cube colours [face, deep] (the web game's list)
const COLORS := [
	["Pink", Color("ff4fa3"), Color("c21f72")], ["Red", Color("ff5a4e"), Color("c42a20")],
	["Orange", Color("ff9a1f"), Color("cc6a00")], ["Yellow", Color("ffd60a"), Color("c9a200")],
	["Lime", Color("8be22b"), Color("559e0c")], ["Green", Color("1fcf7a"), Color("0c9152")],
	["Teal", Color("14c8d4"), Color("088d97")], ["Blue", Color("3d8bff"), Color("1b5bc4")],
	["Purple", Color("9b5cff"), Color("6a2fd1")], ["Coral", Color("ff7f6e"), Color("cc4f3f")],
	["Mint", Color("5ee0b4"), Color("25a57c")], ["Sky", Color("62c4ff"), Color("2b8ccc")],
	["Lavender", Color("c39bff"), Color("8b62d6")], ["Magenta", Color("e040fb"), Color("a514c0")],
]

# The tower's regions, every 50 m, each with its own colours and what turns up there
# (bg: [top, bottom] of the air; plat: [face, deep] of the platforms)
const REGIONS := [
	{"name": "start", "bg": [Color("fff8f1"), Color("fde9ee")], "plat": [Color("c8b6f2"), Color("9a84d6")]},
	{"name": "garden", "bg": [Color("f0faf3"), Color("e0f4e8")], "plat": [Color("bfe3a8"), Color("86bd6c")]},
	{"name": "spikes", "bg": [Color("fff1f5"), Color("fde2eb")], "plat": [Color("f7a8c4"), Color("d97a9f")]},
	{"name": "blades", "bg": [Color("f1f6ff"), Color("e2edfc")], "plat": [Color("a8d4f5"), Color("6fa5d6")]},
	{"name": "fire", "bg": [Color("fff4ec"), Color("ffe5d6")], "plat": [Color("ffc7a1"), Color("e39a6c")]},
	{"name": "storm", "bg": [Color("f6f1ff"), Color("ebe2fc")], "plat": [Color("d4c2f7"), Color("8e74d0")]},
]
const REGION_M := 50.0

static func region_at(m: float) -> Dictionary:
	return REGIONS[int(max(0.0, m) / REGION_M) % REGIONS.size()]

# How hard the tower is at this height: 0 at the bottom, 1 from 400 m up
static func diff(m: float) -> float:
	return clampf(m / 400.0, 0.0, 1.0)
