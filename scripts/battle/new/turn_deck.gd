class_name TurnDeck
extends RefCounted
# Placed fragments discard immediately. Cards still in hand discard at end of turn.
# FragmentDeckDraw reshuffles when the draw pile is empty.

var hand: Array[FragmentData] = []
var _draw: FragmentDeckDraw


func _init(p_draw: FragmentDeckDraw) -> void:
	_draw = p_draw


func draw_hand(count: int) -> void:
	hand = _draw.draw(count)


func draw_extra(count: int) -> void:
	hand.append_array(_draw.draw(count))


func fragment_at(index: int) -> FragmentData:
	if index < 0 or index >= hand.size():
		return null
	return hand[index]


func play(index: int) -> void:
	if index < 0 or index >= hand.size():
		return
	var fragment := hand[index]
	hand.remove_at(index)
	_draw.discard(fragment)


func rotate_at(index: int) -> void:
	if index >= 0 and index < hand.size():
		hand[index] = hand[index].rotated_cw()


func end_turn() -> void:
	_draw.discard_many(hand)
	hand.clear()


func draw_pile_size() -> int:
	return _draw.draw_pile.size()


func discard_pile_size() -> int:
	return _draw.discard_pile.size()
