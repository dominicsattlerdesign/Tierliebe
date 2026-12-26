# Tierliebe – 3D-Haustier-Simulator

**Phase 1: Tiermodelle.** Aktuell gibt es genau ein Tier, den Baby-Polarfuchs. Noch keine Spielmechanik, kein Inventar, keine UI.

![Polarfuchs aus vier Richtungen](docs/bilder/polarfuchs_ansichten.png)

## Starten

1. Ordner in **Godot 4.7** öffnen (der erste Import dauert kurz).
2. **F5** startet die Testszene.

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

- [Status des Polarfuchses](docs/POLARFUCHS_STATUS.md): was fertig ist und was fehlt
- [Architektur](docs/ARCHITEKTUR.md): Aufbau, Rig, Fell, Modell neu bauen

## Test

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/test_arctic_fox.gd
```
