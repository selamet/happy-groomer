extends SceneTree
## Headless test runner: runs every test_* method of every res://tests/test_*.gd script.


func _initialize() -> void:
	var total := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at("res://tests"))
	files.sort()
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			print("FAIL %s: script failed to load" % file)
			total += 1
			failed += 1
			continue
		var methods: Array = script.new().get_method_list().map(func(m: Dictionary) -> String: return m.name)
		for method: String in methods:
			if not method.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			case.call(method)
			total += 1
			if case.failures.is_empty():
				print("PASS %s.%s" % [file, method])
			else:
				failed += 1
				for msg in case.failures:
					print("FAIL %s.%s: %s" % [file, method, msg])
	if failed == 0:
		print("ALL PASSED (%d tests)" % total)
		quit(0)
	else:
		print("%d FAILED" % failed)
		quit(1)
