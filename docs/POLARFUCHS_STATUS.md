# Baby-Polarfuchs: Status

Stand: Prototyp 1

![Gesicht](bilder/polarfuchs_gesicht.png)

## Umgesetzt

**Design**
- [x] Babyproportionen: Kopf rund halb so hoch wie das ganze Tier, kompakter Körper, kurze Beine
- [x] Große, glänzende Augen mit Iris, Lidrand und festen Glanzpunkten
- [x] Schwarze Nase, freundlicher Mund, leichte Wangenröte
- [x] Flauschige Ohren mit rosa Innenseite, Backenfell, Schopf
- [x] Großer, buschiger Schwanz
- [x] Kleine Pfoten mit angedeuteten Zehen
- [x] Weißes bis cremefarbenes Fell, gekämmt und je nach Körperstelle unterschiedlich lang

**Technik**
- [x] Geschlossenes, symmetrisches Mesh aus Quads (rund 10.000), zusammen etwa 26.000 Dreiecke ohne Fellschichten
- [x] Skelett mit 36 Knochen und Gewichten, Blinzeln über Lidknochen, 3 Mimik-Formen
- [x] PBR-Materialien: Körper (Albedo, Normal, ORM je 2048²), Auge (1024²), Nase, Lid, Lidkante, Glanzpunkt
- [x] GLB-Export; das GLB funktioniert auch ohne den Fell-Shader

**Testszene**
- [x] Fuchs mittig, Orbit-Kamera mit Zoom (Maus und Touch), Dreipunktlicht, neutraler Hintergrund, Boden

## Bekannte Schwächen

- Die Lider haben kein Fell und wirken geschlossen glatt.
- Der Mund lässt sich nicht öffnen: Es gibt keine Mundhöhle, Zunge oder Zähne. `jaw` bewegt nur das Kinn.
- Der dunkle Lidrand ist aus der Nähe leicht ausgefranst.
- Die Pfotenballen sind nur Farbe, nicht modelliert.
- Die UVs sind automatisch zerlegt (viele kleine Inseln) und zum Bemalen von Hand unpraktisch.
- Topologie automatisch erzeugt: keine gezielten Kantenringe um Augen, Maul und Gelenke. Starke Beugung kann Falten zeigen.
- Im Compatibility-Renderer läuft alles, das Bild ist dort aber zu hell.

## Fehlt noch

- [ ] Animationen (Idle, Blinzeln, Laufen, Schwanzwedeln, Sitzen, Schlafen)
- [ ] Mundhöhle, Zunge und mehr Mimik
- [ ] IK und Steuerknochen zum Animieren in Blender
- [ ] Bewegung im Fell (Wind, Nachschwingen)
- [ ] Fell-Qualitätsstufen je Gerät und Entfernung
- [ ] Handgemachte Retopologie und UVs für die Endfassung

## Geprüft

- Automatischer Test: Knochen, Mimik, Texturen, Fell-Daten, Drehen, Zoomgrenzen, Reset
- Sichtprüfung in Godot 4.7.1: vorn, schräg, Seite, hinten, geschlossene Augen, Beine/Ohren/Schwanz in Bewegung

**Nicht geprüft:** Bildrate und Aussehen auf echter Grafikkarte oder auf einem Smartphone (gerendert wurde nur per Software),
Touch-Bedienung auf einem Gerät sowie der Bau mit einer installierten Blender-Version statt `bpy`.
