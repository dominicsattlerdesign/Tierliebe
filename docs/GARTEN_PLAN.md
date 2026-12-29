# Bauplan: Garten, Australian Shepherd, Pony, Schlange

Reihenfolge und Entscheidungen für das Garten-Update. Nach jeder Phase wird getestet und eine Test-App gebaut.

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Analyse, Aussehen-System, Bereiche und Türen | fertig |
| 2 | Garten, Einrichtung, Polarfuchs und Katze draußen | offen |
| 3 | Australian Shepherd | offen |
| 4 | Pony mit Weide und Führleine | offen |
| 5 | Schlange mit Terrarium | offen |
| 6 | Alles zusammen prüfen | offen |

## Was schon da war

- Das Wohnzimmer hat eine **Gartentür** in der Rückwand. Dahinter liegt der Garten, in denselben Koordinaten.
- `PetHome` und `Enclosure` tragen jedes Tier mit Bedürfnissen, Verhalten, Futterstelle und Einrichtung.
- Der Papagei zeigt, wie ein Tier sein Gehege verlässt: eigene Karte draußen, Liste erlaubter Verhalten, `PetHome.surroundings()`.
- Shop, Inventar, Münzen, Freundschaften, Spielzeug, Namen und Spielstand kennen keine einzelnen Tierarten.

## Entscheidungen

**Garten (Phase 2).** Ein eigener Bereich mit eigenem `Furnishing` und eigenem Lebensraum `garden` im Shop. `WorldMap` verbindet ihn mit dem
Zimmer. Kamera, Hand, Einrichten und Oberfläche bleiben dieselben und wenden sich dem Bereich zu, so wie heute einem Gehege. Gezeichnet wird
immer nur der Bereich, den man besucht. Vor den Fenstern wird aus der Winterlandschaft ein grüner Garten.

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

## Bekannte Fehler von früher, noch offen

- **Beim Spielen im Möbelrand:** Fuchs, Katze und Meerschweinchen stehen selten ein paar Sekunden im Rand eines Möbels, zum Beispiel
  wenn das Spielzeug direkt daran liegt. `tests/test_toys.gd` (dritter Teil) meldet es in etwa jedem siebten Lauf, schon seit Prototyp 37.
  Der Garten bringt neue Möbel und Hindernisse; dort wird es mit behoben.
- **Neugier der Katze:** Sehr selten klettert sie, statt zum Nachbarn zu schauen (`tests/test_cat_home.gd`, vierter Teil).
