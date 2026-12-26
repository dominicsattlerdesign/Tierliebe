# Goldfisch „Blubb“: Stand

| Phase | Stand |
|---|---|
| 1 Modell und Animationen | fertig: eigenes Rig, weiche Flossen, Schwimmen, Wenden, Steigen, Sinken, Fressen, Blasen, Salto, Ruhen, Mimik |
| 2 Aquarium und Wasser | fertig: vier Becken, Wasseroberfläche mit Wellen und Ringen, Lichtnetz, Lichtstrahlen, Blasen, Kies und Sand |
| 3 Kamera und Interaktion | fertig: gleitet hin und zurück, drehen, zoomen; Tippen ans Glas lockt ihn an, Zuschauen, Streicheln |
| 4 Einrichten | fertig: Deko und Pflanzen aufstellen, schieben, drehen, wegräumen; Boden, Filter, Licht und Beckengröße wechseln |
| 5 Shop | fertig: 26 Artikel in sechs Kategorien, dazu ein Scheibenmagnet und der Fisch selbst (350 Münzen) |
| 6 Bedürfnisse | fertig: Hunger, Müdigkeit, Fröhlichkeit, Sauberkeit, Zuneigung, Wasser |
| 7 Speichern und Test | fertig: `tests/test_goldfish.gd` (Modell), `tests/test_goldfish_home.gd` (Spiel) |

Der Polarfuchs (`animals/arctic_fox`, `shared`, `blender_src/arctic_fox`) und das Hamstermodell sind dabei nicht verändert worden.

**Noch offen**
- Auf dem Handy mit drei Tieren noch nicht gemessen; das Wasser ist durchscheinend und kostet Zeichenzeit
- Blubbern, Tropfen und Wischen sind errechnet und nicht nach Gehör abgestimmt

**Feinschliff (Prototyp 26)**
- Deko, die den Fisch verdeckt, wird nur noch halb durchscheinend, sanfter und ohne Flackern. Geprüft wird die echte Form: Durch den
  Torbogen oder über der Mauer bleibt das Schloss ganz da
- Steinhöhle rund gemauert aus weichen Pflastersteinen
- Kies aus runden, übereinander liegenden Steinchen mit Licht und Schatten statt flachem Mosaik

Modell neu bauen: `python blender_src/goldfish/build.py`, danach in Godot importieren. Texturen: `tools/make_water_textures.py`.
