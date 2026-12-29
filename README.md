# Tierliebe – 3D-Haustier-Simulator

Ein Baby-Polarfuchs lebt in deinem Wohnzimmer: füttern, tränken, streicheln, bürsten, spielen, schlafen legen, einkaufen und einrichten.
Im Tier-Shop gibt es dazu einen Hamster mit Käfig, ein Langhaar-Meerschweinchen mit
Gehege, eine Katze mit eigener Katzenecke, einen Goldfisch mit Aquarium, fünf weitere Fischarten und einen Papagei mit Voliere.
Der Papagei darf frei durchs Zimmer fliegen. Die Tiere begegnen sich von selbst und schließen Freundschaft.

![Wohnzimmer](docs/bilder/wohnzimmer.png)
![Hamsterkäfig](docs/bilder/hamsterkaefig.png)
![Katzenecke](docs/bilder/katzenecke.png)
![Aquarium](docs/bilder/aquarium_gemeinsam.png)
![Freiflug](docs/bilder/freiflug_vogelbaum.png)

## Starten

1. Ordner in **Godot 4.7** öffnen (der erste Import dauert kurz).
2. **F5** startet das Spiel im Wohnzimmer.

| Eingabe | Wirkung |
| --- | --- |
| Über das Fell streichen | Streicheln; mit Bürste oder Shampoo in der Hand pflegen |
| Boden antippen | Der Fuchs kommt dorthin |
| Napf, Ball oder Körbchen antippen | Füttern oder Wasser geben, noch einmal spielen, schlafen |
| Futter oder Spielzeug aus der Leiste ziehen | In den Napf oder auf den Boden |
| Neben dem Fuchs ziehen | Kamera drehen |
| Mausrad / zwei Finger | Zoom |
| Rechte Maustaste / zwei Finger schieben | Umsehen |
| Käfig, Aquarium, Voliere oder Tierbild antippen | Zu diesem Tier und wieder zurück |
| „Freunde“ | Zeigt, wie gut sich die Tiere kennen, und lässt sie sich besuchen; „Umbenennen“ ändert den Namen |
| Noten-Knopf | Ton an / nur Töne / Ton aus |

## Testszene für den Fuchs

`scenes/model_viewer/model_viewer.tscn` öffnen und **F6** drücken.

| Eingabe | Wirkung |
| --- | --- |
| Ziehen mit linker oder mittlerer Maustaste / ein Finger | Kamera drehen |
| Mausrad / zwei Finger | Zoom |
| C oder Doppelklick | Startansicht |
| 1 / 2 / 3 / 4 | Stehen / Sitzen / Schlafen / Laufen (auf der Stelle) |
| R | Rennen (auf der Stelle) |
| A / D / S | Nach links / nach rechts / ganz umdrehen |
| A / D halten beim Laufen oder Rennen | Kurve nach links / nach rechts |
| 5 / 6 / 7 / 8 | Gähnen / Hecheln / Kauen / Schlecken |
| 9 | Freudentanz |
| E | Fressen (drei Bissen vom Boden) |
| V | Trinken |
| X / P | Strecken / Spielen |
| F / G / T / N | Fröhlich / neugierig / traurig / neutral |
| M / B / H | Müde / beleidigt / erschrecken |
| W | Starker Wind an und aus |
| Q | Fell-Qualität: automatisch / hoch / mittel / niedrig |

Der Fenstertitel zeigt Fellstufe, Schichten und Bilder pro Sekunde.

## Dokumentation

- [Das Spiel](docs/SPIEL.md): Aufbau, Bedürfnisse, neue Gegenstände, Möbel, Verhalten und Tiere hinzufügen
- [Status des Polarfuchses](docs/POLARFUCHS_STATUS.md): was fertig ist und was fehlt
- [Status des Hamsters](docs/HAMSTER_STATUS.md)
- [Status des Goldfischs](docs/GOLDFISCH_STATUS.md)
- [Großer Ausbau in fünf Phasen](docs/AUSBAU_STATUS.md)
- [Papagei und Tierfreundschaften](docs/PAPAGEI_STATUS.md)
- [Architektur](docs/ARCHITEKTUR.md): Aufbau, Rig, Fell, Modell neu bauen

## Test

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/test_arctic_fox.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_game.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_hamster_home.gd
godot --headless --fixed-fps 30 --path . --script res://tests/test_guinea_home.gd
godot --headless --fixed-fps 30 --path . --script res://tests/test_goldfish_home.gd
```

```bash
godot --headless --path . --script res://tests/test_hamster.gd
godot --headless --path . --script res://tests/test_guinea_pig.gd
godot --headless --fixed-fps 30 --path . --script res://tests/test_cat.gd
godot --headless --fixed-fps 30 --path . --script res://tests/test_cat_home.gd
godot --headless --fixed-fps 30 --path . --script res://tests/test_goldfish.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_parrot_home.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_free_flight.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_parrot.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_friends.gd
```

```bash
godot --headless --fixed-fps 30 --path . --script res://tests/test_names_room.gd
```
