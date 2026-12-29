class_name PetItemData
extends ItemData
## Ein Tier aus dem Tier-Shop. Wer es im Inventar hat, dem gehoert es fuer immer.

@export_file("*.tres") var animal_path := ""
## Davon duerfen mehrere hier wohnen.
@export var several := false


var _animal: AnimalData


## Eigenschaften des Tiers. Das Modell laedt erst AnimalData.scene.
func animal() -> AnimalData:
	if _animal == null:
		_animal = load(animal_path)
	return _animal
