# Das Spiel: Wohnzimmer und Pflegesystem

Alles Spielbezogene liegt in `game/`. Der Fuchs in `animals/` und die Bausteine in `shared/` bleiben davon unberührt:
Das Spiel erzeugt die fertige Tierszene und steuert sie nur von außen.

```
game/
  core/       Regeln ohne Darstellung: needs, inventory, shop, bond, rewards, save_file, game_state, catalog
  data/       Beschreibungen als .tres: items/, needs/, animals/ (Klassen: item_data, furniture_data, surface_data, need_data, animal_data)
  pet/        Tier im Raum: pet (Hülle um die Tierszene), pet_walker (Wege), pet_brain (Entscheidung), care (Pflege)
    activities/  je Verhalten eine Datei: eat, drink, beg, sleep, play, visit_player, wander, rest, come, enjoy
  room/       Wohnzimmer: living_room (verdrahtet alles), room_shell, room_map, furnishing, decorator, feeding_place, toy_box, hand, follow_camera,
              room_shell baut den Raum, surface_maker Tapeten und Böden,
              see_through (Möbel vor dem Tier werden durchscheinend), room_sounds (alle Töne)
  ui/         Oberfläche: hud, item_panel (Shop und Inventar), tray, need_badge, look (Farben und Formen)
  props/      prop_look: gemeinsame Materialien aller Dinge
  models/, icons/, audio/, fonts/   erzeugte Modelle, Symbole und Töne, Schrift Fredoka (OFL)
blender_src/props/   Quelle aller Möbel und Gegenstände
tools/render_icons.gd   rendert die Symbole aus den 3D-Modellen
tools/make_sounds.py   erzeugt alle Töne und die Musik (nur numpy)
tests/test_game.gd   prüft die Spielregeln
```

## Bedürfnisse

Alle Werte laufen von 0 bis 100, und **100 ist immer gut** (satt, wach, sauber). Der volle Ring heißt also: alles bestens.

| Bedürfnis | von 100 auf 0 in Spielzeit | bei niedrigem Wert |
|---|---|---|
| Hunger | 80 min | geht zum leeren Napf, schaut traurig zum Kind, setzt sich |
| Durst | 70 min | dasselbe am Wassernapf, hechelt |
| Müdigkeit | 90 min | gähnt, geht langsamer, rennt nicht, legt sich ins Körbchen |
| Fröhlichkeit | 70 min | ruhig und zurückhaltend; hoch: rennt, tanzt, spielt |
| Sauberkeit | 150 min | Fell zerzaust; Bürsten glättet es |
| Zuneigung | 110 min | traurig; hoch: kommt öfter von selbst |

**Abwesenheit** (Spiel war zu): Die Werte sinken nur mit 12 % des Tempos, höchstens um 25 Punkte und nie unter 45. Was schon
niedriger war, bleibt gleich. Müdigkeit erholt sich.

**Freundschaft** (Herz oben rechts, Stufe 1 bis 10) wächst mit jeder guten Pflege und wird nie kleiner. **Münzen** gibt es für
Punkte, die wirklich ankommen (2 Punkte = 1 Münze), und für jede neue Freundschaftsstufe. Wer weder Futter noch Geld hat,
bekommt im Shop Trockenfutter geschenkt.

## Neue Dinge hinzufügen

**Gegenstand:** Modell als Funktion in `blender_src/props/propkit/items.py` (oder `furniture.py`) schreiben und in die Liste am
Dateiende eintragen, dann bauen, importieren und das Symbol rendern:

```bash
python blender_src/props/build.py mein_ding
```

```bash
godot --headless --path . --import
```

```bash
godot --path . --script res://tools/render_icons.gd -- mein_ding
```

Danach eine `.tres` in `game/data/items/` anlegen (am einfachsten eine ähnliche duplizieren). Sie erscheint von selbst im Shop.
Die `id` nie mehr ändern, sie steht in den Spielständen.

**Möbel** genauso, mit `FurnitureData`: `footprint` ist die Stellfläche, `flat` gilt für Teppiche, `role` für besondere Plätze.

**Tapete oder Boden** braucht kein Modell: eine `wall_….tres` oder `floor_….tres` in `game/data/items/` duplizieren, `id`, Farben
(`colors`) und Muster (`pattern`) ändern, dann das Symbol rendern. Neue Muster kommen in `surface_maker.gd`.

**Verhalten:** Skript in `game/pet/activities/`, das `PetActivity` erweitert: `wish()` sagt, wie dringend es ist, `run()` tut es.
Als Kind unter `Brain` in `living_room.tscn` hängen, fertig. Fehlende Animationen kommen als Clip ins Tier-GLB und werden mit
`perform(&"clip")` gespielt.

**Ton:** in `tools/make_sounds.py` ergänzen oder eine eigene WAV nach `game/audio/` legen, dann in `room_sounds.gd` mit einem
Signal verbinden. Eine andere Musik ersetzt einfach `game/audio/music.wav`; `music_sleep.wav`
läuft, solange das Tier schläft.

**Tier:** eigene `AnimalData` in `game/data/animals/` mit Szene, Berührungszonen und Halsband-Sitz. Die Tierszene braucht
`IdleLife` und `MoodLayer` wie der Fuchs.

**Speicherstand:** `user://spielstand.json`, dazu eine Sicherung `.bak`. Neue Teile brauchen nur `to_save()` und `from_save()`
und einen Eintrag in `GameState.parts`. Gekauftes wird sofort gespeichert; Gegenstände, die eine Version nicht kennt, bleiben erhalten.

## Noch offen

- Größeres oder zweites Zimmer
- Töne und Musik sind rechnerisch erzeugt und nur gemessen, nicht nach Gehör abgestimmt
- Beim Gehen durch enge Stellen kann der Schwanz Möbel berühren
- Auf dem Handy läuft Prototyp 22 laut Test flüssig; genaue Bildraten sind nicht notiert
