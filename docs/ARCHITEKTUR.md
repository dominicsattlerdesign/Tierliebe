# Architektur

```
animals/arctic_fox/      Das Tier. Kennt weder Testszene noch Spiellogik.
  arctic_fox.tscn        Fertiger Fuchs zum Einsetzen: GLB + Fell
  model/arctic_fox.glb   Mesh, Rig, Materialien, Mimik (Texturen entpackt Godot daneben)
shared/fur/              Fell-Baustein, für jedes Tier wiederverwendbar
scenes/model_viewer/     Testszene mit Kamera, Licht, Boden
tests/                   Automatischer Struktur- und Kameratest
blender_src/arctic_fox/  Quelle des Modells (von Godot ignoriert)
  build.py               Baut .blend und .glb
  foxbuild/shape.py      Proportionen, Gesicht, Felllänge, Fellrichtung, Mimik,
                         Kopfgröße (HEAD_SCALE), Stauchung (BODY_SQUASH)
  foxbuild/mesh.py       Oberfläche, Augen, Lider, Nase
  foxbuild/textures.py   UVs, Farben, Texturen
  foxbuild/rig.py        Knochen und Gewichte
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

## Rig (36 Knochen)

```
root
└ hips
  ├ spine › chest › neck › head
  │         │              ├ jaw, nose
  │         │              ├ ear_01 › ear_02            (L/R)
  │         │              └ eye, eyelid_upper, eyelid_lower (L/R)
  │         └ front_upper_leg › front_lower_leg › front_paw  (L/R)
  ├ hind_upper_leg › hind_lower_leg › hind_paw               (L/R)
  └ tail_01 › … › tail_06
```

- Die lokale X-Achse ist die Beugeachse der Gelenke.
- **Blinzeln:** `eyelid_upper_*` um +84° und `eyelid_lower_*` um −84° um lokal X drehen. In der Ruhepose sind die Augen offen.
- **Mimik (Blend Shapes):** `mouth_smile`, `brow_raise`, `brow_worry`.
- Höchstens 4 Knochen beeinflussen einen Vertex.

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
10–16 mobil, 0 schaltet das Fell ab.

Die Felllänge je Körperregion steht als Tabelle `FUR` in `foxbuild/shape.py`. Alles zusammen kürzer oder länger
macht `length_scale` am Fell-Node, ohne das Modell neu zu bauen.
