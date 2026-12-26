# Baby-Polarfuchs: Status

Stand: Prototyp 18b (Schlussprüfung)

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
- [x] Geschlossenes, symmetrisches Mesh aus Quads (rund 9.000), zusammen etwa 30.000 Dreiecke ohne Fellschichten
- [x] Skelett mit 57 Knochen und Gewichten, Blinzeln über Lidknochen, 4 Mimik-Formen
- [x] PBR-Materialien: Körper (Albedo, Normal, ORM je 2048²), Auge (1024²), Nase, Lid, Lidkante, Lidrand, Glanzpunkt
- [x] Animationen im GLB: `idle`, `sit`, `sleep` (je 8 s Schleife), `walk` (0,8 s Schleife), `walk_start`,
  `walk_stop`, `run` (0,47 s Schleife), `run_start`, `run_stop`, `turn_left_*` und `turn_right_*` (45, 90, 180 Grad), `yawn`, `pant`, `chew`, `lick`, `sit_down`, `stand_up`, `lie_down`, `wake_up`,
  `blink`, `ear_twitch_L`, `ear_twitch_R`, `joy`, `startle`, `stretch`, `play`, `eat_*`, `drink_*` und die Posen `mood_*` für sechs Stimmungen
- [x] GLB-Export; das GLB funktioniert auch ohne den Fell-Shader

**Testszene**
- [x] Fuchs mittig, Orbit-Kamera mit Zoom (Maus und Touch), Dreipunktlicht, neutraler Hintergrund, Boden

## Schlussprüfung (Prototyp 18b)

Geprüft: alle Bewegungen mit allen Stimmungen in Bild und Zahl, dazu 30 Spielminuten Zufallsbefehle in schneller Folge.
Der Fuchs blieb nie hängen und stand am Ende immer ruhig. Dabei gefunden und behoben:

- Beim Fressen, Trinken, Spielen und Strecken führt der Auftritt den Kopf; vorher drückten „müde“ und „traurig“ die
  Schnauze in den Boden, und „beleidigt“ drehte sich vom Futter weg
- Bricht ein Auftritt ein Gähnen ab, klingt es kurz aus, statt dass Lider und Mund zuschnappen
- Weicher Schatten der Ohren ohne Punktraster (Lichtgröße 1 statt 3 Grad)

Bekannt: Im Schlaf liegt der Bauch 3 cm tief im Boden, damit er weich aufliegt; das fiele nur bei durchsichtigem Boden auf.

## Neu in Prototyp 18: Trinken

- **Trinken** (Taste V): beugt sich zum Wasser, schleckt mit schnellen Zungenschlägen, schluckt dazwischen und
  schleckt sich danach das Maul
- Auch beim Blinzeln, Gähnen und Schlucken zeigen halb geschlossene Lider keine dunklen Stellen mehr
- Wasser und Napf gibt es noch nicht, sie gehören nicht zum Tiermodell

![Trinken](bilder/trinken.png)

Video: [trinken.mp4](bilder/trinken.mp4)

## Neu in Prototyp 17: Strecken und Spielen

- **Strecken** (Taste X): Vorderpfoten vor, Brust runter, Po hoch, dabei gähnen; dann nach vorn schieben und
  nacheinander die Hinterbeine ausstrecken. Kommt von selbst, wenn er nach dem Schlafen aufsteht und stehen bleibt
- **Spielen** (Taste P): Spielaufforderung mit wedelndem Schwanz, ducken und mit dem Po wackeln, Mäusesprung mit beiden
  Vorderpfoten voran, mit schiefem Kopf nachsehen, zurückhüpfen

![Strecken und Spielen](bilder/strecken_spielen.png)

Video: [strecken_spielen.mp4](bilder/strecken_spielen.mp4)

## Neu in Prototyp 16: Müde, erschrocken, beleidigt

- **Müde** (Taste M): halb geschlossene Augen, hängende Ohren; gähnt, nickt langsam ein und schreckt wieder hoch
- **Erschrocken** (Taste H): Satz in die Luft, geducktes Zurückweichen, angelegte Ohren, gesträubtes Fell, leichtes Zittern
- **Beleidigt** (Taste B): dreht den Kopf weg, Nase hoch, Mundwinkel unten; schielt ab und zu kurz herüber
- Lider zeigen bei halb geschlossenen Augen keine dunklen Stellen mehr, auch bei „traurig“

