# Großer Ausbau: Stand

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Größeres Zimmer, Namen für alle Tiere, Umzug alter Spielstände | fertig (Prototyp 28) |
| 2 | Papagei: Freiflug, Landeplätze, Sitz- und Kletterdinge | fertig (Prototyp 29) |
| 3 | Aquarium: fünf neue Fischarten, Haltungsregeln | offen |
| 4 | Langhaar-Meerschweinchen mit eigenem Gehege | offen |
| 5 | Katze mit eigenem Bereich | offen |

## Phase 1

![Großes Zimmer](bilder/zimmer_gross.png)

![Namensfrage](bilder/namen.png)

- **Zimmer:** 15 × 11 statt 8,8 × 7 Meter. Sitzecke am Fenster, Gartentür, Fuchsecke rechts, Hamster links (daneben ist Platz für
  das Meerschweinchen), Voliere hinten rechts, Aquarium vorn, vorn rechts am zweiten Fenster Platz für die Katze
- **Kamera:** weiter herauszoomen, weiter umsehen; Wände, die nur als schmaler Streifen im Bild stünden, verschwinden
- **Namen:** Frage beim Kauf und beim ersten Start nach dem Update, Schild über jedem Tier, umbenennen unter „Freunde“ und
  „Meine Sachen → Tiere“. ID, Tierart und Name stehen getrennt im Spielstand; auch mehrere Tiere einer Art gehen
- **Alte Spielstände:** Münzen, Dinge, Freundschaften und Gehege bleiben. Möbel am Anfangsplatz kommen an den neuen, was an einer
  Wand stand, steht wieder an der Wand

Geprüft mit `tests/test_names_room.gd` (auch mit einem echten Spielstand aus Prototyp 27) und allen früheren Prüfungen.

## Phase 2

![Vogelbaum](bilder/freiflug_vogelbaum.png)

![Ringschaukel](bilder/freiflug_schaukel.png)

- **Freiflug:** Knopf „Freiflug“ öffnet das Türchen, der Papagei fliegt durch die Tür hinaus, von Platz zu Platz, setzt sich und
  schaut. „Heimrufen“ holt ihn jederzeit zurück; zum Fressen, Trinken und Schlafen fliegt er von selbst nach Hause
- **Landeplätze:** Sofa, Sessel, Kommode, Regal und Dach der Voliere, dazu zwölf neue Dinge in der Abteilung „Vogelplätze“
  (55 bis 380 Münzen): Vogelbaum, drei Sitzäste, Wandstange, Wandast, Sitzbrettchen, Hängestange, Ringschaukel, Kletterseil,
  Plattformturm, Vogelspielplatz. Antippen schickt ihn dorthin
- **Wand und Decke:** Wandstücke suchen sich beim Verschieben selbst die Wand und lassen Fenster, Tür und Bilder frei
- **Grenzen:** Er fliegt um Möbel und Gehege herum und kommt nur durch die Tür in die Voliere

Geprüft mit `tests/test_free_flight.gd` und allen früheren Prüfungen. Ein neu geladenes Spiel beginnt mit dem Papagei in der Voliere.

Offen für Phase 3: Der Goldfisch ragt in `test_goldfish_home` selten etwas über 0,1 (Fischmeter) durchs Glas. Das trat auch mit
Prototyp 28 auf, etwa in jedem zehnten Lauf.

## Architektur in Kürze

| Teil | Wie es weitergeht |
|---|---|
| `PetHome` / `Enclosure` | je Tier ein Zuhause; Meerschweinchen und Katze benutzen dasselbe |
| `PetFlyer`, `FlightMap` | fliegen in Voliere und Zimmer; jedes Möbel mit `perches` ist ein Landeplatz, auch für spätere Vögel |
| `Aquarium` | beherbergt genau einen Fisch; für Phase 3 muss ein Zuhause mehrere Bewohner haben |
| `PetBook`, `Relationships` | arbeiten nur mit IDs, brauchen für neue Tiere nichts |
