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
## Lebt im Garten: Die Szene ist dann ein GardenHome, start_layout steht auf der Wiese (von der Gartenmitte aus), und das
## Moebel im Wohnzimmer entfaellt.
@export var lives_outside := false
## Das Moebel im Wohnzimmer, in dem das Tier lebt.
@export var piece: StringName = &""
## Gibt es das Moebel in mehreren Ausfuehrungen (Aquariengroessen), zaehlt jedes mit dieser Aufgabe.
@export var piece_role: StringName = &""
## Jedes Tier dieser Art hat sein eigenes Moebel (Furnishing.Placed.owner), statt es zu teilen.
@export var each_own := false
## So viele Tiere derselben Art teilen sich ein solches Zuhause.
@export var places := 1
## Das bringt jedes weitere Tier mit, etwa ein eigenes Haeuschen; ist kein Platz dafuer, liegt es bei Meine Sachen.
@export var mate_brings: StringName = &""
## Wohin es nach dem Kauf moeglichst kommt (x, z).
@export var piece_near := Vector2.ZERO
## Drehung dabei, in Grad.
@export var piece_turn := 0.0
## Grundausstattung: Gegenstand -> Anzahl.
@export var start_items: Dictionary[StringName, int] = {}
@export var start_equipped: Array[StringName] = []
## Einrichtung am Anfang: [id, x, z, Drehung in Grad], in den Metern des Geheges.
@export var start_layout: Array[Array] = []
@export var view: CameraView
@export_group("Worte")
## Eigene Saetze fuer diesen Lebensraum; was fehlt, steht in WORDS.
@export var words: Dictionary[StringName, String] = {}

const WORDS: Dictionary[StringName, String] = {
	&"feed": "Tippe auf den Napf oder zieh das Futter hinein.",
	&"missed": "Zieh das Futter zum Napf.",
	&"still_food": "Im Napf ist noch etwas.",
	&"care": "Streich damit übers Fell.",
	&"stroke": "Streichle %s mit dem Finger übers Fell.",
	&"bedding_fresh": "Die Einstreu ist noch ganz frisch.",
	&"bedding_new": "Alles frisch und kuschelig!",
	&"clean": "%s ist blitzsauber!",
	&"in_use": "Im Käfig",
	&"standing": "Steht im Käfig",
	&"full": "Mehr als zwei passen nicht in den Käfig.",
	&"no_space": "Im Zimmer ist kein Platz für den Käfig. Räum erst etwas weg.",
}


func word(key: StringName) -> String:
	return words.get(key, WORDS[key])


## Das Moebel im Wohnzimmer, in dem dieses Zuhause steckt. owner = ID des Tiers, falls jedes sein eigenes hat.
func find_piece(room: Furnishing, owner: StringName = &"") -> Furnishing.Placed:
	if each_own:
		for one in room.placed:
			if one.data.id == piece and one.owner == owner:
				return one
		return null
	return room.find_role(piece_role) if piece_role != &"" else room.find(piece)
