# Test auf dem Android-Handy

Die Test-App zeigt nur die Testszene mit dem Polarfuchs. Sie braucht keine Berechtigungen und kein Internet.
Voraussetzung: ein 64-Bit-Handy (arm64) mit Android 7 oder neuer.

## Bedienung

| Geste | Wirkung |
|---|---|
| Ein Finger ziehen | Kamera drehen |
| Zwei Finger | Zoom |
| Kurz antippen | nächste Bewegung (unten steht, welche) |
| Text oben antippen | Fellstufe: automatisch, hoch, mittel, niedrig |
| Knopf „Messen“ | misst 60 Sekunden lang, was wie viel Rechenzeit kostet, und zeigt das Ergebnis zum Abfotografieren |

Oben stehen Bildrate, Fellstufe, Grafikchip und die Auflösung, in der gerechnet wird. Die kurze Bildschirmseite wird
mit höchstens 1080 Punkten gerechnet. Das alles steckt in `scenes/model_viewer/touch_test.gd` und erscheint nur auf Mobilgeräten.

## Messungen

Pixel 6a (Mali-G78), 1080 x 2400, Grafikzeit je Bild in Millisekunden, Prototyp 15b:

| Fall | ms |
|---|---|
| hoch, 42 Schichten | 24,2 |
| mittel, 26 Schichten | 22,1 |
| niedrig, 16 Schichten | 18,3 |
| ohne Fell | 12,3 |
| mittel, halbe Auflösung je Seite | 19,0 |
| mittel, ohne Kantenglättung | 22,2 |
| mittel, nur ein Licht | 18,3 |
| mittel, ohne Schatten | 20,0 |

„Hoch“ lief als Erstes auf kühlem Gerät und wirkt darum zu günstig; seit 15c gibt es einen Vorlauf.

Prototyp 15c, gleiches Gerät: mittel 17,0 (gesamt 18,8 ms, etwa 53 Bilder/s), niedrig 14,9 (volle 60 Bilder/s), hoch 25,0,
ohne Fuchs 11,7. Einzeln gebracht haben das einfachere Fell-Licht etwa 2,6 und die LODs etwa 2,8 ms; ohne Schatten wären es 2,4 weniger.
Bei geringer Last senkt das Handy den Takt, kleine Werte sind darum eher zu hoch.

Prototyp 15d (Hintergrund ohne Lichtberechnung, Schattenkarte 1024 statt 2048): mittel 17,4, also kein Gewinn, dafür gezackter
Schattenrand. Die kleine Schattenkarte ist darum wieder weg. Weitere Werte: niedrig 13,6, 22 Schichten 16,4, ohne Boden 15,8,
nur ein Licht 16,2, ohne Schatten 14,5, ohne Fuchs 10,2.

Seit 15e auf dem Handy: 22 statt 26 Schichten, fester weicher Schattenrand statt Halbschatten, Boden mit Licht je Eckpunkt, nur der
Körper wirft Schatten. Fellschichten von außen nach innen zu zeichnen wäre schneller, erzeugt aber ein Punktmuster am Kragen.

## App bauen

Nötig sind die Godot-Exportvorlagen, ein JDK und aus dem Android-SDK `build-tools` und `platform-tools`
(Pfade in den Godot-Editor-Einstellungen). Den Schlüssel zum Signieren liest Godot aus Umgebungsvariablen, er gehört nicht ins Repo:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=... GODOT_ANDROID_KEYSTORE_RELEASE_USER=... GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
```

```bash
godot --headless --path . --import
godot --headless --path . --script res://tools/pack_scenes.gd   # Modelle kleiner packen, Inhalt bleibt gleich
godot --headless --path . --export-release "Android Test"
```

Zwei Fassungen stehen in `export_presets.cfg`:

| Vorlage | Für | Unterschied |
|---|---|---|
| „Android Test“ | zum Ausprobieren | immer genug Geld (Merkmal `testgeld`), zeigt die Bildrate |
| „Android Familie“ | zum richtigen Spielen | 1000 Münzen Startkapital, eigener Paketname: eigener Spielstand, steht neben der Test-App |

Für ein Update beider Fassungen muss `version/code` steigen und der Schlüssel derselbe bleiben, sonst ginge der Spielstand verloren.

Das Ergebnis liegt in `export/` (nicht im Repo). Eine App mit anderem Schlüssel lässt sich nicht über die alte installieren:
dann die alte zuerst deinstallieren.
