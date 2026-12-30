# Das Spiel: Wohnzimmer, Lebensräume und Pflegesystem

Alles Spielbezogene liegt in `game/`. Die Tiere in `animals/` und die Bausteine in `shared/` bleiben davon unberührt:
Das Spiel erzeugt die fertigen Tierszenen und steuert sie nur von außen.

```
game/
  core/       Regeln ohne Darstellung: needs, inventory, shop, bond, rewards, save_file, save_migration (alte Spielstände),
              pet_book (ID, Art und Name jedes Tiers), game_state, catalog
  data/       Beschreibungen als .tres: items/, needs/, animals/, habitats/ (Klassen: item_data, furniture_data, surface_data, bedding_data,
              pet_item_data, need_data, animal_data, habitat_data, camera_view)
  pet/        pet_home (ein Tier mit allem, was dazugehört), pet (Hülle um die Tierszene), pet_walker (Wege), pet_brain (Entscheidung), care (Pflege)
    activities/  je Verhalten eine Datei: eat, drink, beg, sleep, play, visit_player, wander, rest, come, enjoy,
                 run_wheel, explore_tunnel, use_toy, habit (schnuppern, putzen)
  friends/    Freundschaften der Tiere: relationships (Werte), meetings (wer wann), meet (Verhalten), gaze_layer (Blick)
  aviary/     Voliere, Luftraum und was nur ein Vogel tut
  room/       Wohnzimmer: living_room (verdrahtet alles), room_shell, room_map, furnishing, decorator, feeding_place, toy_box, hand, follow_camera,
              room_shell baut den Raum, surface_maker Tapeten und Böden,
              see_through (Möbel vor dem Tier werden durchscheinend), room_sounds (alle Töne)
              enclosure (Gehege als Möbel im Zimmer), hamster_cage.tscn, guinea_pen.tscn, cat_corner.tscn, cage_feeding (Napf und Tränke als Möbel)
  ui/         Oberfläche: hud, item_panel (Shop und Inventar), tray, need_badge, friends_panel, name_dialog, name_tags, look (Farben und Formen)
  props/      prop_look: gemeinsame Materialien aller Dinge
  models/, icons/, audio/, fonts/   erzeugte Modelle, Symbole und Töne, Schrift Fredoka (OFL)
blender_src/props/   Quelle aller Möbel und Gegenstände
tools/render_icons.gd   rendert die Symbole aus den 3D-Modellen
tools/make_sounds.py   erzeugt alle Töne und die Musik (nur numpy)
tests/test_game.gd   prüft die Spielregeln, tests/test_hamster_home.gd alles rund um den Hamster,
                     tests/test_guinea_home.gd alles rund um das Meerschweinchen,
                     tests/test_aussie_home.gd alles rund um den Hund (Teile 1 bis 6 auch gleichzeitig),
                     tests/test_pony.gd das Modell des Ponys, tests/test_pony_home.gd alles rund um das Pony (Teile 1 bis 6),
                     tests/test_everything.gd alle Tiere zugleich, Shop und Spielstände (Teile 1 bis 5),
                     tests/test_snake.gd das Modell der Schlange, tests/test_snake_home.gd alles rund um die Schlange (Teile 1 bis 5),
                     tests/test_cat_home.gd alles rund um die Katze (Teile 1 bis 5 auch gleichzeitig),
                     tests/test_goldfish_home.gd alles rund um den Goldfisch, tests/test_parrot_home.gd um den Papagei,
                     tests/test_friends.gd die Freundschaften der Tiere, tests/test_names_room.gd Namen, Zimmergröße und Umzug,
                     tests/test_free_flight.gd den Freiflug (Teile 1 bis 5 auch gleichzeitig),
                     tests/test_tank_mates.gd die weiteren Fische (Teile 1 bis 3), tests/test_use_side.gd die Pfeile an Möbeln
```

## Mehrere Tiere

