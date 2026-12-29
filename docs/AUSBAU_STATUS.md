# Großer Ausbau: Stand

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Größeres Zimmer, Namen für alle Tiere, Umzug alter Spielstände | fertig (Prototyp 28) |
| 2 | Papagei: Freiflug, Landeplätze, Sitz- und Kletterdinge | offen |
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

## Architektur in Kürze

| Teil | Wie es weitergeht |
|---|---|
| `PetHome` / `Enclosure` | je Tier ein Zuhause; Meerschweinchen und Katze benutzen dasselbe |
| `PetFlyer`, `AviaryMap` | fliegen bisher nur in der Voliere; für Phase 2 braucht das Zimmer eine Luftkarte und Möbel Sitzpunkte |
| `Aquarium` | beherbergt genau einen Fisch; für Phase 3 muss ein Zuhause mehrere Bewohner haben |
| `PetBook`, `Relationships` | arbeiten nur mit IDs, brauchen für neue Tiere nichts |
