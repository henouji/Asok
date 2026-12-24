class_name WinPick
extends RefCounted
## The pick after every won normal fight: three spaces, take one or skip. Cards are strings: the
## space type, with a "+" when it comes upgraded ("A", "D+", "K"). Kinds: "A" "D" "C", and "B" for
## any buff space.

const KINDS := ["A", "D", "C", "B"]

static func kind_name(kind: String) -> String:
	return {"A": "Attack", "D": "Defend", "C": "Charge", "B": "Buff"}.get(kind, "")

static func kind_of(card: String) -> String:
	var t := type_of(card)
	return "B" if t in Board.BUFF_TYPES else t

static func type_of(card: String) -> String:
	return card.left(1)

static func is_up(card: String) -> bool:
	return card.ends_with("+")

static func label(card: String) -> String:
	var nm: String = {"A": "Attack", "D": "Defend", "C": "Charge", "R": "Archer", "X": "Amplifier",
		"K": "Cannon", "H": "Field Kitchen", "L": "Ballista"}[type_of(card)]
	return nm + ("+" if is_up(card) else "")

## A random kind, by the weights in Balance.FIGHT_KIND_PCT.
static func roll_kind(rng: RandomNumberGenerator) -> String:
	var n := rng.randi_range(1, 100)
	for k in KINDS:
		n -= Balance.FIGHT_KIND_PCT[k]
		if n <= 0:
			return k
	return KINDS[-1]

## Three cards of three different kinds; the first is of `kind` (the one shown on the map).
static func offer(kind: String, rng: RandomNumberGenerator) -> Array:
	if not kind in KINDS:
		kind = roll_kind(rng)
	var others: Array = KINDS.duplicate()
	others.erase(kind)
	while others.size() > Balance.WIN_CARDS - 1:
		others.remove_at(rng.randi_range(0, others.size() - 1))
	var out: Array = []
	for k in [kind] + others:
		out.append(_card(k, rng))
	return out

static func _card(kind: String, rng: RandomNumberGenerator) -> String:
	if kind == "B":
		return Board.BUFF_TYPES[rng.randi_range(0, Board.BUFF_TYPES.size() - 1)]
	return kind + ("+" if rng.randi_range(1, 100) <= Balance.WIN_UPGRADED_PCT else "")

## True when only the plots that must stay empty are left, so a new space replaces an old one.
static func replaces(board: Board) -> bool:
	return not board.can_lose_plot()

## Ids the new space may go on: any plot, or any ordinary space once it has to replace one.
static func targets(board: Board) -> Array:
	if not replaces(board):
		return board.plot_ids()
	var out: Array = []
	for e in board.entries:
		if not e["corner"] and e["type"] != "P":
			out.append(e["id"])
	return out

static func apply(card: String, board: Board, target_id: int) -> bool:
	return target_id in targets(board) and board.set_space(target_id, type_of(card), is_up(card))
