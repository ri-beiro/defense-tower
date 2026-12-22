class_name HangarKit
extends RefCounted
## Material único do hangar (hangar_prop.gdshader) e a cinemática inversa de dois ossos usada pelos
## braços e pernas da equipe e pelo braço robótico.

const METAL := 0.75
const CLOTH := 0.5
const PANEL := 0.25

static var _mats := {}


## Cor com o tipo de material no alfa (1 = pintura acetinada).
static func c(hex: String, kind := 1.0) -> Color:
	var k := Color(hex)
	k.a = kind
	return k


static func kind(col: Color, k: float) -> Color:
	return Color(col.r, col.g, col.b, k)


static func mat(near_fade := 0.0, ao := 1.0, key := "") -> ShaderMaterial:
	var id := "%s_%.2f_%.2f" % [key, near_fade, ao]
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/hangar_prop.gdshader")
		m.set_shader_parameter("near_fade", near_fade)
		m.set_shader_parameter("ground_ao", ao)
		_mats[id] = m
	return _mats[id]


static func node(k: MeshKit, parent: Node3D, m: Material, shadow := true, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Meia-calota (cabelo, capacete, tampa): arco de lat0 até o polo; tilt levanta a frente (−Z).
static func cap(k: MeshKit, r: float, lat0: float, tilt: float, col: Color, pos: Vector3, seg := 28, sq := 1.0) -> void:
	var pr := []
	for i in 10:
		var a := lerpf(lat0, PI * 0.5, i / 9.0)
		pr.append(Vector2(maxf(0.001, cos(a) * r), sin(a) * r * sq))
	k.lathe(pr, seg, col, Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, tilt), pos))


static func camera(n: Node) -> Camera3D:
	var vp := n.get_viewport()
	return vp.get_camera_3d() if vp else null


# ───────────────────────── dois ossos ─────────────────────────

## Ponta alcançável: limita o alvo ao comprimento dos dois ossos.
static func reach(a: Vector3, b: Vector3, l1: float, l2: float) -> Vector3:
	var d := b - a
	var m := (l1 + l2) * 0.998
	return b if d.length() <= m else a + d.normalized() * m


## Junta do meio (cotovelo/joelho), dobrando para o lado de `pole`.
static func joint(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var ln := clampf(d.length(), 0.01, (l1 + l2) * 0.998)
	var n := d / maxf(d.length(), 0.0001)
	var along := (l1 * l1 - l2 * l2 + ln * ln) / (2.0 * ln)
	var h := sqrt(maxf(0.0, l1 * l1 - along * along))
	var q := pole - n * pole.dot(n)
	q = q.normalized() if q.length() > 0.001 else Vector3.UP
	return a + n * along + q * h


## Deita o nó no segmento from→to (malha modelada para baixo, −Y); hint = para onde aponta o +Z.
static func aim(n: Node3D, from: Vector3, to: Vector3, hint: Vector3) -> void:
	var y := (from - to).normalized()
	var x := y.cross(hint)
	x = x.normalized() if x.length() > 0.01 else y.cross(Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, y, x.cross(y)), from)
