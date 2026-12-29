class_name AnimalData
extends Resource
## Alles, was das Spiel ueber eine Tierart wissen muss. Weitere Tiere bekommen eine eigene .tres.

@export var id: StringName
@export var title := ""
## Vorschlag fuer den Namen; wie ein Tier wirklich heisst, steht im PetBook.
@export var nickname := ""
## Weitere Vorschlaege.
@export var name_ideas: Array[String] = []
@export var habitat: HabitatData
## Bild fuer den Wechselknopf.
@export var portrait: Texture2D
## Was das Kind mit ihm tun kann, in der Reihenfolge der Knoepfe (siehe Hud.CARE_BUTTONS).
## Eigene Bilder fuer einzelne Knoepfe.
@export var button_icons: Dictionary[StringName, Texture2D] = {}
@export var interactions: Array[StringName] = [&"feed", &"drink", &"pet", &"brush", &"play", &"sleep"]
## Als Pfad: Shop und Regeln fragen staendig nach den Tieren, das grosse Modell braucht es erst beim Einzug.
@export_file("*.tscn") var scene_path := ""
var scene: PackedScene:
	get: return load(scene_path)
@export_group("Knoten in der Tierszene")
@export var life_path: NodePath = ^"IdleLife"
@export var moods_path: NodePath = ^"MoodLayer"
@export var skeleton_path: NodePath
## Leer = hat kein Fell.
@export var fur_path: NodePath
## Leer = das Aussehen steht fest; sonst der Knoten, der es anlegt (PetLook).
@export var coat_path: NodePath
@export_group("Aussehen zum Aussuchen")
## Was man sich aussuchen kann, in der Reihenfolge des Fensters (LookEditor); leer = nichts.
@export var looks: Array[LookPart] = []
## So viel Platz nimmt es auf der Buehne des Fensters ein; leer = wie das Modell in Ruhe.
@export var stage_box := AABB()
@export_group("Koerper")
## Schwimmt frei im Wasser (PetSwimmer) statt zu laufen; der Ursprung des Modells ist dann die Koerpermitte.
@export var swims := false
## Kann fliegen (PetFlyer); auf dem Boden laeuft es kurze Strecken.
@export var flies := false
## Mehr als so viele dieser Art gibt es nicht (nur bei PetItemData.several); 0 = beliebig viele.
@export var at_most := 0
## Darf in den Garten (Outing).
@export var goes_out := false
## Springt und klettert auf Moebel (PetClimber).
@export var climbs := false
## Schlaengelt: Der ganze Koerper folgt dem Weg des Kopfes, auch ueber Aeste (PetSlither).
@export var slithers := false
## Nur Schwimmer: so weit reicht der Koerper samt Flossen von der Mitte aus (links/rechts, unten/oben, Schwanz/Nase).
@export var body_box := AABB(Vector3(-0.42, -0.5, -0.95), Vector3(0.84, 1.05, 1.52))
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
@export var voice_pitch := 1.0
## Eigene Verhalten dieser Art: eine Szene, deren Kinder PetActivity sind. Sie kommen zu denen des Lebensraums dazu.
@export var habits: PackedScene
## Kunststuecke, die es lernen kann, vom leichtesten zum schwersten; braucht das Verhalten Tricks (PracticeTricks).
@export var tricks: Array[TrickData] = []
@export_group("Im Aquarium")
## Zieht ins Becken dieser Tierart mit ein; leer = bringt ein eigenes Zuhause mit.
@export var joins: StringName = &""
## So viel Platz braucht es (siehe TankData.room_for).
@export var tank_space := 3
## Vertraegt sich mit niemandem im selben Becken.
@export var lives_alone := false
## Schwarmfisch: Erst ab so vielen fuehlt er sich richtig wohl; 0 = kein Schwarm.
@export var school_from := 0
## Tiefste und hoechste Koerpermitte: Abstand zum Bodengrund und zur Oberflaeche (Meter).
@export var from_ground := 0.5
@export var from_surface := 0.55
## Wo er sich am liebsten aufhaelt: 0 = unten, 1 = oben.
@export var layer := Vector2(0.0, 1.0)
## Sucht sein Futter nur am Boden.
@export var eats_from_ground := false
@export_group("Halsband")
## Leer = traegt keins.
@export var collar_bone: StringName = &"neck"
@export var collar_offset := Transform3D.IDENTITY
@export_group("Ungepflegtes Fell")
## Wie glatt das Fell gekaemmt liegt: gepflegt und ganz zerzaust.
@export var comb_clean := 0.9
@export var comb_messy := 0.1


func has_choice() -> bool:
	return not looks.is_empty()


## Was das Tier traegt: Bereich -> LookData. Unbekanntes und Fehlendes wird zur ersten Wahl.
func looks_of(look: Dictionary[StringName, StringName]) -> Dictionary[StringName, LookData]:
	var out: Dictionary[StringName, LookData] = {}
	for part in looks:
		out[part.id] = part.choice(look.get(part.id, &""))
	return out


## Das Bild zu einem bestimmten Tier in seinen Farben: fertig gezeichnet (tools/render_icons.gd) oder fotografiert.
func portrait_of(pet: PetBook.Entry) -> Texture2D:
	if not has_choice():
		return portrait
	var worn := looks_of(pet.look)
	var drawn := "res://game/icons/%s.png" % picture_name(worn)
	return load(drawn) if ResourceLoader.exists(drawn) else LookPortrait.of(self, worn)


func picture_name(worn: Dictionary[StringName, LookData]) -> String:
	return "looks/%s_%s" % [id, "_".join(looks.map(func(part: LookPart) -> String: return String(worn[part.id].id)))]