Jedes Tier hat ein eigenes `PetHome`: Bedürfnisse, Freundschaft, Verhalten, Einrichtung, Futterstelle und Pflege. Die Klassen
dahinter sind für alle Tiere dieselben. Der Fuchs lebt im Wohnzimmer (`FoxHome` in `living_room.tscn`), der Hamster in einem
`Enclosure`, das als Möbel im Wohnzimmer steht. `LivingRoom.visit()` schaltet Kamera, Hand, Einrichten, Töne und Oberfläche um.
Gemeinsam sind nur Münzen, Inventar und Shop.

Im Gehege gelten eigene Meter: Dort ist der Hamster so groß wie seine Modelldatei, `scale_in_room` verkleinert alles zusammen.
Hand, Wege und Einrichtung rechnen immer in den Koordinaten des Zuhauses und merken davon nichts.

**Goldfisch:** gibt es im Tier-Shop für 350 Münzen, zusammen mit kleinem Aquarium und Grundausstattung. Er lebt in
`game/aquarium/aquarium.tscn` (`Aquarium extends Enclosure`). Neu gegenüber dem Käfig sind nur:

- `PetSwimmer` statt `PetWalker`: dieselben Aufrufe, dazu die Höhe (`swim_to`). Er hält Nase, Schwanz und Flossen im Wasser
- `WaterMap` statt `RoomMap`: Wege in drei Richtungen, auch über Hindernisse hinweg
- `FishFeeding`: sechs Bröckchen fallen hinein, treiben, sinken; der Fisch holt jedes einzeln
- `WaterBody`, `GravelBed`, `Bubbles`: Wasser, Bodengrund und Blasen in jeder Beckengröße
- Bedürfnis `water` (Wasserqualität): Filter und Pflanzen halten es länger oben, Wasserwechsel füllt es auf. Trübes Wasser macht
  ihn nur langsamer, er bittet dann freundlich um frisches

**Weitere Fische** ziehen als `TankMate` (`game/aquarium/tank_mate.gd`) ins Becken des Goldfischs. Sie haben eigene Bedürfnisse und
ein eigenes Gehirn; Einrichtung, Futter und Wasser gehören dem `Aquarium`. Eine neue Fischart braucht keinen Code:

1. Modell: `blender_src/fish/kinds/<art>.py`, dann `blender_src/fish/build.py <art>`; Szene in `animals/<art>/`
2. `game/data/animals/<art>.tres`: `joins = &"goldfish"` (oder leer mit eigenem Lebensraum), `tank_space`, `lives_alone`,
   `school_from`, `layer`, `from_ground`, `eats_from_ground` und `habits`
3. `game/aquarium/habits/<art>.tscn`: Verhalten aus `game/pet/activities` (school, dart, nibble, greet, forage, surface, habit)
4. `game/data/items/pet_<art>.tres` mit Preis, Beschreibung und `several = true`; Bild mit `tools/render_icons.gd`

Der Kampffisch benutzt dieselbe `aquarium.tscn` mit eigenem Lebensraum (`aquarium_betta.tres`) und festem Becken (`tank_betta`).

**Papagei:** für 450 Münzen, in `game/aviary/aviary.tscn` (`Aviary extends Enclosure`). Dazu gehören `PetFlyer` (fliegt mit denselben
Aufrufen, `fly_to` auf eine Stange), `AviaryMap` mit `AirSpace` und `HangingPiece` (Dinge an der Decke, die schwingen). Größen eines
Geheges sind `HousingData`, für Aquarium und Voliere gemeinsam. Mehr in [PAPAGEI_STATUS.md](PAPAGEI_STATUS.md).

**Freiflug:** Draußen legt sich der `Aviary`-Knoten über das ganze Zimmer und seine Einrichtung wird gegengerechnet. Vogel, Kamera,
Hand und Pflege rechnen deshalb unverändert weiter; nur `FlightMap` (mit `RoomAir`) und die Sitzplätze sind andere. `PetBrain.go_there`
bringt ihn vor jedem Verhalten an den richtigen Ort, `Aviary.OUTSIDE` nennt, was er draußen tut.

**Freundschaften:** `Meetings` lässt freie Tiere einander begegnen, was dabei geschieht, steht in `game/data/meetings/*.tres`.

