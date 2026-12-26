# Architektur

Hier geht es um das Tier und die Bausteine dafür. Das Spiel selbst beschreibt [SPIEL.md](SPIEL.md).

```
animals/arctic_fox/      Das Tier. Kennt weder Testszene noch Spiellogik.
  arctic_fox.tscn        Fertiger Fuchs zum Einsetzen: GLB + Fell
  model/arctic_fox.glb   Mesh, Rig, Materialien, Mimik (Texturen entpackt Godot daneben)
shared/fur/              Fell-Baustein, für jedes Tier wiederverwendbar
shared/animation/        Ruheverhalten und Import-Skript, ebenfalls für jedes Tier
scenes/model_viewer/     Testszene mit Kamera, Licht, Boden
tests/                   Automatischer Struktur- und Kameratest
blender_src/arctic_fox/  Quelle des Modells (von Godot ignoriert)
  build.py               Baut .blend und .glb
  foxbuild/shape.py      Proportionen, Gesicht, Felllänge, Fellrichtung, Mimik,
                         Kopfgröße (HEAD_SCALE), Stauchung (BODY_SQUASH)
  foxbuild/mesh.py       Oberfläche, Augen, Lider, Nase
  foxbuild/textures.py   UVs, Farben, Texturen
  foxbuild/rig.py        Knochen und Gewichte
  foxbuild/mouth.py      Lippen, Mundhöhle, Zähne und Zunge
  foxbuild/lashes.py     Wimpern und ihre Bewegung beim Lidschluss
  foxbuild/posing.py     Posen rechnen: Vorwärtskinematik, Bein-IK, Schwanzführung
  foxbuild/postures.py   Haltungen stehen, sitzen, schlafen, Zwischenstufen und Laufzyklus
  foxbuild/animations.py Animationen
  foxbuild/materials.py  PBR-Materialien
```

## Modell ändern

Das Modell entsteht per Skript aus `foxbuild/`. Zahlen dort ändern, dann neu bauen (rund eine Minute):

```bash
blender -b --factory-startup --python blender_src/arctic_fox/build.py
```

Ohne installiertes Blender geht es mit dem offiziellen Python-Paket (gebaut und geprüft mit `bpy` 5.3.1, Python 3.13):

```bash
pip install bpy && python blender_src/arctic_fox/build.py
```

Mit `FOX_TEXTURE_SIZE=512` läuft ein schneller Probebau.

**Achtung:** `build.py` überschreibt `arctic_fox.blend`. Wer von Hand in Blender weiterarbeitet, speichert unter einem
neuen Namen und exportiert selbst als GLB. Dabei müssen UVs, Normalen, **Tangenten**, Skinning und Shape Keys aktiv sein.
Beim Verformen des Meshes bleiben die Fell-UV-Ebenen gültig, bei neuer Topologie müssen sie neu berechnet werden.

## Maße und Achsen

Der Fuchs ist 1 Einheit hoch, steht auf y = 0 und schaut in Godot nach +Z (Blender: −Y). Die reale Größe
im Spiel wird später über eine gleichmäßige Skalierung der Szene gesetzt.

## Rig (57 Knochen)

```
root
└ hips
  ├ spine › chest › neck › nod › head  (ribcage hängt an chest, nur zum Atmen; nod nickt nur bei Gesten)
  │         │              ├ jaw › lip_lower, tongue_01 › … › tongue_04; mouth_corner (L/R); nose
  │         │              ├ ear_01 › ear_02            (L/R)
  │         │              └ eye, eyelid_upper, eyelid_lower, eye_rim, eyelash_1…5 (L/R)
  │         └ front_upper_leg › front_lower_leg › front_paw  (L/R)
  ├ hind_upper_leg › hind_lower_leg › hind_paw               (L/R)
  └ tail_01 › … › tail_06
```

- Die lokale X-Achse ist die Beugeachse der Gelenke.
- **Blinzeln:** `eyelid_upper_*` um +84° und `eyelid_lower_*` um −84° um lokal X drehen. In der Ruhepose sind die Augen offen. Geschlossen werden Lider auf 1.045 und `eye_rim_*` auf 0.86 skaliert,
  damit der dunkle Rand verschwindet. Die Animation `blink` macht das alles bereits.
- **Mimik (Blend Shapes):** `mouth_smile`, `mouth_frown`, `brow_raise`, `brow_worry` (Körper und, soweit sie dort wirken, Wimpern).
- Höchstens 4 Knochen beeinflussen einen Vertex.

## Animationen

Die Clips entstehen in `foxbuild/animations.py` und stecken im GLB. Der Node `IdleLife` spielt die Ruheschleife und
startet Blinzeln, Ohrenzucken und Mundgesten auf eigenen AnimationPlayern. Deshalb gilt: **Haltungen dürfen keine
Lid-, Ohr- und Mundknochen bewegen** (der Test prüft das). Ausnahme sind die Schlafclips: Sie steuern die Lider selbst, solange
ist das Blinzeln aus.

