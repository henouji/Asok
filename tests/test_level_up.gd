extends RefCounted
var t

func test_offer_three_distinct_usable() -> bool:
	var b := Board.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 20:
		var o := LevelUp.offer(b, rng, b.player_id)
		t.check(o.size() == 3, "3 offered")
		var seen := {}
		for r in o:
			t.check(not seen.has(r), "distinct")
			seen[r] = true
			t.check(LevelUp.usable(r, b, b.player_id), "usable")
	return true

func test_unusable_not_offered() -> bool:
	var rng := RandomNumberGenerator.new()
	var b := Board.new()
	for e in b.entries:
		if not e["corner"] and e["type"] != "P": e["up"] = true
	for i in 10:
		t.check(not ("upgrade" in LevelUp.offer(b, rng)), "no upgrade when all upgraded")
	var b2 := Board.new()
	for i in 12:
		for e in b2.entries:
			if b2.remove(e["id"]): break
	for i in 10:
		t.check(not ("demolish" in LevelUp.offer(b2, rng)), "no demolish at 8")
	var b3 := Board.new()
	for id in b3.plot_ids():
		b3.fill(id, "A")
	for i in 20:
		var o := LevelUp.offer(b3, rng)
		t.check(not ("fill_A" in o or "fill_D" in o or "fill_C" in o), "no fill without plots")
	return true

func test_fill_and_expand() -> bool:
	var b := Board.new()
	t.check(not LevelUp.apply("fill_D", b, b.id_at(1)), "fill needs a plot")
	t.check(LevelUp.apply("fill_D", b, b.id_at(2)), "fill a plot")
	t.check(b.entries[2]["type"] == "D", "plot is now Defend")
	t.check(LevelUp.apply("expand", b, b.id_at(3)), "expand")
	t.check(b.entries[4]["type"] == "P" and b.space_count() == 21, "new plot right after clicked")
	return true

func test_pending_landing_protected() -> bool:
	var b := Board.new()
	var land := b.id_at(5)
	t.check(not LevelUp.apply("demolish", b, land, land), "protected")
	t.check(not (land in LevelUp.targets("demolish", b, land)), "not highlighted")
	t.check(LevelUp.apply("demolish", b, b.id_at(2), land), "demolish a plot")
	return true

func test_upgrade_apply() -> bool:
	var b := Board.new()
	var id := b.id_at(3)
	t.check(LevelUp.apply("upgrade", b, id), "ok")
	t.check(not LevelUp.apply("upgrade", b, id), "no second")
	t.check(not LevelUp.apply("upgrade", b, b.id_at(2)), "not a plot")
	return true

func test_corner_rewards() -> bool:
	var b := Board.new()
	t.check(LevelUp.usable("corner_shrine", b), "usable with empty corners")
	var tg := LevelUp.targets("corner_shrine", b)
	t.check(tg.size() == 3, "3 empty corners")
	t.check(LevelUp.apply("corner_shrine", b, tg[0]), "installed")
	t.check(b.entries[b.index_of(tg[0])]["type"] == "shrine", "is shrine")
	t.check(not LevelUp.apply("corner_forge", b, tg[0]), "slot taken")
	t.check(not LevelUp.apply("corner_forge", b, b.id_at(0)), "not on Start")
	LevelUp.apply("corner_forge", b, tg[1])
	LevelUp.apply("corner_forge", b, tg[2])
	t.check(not LevelUp.usable("corner_forge", b), "no empty slots left, not offered")
	return true