**Hamster:** gibt es im Tier-Shop für 250 Münzen, zusammen mit Käfig und Grundausstattung. Antippen des Käfigs, das Bild oben
links oder „Besuchen“ führt hin, „Zurück“ zur vorherigen Ansicht. Von 18 bis 7 Uhr (Uhr des Geräts) ist er munter, tagsüber döst
er öfter, kommt aber, wenn man ihn ruft. Ruhe schadet ihm nie: Im Schlaf und solange das Spiel zu ist, sinkt kein Wert.
Wen man gerade nicht besucht, dessen Werte sinken halb so schnell.

**Meerschweinchen:** gibt es im Tier-Shop für 350 Münzen, zusammen mit dem Gehege. „Heu“ schickt es an die Raufe (`NibbleHay`):
Das stillt nur den kleinen Hunger, satt wird es am Napf. Wohnt nebenan ein Hamster, läuft es an die Seite zu ihm, reckt sich und
schaut ihm zu (`WatchNeighbour`); Töne des Hamsters machen es neugierig, ein schlafender Hamster hat seine Ruhe. Beide bleiben
immer in ihren eigenen Gehegen, ihre Sachen passen nicht ins jeweils andere.

**Australian Shepherd:** gibt es im Tier-Shop für 560 Münzen, bis zu drei. Er wohnt im Garten. „Tricks“ öffnet die Leiste mit seinen
Kunststücken, „Parcours“ schickt ihn über alles, was auf der Wiese steht. Ball oder Wurfscheibe im Schwung loslassen: Er bringt sie zurück.

**Pony:** gibt es im Tier-Shop für 680 Münzen, auch mehrere. Es lebt auf seiner Weide hinter dem Gartenzaun. „Führen“ legt ihm das
Halfter an: Finger auf die leuchtenden Hufspuren legen und ziehen. „Nach Hause“ bringt es jederzeit zurück. Einmal ganz herum gibt Münzen.

**Schlange:** gibt es im Tier-Shop für 420 Münzen, bis zu zwei, jede mit eigenem Terrarium. „Wärme“ öffnet das Thermometer der Wärmelampe:
Zwischen 30 und 34 Grad ist es genau richtig, dann sonnt sie sich auf der Steinplatte. Die Lampe verstellt sich mit der Zeit etwas. „Klettern“
schickt sie auf einen Ast, „Zuschauen“ holt sie an die Scheibe. Sauber wird sie durch frischen Bodengrund.

**Katze:** gibt es im Tier-Shop für 420 Münzen, zusammen mit der Katzenecke. „Kratzen“ schickt sie an Säule, Brett oder Stamm
(`Scratch`), „Klettern“ hinauf auf ein Möbel (`Climb`); wie sie hinaufkommt, regelt `PetClimber`. Ans Spielzeug schleicht sie sich an
(`stalk.gd`). Die Nachbarn schaut sie sich von ihrer Ecke aus an, gern von oben, und antwortet auf Töne. Sie verlässt ihr Podest nie.
Fell- und Augenfarbe sucht man beim Einzug im Namensfenster aus und ändert sie später über „Name und Farben“.

## Garten

Der Garten (`game/world/`) ist ein zweiter Bereich in denselben Koordinaten wie das Wohnzimmer, hinter der Gartentür. `Outdoors` entscheidet,
was zu sehen ist: Gezeichnet wird immer nur ein Bereich, das andere läuft weiter. `Garden` hält Landschaft und Einrichtung.

- **Ein Tier darf hinaus** mit `goes_out = true` in seiner `.tres`. Dann bekommt es einen `Outing`-Knoten, der es durch die Tür bringt
- **Verhalten** fragen wie immer `PetWorld` nach Karte, Möbeln und Futter; draußen sind das die des Gartens. Neue Gartenverhalten erben von
  `OutdoorActivity` und stehen in der Liste in `outing.gd`
