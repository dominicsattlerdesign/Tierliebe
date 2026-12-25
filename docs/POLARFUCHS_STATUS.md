# Baby-Polarfuchs: Status

Stand: Prototyp 3 (Augen überarbeitet)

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
- [x] Geschlossenes, symmetrisches Mesh aus Quads (rund 9.000), zusammen etwa 25.000 Dreiecke ohne Fellschichten
- [x] Skelett mit 36 Knochen und Gewichten, Blinzeln über Lidknochen, 3 Mimik-Formen
- [x] PBR-Materialien: Körper (Albedo, Normal, ORM je 2048²), Auge (1024²), Nase, Lid, Lidkante, Lidrand, Glanzpunkt
- [x] GLB-Export; das GLB funktioniert auch ohne den Fell-Shader

**Testszene**
- [x] Fuchs mittig, Orbit-Kamera mit Zoom (Maus und Touch), Dreipunktlicht, neutraler Hintergrund, Boden

## Neu in Prototyp 3: Augen

Links vorher, rechts nachher:

![Augen vorher und nachher](bilder/augen_vorher_nachher.png)

| Wirkte unheimlich | Lösung |
| --- | --- |
| Weißer Rand oben und außen: aufgerissener Blick | Iris füllt fast das ganze Auge |
| Iris zur Nase versetzt: schielt | Iris mittig in der Augenöffnung |
| Dunkler Ring rundum: Brille, Puppe | Wimpernstrich nur oben außen |
| Grelles Orange, harte Pupille: Raubtier | Warmes Dunkelbraun, weicher Übergang |
| Viele Glanzpunkte am Rand | Ein großer, ein kleiner, beide auf der Iris |
| Sehr breiter Mund | Kleiner Mund |

## Neu in Prototyp 2

- Kompakter und babyhafter: größerer Kopf, niedrigere Beine, breiterer Körper
- Lidrand als eigene, glatte Geometrie statt gemalter Linie; macht die Mimik mit
- Kurzes Fell auf den Lidern
- Mundlinie wird nicht mehr vom Fell zerfranst
- Schopf aus längerem Fell

## Bekannte Schwächen

- Bei geschlossenen Augen bleibt der dunkle Lidrand als voller Ring sichtbar.
- Der Mund lässt sich nicht öffnen: Es gibt keine Mundhöhle, Zunge oder Zähne. `jaw` bewegt nur das Kinn.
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