![Neue Stimmungen](bilder/stimmungen_neu.png)

Video: [stimmungen_neu.mp4](bilder/stimmungen_neu.mp4)

## Neu in Prototyp 15: Fressen

- Der Fuchs bückt sich und schnuppert, schnappt mit offenem Maul zu, zupft, hebt den Kopf, kaut und schluckt
- Beliebig viele Bissen; danach richtet er sich auf und schleckt sich das Maul
- Dabei wedelt er leicht, und die Augen werden beim Kauen genüsslich schmal
- Taste E: drei Bissen. Nur die Bewegung, es gibt noch kein Futter (die Beeren im Video dienen nur der Anschauung)

![Fressen](bilder/fressen.png)

Video: [fressen.mp4](bilder/fressen.mp4)

## Neu in Prototyp 14: Kurven

- Kurven beim Laufen (Radius ab etwa 45 cm) und beim Rennen (ab 1 m), stufenlos nach links und rechts
- Pfoten folgen dem Kreisbogen und rutschen nicht mehr als geradeaus; ein Test misst das
- Körper biegt sich in die Kurve, beim Rennen neigt er sich, der Kopf blickt voraus, der Schwanz zieht nach
- Testszene: beim Laufen oder Rennen A oder D gedrückt halten

![Kurven](bilder/kurven.png)

Video: [kurven.mp4](bilder/kurven.mp4)

## Neu in Prototyp 13: Fell-Qualitätsstufen

- Drei Stufen: hoch (42 Schichten, unverändert), mittel (22, anfangs 26), niedrig (16)
- Automatisch: Handy und Browser beginnen auf mittel, der Rechner auf hoch; ruckelt es länger, geht es eine Stufe herunter
- Ist der Fuchs klein im Bild, werden weniger Schichten gezeichnet
- Rechenzeit je Bild von Nahem, mit Software-Rendering gemessen: mittel etwa 64 %, niedrig etwa 44 % von hoch; auf echten Grafikchips noch nicht gemessen
- Taste Q schaltet um; der Fenstertitel zeigt Stufe, Schichten und Bilder pro Sekunde

![Fell-Stufen](bilder/fell_stufen.png)

Von links: hoch, mittel, niedrig.

## Neu in Prototyp 12: Fell in Bewegung

- Langes Fell (Kragen, Wangen, Brust, Schwanz) schwingt bei jeder Bewegung nach und legt sich beim Rennen nach hinten
- Leichter Wind in Böen; Taste W schaltet auf starken Wind und zurück
- Kurzes Fell im Gesicht und an den Beinen bleibt ruhig
- Behoben: Taste R setzte beim Rennen auch die Kamera zurück; die Startansicht liegt jetzt auf C
- Behoben: Im Galopp schlug das rechte Vorderbein für ein bis zwei Bilder um und verzog die Flanke; ein Test achtet jetzt darauf

![Fell in Bewegung](bilder/fell_bewegung.png)

Links ohne Bewegung, Mitte Fahrtwind, rechts Seitenwind. Video: [fell_bewegung.mp4](bilder/fell_bewegung.mp4)

## Neu in Prototyp 11: Rennen und Umdrehen

- Rennen `run` (Taste R): Welpengalopp mit Flugphase, Rücken beugt und streckt sich, Kopf bleibt ruhig; 1,31 m/s
- Weiche Übergänge zwischen Laufen und Rennen; `IdleLife.current_speed()` liefert das passende Tempo
- Umdrehen auf der Stelle (Tasten A links, D rechts, S ganz herum): Der Kopf schaut voraus, die Pfoten machen echte
  Schritte und rutschen höchstens rund 3 mm je Bild

![Rennen](bilder/rennen.png)

Video: [rennen_umdrehen.mp4](bilder/rennen_umdrehen.mp4)

## Neu in Prototyp 10: Freude und Mimik

- Drei Stimmungen, die sich weich über Stehen, Sitzen und Laufen legen (Tasten F, G, T; N = neutral):
  - fröhlich: offenes Lachen, lachende Augen, wedelnder Schwanz
  - neugierig: Kopf schief (die Seite wechselt), Ohren nach vorn
  - traurig: hängende Ohren und Lider, Mundwinkel und Schwanz unten