Haltungen wechselt man mit `IdleLife.go_to(&"sit")` (`run`, `walk`, `stand`, `sit`, `sleep`). Der Weg führt immer über die Nachbarn,
das Signal `posture_reached` meldet die Ankunft. Übergänge nicht direkt am AnimationPlayer überspringen: `idle` bewegt
die Beine nicht und würde sie sonst in der Sitzhaltung stehen lassen.
 `IdleLife.active = false` schaltet das Ruheverhalten ab.

Godot ergänzt beim Import in jedem Clip Spuren für alle animierten Knochen. Das Import-Skript
`shared/animation/strip_rest_tracks.gd` entfernt sie wieder; es ist in den Import-Einstellungen des GLB eingetragen.

Mundgesten startet man mit `IdleLife.gesture(&"yawn")` (`yawn`, `pant`, `chew`, `lick`). Im Schlaf und während einer
laufenden Geste gibt der Aufruf `false` zurück.

Einmalige Auftritte startet `IdleLife.act(&"joy")`: Der Fuchs geht dafür erst in den Stand und bleibt danach dort.
Ebenso `stretch` und `play`. `act_after_sleep` ist der Auftritt, der nach dem Schlafen von selbst kommt, sobald der Fuchs steht.

**Trinken:** `IdleLife.drink(3)` funktioniert genauso mit `drink_start`, `drink_lap` (vier Zungenschläge) und `drink_stop`;
`sip_taken(left)` meldet jede Runde. Die Wasseroberfläche liegt am besten knapp über dem Boden direkt vor den Pfoten.

**Fressen:** `IdleLife.eat(3)` spielt `eat_start`, dreimal `eat_bite` und `eat_stop`, danach schleckt sich der Fuchs das Maul.
`bite_taken(left)` meldet jeden geschluckten Bissen, `stop_eating()` oder eine neue Haltung beendet das Fressen nach dem laufenden
Bissen. Das Futter gehört auf den Boden, 46 cm vor den Ursprung des Fuchses und höchstens etwa 4 cm hoch; das Maul schnappt
0,5 Sekunden nach Beginn eines Bissens zu. Den Mund bewegt der eigene Clip `eat_bite_mouth`: Zu jedem Auftritt startet `IdleLife`
von selbst eine Mundgeste gleichen Namens mit der Endung `_mouth`, falls es sie gibt.

**Stimmungen:** Der Node `MoodLayer` legt eine Stimmung über alles, was gerade läuft: `MoodLayer.show_mood(&"happy")`
(`happy`, `curious`, `sad`, `tired`, `startled`, `offended`, leer = neutral), mit zweitem Argument klingt sie nach so vielen Sekunden ab. Er rechnet nach den
Animationen (`SkeletonModifier3D`) und addiert den Unterschied zwischen Stimmungspose und Ruhepose. Beim Blinzeln geben die Lider
nach, bei Mundgesten der Mund, im Schlaf ruht die Stimmung. Eine Stimmung ist eine `Mood`-Ressource in `arctic_fox.tscn`:
Pose (`mood_*` aus `MOODS` in `foxbuild/animations.py`), Gesichtsformen, Wedeln und Kopfneigung.
Dazu kann eine Stimmung von sich aus etwas tun: einnicken (`doze`), zittern (`tremble`), sich wegdrehen und zurückschielen
(`look_away`), das Fell sträuben (`bristle`, Instanz-Parameter des Fell-Shaders) und mit einer Mundgeste beginnen
(`opening_gesture`). In `own_head_acts` stehen die Auftritte, bei denen keine Stimmung den Kopf bewegt. `blend_time` macht einen Wechsel schneller oder langsamer. Zum Schreck gehört der Auftritt
`IdleLife.act(&"startle")`; Stimmung und Sprung löst man zusammen aus, siehe `startle()` in `posture_keys.gd`.

`walk` und `run` laufen auf der Stelle. Wer den Fuchs durch die Welt bewegt, verschiebt ihn je Bild mit
`IdleLife.current_speed()` in Blickrichtung (`global_basis.z`). Das Tempo passt auch beim Anlaufen und Abbremsen, sodass die
Pfoten kaum rutschen. Schrittlänge und Takt stehen bei `WALK_*` und `RUN_*` in `foxbuild/postures.py`; wer sie ändert, passt
`walk_speed` und `run_speed` an.

**Kurven:** `IdleLife.steer` ist die gewünschte Kurve als 1 / Radius in Metern, positiv = nach links. `IdleLife` biegt weich
ein, begrenzt auf die engste Kurve zum Tempo (`walk_curve_limit`, `run_curve_limit`) und dreht `body`; vorwärts bewegt den Fuchs
weiterhin, wer ihn steuert. Eigene Clips gibt es dafür nicht: Der Node `CurveLayer` rechnet nach den Animationen und legt den
Weg jeder Pfote auf den Kreisbogen (Zwei-Knochen-IK), sodass sie nicht mehr rutschen als geradeaus. Dazu kommen Biegung (`bends`),
Neigung nach Fliehkraft (`lean`), Blick in die Kurve (`looks`) und ein nachziehender Schwanz (`tail_degrees`).

