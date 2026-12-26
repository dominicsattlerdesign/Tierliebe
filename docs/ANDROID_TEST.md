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
| Knopf „Messen“ | misst 50 Sekunden lang, was wie viel Rechenzeit kostet, und zeigt das Ergebnis zum Abfotografieren |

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

## App bauen

Nötig sind die Godot-Exportvorlagen, ein JDK und aus dem Android-SDK `build-tools` und `platform-tools`
(Pfade in den Godot-Editor-Einstellungen). Den Schlüssel zum Signieren liest Godot aus Umgebungsvariablen, er gehört nicht ins Repo:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=... GODOT_ANDROID_KEYSTORE_RELEASE_USER=... GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
```

```bash
godot --headless --path . --export-release "Android Test"
```

Das Ergebnis liegt in `export/` (nicht im Repo). Eine App mit anderem Schlüssel lässt sich nicht über die alte installieren:
dann die alte zuerst deinstallieren.