- **Landschaft:** `blender_src/props/propkit/garden.py` baut die Modelle und schreibt `garden_layout.gd` (Beete, Ufer, Hügel, Hindernisse)
- **Gegenstand für den Garten:** `habitat = &"garden"`, sonst wie jeder andere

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

**Abwesenheit** (Spiel war zu), beim Fuchs: Die Werte sinken nur mit 12 % des Tempos, höchstens um 25 Punkte und nie unter 45. Was schon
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

**Ding für das Aquarium** ebenso, mit `habitat = &"aquarium"`; Modelle in `propkit/aquarium.py`. `soft` = Pflanze, durch die der
Fisch schwimmen darf; `floats` = liegt auf dem Wasser; Rolle `hide` = Höhle, `arch` = Torbogen, `bubbler` = sprudelt. Becken sind
`TankData`, Kies und Sand `GravelData` (nur Farben), Filter und Lampe `TechData`.

**Ding für den Käfig** ebenso, mit `habitat = &"hamster_cage"`; Modelle in `propkit/hamster.py`, gebaut in Hamster-Metern.
`entrance` ist der Abstand der Tür von der Mitte (Häuser, Räder), `passage` der Abstand der Tunnelöffnungen, `play_clip` die Animation am Spielzeug.
Fürs Meerschweinchen: `habitat = &"guinea_pen"`, Modelle in `propkit/guinea.py`, `role = &"hay"` für Raufen.
Für die Katze: `habitat = &"cat_corner"`, Modelle in `propkit/cat.py`. `perches` sind die Plätze vom untersten zum obersten: bis einen
Meter Höhe springt sie, liegt schon der erste höher, klettert sie vorn am Stamm hinauf. `play_clip` `scratch` oder `knead` mit `use_from`
macht ein Möbel zum Kratzplatz.

**Fell- oder Augenfarbe:** in `blender_src/cat/catbuild/shape.py` (`COATS`) oder `looks.py` (`EYES`) eintragen, mit
`build.py --colors` malen, als `LookData` in `game/data/animals/cat.tres` ergänzen, dann `render_icons.gd -- looks` für die Bilder.
Sehr dunkles Fell braucht `is_dark`. Bekommt später ein anderes Tier Farben, genügen in seiner Szene `DyedFur` und `Coat`, dazu
`coat_path`, `coats` und `eye_colors` in seiner `.tres`. Gespeichert wird im `PetBook`.

**Ding für die Voliere** ebenso, mit `habitat = &"aviary"`; Modelle in `propkit/aviary.py`, gebaut in Papageien-Metern. `perches` sind
Sitzplätze, `hangs` und `hooks` hängen es an die Decke.

**Vogelplatz im Zimmer:** `habitat = &"living_room"`, `made_for = &"aviary"`, Kategorie 19; Modelle in `propkit/birdroom.py` in
Zimmermetern. `perches` genügt, damit er dort landet, auch bei jedem gewöhnlichen Möbel (`perches_flat` für ebene Flächen). `solids`
sind die festen Teile, um die er herumfliegt, `mounted` hängt es an die Wand.

**Tapete oder Boden** braucht kein Modell: eine `wall_….tres` oder `floor_….tres` in `game/data/items/` duplizieren, `id`, Farben
(`colors`) und Muster (`pattern`) ändern, dann das Symbol rendern. Neue Muster kommen in `surface_maker.gd`.

**Verhalten:** Skript in `game/pet/activities/`, das `PetActivity` erweitert: `wish()` sagt, wie dringend es ist, `run()` tut es.
Als Kind unter `Brain` in `living_room.tscn` hängen, fertig. Fehlende Animationen kommen als Clip ins Tier-GLB und werden mit
`perform(&"clip")` gespielt.

**Ton:** in `tools/make_sounds.py` ergänzen oder eine eigene WAV nach `game/audio/` legen, dann in `room_sounds.gd` mit einem
Signal verbinden. Eine andere Musik ersetzt einfach `game/audio/music.wav`; `music_sleep.wav`
läuft, solange das Tier schläft.

