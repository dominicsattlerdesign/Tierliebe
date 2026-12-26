class_name GravelData
extends BeddingData
## Bodengrund fuers Aquarium. Statt eines fertigen Bodens nur Farben: GravelBed legt damit jede Beckengroesse aus.

## Vier Toene, die sich mischen.
@export var colors: Array[Color] = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
## Feiner Sand mit sanften Wellen statt Steinchen.
@export var sand := false