**Umdrehen:** `IdleLife.turn(90.0)` dreht den Node aus `body` mit kleinen Schritten, positiv = nach links. Clips gibt es
für 45, 90 und 180 Grad; bei anderen Winkeln rutschen die Pfoten etwas. Der Clip enthält nur die Schritte, die Drehung selbst
macht `IdleLife` mit derselben Kurve wie `turn` in `foxbuild/postures.py`.

Der Kiefer öffnet mit positiver X-Drehung von `jaw`. `lip_lower` senkt dabei die Lippenmitte (siehe `_mouth` in
`foxbuild/animations.py`), sonst behält die Unterlippe ihre Herzform.

## Fell

In `arctic_fox.tscn` gibt es zwei Fell-Nodes: `BodyFur` (Körper) und `EyelidFur` (Lider).

`FurShells` legt mehrere leicht nach außen versetzte Schichten über das Mesh (Shell-Fell). Es liest seine Daten aus dem GLB:

| Kanal im GLB | in Godot | Inhalt |
| --- | --- | --- |
| TEXCOORD_0 | UV | Texturen |
| TEXCOORD_1 | UV2 | Fellrichtung im Tangentenraum; Länge des Vektors = wie eng das Fell anliegt |
| TEXCOORD_2/3 | CUSTOM0 | Ruheposition (xyz), Felllänge (w) |

Im Import des GLB muss **Force Disable Mesh Compression** an bleiben, damit diese Werte genau genug sind.

Die Schichtzahl `layers` bestimmt die Kosten: Jede Schicht zeichnet das Fellmesh (rund 18.000 Dreiecke) einmal zusätzlich.
Standard sind 42, weil langes Fell mit weniger Schichten stufig wirkt. Startwerte zum Ausprobieren: 32–48 Desktop,
10–16 mobil, 0 schaltet das Fell ab. Den Schatten wirft ein unsichtbarer Zwilling des Meshes ohne Fell
(`<Mesh>_shadow`, von `FurShells` angelegt), damit die Schichten nicht auch noch durch den Schattenpass laufen.

Die Felllänge je Körperregion steht als Tabelle `FUR` in `foxbuild/shape.py`. Alles zusammen kürzer oder länger
macht `length_scale` am Fell-Node, ohne das Modell neu zu bauen.

**Bewegung:** Der Node `FurMotion` lässt langes Fell nachschwingen. Bis zu sechs Messpunkte (`points`: Knochen, Ort in der
Ruhepose, Reichweite) ziehen das Fell um sich herum wie an einer gedämpften Feder mit, dazu kommt `wind`. Er schreibt nur
Instanz-Parameter des Fell-Shaders, die Kosten hängen also nicht von der Schichtzahl ab; im Vertex-Shader kommt je Schicht etwas
Rechnung dazu. `softness`, `frequency` und `damping` stellen das Gefühl ein, `active = false` hält das Fell still. Läuft das
Tier nur auf der Stelle, gibt `travel` den Fahrtwind vor (so macht es die Testszene).

**Handy:** Auf MEDIUM und LOW nehmen Haut und Fell früher vereinfachte Fassungen des Meshes (`lod_bias`, die LODs legt Godot beim
Import an) und rechnen das Licht je Eckpunkt statt je Pixel und Schicht (`fast_light`, `fur_shell_fast.gdshader`). Beide Shader
teilen sich `fur_shell.gdshaderinc`. Grund ist eine Messung auf einem Pixel 6a: Dort bremsen vor allem Fellgeometrie und
Zusatzlichter, Pixel und Kantenglättung kaum. Schatten wirft nur das Körpermesh (`strip_rest_tracks.gd` schaltet ihn bei den übrigen ab).

**Qualität:** Der Node `FurQuality` bestimmt, wie viele der Schichten gezeichnet werden (`level`: `AUTO`, `HIGH`, `MEDIUM`,
`LOW`; beim Fuchs 42, 22 und 16). `AUTO` beginnt auf Handy und im Browser mit `MEDIUM`, sonst mit `HIGH`, und geht herunter, wenn die
Bildrate zwei Sekunden lang unter 75 % des Möglichen liegt; hinauf geht es nicht von selbst, damit das Fell nicht hin- und
herspringt. Je kleiner das Tier im Bild ist, desto weniger Schichten sind es (`full_detail_distance`, `least_detail`). Bei wenigen
Schichten macht `coarse` die Haare dicker und langes Fell etwas kürzer, sonst sähe man Streifen und Stufen. Die Materialien
werden wiederverwendet, ein Wechsel baut nichts neu.

**Mobil-Renderer auf einem Rechner ohne Grafikkarte prüfen:** `GALLIVM_PERF=nopt` setzen. Sonst lässt der Software-Treiber
llvmpipe (Mesa 25.2.8) die Richtungslichter weg, auch in einer leeren Testszene ohne Fuchs.
