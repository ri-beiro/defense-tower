@tool
extends EditorPlugin
## Só acrescenta bibliotecas do Google ao build Gradle; quem as usa é src/core/play_services.gd,
## pela ponte JavaClassWrapper do Godot (não há código Java próprio).

const DEPS := ["com.google.android.play:age-signals:0.0.6", "com.google.android.play:review:2.0.2"]

var _exp: DepsExport


func _enter_tree() -> void:
	_exp = DepsExport.new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null


class DepsExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "CosmoPlay"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)
