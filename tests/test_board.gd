extends RefCounted
var t

func test_layout() -> bool:
	var b := Board.new()
	t.check(b.size() == 16, "16 positions")
	t.check(b.space_count() == 12, "12 spaces")
	var c := b.counts()
	t.check(c["A"] == 5 and c["D"] == 4 and c["C"] == 3, "5/4/3")
	t.check(b.entries[0]["type"] == "start", "start first")
	return true

func test_wrap_and_pass_vs_land() -> bool:
	var b := Board.new()
	# from index 14, 3 steps: passes 15,0(start), lands 1
	var f := b.forward(14, 3)
	t.check(f["landed"] == 1, "wrapped landing")
	t.check(0 in f["passed"], "passed start")
	# landing exactly on start passes nothing
	f = b.forward(14, 2)
	t.check(f["landed"] == 0 and f["passed"].is_empty(), "land on start is not a pass")
	return true

func test_shove_stops_at_start() -> bool:
	var b := Board.new()
	t.check(b.back_target(1, 2) == 0, "stops at start")
	t.check(b.back_target(5, 2) == 3, "normal shove")
	t.check(b.back_target(0, 2) == 0, "on start stays")
	return true

func test_edit_keeps_player_and_corners() -> bool:
	var b := Board.new()
	b.player_id = b.id_at(6)
	var corners_before := 0
	for e in b.entries:
		if e["corner"]: corners_before += 1
	b.insert_after(b.id_at(2), "A")
	t.check(b.entries[b.player_index()]["id"] == b.player_id, "player on same space after insert")
	t.check(b.player_index() == 7, "index moved by one")
	t.check(b.space_count() == 13, "13 spaces")
	t.check(not b.remove(b.player_id), "cannot remove player's space")
	t.check(not b.remove(b.id_at(0)), "cannot remove Start")
	t.check(not b.remove(b.id_at(5)), "cannot remove a corner")
	t.check(b.remove(b.id_at(1)), "can remove ordinary")
	var c := 0
	for e in b.entries:
		if e["corner"]: c += 1
	t.check(c == corners_before, "corners kept")
	t.check(b.entries[b.player_index()]["id"] == b.player_id, "player still on space")
	return true

func test_min_eight() -> bool:
	var b := Board.new()
	var removed := 0
	for i in 20:
		for e in b.entries:
			if b.remove(e["id"]):
				removed += 1
				break
	t.check(b.space_count() == 8, "stops at 8 (got %d)" % b.space_count())
	t.check(removed == 4, "removed exactly 4")
	return true

func test_upgrade_once() -> bool:
	var b := Board.new()
	var id := b.id_at(1)
	t.check(b.upgrade(id), "first upgrade")
	t.check(not b.upgrade(id), "no second upgrade")
	t.check(not b.can_upgrade(b.id_at(0)), "no upgrading corners")
	return true

func test_corner_data() -> bool:
	var b := Board.new()
	t.check(Board.CORNERS["start"]["pass"] == "level_up", "start pass")
	t.check(b.install_corner(b.empty_corner_ids()[0], "shrine"), "install")
	t.check(b.empty_corner_ids().size() == 2, "two empty left")
	return true
