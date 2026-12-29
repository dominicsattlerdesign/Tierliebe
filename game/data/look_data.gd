class_name LookData
extends Resource
## Eine Fell- oder Augenfarbe, die man sich fuer ein Tier aussuchen kann (AnimalData.coats und eye_colors).

@export var id: StringName
@export var title := ""
## Farben des runden Knopfs: Grundfarbe, dann bis zu zwei weitere.
@export var swatch: Array[Color] = []
## Leer = wie im Modell. Als Pfad, damit nur geladen wird, was ein Tier wirklich traegt.
@export_file("*.png") var texture_path := ""
@export_group("Fell")
## Ein Teil des Fells ist sehr dunkel (siehe DyedFur).
@export var is_dark := false
## Durchsichtig = wie im Modell.
@export var lid := Color.TRANSPARENT


func texture() -> Texture2D:
	return load(texture_path) if texture_path != "" else null


static func find(among: Array[LookData], wanted: StringName) -> LookData:
	for look in among:
		if look.id == wanted:
			return look
	return among[0] if not among.is_empty() else null
