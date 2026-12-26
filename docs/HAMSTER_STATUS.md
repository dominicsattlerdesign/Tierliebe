# Hamster „Krümel“: Stand

| Phase | Stand |
|---|---|
| 1 Modell und Animationen | fertig: 8099 Eckpunkte, 52 Knochen, 53 Clips, gleiches Fell, gleiche Augen und Mimik-Bausteine wie der Fuchs |
| 2 Käfig und Grundausstattung | fertig: Glaskäfig auf Schränkchen, Haus, Rad, Tunnel, Napf, Trinkflasche, Knabberholz, Einstreu |
| 3 Kamera und Käfigansicht | fertig: gleitet hin und zurück, drehen, zoomen, verschieben |
| 4 Einrichten | fertig: aufstellen, schieben, drehen, wegräumen, keine Überschneidungen, drei Sorten Einstreu |
| 5 Tier-Shop | fertig: 250 Münzen, Käfig zieht mit ein, dauerhaft freigeschaltet |
| 6 Bedürfnisse und Verhalten | fertig: Fressen, Trinken, Laufrad, Tunnel, Spielzeug, Schnuppern, Putzen, Schlafen, abends munter |
| 7 Speichern und Test | fertig: `tests/test_hamster.gd` (Modell), `tests/test_hamster_home.gd` (Spiel) |

Der Polarfuchs (`animals/arctic_fox`, `shared`, `blender_src/arctic_fox`) ist dabei nicht verändert worden.

**Noch offen**
- Auf dem Handy mit zwei Tieren noch nicht gemessen
- Quieken, Nagen, Laufrad und Rascheln sind errechnet und nicht nach Gehör abgestimmt

**Feinschliff (Prototyp 24)**
- Die Pfoten rollen über die eigenen Zehen ab. Vorher saß der Drehpunkt wie beim Fuchs, die längeren Hinterzehen tauchten dadurch
  17 mm in den Boden und schoben nach hinten. Sohlen am Boden rutschen jetzt mit 9 % statt 68 % des Tempos, beim Rennen 7 % statt 31 %
- Eckpfosten des Käfigs werden durchscheinend, solange sie Krümel verdecken

Modell neu bauen: `python blender_src/hamster/build.py`, danach in Godot importieren.
