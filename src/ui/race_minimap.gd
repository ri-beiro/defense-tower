class_name RaceMinimap
extends Control
## Minimapa da corrida: traçado visto de cima (branco com contorno), portões de habilidade
## (marcas amarelas), linha de chegada e todos os carros (jogador maior, com contorno branco).

var sim: RaceSim
var _pts := PackedVector2Array()
var _mn := Vector2.ZERO
var _sc := 1.0
var _off := Vector2.ZERO
var _gates: Array = []          ## [[pos, normal]]
var _pads := PackedVector2Array()
var _ready_for := ""


func _build() -> void:
	var t := sim.track
	_pts = PackedVector2Array()
	var n := 140
	var raw: Array[Vector2] = []
	for i in n + 1:
		var o := t.transform_at(t.length * float(i) / n, 0.0, 0.0).origin
		raw.append(Vector2(o.x, o.z))
	var mn := raw[0]
	var mx := raw[0]
	for q in raw:
		mn = mn.min(q)
		mx = mx.max(q)
	var pad := 14.0
	var ext := mx - mn
	_sc = minf((size.x - pad * 2) / maxf(ext.x, 1.0), (size.y - pad * 2) / maxf(ext.y, 1.0))
	_mn = mn
	_off = (size - ext * _sc) * 0.5
	for q in raw:
		_pts.append(_map(q))
	_gates.clear()
	for f in t.gate_fracs():
		_gates.append(_marker(t.length * f))
	_gates.append(_marker(0.0))
	_pads = PackedVector2Array()
	for pd in t.boost_pads():
		_pads.append(_marker(pd.x)[0])
	_ready_for = t.id + str(size)


func _map(q: Vector2) -> Vector2:
	return _off + (q - _mn) * _sc


func _marker(d: float) -> Array:
	var xf := sim.track.transform_at(d, 0.0, 0.0)
	var o := xf.origin
	var side := xf.basis.x
	return [_map(Vector2(o.x, o.z)), Vector2(side.x, side.z).normalized()]


func _draw() -> void:
	if sim == null or sim.track == null or size.x < 10.0:
		return
	if _ready_for != sim.track.id + str(size):
		_build()
	draw_polyline(_pts, Color(0.04, 0.06, 0.12, 0.9), 12.0, true)
	draw_polyline(_pts, Color(0.95, 0.97, 1.0), 6.0, true)
	for i in _gates.size():
		var g: Array = _gates[i]
		var c: Vector2 = g[0]
		var nrm: Vector2 = g[1]
		var col := Color("ffd23a") if i < _gates.size() - 1 else Color.WHITE
		draw_line(c - nrm * 9.0, c + nrm * 9.0, Color(0.04, 0.06, 0.12), 7.0)
		draw_line(c - nrm * 8.0, c + nrm * 8.0, col, 4.0)
	for p in _pads:
		draw_circle(p, 4.0, Color(0.04, 0.06, 0.12))
		draw_circle(p, 2.8, Color("ff9a2a"))
	var me: Vector2 = Vector2.ZERO
	for r in sim.racers:
		var o := sim.track.transform_at(r.dist, r.x, 0.0).origin
		var p := _map(Vector2(o.x, o.z))
		if r.is_player:
			me = p
			continue
		draw_circle(p, 6.0, Color(0.04, 0.06, 0.12))
		draw_circle(p, 4.5, r.team_color)
	if sim.player:
		draw_circle(me, 9.5, Color(0.04, 0.06, 0.12))
		draw_circle(me, 8.0, Color.WHITE)
		draw_circle(me, 5.5, Color("e8112d"))
