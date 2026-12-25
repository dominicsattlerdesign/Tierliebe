# Baby-Polarfuchs: Status

Stand: Prototyp 6 (Sitzen und Schlafen)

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
- [x] Skelett mit 39 Knochen und Gewichten, Blinzeln über Lidknochen, 3 Mimik-Formen
- [x] PBR-Materialien: Körper (Albedo, Normal, ORM je 2048²), Auge (1024²), Nase, Lid, Lidkante, Lidrand, Glanzpunkt
- [x] Animationen im GLB: `idle`, `sit`, `sleep` (je 8 s Schleife), `sit_down`, `stand_up`, `lie_down`, `wake_up`,
  `blink`, `ear_twitch_L`, `ear_twitch_R`
- [x] GLB-Export; das GLB funktioniert auch ohne den Fell-Shader

**Testszene**
- [x] Fuchs mittig, Orbit-Kamera mit Zoom (Maus und Touch), Dreipunktlicht, neutraler Hintergrund, Boden

## Neu in Prototyp 6: Sitzen und Schlafen

- Sitzen: aufrecht, Schwanz neben dem Körper, schaut sich um
- Schlafen: eingerollt, Augen zu, tiefer langsamer Atem, Ohren zucken weiter
- Übergänge in beide Richtungen; die Vorderpfoten bleiben beim Hinsetzen und Aufstehen stehen
- In der Testszene: Taste 1 stehen, 2 sitzen, 3 schlafen
- Bekannt: Im Liegen sinken die Oberarme innen bis 3,6 cm in den Boden (vom Körper verdeckt)

![Sitzen und Schlafen](bilder/sitzen_schlafen.png)

## Neu in Prototyp 5: Ruheanimation

- Atmen über den Brustkorb, die Pfoten bleiben fest am Boden
- Kopf wiegt leicht und legt sich einmal je Schleife neugierig schief
- Schwanz schwingt weich, die Spitze folgt verzögert
- Zufälliges Blinzeln (auch doppelt) und Ohrenzucken
- Der dunkle Lidrand verschwindet beim Schließen der Augen

## Neu in Prototyp 4: Felllängen

Gemessene mittlere Länge in Promille der Körperhöhe (das Fell legt sich an, steht also weniger weit ab):

| Region | vorher | jetzt |
| --- | --- | --- |
| Schnauze, Pfoten | 3–4 | 3–4 |
| Beine | 17 | 17 |
| Hinterkopf | 36 | 38 |
| Flanke | 40 | 49 |
| Rücken (vorn in die Halskrause übergehend) | 40 | 67 |
| Backen | 50 | 94 |
| Hals und Nacken | 46 | 140 |
| Brust | 59 | 151 |
| Schwanzansatz | 52 | 79 |
| Schwanz | 85 | 149 |

![Fell an Backen, Hals und Schwanz](bilder/polarfuchs_fell.png)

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

- Der Mund lässt sich nicht öffnen: Es gibt keine Mundhöhle, Zunge oder Zähne. `jaw` bewegt nur das Kinn.
- Aus nächster Nähe sind an langen Haarspitzen feine Treppenstufen sichtbar (Eigenheit von Schichtfell).
- Die Pfotenballen sind nur Farbe, nicht modelliert.
- Die UVs sind automatisch zerlegt (viele kleine Inseln) und zum Bemalen von Hand unpraktisch.
- Topologie automatisch erzeugt: keine gezielten Kantenringe um Augen, Maul und Gelenke. Starke Beugung kann Falten zeigen.
- Im Compatibility-Renderer läuft alles, das Bild ist dort aber zu hell.

## Fehlt noch

- [ ] Weitere Animationen (Laufen, freudiges Wedeln, Fressen, Gähnen)
- [ ] Mundhöhle, Zunge und mehr Mimik
- [ ] IK und Steuerknochen zum Animieren in Blender
- [ ] Bewegung im Fell (Wind, Nachschwingen)
- [ ] Fell-Qualitätsstufen je Gerät und Entfernung
- [ ] Handgemachte Retopologie und UVs für die Endfassung

## Geprüft

- Automatischer Test: Knochen, Mimik, Animationen, Texturen, Fell-Daten, Drehen, Zoomgrenzen, Reset
- Sichtprüfung in Godot 4.7.1: vorn, schräg, Seite, hinten, geschlossene Augen, Beine/Ohren/Schwanz in Bewegung

**Nicht geprüft:** Bildrate und Aussehen auf echter Grafikkarte oder auf einem Smartphone (gerendert wurde nur per Software),
Touch-Bedienung auf einem Gerät sowie der Bau mit einer installierten Blender-Version statt `bpy`.
