extends Control
## Shown after a defeat: what ended the run, the ring the player built, and the run's numbers.
var main
var run: RunState

const RING := Rect2(60, 180, 720, 420)
const STATS := Rect2(820, 180, 400, 420)
const TILE_Y := 0.55   # how flat the ring lies

func _ready() -> void:
	Sfx.play("defeat")
	UI.button(self, "New run", Rect2(410, 630, 220, 66), func(): main.start_run(""))
	ToyTheme.plain(UI.button(self, "Main menu", Rect2(650, 630, 220, 66), func(): main.show_start()))

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.sky(self, Daylight.DUSK)
	UI.text_c(self, "DEFEAT", Vector2(640, 70), 80, UI.COL_A, 6, UI.EDGE)
	UI.text_c(self, _cause(), Vector2(640, 142), 26, Color("#fffdf6"), 4, UI.EDGE)
	UI.panel(self, RING)
	UI.text(self, "Your ring", RING.position + Vector2(22, 14), 22, UI.DIM)
	_draw_ring()
	UI.panel(self, STATS)
	var rows := [["Fights won", str(run.fights_won)], ["Level reached", str(run.level)],
		["Spaces on the ring", str(_built())], ["Turns taken", str(run.turns)], ["Seed", str(run.seed_value)]]
	var c := run.combat
	if c != null:
		rows.push_front(["%s's HP left" % run.death_enemy, "%d / %d" % [maxi(c.enemy_hp, 0), c.enemy_max]])
	for i in rows.size():
		var y := STATS.position.y + 30 + i * 62
		UI.text(self, rows[i][0], Vector2(STATS.position.x + 26, y), 23, UI.TEXT)
		var v: String = rows[i][1]
		UI.text(self, v, Vector2(STATS.end.x - 26 - UI.text_w(v, 26, UI.bold()), y - 2), 26, UI.GOLD_INK)

## "You landed on the Brute's Big Spikes."
func _cause() -> String:
	var foe := ("Elite " if run.combat != null and run.combat.is_elite else "") + run.death_enemy
	if run.death_by == "":
		return "The %s beat you." % foe
	return ("You landed on the %s's %s." if run.death_landed else "The %s's %s got you in passing.") % [foe, run.death_by]

## Ordinary spaces that aren't plots.
func _built() -> int:
	return run.board.space_count() - run.board.plot_ids().size()

## The ring seen from the same side as in a fight, one tile per space with its picture on top.
func _draw_ring() -> void:
	var b := run.board
	var lay := BoardLayout.make(b)
	var at := {}
	var box := Rect2()
	for i in b.size():
		var p: Vector3 = lay["cells"][i]["pos"]
		at[i] = -Vector2(p.x - p.z, (p.x + p.z) * TILE_Y)   # Start at the bottom
		box = Rect2(at[i], Vector2.ZERO) if i == 0 else box.expand(at[i])
	var room := RING.grow_individual(-56, -78, -56, -44)
	var k := minf(room.size.x / box.size.x, room.size.y / box.size.y)
	var order := range(b.size())
	order.sort_custom(func(x, y): return at[x].y < at[y].y)   # the far side first
	for i in order:
		_draw_tile(b, i, room.get_center() + (at[i] - box.get_center()) * k, k)

func _draw_tile(b: Board, i: int, p: Vector2, k: float) -> void:
	var e: Dictionary = b.entries[i]
	var half := 0.5 * k * (1.25 if e["corner"] else 1.0)
	var col := Color("#c8c0ae")
	if not e["corner"]:
		col = Color("#a79f8e") if e["type"] == "P" else BoardLayout.space_colour(e["type"])
	for q in [[3.0, UI.EDGE], [0.0, col]]:
		var r: float = half * 0.98 + q[0]
		Pnt.poly(self, PackedVector2Array([p + Vector2(0, -2 * r * TILE_Y), p + Vector2(2 * r, 0) * 0.98,
			p + Vector2(0, 2 * r * TILE_Y), p + Vector2(-2 * r, 0) * 0.98]), q[1])
	var model := "tower_" + str(e["type"]) if e["corner"] else BoardLayout.icon_of(b, i)
	var px := Vector2.ONE * k * (1.9 if e["corner"] else 1.35)
	if e["corner"] and e["type"] == "start":
		Glyph.draw(self, "start", p - Vector2(0, k * 0.4), int(k * 1.1))
	elif model != "" and Vox.has(model):
		Pnt.icon(self, UI.model_image(model, 96), Rect2(p - Vector2(px.x / 2.0, px.y * 0.72), px))
