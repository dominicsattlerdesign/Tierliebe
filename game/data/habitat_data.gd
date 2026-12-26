class_name HabitatData
extends Resource
## Ein Lebensraumtyp: was man dafuer kaufen kann, womit er anfaengt und wie die Kamera ihn zeigt.
## Das Wohnzimmer ist selbst einer; alle anderen stehen als eigenes Moebel darin und bringen eine PetHome-Szene mit.

@export var id: StringName
## So heisst die Abteilung im Shop.
@export var title := ""
## Reiter der Abteilung.
@export var categories: Array[ItemData.Category] = []
## Davon laesst sich das hier aufstellen.
@export var placeable: Array[ItemData.Category] = [ItemData.Category.FURNITURE]
@export_group("Eigenes Gehege")
## Szene mit Enclosure; leer = das Wohnzimmer selbst.
@export_file("*.tscn") var scene_path := ""
## Das Moebel im Wohnzimmer, in dem das Tier lebt.
@export var piece: StringName = &""
## Wohin es nach dem Kauf moeglichst kommt (x, z).
@export var piece_near := Vector2.ZERO
## Grundausstattung: Gegenstand -> Anzahl.
@export var start_items: Dictionary[StringName, int] = {}
@export var start_equipped: Array[StringName] = []
## Einrichtung am Anfang: [id, x, z, Drehung in Grad], in den Metern des Geheges.
@export var start_layout: Array[Array] = []
@export var view: CameraView
