class_name GardenLayout
## Von blender_src/props/propkit/garden.py geschrieben, nicht von Hand aendern. Alles von der Gartenmitte aus (x, z).

const SIZE := Vector2(24.00, 18.00)
const HILL := Vector2(7.40, -5.30)
const HILL_RADIUS := 3.30
const HILL_HEIGHT := 0.62

## Feste Hindernisse: [Mitte, Groesse, Hoehe].
const BLOCKS := [
	[Vector2(-6.20, 8.10), Vector2(6.60, 1.10), 0.60],
	[Vector2(8.60, 8.10), Vector2(4.40, 1.10), 0.60],
	[Vector2(-11.10, -0.60), Vector2(1.10, 2.80), 0.60],
	[Vector2(-11.00, -7.90), Vector2(1.78, 1.78), 1.47],
	[Vector2(-9.40, -8.30), Vector2(1.36, 1.36), 1.12],
	[Vector2(-3.20, -8.30), Vector2(1.44, 1.44), 1.19],
	[Vector2(-1.90, -8.50), Vector2(1.19, 1.19), 0.98],
	[Vector2(3.40, -8.40), Vector2(1.36, 1.36), 1.12],
	[Vector2(11.10, -7.90), Vector2(1.70, 1.70), 1.40],
	[Vector2(11.20, -1.20), Vector2(1.27, 1.27), 1.05],
	[Vector2(-11.20, 5.20), Vector2(1.44, 1.44), 1.19],
	[Vector2(11.20, 5.60), Vector2(1.36, 1.36), 1.12],
	[Vector2(-4.90, -5.70), Vector2(0.92, 0.80), 0.42],
	[Vector2(-5.20, -3.30), Vector2(0.66, 0.57), 0.30],
	[Vector2(4.30, -7.60), Vector2(0.88, 0.76), 0.40],
	[Vector2(10.60, -4.30), Vector2(0.99, 0.85), 0.45],
	[Vector2(-8.80, 2.20), Vector2(0.60, 0.60), 3.00],
	[Vector2(9.60, 3.00), Vector2(0.51, 0.51), 3.00],
	[Vector2(7.40, -6.20), Vector2(0.48, 0.48), 3.00],
	[Vector2(-7.60, -4.40), Vector2(4.30, 1.88), 0.16],
	[Vector2(-7.60, -4.40), Vector2(2.73, 3.15), 0.16],
]
## Blumen zum Schnuppern: [wo man steht, wo die Blume ist].
const FLOWERS := [
	[Vector2(-8.40, 7.10), Vector2(-8.40, 7.90)],
	[Vector2(-6.20, 7.10), Vector2(-6.20, 7.90)],
	[Vector2(-4.00, 7.10), Vector2(-4.00, 7.90)],
	[Vector2(7.60, 7.10), Vector2(7.60, 7.90)],
	[Vector2(9.30, 7.10), Vector2(9.30, 7.90)],
	[Vector2(-10.10, -0.20), Vector2(-10.90, -0.20)],
]
## Hier laesst sich aus dem Teich trinken: Uferkante und Richtung aufs Wasser.
const SHORE := [
	[Vector2(-5.52, -4.79), Vector2(-0.97, 0.25)],
	[Vector2(-5.52, -4.01), Vector2(-0.97, -0.25)],
	[Vector2(-6.03, -3.34), Vector2(-0.73, -0.68)],
]
## Schattige Plaetze unter den Baeumen und sonnige auf der Wiese.
const SHADE := [Vector2(-7.50, 3.20), Vector2(-9.90, 3.40), Vector2(8.50, 4.10)]
## Die Ponyweide, das Tor dorthin und der Rundweg, auf dem man das Pony durch den Garten fuehrt.
const PADDOCK := Rect2(-12.00, -17.74, 24.00, 8.50)
## Stuecke des Zauns (von x bis x), an denen kein Busch zwischen Kamera und Tieren steht; geschaut wird von der Mitte her.
const FENCE_VIEWS: Array[Vector2] = [Vector2(-8.0, -6.0), Vector2(6.5, 9.0)]
const GATE := Vector2(0.70, -9.12)
const GATE_WIDTH := 1.70
const LEAD: PackedVector2Array = [Vector2(0.70, -8.00), Vector2(0.50, -6.70), Vector2(-0.60, -5.60), Vector2(-2.20, -4.60), Vector2(-3.40, -3.20), Vector2(-3.90, -1.50), Vector2(-4.40, 0.30), Vector2(-5.00, 2.00), Vector2(-5.00, 3.70), Vector2(-3.70, 5.00), Vector2(-1.80, 5.50), Vector2(0.30, 5.30), Vector2(2.20, 5.20), Vector2(4.40, 5.00), Vector2(6.20, 4.30), Vector2(7.30, 2.90), Vector2(7.30, 1.20), Vector2(6.30, -0.20), Vector2(4.90, -1.50), Vector2(3.70, -3.00), Vector2(2.80, -4.70), Vector2(1.70, -6.20), Vector2(0.90, -7.20), Vector2(0.70, -8.00)]
const SUN := [Vector2(-1.80, -2.60), Vector2(1.60, -1.20), Vector2(0.20, 0.60), Vector2(4.60, -1.00), Vector2(-4.20, 4.60), Vector2(7.00, -3.40)]
