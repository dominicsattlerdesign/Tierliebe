class_name ItemData
extends Resource
## Beschreibt einen Gegenstand. Neue Gegenstaende brauchen nur eine weitere .tres in game/data/items, keinen Code.

## Neue nur hinten anfuegen: Die .tres speichern die Nummer.
enum Category { BOWL, FOOD, ACCESSORY, TOY, CARE, FURNITURE, SURFACE, BED, WHEEL, TUNNEL, BEDDING, PET, DECOR, PLANT, AQUARIUM, TECH, GRAVEL, AVIARY, PERCH, BIRD, CLIMB }

## Passt in jeden Lebensraum.
const ANYWHERE := &"any"

const CATEGORY_NAMES: Dictionary[Category, String] = {
	Category.BOWL: "Näpfe", Category.FOOD: "Futter", Category.ACCESSORY: "Accessoires",
	Category.TOY: "Spielzeug", Category.CARE: "Pflege", Category.FURNITURE: "Möbel",
	Category.SURFACE: "Wand & Boden", Category.BED: "Schlafplätze", Category.WHEEL: "Laufräder",
	Category.TUNNEL: "Tunnel", Category.BEDDING: "Einstreu", Category.PET: "Tiere",
	Category.DECOR: "Dekoration", Category.PLANT: "Pflanzen", Category.AQUARIUM: "Aquarien",
	Category.TECH: "Technik", Category.GRAVEL: "Boden",
	Category.AVIARY: "Volieren", Category.PERCH: "Sitzplätze",
	Category.BIRD: "Vogelplätze", Category.CLIMB: "Kletteräste",
}

## Eindeutig und fuer immer gleich: So steht der Gegenstand im Spielstand.
@export var id: StringName
@export var title := ""
@export_multiline var description := ""
@export var category := Category.FOOD
## Lebensraum, fuer den es gedacht ist (HabitatData.id), oder ANYWHERE.
@export var habitat: StringName = &"living_room"
## Mit ANYWHERE: ausser hier, etwa die Fellbuerste nicht im Aquarium.
@export var not_in: Array[StringName] = []
## Steht im Wohnzimmer, ist aber fuer das Tier dieses Lebensraums: Es liegt auch in dessen Abteilung und setzt es voraus.
@export var made_for: StringName = &""
## Preis in Spielmuenzen. Unverkaeufliches gehoert zur Ausstattung am Anfang.
@export var price := 0
@export var for_sale := true
@export var model: PackedScene
@export var icon: Texture2D
## Wirkung je Anwendung: Beduerfnis -> Punkte. Bei Pflege je Meter Streichen, bei Spielzeug je Spielrunde.
@export var effects: Dictionary[StringName, float] = {}
## So viele Portionen bringt ein Kauf; 0 = haelt ewig und wird nur einmal gekauft.
@export var portions := 0
## Futter: So sieht es im Napf aus.
@export var fill_model: PackedScene
## Platz, an dem es getragen oder aufgestellt wird: food_bowl, water_bowl, collar, wallpaper, floor; leer = keiner.
@export var slot: StringName = &""
## Spielzeug: rollt weg, wenn man es wirft.
@export var rolls := false
## Napf fuellt sich von selbst nach (Trinkbrunnen).
@export var never_empty := false


func is_consumable() -> bool:
	return portions > 0


func fits_habitat(which: StringName) -> bool:
	return habitat == which or habitat == ANYWHERE and not which in not_in
