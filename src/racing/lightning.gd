class_name Lightning
extends Node
## Relâmpagos dos mundos com chuva: a cada poucos segundos um clarão duplo ilumina céu e pista.

var sun: DirectionalLight3D
var env: Environment
var base := 1.0
var _t := 0.0
var _next := 3.5


func setup(s: DirectionalLight3D, e: Environment) -> void:
	sun = s
	env = e
	base = s.light_energy


func _process(delta: float) -> void:
	_t += delta
	var k := _t - _next
	if k < 0.0:
		return
	var f := maxf(exp(-k * 14.0), exp(-absf(k - 0.16) * 16.0) * 0.8 if k > 0.1 else 0.0)
	if k > 0.8:
		_next = _t + randf_range(4.0, 9.0)
		f = 0.0
	sun.light_energy = base * (1.0 + f * 1.1)
	env.background_energy_multiplier = 1.0 + f * 0.7
