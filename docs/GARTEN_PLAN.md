# Bauplan: Garten, Australian Shepherd, Pony, Schlange

Reihenfolge und Entscheidungen für das Garten-Update. Nach jeder Phase wird getestet und eine Test-App gebaut.

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Analyse, Aussehen-System, Bereiche und Türen | fertig |
| 2 | Garten, Einrichtung, Polarfuchs und Katze draußen | fertig |
| 3 | Australian Shepherd | fertig |
| 4 | Pony mit Weide und Führleine | fertig |
| 5 | Schlange mit Terrarium | fertig |
| 6 | Alles zusammen prüfen | fertig |

## Was schon da war

- Das Wohnzimmer hat eine **Gartentür** in der Rückwand. Dahinter liegt der Garten, in denselben Koordinaten.
- `PetHome` und `Enclosure` tragen jedes Tier mit Bedürfnissen, Verhalten, Futterstelle und Einrichtung.
- Der Papagei zeigt, wie ein Tier sein Gehege verlässt: eigene Karte draußen, Liste erlaubter Verhalten, `PetHome.surroundings()`.
- Shop, Inventar, Münzen, Freundschaften, Spielzeug, Namen und Spielstand kennen keine einzelnen Tierarten.

## Entscheidungen

**Garten (Phase 2).** Ein eigener Bereich mit eigenem `Furnishing` und eigenem Lebensraum `garden` im Shop. `WorldMap` verbindet ihn mit dem
Zimmer. Kamera, Hand, Einrichten und Oberfläche bleiben dieselben und wenden sich dem Bereich zu, so wie heute einem Gehege. Gezeichnet wird
immer nur der Bereich, den man besucht. Vor den Fenstern wird aus der Winterlandschaft ein grüner Garten.

Spielelemente für das Pony gehören zu seiner Weide und kommen mit Phase 4.

**Wer hinaus darf.** Fuchs, Katze und Hund frei; sie gehen von selbst und auf Ruf. Das Pony bleibt auf seiner Weide und verlässt sie nur an der
Führleine auf dem Weg. Die Schlange bleibt im Terrarium. Hamster, Meerschweinchen, Vogel und Fische bleiben, wo sie sind.

**Aussehen.** Eine Tierart nennt ihre Bereiche in `AnimalData.looks`, ihre Szene hat einen Knoten mit `PetLook`. Fenster, Vorschau und
Speichern sind für alle gleich.

- *Hund:* Fellmuster, dazu Farben je Fellbereich, linkes und rechtes Auge einzeln
- *Pony:* Fell, Mähne und Schweif
- *Schlange:* Grundfarbe, Musterfarbe, Muster

Bei so vielen Mischungen gibt es keine fertigen Bilder mehr wie bei der Katze. Die Textur entsteht aus Masken und Farben einmal auf der
Grafikkarte und wird dann benutzt wie jede andere; das Porträt für die Knöpfe fotografiert die Bühne des Fensters.

**Mehrere derselben Art.** Hunde und Ponys teilen sich den Garten, Schlangen bekommen je ein Terrarium. Dafür merkt sich das Möbel, wem es
gehört.

**Reiten** kommt nicht, bleibt aber möglich: Die Führleine lenkt das Pony über einen Weg aus Punkten, denselben könnte ein Reiter benutzen.

## So wohnt ein Tier im Garten (seit Phase 3)

`HabitatData.lives_outside = true` und eine Szene mit `GardenHome` (`game/world/garden_home.gd`). Das Tier zieht direkt auf die Wiese,
`start_layout` stellt seine Sachen in den Garten. Im Haus ist es nur zu Besuch und benutzt die Möbel des Wohnzimmers. Sachen für ein
bestimmtes Tier tragen `habitat = &"garden"` und `made_for = &"dog_yard"`; Betten und Näpfe lassen die anderen Tiere dann stehen. Das Pony
macht es genauso, dazu kommt die Grenze seiner Weide (siehe unten).

**Parcours:** Jedes Möbel mit der Rolle `hurdle`, `slalom`, `tunnel` oder `podium` ist eine Station. **Tricks:** je eine `.tres` in
`game/data/tricks`. **Apportieren:** der Schritt `fetch` in einem Spielzug.

## Die Ponyweide (seit Phase 4)

`GardenLayout.PADDOCK` ist ein eigener Teil des Gartens mit eigenem Zaun. Wessen Zuhause `pony_paddock` ist, der bleibt darauf; alle anderen
Tiere bleiben draußen. Getroffen wird sich über den Zaun (`Meetings`), an Stellen, die `GardenLayout.FENCE_VIEWS` nennt.

**Führen:** `Lead` legt den Rundweg `GardenLayout.LEAD` um die Möbel herum zu einem `WalkPath`. Das Pony folgt der Stelle auf dem Weg, zu der
die Hand zieht, und kommt am Ende immer nach Hause. Ein Reiter könnte denselben Weg benutzen und nur etwas anderes ziehen lassen.

## Das Terrarium (seit Phase 5)

`HabitatData.each_own = true`: Jede Schlange hat ihr eigenes Möbel, `Furnishing.Placed.owner` merkt sich, wem es gehört. Höhlen, Lampen und
Schalen darf man dann einmal je Terrarium kaufen (`Shop.homes_for`).

**Körper:** Nur Kopf und Hals sind animiert. `SnakeBody` legt den übrigen Körper auf den Weg, den der Kopf genommen hat, am Boden wie auf
einem Ast. `PetSlither` führt sie dorthin; ein Ast ist ein Möbel mit `perches` in der Kategorie `CLIMB`. Sie kommt an einem Ende hinauf und am
anderen herunter, deshalb brauchen beide Enden etwas Platz.

**Wärme:** `Terrarium.heat` gehört zum Terrarium und wird mitgespeichert. Ob das Sonnen gut tut, sagt `comfort()`.

## Bekannte Fehler von früher, noch offen

- **Neugier der Katze:** Sehr selten klettert sie, statt zum Nachbarn zu schauen (`tests/test_cat_home.gd`, vierter Teil).
