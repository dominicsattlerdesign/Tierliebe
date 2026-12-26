class_name Bond
extends Node
## Die Freundschaft zwischen Kind und Tier. Sie waechst durch Zuwendung und wird nie kleiner.

signal grew(points: float)
signal level_up(level: int)

const HIGHEST_LEVEL := 10
## Punkte bis Stufe 2; jede weitere Stufe braucht etwas mehr.
const FIRST_STEP := 40.0

var points := 0.0


## 1 bis 10.
func level() -> int:
	return mini(1 + floori((sqrt(1.0 + 8.0 * points / FIRST_STEP) - 1.0) * 0.5), HIGHEST_LEVEL)


## Fortschritt zur naechsten Stufe, 0 bis 1.
func progress() -> float:
	var now := level()
	if now >= HIGHEST_LEVEL:
		return 1.0
	return clampf((points - _needed(now)) / (_needed(now + 1) - _needed(now)), 0.0, 1.0)


func grow(amount: float) -> void:
	if amount <= 0.0 or is_nan(amount):
		return
	var before := level()
	points += amount
	grew.emit(amount)
	if level() > before:
		level_up.emit(level())


func _needed(for_level: int) -> float:
	return FIRST_STEP * for_level * (for_level - 1) * 0.5
