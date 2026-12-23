extends RefCounted
var t

func test_every_enemy_has_a_model() -> bool:
	for nm in Enemies.DATA:
		var key := Board3D.enemy_model(nm)
		t.check(key != "enemy", "%s has its own model" % nm)
		t.check(UI.FACES.has(key), "%s has a portrait crop" % nm)
	t.check(Board3D.enemy_model("Nobody") == "enemy", "an unknown enemy uses the plain figure")
	return true

func test_model_rows_line_up() -> bool:
	for nm in Vox.defs():
		var sz := Vox.size_of(nm)
		var pal: Dictionary = Vox.defs()[nm]["palette"]
		for L in Vox.defs()[nm]["layers"]:
			var rows: Array = L["rows"] if L is Dictionary else L
			t.check(rows.size() == sz.z, "%s: every layer has %d rows" % [nm, sz.z])
			for row in rows:
				t.check(row.length() == sz.x, "%s: every row has %d cubes" % [nm, sz.x])
				for ch in row:
					t.check(ch == "." or pal.has(ch), "%s: colour %s is in the palette" % [nm, ch])
	return true

func test_guns_have_models() -> bool:
	for nm in Board3D.GUNS:
		t.check(Vox.has(nm), "%s has a model" % nm)
	return true
