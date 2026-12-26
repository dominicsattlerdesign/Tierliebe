class_name TechData
extends ItemData
## Technik mit festem Platz im Aquarium (slot aquarium_filter oder aquarium_lamp).

## So schnell truebt sich das Wasser damit; 1 = wie ganz ohne Filter.
@export_range(0.0, 1.0, 0.05) var water_pace := 1.0
## Luftblasen je Sekunde am Auslauf.
@export var bubbles := 0.0
