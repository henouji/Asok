extends RefCounted
var t
# Start layout by index: 0 Start | 1 A 2 . 3 D 4 C 5 . | 6 corner | 7 A 8 D 9 . 10 A 11 .
# | 12 corner | 13 . 14 C 15 A 16 D 17 . | 18 corner | 19 A 20 . 21 D 22 C 23 A

func test_layout() -> bool:
	var b := Board.new()
	t.check(b.size() == 24, "24 positions")
	t.check(b.space_count() == 20, "20 ordinary entries")
	var c := b.counts()
	t.check(c["A"] == 6 and c["D"] == 4 and c["C"] == 3 and c["P"] == 7, "6/4/3 + 7 plots: %s" % str(c))
	t.check(b.entries[0]["type"] == "start", "start first")
	for i in [6, 12, 18]:
		t.check(b.entries[i]["corner"] and b.entries[i]["type"] == "empty", "corner at %d" % i)
	var s := ""
	for e in b.entries:
		s += "S" if e["type"] == "start" else ("|" if e["corner"] else ("." if e["type"] == "P" else e["type"]))
	t.check(s == "SA.DC.|AD.A.|.CAD.|A.DCA", "layout string %s" % s)
	return true

func test_wrap_and_pass_vs_land() -> bool:
	var b := Board.new()
	var f := b.forward(22, 3)
	t.check(f["landed"] == 1, "wrapped landing")
	t.check(f["passed"] == [23, 0], "passed 23 and start")
	f = b.forward(22, 2)
	t.check(f["landed"] == 0 and not (0 in f["passed"]), "land on start is not a pass")
	return true

func test_shove_stops_at_start() -> bool:
	var b := Board.new()
	t.check(b.back_target(1, 2) == 0, "stops at start")
	t.check(b.back_target(5, 2) == 3, "normal shove")
	t.check(b.back_target(0, 2) == 0, "on start stays")
	return true

func test_edit_keeps_player_and_corners() -> bool:
	var b := Board.new()
	b.player_id = b.id_at(8)
	b.insert_after(b.id_at(2), "P")
	t.check(b.player_index() == 9, "index moved by one")
	t.check(b.space_count() == 21, "21 ordinary")
	t.check(not b.remove(b.player_id), "cannot remove player's space")
	t.check(not b.remove(b.id_at(0)), "cannot remove Start")
	t.check(not b.remove(b.id_at(7)), "cannot remove a corner")
	t.check(b.remove(b.id_at(1)), "can remove ordinary")
	t.check(b.remove(b.id_at(1)), "can remove a plot")
	var c := 0
	for e in b.entries:
		if e["corner"]: c += 1
	t.check(c == 4, "corners kept")
	t.check(b.entries[b.player_index()]["id"] == b.player_id, "player still on space")
	return true

func test_min_eight_counts_plots() -> bool:
	var b := Board.new()
	var removed := 0
	for i in 40:
		for e in b.entries:
			if b.remove(e["id"]):
				removed += 1
				break
	t.check(b.space_count() == 8, "stops at 8 (got %d)" % b.space_count())
	t.check(removed == 12, "removed exactly 12")
	return true

func test_upgrade_once_and_not_plots() -> bool:
	var b := Board.new()
	var id := b.id_at(1)
	t.check(b.upgrade(id), "first upgrade")
	t.check(not b.upgrade(id), "no second upgrade")
	t.check(not b.can_upgrade(b.id_at(0)), "no upgrading corners")
	t.check(not b.can_upgrade(b.id_at(2)), "no upgrading plots")
	return true

func test_fill_plot() -> bool:
	var b := Board.new()
	t.check(b.fill(b.id_at(2), "A"), "fill plot")
	t.check(b.entries[2]["type"] == "A", "now Attack")
	t.check(not b.fill(b.id_at(2), "D"), "not a plot any more")
	t.check(not b.fill(b.id_at(1), "D"), "cannot fill a space")
	t.check(not b.fill(b.id_at(6), "D"), "cannot fill a corner")
	t.check(b.plot_ids().size() == 6, "6 plots left")
	return true

func test_primed_attack_marks() -> bool:
	var b := Board.new()
	var primed: Array = []
	for i in b.size():
		if b.primed(i): primed.append(i)
	t.check(primed == [15, 23], "primed at 15 and 23, got %s" % str(primed))
	var a_id := b.id_at(15)
	t.check(b.remove(b.id_at(14)), "remove the Charge before it")
	t.check(not b.primed(b.index_of(a_id)), "no longer primed")
	b.insert_after(b.id_at(b.index_of(a_id) - 1), "C")
	t.check(b.primed(b.index_of(a_id)), "primed again after a Charge is put before it")
	return true

func test_side_indices() -> bool:
	var b := Board.new()
	t.check(b.side_indices(3) == [1, 2, 3, 4, 5], "side 0")
	t.check(b.side_indices(23) == [19, 20, 21, 22, 23], "last side")
	t.check(b.side_indices(6).is_empty(), "corner has no side")
	return true

func test_corner_data() -> bool:
	var b := Board.new()
	t.check(Board.CORNERS["start"]["pass"] == "level_up", "start pass")
	t.check(b.install_corner(b.empty_corner_ids()[0], "shrine"), "install")
	t.check(b.empty_corner_ids().size() == 2, "two empty left")
	return true