- Freudentanz `joy` (Taste 9): ducken, zwei Hüpfer, Verbeugung mit Wedeln
- Die Wimpern folgen jetzt auch den Brauen

![Stimmungen](bilder/stimmungen.png)

Video: [stimmungen.mp4](bilder/stimmungen.mp4)

## Neu in Prototyp 9: Wimpern

- Fünf dunkle, geschwungene Wimpern je Oberlid, außen am längsten (`foxbuild/lashes.py`)
- Offen sitzen sie auf dem Lidrand; beim Blinzeln, Gähnen, Schlecken und Schlafen gehen sie mit der Lidkante mit
- Länge, Lage und Anzahl stehen in der Liste `LASHES`

![Wimpern](bilder/wimpern.png)

## Neu in Prototyp 8: Gang und Mund überarbeitet

Rückmeldung: Schritte zu klein, Mund und Zungenbewegung wirken unecht.

- Gang: Schritte fast doppelt so weit (±8 statt ±4,6 cm), Pfoten heben 5 bis 6 statt 3,6 cm. Schultern und Hüfte arbeiten
  mit, die Pfoten setzen mit der Ferse auf und rollen über die Zehen ab. Bei 0,333 m/s rutschen sie nicht
- Mund: Verlauf von Lippe über Zahnfleisch zum dunklen Rachen, kleine Milchzähne, bewegliche Mundwinkel
- Zunge: breit mit runder Spitze und Mittelfurche, vier statt zwei Glieder, schwingt von hinten nach vorn nach
- Gesten: Kopf, Mundwinkel und beim Gähnen auch die Ohren gehen mit; nach dem Gähnen schmatzt er

## Neu in Prototyp 7: Mund, Zunge und Laufen

- Der Mund lässt sich öffnen: Lippen, Mundhöhle und bewegliche Zunge. Geschlossen sieht das Gesicht aus wie vorher
- Gesten: gähnen, hecheln, kauen, Nase schlecken. Schlecken und Gähnen kommen ab und zu von selbst, Gähnen auch nach dem Aufwachen
- Laufen auf der Stelle, mit Anlaufen und Anhalten. Tempo siehe Prototyp 8
- In der Testszene: Taste 4 laufen, 5 bis 8 Gesten
- Bekannt: An den Mundwinkeln liegen 12 winzige gefaltete Kanten (unter 7 mm), im Bild nicht zu sehen

![Mund und Laufen](bilder/mund_laufen.png)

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

- Die Brauen sind weiß auf weiß kaum zu sehen; Gefühle zeigen vor allem Lider, Ohren, Mund, Kopf und Schwanz.
- Aus nächster Nähe sind an langen Haarspitzen feine Treppenstufen sichtbar (Eigenheit von Schichtfell).
- Die Pfotenballen sind nur Farbe, nicht modelliert.
- Die UVs sind automatisch zerlegt (viele kleine Inseln) und zum Bemalen von Hand unpraktisch.
- Topologie automatisch erzeugt: keine gezielten Kantenringe um Augen, Maul und Gelenke. Starke Beugung kann Falten zeigen.
- Im Compatibility-Renderer läuft alles, das Bild ist dort aber zu hell.

## Fehlt noch

- [ ] IK und Steuerknochen zum Animieren in Blender
- [ ] Handgemachte Retopologie und UVs für die Endfassung

## Geprüft

- Automatischer Test: Knochen, Mimik, Animationen, Texturen, Fell-Daten, Drehen, Zoomgrenzen, Reset
- Sichtprüfung in Godot 4.7.1: vorn, schräg, Seite, hinten, geschlossene Augen, Beine/Ohren/Schwanz in Bewegung

**Vom Auftraggeber geprüft:** Testszene mit langem Fell (Prototyp 7) läuft auf dem eigenen Rechner flüssig.

**Auf dem Handy geprüft (Pixel 6a):** Die Test-App läuft mit rund 50 Bildern/s bei Stufe mittel, das genügt dem Auftraggeber.
Gemessen ist das mit Prototyp 15d; 15e sollte etwas schneller sein, ist dort aber nicht gemessen. Werte in [ANDROID_TEST.md](ANDROID_TEST.md).

**Nicht geprüft:** Andere Smartphones (hier wurde nur per Software gerendert),
Touch-Bedienung im Einzelnen sowie der Bau mit einer installierten Blender-Version statt `bpy`.
