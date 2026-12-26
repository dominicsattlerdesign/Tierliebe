class_name PetItemData
extends ItemData
## Ein Tier aus dem Tier-Shop. Wer es im Inventar hat, dem gehoert es fuer immer.

## Als Pfad, damit Modelle nur geladen werden, wenn das Tier wirklich da ist.
@export_file("*.tres") var animal_path := ""


func animal() -> AnimalData:
	return load(animal_path)
