class_name ToyData
extends ItemData
## Ein Spielzeug, das man selbst in die Hand nimmt und durchs Zimmer fuehrt. Ein neues braucht nur eine .tres mit
## diesem Skript: Art der Bewegung, wie weit es auffaellt und wie jede Tierart damit spielt (PlayStyle).

## LURE = haengt an einer Angel in der Luft, BALL = rollt und laesst sich werfen, DRAG = gleitet ueber den Boden.
enum Kind { LURE, BALL, DRAG }

@export_group("Spielen")
@export var kind := Kind.DRAG
## Halbe Dicke: Abstand zu Waenden und Moebeln, beim Ball der Radius.
@export var girth := 0.12
## Segelt wie eine Wurfscheibe: So viel weniger zieht es zu Boden (0 bis 1).
@export_range(0.0, 1.0, 0.05) var glides := 0.0
## So weit weg faellt es einem Tier auf, solange es sich bewegt (Meter im Zimmer).
@export var notice := 4.5
## Hoehe ueber dem Boden, wenn man es in der Hand hat.
@export var hover := 0.0
## Was man dem Kind sagt, wenn es das Spielzeug nimmt.
@export var hint := ""
## Wenn ein Tier es faengt, %s = Name.
@export var catch_text := ""
## Sieht in der Hand anders aus als am Boden, etwa die Angel.
@export var held_model: PackedScene
## Haengt nicht an einer Schnur, sondern sitzt fest am Stab.
@export var stiff := false
## So viele Luftblasen kommen je Sekunde heraus, wenn man es im Wasser haelt; schnell bewegt sind es mehr.
@export var blows := 0.0
## Tierart -> wie sie damit spielt. Wer fehlt, spielt nicht damit.
@export var styles: Dictionary[StringName, PlayStyle] = {}
@export_group("Muenzen")
## Fuer eine gelungene Spielrunde und fuers Fangen (RewardBook kennt die Grenzen).
@export var coins_round := 5
@export var coins_catch := 0
