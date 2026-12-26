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
| Knopf „Messen“ | misst 40 Sekunden lang, was wie viel Rechenzeit kostet, und zeigt das Ergebnis zum Abfotografieren |

Oben stehen Bildrate, Fellstufe, Grafikchip und die Auflösung, in der gerechnet wird. Die kurze Bildschirmseite wird
mit höchstens 1080 Punkten gerechnet. Das alles steckt in `scenes/model_viewer/touch_test.gd` und erscheint nur auf Mobilgeräten.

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
