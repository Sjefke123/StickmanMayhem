extends SceneTree
## Loads every script so that all parse errors show up at once.
func _initialize() -> void:
	var bad := 0
	for d in ["autoload", "core", "arenas", "weapons", "characters", "ui", "tests"]:
		for f in DirAccess.get_files_at("res://" + d):
			if f.ends_with(".gd"):
				var s = load("res://%s/%s" % [d, f])
				if s == null or not s.can_instantiate(): bad += 1; print("BAD ", d, "/", f)
	print("compiled, bad=", bad); quit(bad)
