extends RefCounted
var t

## Every {name} written in the screens and rules is a glyph that exists (a typo would show as text).
func test_names_exist() -> bool:
	var re := RegEx.create_from_string("\\{([a-z_]+)\\}")
	var seen := 0
	for f in ["res://scenes/fight_screen.gd", "res://scenes/map_screen.gd", "res://core/combat.gd",
			"res://core/enemies.gd", "res://core/event_cards.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			seen += 1
			t.check(Glyph.ART.has(m.get_string(1)), "%s in %s" % [m.get_string(), f])
	t.check(seen > 50, "found the glyph names (%d)" % seen)
	for k in Balance.HAZARDS:   # these are used by name, "{%s}"
		t.check(Glyph.ART.has(k), "a glyph for the hazard " + k)
	return true

func test_every_glyph_draws() -> bool:
	for g in Glyph.ART:
		var im := Glyph.image(g, 20)
		t.check(im.get_width() == 40 and im.get_used_rect().size.x > 15, "%s has a picture" % g)
	return true

func test_splitting() -> bool:
	t.check(Glyph.parts("{land}10 {pass}4") == [["land", true], ["10 ", false], ["pass", true], ["4", false]], "glyphs and numbers")
	t.check(Glyph.parts("plain") == [["plain", false]], "plain text")
	t.check(Glyph.parts("a {what}") == [["a {what}", false]], "an unknown name stays text")
	return true

func test_every_card_has_glyphs() -> bool:
	for c in EventCards.DECK:
		t.check(EventCards.glyphs(c) != "", c)
	return true

## The bubble over the monster shows one thing about a trap; the rest is in the words.
func test_the_threat_is_one_thing() -> bool:
	for k in Balance.HAZARDS:
		var h := Enemies.new_hazard(k)
		var s := Enemies.hazard_threat(h)
		t.check(Glyph.parts(s).filter(func(p): return p[1]).size() == 1, "%s: one glyph in %s" % [k, s])
	t.check(Enemies.hazard_threat(Enemies.new_hazard("spikes")) == "-%d{heart}" % Balance.HAZARDS["spikes"]["land"], "spikes: what landing costs")
	t.check(Enemies.hazard_threat(Enemies.new_hazard("crack")) == "-%d{heart}" % Balance.HAZARDS["crack"]["slide"], "cracked ice: what sliding costs")
	t.check(Enemies.hazard_threat(Enemies.new_hazard("wall")) == "{stop}", "a wall stops you")
	return true

func test_hazards_say_everything() -> bool:
	var h := Enemies.new_hazard("spikes")
	t.check(Enemies.hazard_glyphs(h) == "{pass}%d {land}%d" % [h["pass"], h["land"]], "spikes numbers")
	t.check(Enemies.hazard_glyphs(Enemies.new_hazard("wall")) == "{stop}", "a wall stops you")
	t.check("{nokeg}" in Enemies.hazard_glyphs(Enemies.new_hazard("rot")), "rot takes the Charge")
	t.check("{nonudge}" in Enemies.hazard_glyphs(Enemies.new_hazard("ooze")), "ooze stops nudges")
	return true
