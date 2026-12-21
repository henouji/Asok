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
	var b := Board.new()
	for e in b.entries:
		if not e["corner"]: e["up"] = true
	var rng := RandomNumberGenerator.new()
	for i in 10:
		t.check(not ("upgrade" in LevelUp.offer(b, rng)), "no upgrade when all upgraded")
	var b2 := Board.new()
	for i in 4:
		for e in b2.entries:
			if b2.remove(e["id"]): break
	for i in 10:
		t.check(not ("remove" in LevelUp.offer(b2, rng)), "no remove at 8 spaces")
	return true

func test_apply_insert_after_clicked() -> bool:
	var b := Board.new()
	var click := b.id_at(3)
	t.check(LevelUp.apply("add_D", b, click), "applied")
	t.check(b.entries[4]["type"] == "D", "right after clicked")
	t.check(b.space_count() == 13, "grew")
	return true

func test_pending_landing_protected() -> bool:
	var b := Board.new()
	var land := b.id_at(5)
	t.check(not LevelUp.apply("remove", b, land, land), "protected")
	t.check(not (land in LevelUp.targets("remove", b, land)), "not highlighted")
	return true

func test_upgrade_apply() -> bool:
	var b := Board.new()
	var id := b.id_at(2)
	t.check(LevelUp.apply("upgrade", b, id), "ok")
	t.check(not LevelUp.apply("upgrade", b, id), "no second")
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
