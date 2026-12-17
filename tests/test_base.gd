class_name TestBase
extends RefCounted
## Utilitário mínimo de asserções para a suíte headless.

var passed := 0
var failed := 0
var failures: Array[String] = []
var current := ""


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("%s: %s" % [current, msg])
		printerr("  FALHOU  %s: %s" % [current, msg])


func near(a: float, b: float, tol: float, msg: String) -> void:
	check(absf(a - b) <= tol, "%s (obtido %.4f, esperado %.4f ±%.4f)" % [msg, a, b, tol])


func run_all() -> void:
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_"):
			current = n
			call(n)
