# Papagei „Coco“ und Tierfreundschaften: Stand

![Voliere](bilder/voliere.png)

## Teil A: Papagei

| Teil | Stand |
|---|---|
| Modell und Bewegungen | fertig: Baby-Ara mit eigenem Rig; ruhen, laufen, sitzen, fliegen, landen, umschauen, Flügel schlagen, putzen, fressen, trinken, schlafen, zwitschern, plappern, freuen, beobachten |
| Voliere | fertig: drei Größen; das Gitter zur Kamera hin wird blass; anklicken, drehen, zoomen, einrichten |
| Fliegen | fertig: von Stange zu Stange, landet immer, auch wenn ihn jemand unterbricht oder die Stange wegräumt |
| Bedürfnisse | die sechs der anderen Tiere, gleicher Code |
| Eigenes Verhalten | Schaukeln, Klettern, Glöckchen, Nachahmen (Töne der anderen Tiere, die er gehört hat) |
| Shop | 20 Artikel in fünf Kategorien, jeder mit eigenem Modell; der Papagei kostet 450 Münzen |

## Teil B: Freundschaften

![Freunde](bilder/freunde.png)

![Begegnung](bilder/begegnung.png)

Gilt für alle Tiere, der Code in `game/friends/` kennt keine Tierart.

- **Beziehung** (`Relationships`): je Paar Tier-ID A und B, Wert 0 bis 100, Stufe, letzte Begegnung, Anzahl schöner Begegnungen.
  Stufen: Unbekannt (0), Neugierig (ab 5), Bekannt (25), Vertraut (50), Gute Freunde (80). Sie wird nie kleiner
- **Begegnung** (`Meetings`, `MeetingData`): alle 45 bis 100 Sekunden, nur wenn beide wach sind und Zeit haben. Rund 35 bis zur
  besten Freundschaft. Was das Kind möchte, geht immer vor
- **Sicher:** Jedes Tier bleibt in seinem Zuhause. Es geht an die Stelle, die dem anderen am nächsten ist, und schaut von dort
- **Blicke** (`GazeLayer`): wendet den Kopf zum anderen, auch wenn dieses einen Ton von sich gibt; Bekannte horchen öfter auf
- **Anzeige:** Knopf „Freunde“ mit Bild, Name, Wert und Stufe; „Besuchen“ bringt zwei zusammen und zeigt beide

**Neue Begegnung:** eine `.tres` in `game/data/meetings/` anlegen (Schritte stehen in `meeting_data.gd`), kein Code.
**Neues Tier:** wird beim Einzug von selbst aufgenommen und benutzt die allgemeinen Begegnungen, bis es eigene hat.

## Teil C: Prüfungen

| Frage | Ergebnis |
|---|---|
| 1 Papagei vollständig? | ja, `tests/test_parrot.gd`, `test_parrot_home.gd` |
| 2 Voliere? | ja, drei Größen, Kamera, Umzug |
| 3 Kaufen und platzieren? | ja |
| 4 Bisherige Tiere? | ja, alle früheren Prüfungen bestehen; Fuchs- und Hamstermodell sind unverändert |
| 5 Beziehungen aller vier? | ja, alle sechs Paare, jeweils als Fremde und als Vertraute, `tests/test_friends.gd` |
| 6 Gespeichert? | ja, jedes Paar für sich |
| 7 Ohne Eingabe? | ja, 13 Spielminuten beobachtet |
| 8 Sicher? | ja, in der ganzen Zeit war kein Tier außerhalb seines Zuhauses |

Dabei gefunden und behoben: Der Fuchs kürzte beim Rennen manchmal eine Ecke durch ein Möbel oder Gehege ab.

**Noch offen**
- Auf dem Handy läuft Prototyp 27 laut Test flüssig; die Bildrate ist nicht gemessen
- Die Papageientöne sind errechnet und nicht nach Gehör abgestimmt
- Mit allen vier Tieren wird das Zimmer voll; ein größeres oder zweites Zimmer gibt es noch nicht

Modell neu bauen: `python blender_src/parrot/build.py`, danach in Godot importieren.
