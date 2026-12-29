class_name CoatColors
extends LookData
## Farben, aus denen CoatPainter ein Fell malt. Als Grundmuster gilt es fuer das ganze Tier, als Farbe eines Bereichs nur
## dort. Durchsichtig heisst: gibt es nicht.

## Fell ueberall.
@export var ground := Color.TRANSPARENT
## Merle-Flecken darauf.
@export var spots := Color.TRANSPARENT
## Punkte ueber den Augen, Backen und Beine.
@export var copper := Color.TRANSPARENT
## Blesse, Kragen, Brust und Pfoten.
@export var white := Color.TRANSPARENT
## Maehne und Schweif, solange dafuer nichts Eigenes ausgesucht ist (CoatPainter.hair_parts).
@export var hair := Color.TRANSPARENT
## Nasenspiegel; durchsichtig = wie im Modell.
@export var nose := Color.TRANSPARENT
## Welche der drei Fleckenzeichnungen; nur beim Bereich dafuer von Bedeutung.
@export var layout := 0


func is_painted() -> bool:
	return ground.a > 0.0


func darkest() -> float:
	var out := 1.0
	for color: Color in [ground, spots, copper, white, hair]:
		if color.a > 0.0:
			out = minf(out, color.get_luminance())
	return out