**Tier:** eigene `AnimalData` in `game/data/animals/` mit Szene, Berührungszonen und Halsband-Sitz. Die Tierszene braucht
`IdleLife` und `MoodLayer` wie der Fuchs. Dazu eine `HabitatData` (Kategorien im Shop, Startausstattung, Kameraansicht, Szene des
Geheges) und eine `PetItemData` als Ware im Tier-Shop. Das Modell steht als Pfad in `scene_path`, damit Shop und Regeln es nicht laden. `hamster.tres`, `habitats/hamster_cage.tres`, `pet_hamster.tres` und
`hamster_cage.tscn` sind die Vorlage; am Wohnzimmer selbst ändert sich nur die Liste `habitats`.

**Namen:** `PetBook` führt je Tier ID, Tierart und Name getrennt. Alles merkt sich nur die ID (`PetHome.id`), angezeigt wird
`PetHome.pet_name`. Das erste Tier einer Art hat die ID der Art, weitere `hamster_2` und so fort. Ein neues Tier braucht dafür
keinen Code; Vorschläge stehen als `nickname` und `name_ideas` in seiner `.tres`.

**Zimmergröße:** steht in `RoomShell.size`, Fenster, Tür und Bilder in `RoomShell.OPENINGS` und `PICTURES`, die Kamera in
`living_room_view.tres`. Wohin ein Gehege nach dem Kauf kommt, sagen `piece_near` und `piece_turn` in `habitats/*.tres`.

**Alte Spielstände:** `SaveFile.VERSION` erhöhen und in `SaveMigration` einen Schritt ergänzen. Der alte Stand bleibt als
`spielstand.json.v1` unverändert liegen. `tests/data/spielstand_v1.json` ist ein echter Stand aus Prototyp 27.

**Speicherstand:** `user://spielstand.json`, dazu eine Sicherung `.bak`. Neue Teile brauchen nur `to_save()` und `from_save()`
und einen Eintrag in `GameState.parts`. Gekauftes wird sofort gespeichert; Gegenstände, die eine Version nicht kennt, bleiben erhalten.

### Spielzeug zum Führen

1. `game/data/items/toy_….tres` mit Skript `toy_data.gd`: Art (`LURE` hängt an der Angel, `BALL` rollt, `DRAG` gleitet), Dicke, Hinweis,
   wie weit es auffällt, Wirkung und Münzen
2. je Tierart eine `PlayStyle` in `game/data/styles`: Spielzüge mit Schritten wie `chase:1.4`, `creep`, `strike:pounce`, `hold:2`, `clip:joy`.
   Welche Schritte es gibt, steht in `chase_toy.gd` (`_do`). `special` macht einen Zug zur Entdeckung

**Nur für Käfig oder Voliere:** `habitat` auf `hamster_cage` oder `aviary` setzen. Dann liegt es in der Einrichtung dieses Zuhauses und
alles rechnet in dessen eigenen Metern (`ToyGround.read_home`, `ToyBox.ground_for`). Eine `LURE` lässt sich in der Voliere auch nach oben
führen; der Schritt `swoop` lässt einen Vogel hindurchfliegen. `is_low` an `FeatherWand` legt den Stab schräg durchs Gitter.

**Fürs Aquarium:** `habitat` auf `aquarium`, Art `LURE`, `stiff = true` (fester Stab ohne Schnur). `blows` lässt Blasen aufsteigen. Fische
spielen mit `ChaseInWater`; zusätzliche Schritte sind `through` (durch den Ring), `pop:3` (Blasen zerplatzen) und `follow:3`. Gibt es zwei
Becken, liegt ein Spielzeug immer in dem, das man besucht (`ToyBox.visited`).

### Tagesaufgabe

Eine `.tres` in `game/data/tasks` mit Skript `task_data.gd`: welche Tat zählt (`deeds.gd`), wie oft, mit welchem Tier oder Gegenstand.

## Noch offen

- Töne und Musik sind rechnerisch erzeugt und nur gemessen, nicht nach Gehör abgestimmt
- Beim Gehen durch enge Stellen kann der Schwanz Möbel berühren
- Auf dem Handy läuft Prototyp 27 laut Test flüssig
