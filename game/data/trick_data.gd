class_name TrickData
extends Resource
## Ein Kunststueck, das ein Tier lernen kann. Welche eine Art kennt, steht in AnimalData.tricks.

@export var id: StringName
@export var title := ""
@export var icon: Texture2D
## Auftritt; leer = es setzt sich nur hin.
@export var clip: StringName
## So oft muss es gelingen, bis es sitzt.
@export var practice := 3
## So viele andere muss es vorher schon koennen.
@export var after := 0
## Wenn es klappt, %s = Name.
@export var tells := "%s macht das toll!"
