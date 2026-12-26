class_name AnimalData
extends Resource
## Alles, was das Spiel ueber eine Tierart wissen muss. Weitere Tiere bekommen eine eigene .tres.

@export var id: StringName
@export var title := ""
## Rufname.
@export var nickname := ""
@export var habitat: HabitatData
## Bild fuer den Wechselknopf.
@export var portrait: Texture2D
## Was das Kind mit ihm tun kann, in der Reihenfolge der Knoepfe (siehe Hud.CARE_BUTTONS).
@export var interactions: Array[StringName] = [&"feed", &"drink", &"pet", &"brush", &"play", &"sleep"]
@export var scene: PackedScene
@export_group("Knoten in der Tierszene")
@export var life_path: NodePath = ^"IdleLife"
@export var moods_path: NodePath = ^"MoodLayer"
@export var skeleton_path: NodePath
@export var fur_path: NodePath
@export_group("Koerper")
## Halber Platzbedarf beim Gehen in Metern.
@export var walk_radius := 0.42
## Von der Tiermitte bis zur Schnauze am Napf.
@export var eat_reach := 0.47
## Dasselbe am Wasser.
@export var drink_reach := 0.47
## Kugeln zum Streicheln und Buersten: Knochen -> Radius.
@export var touch_zones: Dictionary[StringName, float] = {}
## Diese Zonen gehoeren zum Kopf (dort nur sanft streicheln, kein Shampoo).
@export var head_zones: Array[StringName] = []
@export_group("Wesen")
## Daemmerungs- und nachtaktiv: tagsueber gibt es oefter Nickerchen, abends wird es munter.
@export var nocturnal := false
## So viel vom ueblichen Absinken gilt im Schlaf und in der Abwesenheit; 0 = gar nichts.
@export_range(0.0, 1.0, 0.05) var asleep_pace := 0.4
@export_range(0.0, 1.0, 0.05) var absence_pace := 1.0
## Tonhoehe der Stimme und der uebrigen Geraeusche.
@export var voice: StringName = &"voice"
@export_group("Halsband")
## Leer = traegt keins.
@export var collar_bone: StringName = &"neck"
@export var collar_offset := Transform3D.IDENTITY
@export_group("Ungepflegtes Fell")
## Wie glatt das Fell gekaemmt liegt: gepflegt und ganz zerzaust.
@export var comb_clean := 0.9
@export var comb_messy := 0.1
