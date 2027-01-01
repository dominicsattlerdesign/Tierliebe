# Großer Ausbau: Stand

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Größeres Zimmer, Namen für alle Tiere, Umzug alter Spielstände | fertig (Prototyp 28) |
| 2 | Papagei: Freiflug, Landeplätze, Sitz- und Kletterdinge | fertig (Prototyp 29) |
| 3 | Aquarium: fünf neue Fischarten, Haltungsregeln | fertig (Prototyp 30) |
| 4 | Langhaar-Meerschweinchen mit eigenem Gehege, Namen nur beim Antippen | fertig (Prototyp 31) |
| 5 | Katze mit eigenem Bereich | fertig (Prototyp 33) |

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

## Phase 3

![Gemeinsames Aquarium](bilder/aquarium_gemeinsam.png)

![Kampffisch](bilder/aquarium_kampffisch.png)

| Art | Münzen | Platz | Eigenes Verhalten |
|---|---|---|---|
| Neonfisch | 90 | 1 | zieht ab zweien im Schwarm, ab dreien ist er zufriedener |
| Guppy | 120 | 1 | schießt los, tanzt, begrüßt andere; lebt oben |
| Platy | 140 | 2 | zupft an Pflanzen, begrüßt jeden |
| Panzerwels | 160 | 2 | wühlt im Kies, holt oben Luft, frisst nur am Boden |
| Kampffisch | 380 | eigenes Becken | spreizt die Flossen, baut am Schaumnest |

- **Haltung:** Der Goldfisch braucht 3 Plätze; die Becken bieten 5, 7, 10 und 14. Ist es voll, sagt das Spiel es vor dem Kauf. Ein
  Becken, in das nicht alle passen, lässt sich weder kaufen noch aufstellen. Zum Kampffisch zieht niemand, er zieht zu niemandem
- **Mehrere Tiere einer Art:** jedes mit eigenem Namen, eigenen Bedürfnissen und eigener Freundschaft; Wasser und Scheiben teilen sie
- **Oberfläche:** zweite Reihe mit allen Fischen des Beckens, Antippen im Wasser wechselt, eigene Karte je Tier in „Meine Sachen“
- **Futter:** drei Stücke mehr je Mitbewohner; keine zwei Fische schwimmen auf dasselbe zu
- **Möbel:** Beim Einrichten zeigen Pfeile, von welcher Seite ein Tier etwas benutzt (grün = frei, rot = verstellt)
- **Test-APK:** füllt die Münzen immer auf (`testgeld` in `export_presets.cfg`, `GameState.fill_purse()`)

Geprüft mit `tests/test_tank_mates.gd`, `tests/test_use_side.gd` und allen früheren Prüfungen. Nicht gemessen: wie flüssig ein volles
Becken auf dem Handy läuft.

## Phase 4

![Gehege](bilder/meerschweinchen_gehege.png)

![Neugierig auf den Hamster](bilder/meerschweinchen_neugier.png)

- **Modell:** dreifarbig, 291 lange Haarsträhnen als eigene Flächen über kurzem Unterfell; am längsten an Seiten und Hinterteil.
  52 Knochen, 58 Animationen, neu dabei: Hochrecken, Quieken, Heu zupfen, Freudensprünge. Quelle: `blender_src/guinea_pig/`
- **Gehege:** gut zweieinhalb mal anderthalb Meter, oben offen, mit Häuschen, Heuraufe, Tunnel, Näpfen, Spielzeug und Einstreu
- **Shop:** 350 Münzen; 23 Artikel nur für sein Gehege (12 bis 320 Münzen)
- **Pflege:** Füttern, Trinken, Streicheln, Bürsten, Heu, Spielen, Einstreu, Schlafen; sechs Bedürfnisse wie bei den anderen
- **Hamster:** zuschauen, auf Töne reagieren, an die Seite zu ihm laufen; getrennte Gehege, kein gemeinsamer Einzug
- **Freundschaft:** eigene Begegnungen mit Hamster, Fuchs, Papagei und Aquarium
- **Namen:** erscheinen nur noch beim Darüberfahren oder Antippen
- **Nebenbei behoben:** Steht ein Napf eng, sucht sich das Tier keinen Platz mehr außerhalb des Geheges (`cage_feeding.gd`)
- **Goldfisch:** rückt bei der Freudenrolle rechtzeitig von der Scheibe ab, statt zurückzuspringen (`pet_swimmer.gd`)
- **Kamera:** lässt sich im Zimmer etwas weiter herauszoomen, damit alle Bereiche ins Bild passen

Geprüft mit `tests/test_guinea_pig.gd`, `tests/test_guinea_home.gd` und allen früheren Prüfungen. Nicht gemessen: Bilder pro
Sekunde auf dem Handy.

### Zwischenschritt: schneller Einzug (Prototyp 32)

- **Ursache:** Der Tier-Shop fragte für jede Karte nach Platz und lud dafür jedes Tiermodell; das Fenster baute sich je Kauf elfmal
  neu auf. Ein Tippen auf „Kaufen“ dauerte auf dem Entwicklungsrechner 6,5 Sekunden, jetzt 0,2
- **Modelle** stehen in `AnimalData.scene_path` und laden erst beim Einzug, im Hintergrund (`pet_loader.gd`)
- **Anzeige** „… zieht gleich ein“ (`moving_in.gd`), bis das Gehege fertig gezeichnet ist; bezahlt wird erst danach
- **Fische** kreisen nicht mehr endlos um ein Ziel, das zu dicht neben ihnen liegt (`pet_swimmer.gd`)

Geprüft mit `tests/test_loading.gd`. Auf dem Handy nicht gemessen.

## Phase 5

![Katzenecke](bilder/katzenecke.png)

![Klettern, Kratzen, Schlafen, Spielen](bilder/katze_klettern.png)

- **Modell:** silbergrau getigert mit grünen Augen, Fell, Wimpern und Mund wie beim Polarfuchs, eigenes Skelett, 65 Animationen;
  neu dabei: Liegen, Einrollen, Schleichen, Springen, Klettern, Kratzen, Treteln, Tatzeln, Schnurren und Miauen. Quelle:
  `blender_src/cat/`
- **Katzenecke:** 3,4 mal 3 Meter Podest am zweiten Fenster, ohne Zaun; die Katze verlässt es nicht, und der Papagei landet dort nicht
- **Shop:** 420 Münzen; 24 Artikel nur für die Katzenecke, alle Möbel lassen sich aufstellen und wieder wegräumen
- **Klettern:** auf Kratzbäume, Fensterliege und Kletterwand Stufe um Stufe, am Kletterstamm hinauf; oben sitzen, liegen, schlafen
- **Pflege:** Füttern, Trinken, Streicheln, Bürsten, Spielen, Kratzen, Klettern, Schlafen; sechs Bedürfnisse wie bei den anderen
- **Nachbarn:** beobachtet Papagei, Goldfisch, Hamster, Meerschweinchen und Fuchs von ihrer Ecke aus und antwortet auf Töne;
  gejagt wird nur Spielzeug
- **Freundschaft:** sieben eigene Begegnungen, jeder bleibt dabei in seinem Bereich
- **Für alle Tiere:** Worum man ein Tier bittet, lässt es nicht mehr für einen kleinen Schluck Wasser liegen (`pet_brain.gd`)

Geprüft mit `tests/test_cat.gd`, `tests/test_cat_home.gd` und allen früheren Prüfungen. Nicht gemessen: Bilder pro Sekunde auf
dem Handy.

### Zwischenschritt: Farbwahl für die Katze (Prototyp 34)

![Farben aussuchen](bilder/katze_farben.png)

- **Auswahl:** acht Felle (Silber getigert, Rot getigert, Braun getigert, Schwarz, Schwarz-weiß, Schneeweiß, Glückskatze, Siam) und vier
  Augenfarben (Grün, Blau, Bernstein, Braun), frei kombinierbar. Sie steht im Namensfenster beim Einzug
- **Später ändern:** „Name und Farben“ unter Meine Sachen → Tiere und in der Freunde-Ansicht; das Kreuz stellt die alte Farbe wieder her.
  Alte Spielstände bleiben silbern
- **Bilder** auf Knöpfen und Karten zeigen die Katze in ihren Farben
- **Technik:** Das Modell der Katze ist unverändert, je Fell gibt es nur eine weitere Textur. Polarfuchs und alle anderen Tiere sind
  unberührt; die Auswahl erscheint bei jedem Tier, in dessen Daten `coats` stehen
- **Behoben:** Lag die Spielmaus zwischen Näpfen und Tunnel, blieb die Katze in etwa einem Drittel der Fälle davor stehen. Die Wegsuche
  nimmt jetzt auch enge Lücken, wenn es sonst keinen Weg gibt (`room_map.gd`)

Geprüft mit `tests/test_cat_home.gd` (Teil 5) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Gameplay-Update: Spielzeug, Münzen, Tagesaufgaben (Prototyp 35)

![Die Katze fängt die Maus](bilder/spielen_katze_maus.png)

![Der Fuchs springt nach der Feder](bilder/spielen_fuchs_feder.png)

![Tagesaufgaben](bilder/tagesaufgaben.png)

- **Spielzeug führen:** Knopf „Spielen“, Spielzeug wählen, durchs Zimmer ziehen. Die Kamera steht dabei still; zwei Finger, Mausrad und
  rechte Maustaste drehen und zoomen weiter. Ring grün = darf hier liegen, rot = kein Platz. „Ablegen“, „Wegräumen“ oder Esc beenden,
  Antippen nimmt ein liegendes Spielzeug wieder auf
- **Fünf Spielzeuge:** Federangel, Ball (im Schwung loslassen = werfen), Spielzeugmaus (neu, 30 Münzen; kommt mit der Katze), Plüschfisch,
  Kuscheltier. Sie gehen über niedrige Möbel hinweg, um hohe herum und nie durch Wände
- **Tiere:** Katze und Fuchs beobachten, überlegen, jagen, springen, fangen und halten fest; das Meerschweinchen schnuppert und stupst;
  Hamster und Papagei schauen aus ihrem Zuhause zu. Jedes wählt aus mehreren Spielzügen, verliert nach ein bis zwei Minuten die Lust und
  bekommt sie nach gut einer Minute zurück. Jedes bleibt in seinem Zuhause: Die Katze spielt in der Katzenecke, der Fuchs im Zimmer
- **Münzen:** nur, wenn ein Tier wirklich mitmacht. Runde 5, Feder gefangen 3, Maus gefangen 5, langes Spielen 5 und 10, Training 5, Pflege 3,
  etwas entdeckt 10. Schnelle Wiederholung bringt immer weniger; höchstens 150 am Tag fürs Spielen und 60 für Pflege. Ein sehr hungriges
  Tier bringt nicht mehr als ein etwas hungriges, und was es sich allein holt, zählt nicht
- **Einmalig:** erste Begegnung 5, neue Freundschaftsstufe 10, Herz-Stufe 15 × Stufe, sechs besondere Erfolge 15 bis 25
- **Tagesaufgaben:** drei am Tag (10, 20, 30 Münzen) aus 19 möglichen, nur solche, die mit den eigenen Tieren und Spielzeugen gehen. Neu um
  Mitternacht; nicht Abgeholtes wird gutgeschrieben, Pausen kosten nichts
- **Behoben:** Bekam ein Tier im Laufen ein neues Ziel direkt vor den Füßen, liefen die Beine auf der Stelle weiter
  (`pet_walker.gd`). Beim Spielen konnte es dadurch hängen bleiben
- **Unverändert:** alle Tiermodelle und Animationen. Alte Spielstände behalten Münzen und Spielzeug

Geprüft mit `tests/test_toys.gd` (sechs Teile) und allen früheren Prüfungen. Läuft auf dem Handy laut Test flüssig.

## Kleine Tiere spielen mit (Prototyp 36)

![Der Hamster fängt die Nuss am Band](bilder/spielen_hamster_nuss.png)

![Der Papagei fliegt durch die Bänder](bilder/spielen_papagei_band.png)

- **Eigenes Spielzeug im Käfig:** Nuss am Band (25 Münzen, die erste kommt mit neuen Hamstern) und Rollkugel (30). Zu „Hamster“ gehen, „Spielen“,
  führen wie im Zimmer. Er flitzt hinterher, greift zu und nagt daran, rollt und stupst die Kugel
- **Eigenes Spielzeug in der Voliere:** Bänderangel (45, die erste kommt mit neuen Papageien) und Klapperkugel (35). Die Bänder folgen dem Finger auch
  nach oben. Er fliegt hindurch, zieht vom Sitzplatz aus daran und trägt sie ein Stück im Schnabel
- **Es bleibt drin:** Spielzeug und Tier verlassen Käfig und Voliere nicht; es geht um Haus, Rad und Stangen herum. Der Fuchs jagt es nicht.
  Fliegt der Papagei frei im Zimmer, sagt das Spiel, dass er erst heimkommen muss. Ein dösender Hamster wird dafür wach
- **Münzen, Lust, Speichern:** dieselben Regeln wie bei allem Spielzeug; drei neue Tagesaufgaben (jetzt 22)
- **Behoben:** Zwischen einem hohen Möbel und der Wand konnte geführtes Spielzeug ins Möbel rutschen, auch im Zimmer. Schnuppern und
  Stupsen gaben bisher keine Freude
- **Unverändert:** alle Tiermodelle und Animationen

Geprüft mit `tests/test_toys.gd` (siebter Teil) und allen früheren Prüfungen. Läuft auf dem Handy laut Test flüssig.

## Fische spielen mit (Prototyp 37)

![Der Goldfisch schwimmt durch den Ring](bilder/spielen_fisch_ring.png)

![Fische jagen Blasen](bilder/spielen_fisch_blasen.png)

- **Knopf „Spielen“ bei allen sechs Fischarten**, auch im Becken des Kampffischs. Zwei Spielzeuge, die man von oben ins Wasser hält; sie
  folgen dem Finger auch nach oben und unten
- **Schwimmring** (35 Münzen, der erste kommt mit neuen Aquarien): Die Fische nehmen Anlauf und schwimmen hindurch, auch zweimal oder mit
  Salto. Bei mehreren kommt einer nach dem anderen dran
- **Blasenstab** (40): Bunte Blasen steigen auf, schneller bewegt sind es mehr. Die Fische schwimmen hin und lassen sie platzen
- **Es bleibt drin:** kein Fisch und kein Spielzeug verlässt das Becken; abgelegt sinkt es langsam auf den Kies. Bei zwei Becken wandert es
  in das, das man gerade besucht
- **Münzen, Lust, Speichern:** dieselben Regeln wie bei allem Spielzeug; zwei neue Tagesaufgaben (jetzt 24)
- **Unverändert:** alle Tiermodelle und Animationen

Geprüft mit `tests/test_toys.gd` (achter Teil) und allen früheren Prüfungen. Läuft auf dem Handy laut Test flüssig.

## Garten-Update

Der Bauplan mit allen sechs Phasen steht in [GARTEN_PLAN.md](GARTEN_PLAN.md).

### Phase 1: Grundlagen (Prototyp 38)

![Aussuchen vor dem Kauf](bilder/aussehen_fenster.png)

- **Ein Fenster zum Aussuchen für alle Tiere** (`LookEditor`): vor dem Kauf, mit drehbarer 3D-Vorschau und Preis. Bezahlt wird erst danach.
  Die Katze ist als Erste umgezogen; später ändern geht über „Name und Farben“
- **Aussehen je Tier:** beliebig viele Bereiche (`LookPart`), gespeichert unter der Tier-ID. Alte Spielstände behalten ihre Farben
- **Welt aus Bereichen:** `WorldMap` verbindet Wohnzimmer und Garten durch `Doorway`; ein Tier läuft wirklich durch die Tür. Im Spiel wird
  das erst mit dem Garten benutzt

Geprüft mit `tests/test_world.gd`, `tests/test_cat_home.gd` (fünfter Teil) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Phase 2: Garten (Prototyp 39)

![Fuchs und Katze im Garten](bilder/garten.png)

![Treffen auf der Wiese](bilder/garten_treffen.png)

- **Garten hinter der Gartentür:** Wiese mit Hügel, Wege, Beete, Büsche, Bäume, Holzzaun, Teich und Schmetterlinge; sonnige und
  schattige Plätze. Der Knopf „Garten/Haus“ oder ein Tipp auf die Tür wechselt, die Kamera fährt durch die Tür
- **Fuchs und Katze gehen hinaus und kommen zurück**, auf Ruf oder selten von selbst, immer durch die Tür. Steht etwas davor, bleiben sie
  da und das Spiel sagt es
- **Was sie draußen tun:** Blumen anschauen, auf der Wiese liegen, Schmetterlingen folgen, toben, am Teich trinken, zusammen spielen
- **Einrichten:** 21 Sachen im Shop, darunter Hundehütte, Kletterstämme, Kratzstamm, Tunnel, Tränke, Futterstelle, Bank und Pflanzen.
  Bank, Blumenkasten und Gartenball sind von Anfang an da
- **Spielzeug:** Gartenball und Knochen gehören in den Garten; was draußen liegt, bleibt dort
- **Gemeinsam:** Münzen, Inventar, Freundschaften, Namen und Speichern. Alte Spielstände bekommen den Garten dazu
- **Behoben:** Tiere bremsen beim Spielen nicht mehr in ein Möbel hinein, und niemand dreht mehr mitten im Tunnel um
- **Unverändert:** alle Tiermodelle und Animationen

Geprüft mit `tests/test_garden.gd` (fünf Teile) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Phase 3: Australian Shepherd (Prototyp 40)

![Australian Shepherd im Garten](bilder/aussie.png)

![Aussehen aussuchen](bilder/aussie_aussehen.png)

![Parcours, Apportieren und Tricks](bilder/aussie_parcours.png)

- **Eigenes Modell** aus der Werkstatt des Polarfuchses: dichtes Fell, buschige Rute, Klappohren, 69 Bewegungen
- **Aussehen vor dem Kauf:** 13 Fellfarben, darunter Blue Merle, Red Merle und Tricolor, drei Arten von Merle-Flecken, sechs Bereiche
  einzeln färbbar, sechs Augenfarben, links und rechts getrennt. Später änderbar, je Hund gespeichert
- **Wohnt im Garten:** Blockhütte, Kuschelbett, Näpfe, Spielzeugkorb, Hürde und Slalom bringt er mit; Sprungreifen, Tunnel, Podest,
  Wurfscheibe und Futter gibt es im Shop unter „Hund“. Bis zu drei Hunde teilen sich den Garten
- **Apportieren:** Er rennt dem geworfenen Ball oder der Wurfscheibe nach und bringt sie im Maul zurück. Manchmal holt er selbst ein
  Spielzeug aus dem Korb
- **Parcours:** Er läuft alles ab, was auf der Wiese steht
- **Tricks:** Sitz, Pfote, Gib Laut, Männchen, Rolle, Tanzen. Sie brauchen Übung und bleiben dann für immer
- **Wesen:** hütet Fuchs und Katze in weitem Bogen, dreht Runden am Zaun, bellt, hechelt, legt den Kopf schief. Elf eigene
  Begegnungen mit den anderen Tieren, drei neue Tagesaufgaben
- **Unverändert:** alle anderen Tiermodelle und Animationen

Geprüft mit `tests/test_aussie.gd`, `tests/test_aussie_home.gd` (sechs Teile) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Phase 4: Pony (Prototyp 41)

![Pony auf seiner Weide](bilder/pony.png)

![Aussehen aussuchen](bilder/pony_aussehen.png)

![Führen und Treffen am Zaun](bilder/pony_fuehren.png)

- **Eigenes Modell** aus der Werkstatt des Polarfuchses: kleiner runder Körper, große Augen, dichte Mähne und Schweif, Hufe
- **Aussehen vor dem Kauf:** zehn Fellfarben, darunter Palomino und zwei Schecken; Mähne, Schweif, Abzeichen im Gesicht, weiße Beine und
  Augen einzeln. Später änderbar, je Pony gespeichert
- **Eigene Weide** hinter dem Gartenzaun mit Torbogen, Pferdestall, Trog, Wasserfass, Heuraufe, Hindernis und Kratzpfosten. Unterstand,
  Strohbett, Blumenhindernis, Futter, Kardätsche und mehr gibt es im Shop unter „Pony“
- **Führen:** Halfter und Strick, leuchtende Hufspuren zeigen den Rundweg durch den Garten, drei goldene Hufeisen liegen an der Strecke.
  Möbel auf dem Weg werden umgangen
- **Verhalten:** grast, zupft Heu, geht, trabt, galoppiert, springt, wiehert, schnaubt, scharrt, scheuert sich, schläft im Stall, spielt Fußball
- **Freunde:** Andere Tiere besuchen es am Zaun. Niemand wechselt die Seite. Tiere, die nie in den Garten kommen, hören es nur
- **Reiten** gibt es nicht, der Weg ist aber so gebaut, dass es später dazukommen kann
- **Unverändert:** alle anderen Tiermodelle und Animationen

Geprüft mit `tests/test_pony.gd`, `tests/test_pony_home.gd` (sechs Teile) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Phase 5: Schlange (Prototyp 42)

![Schlange auf dem Kletterast](bilder/schlange.png)

![Aussehen aussuchen](bilder/schlange_aussehen.png)

![Unter der Wärmelampe](bilder/schlange_waerme.png)

- **Eigenes Modell** aus der Werkstatt des Polarfuchses: große Augen, runder Kopf, echtes Schuppenrelief. Der Körper folgt dem Weg des Kopfes
- **Aussehen vor dem Kauf:** acht Grundfarben, fünf Muster, acht Musterfarben, vier Augenfarben. Später änderbar, je Schlange gespeichert
- **Terrarium** mit warmer und kühler Seite: Höhle, Wärmelampe, Kletterast, Wasser- und Futterschale, Steine, Farn und Sand gehören dazu.
  Weitere Höhlen, Äste, Schalen, Pflanzen, Deko und Bodengründe gibt es im Shop unter „Schlange“
- **Wärme** als neues Bedürfnis: Lampe einstellen, dann sonnt sie sich. Zu kühl oder zu heiß macht nichts kaputt, sie fühlt sich nur weniger wohl
- **Verhalten:** schlängelt sich, klettert und ruht auf dem Ast, sonnt sich, züngelt, richtet sich auf, frisst, trinkt, schläft in der Höhle
- **Futter** ohne lebende Tiere: Wachteleier, Futterröllchen, Sternkekse
- **Freunde:** Sie schaut den anderen durch die Scheibe zu und begegnet ihnen nur durchs Glas. Zwei Schlangen teilen sich seit Prototyp 47 ein Terrarium
- **Unverändert:** alle anderen Tiermodelle und Animationen

Geprüft mit `tests/test_snake.gd`, `tests/test_snake_home.gd` (fünf Teile) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

### Phase 6: Alles zusammen (Prototyp 43)

- **Neue Prüfung** `tests/test_everything.gd` (fünf Teile): so viele Tiere, wie der Shop erlaubt, leben zugleich im Haus und im Garten. Geprüft
  werden ihre Grenzen, Sprünge, Hängenbleiben, Begegnungen, jeder Gegenstand im Shop, Laden, alte und beschädigte Spielstände
- **Behoben:** Mit weiteren Fischen im Becken wurde beim Blick in den Garten ein Teil des Zimmers nicht ausgeblendet
- **Schneller:** Mimik, Blicke und Nachschwingen ruhen bei Tieren, die nicht im Bild sind (`Pet.is_in_view`); der Körper der Schlange wird
  von weitem seltener neu gelegt
- **Unverändert:** alle Tiermodelle und Animationen

Auf dem Handy nicht gemessen.

### App kleiner (Prototyp 44)

- **Modelle:** `tools/pack_scenes.gd` packt sie vor dem Export in einem Stück statt in Häppchen von 4 KB (82 auf 55 MB). Der Inhalt bleibt
  bit-genau gleich, auch bei Polarfuchs und Hamster
- **Bilder:** Symbole und Farbbilder der Tiere mit Qualität 0,95 (52 auf 42 MB). Ausgenommen: Polarfuchs, Hamster, Augen und alle
  Normal-Texturen, sie bleiben verlustfrei

### Begrüßung (Prototyp 45)

- Gerufene Tiere kommen im Zimmer mitten ins Bild und bleiben 2,4 m von den Wänden weg (`PetWorld.spot_near_player`). Vorher lief der
  Polarfuchs beim Start bis an die ausgeblendete vordere Wand, weil die Kamera dahinter steht

### Feinschliff (Prototyp 46)

- **Shop und Meine Sachen:** gleich groß, Abteilungen in eigener Zeile, die Karten füllen die Breite (auch auf 16:9)
- **Viele Tiere:** Die Tierleiste rückt zusammen; der Hinweis rutscht darunter, statt den Shop-Knopf zu verdecken
- **Besuch im Gehege:** Ein Gehege, das davor steht, wird blass und sein Inhalt verschwindet so lange (`SeeThrough._covering`)
- **Halt gilt immer:** Wer genau beim Losrennen angehalten wurde, lief ohne Ziel geradeaus weiter, auch in Möbel
  (`PetWalker._will_move`)
- **Kleinigkeiten:** Knöpfe rechts gleich breit; der Einrichten-Hinweis verschwindet mit „Fertig“

### Zwei in einem Zuhause (Prototyp 47)

- **Platz für zwei:** Hamster, Meerschweinchen, Papageien und Schlangen teilen sich Käfig, Gehege, Voliere oder Terrarium
  (`HabitatData.places`). Eine dritte Schlange braucht ein zweites Terrarium, höchstens vier sind möglich
- **Aufbau:** Das zweite Tier ist ein normales `Enclosure`, das Möbel, Futter und Größe vom ersten mitbenutzt (`Enclosure.shares`,
  `move_in_with`, `settle`). Name, Bedürfnisse, Freundschaft und Kunststücke hat jedes für sich
- **Rücksicht:** Laufrad, Häuschen, Heu, Tunnel, Schaukel, Ast und Lampe benutzt immer nur eins (`PetWorld.usable`, `is_taken`); am Napf
  sitzen sie sich gegenüber oder eins wartet abseits (`place_at`, `waiting_spot`); unterwegs gehen sie umeinander herum (`_keep_apart`)
- **Gemeinsam:** Einstreu, Lampe und Volierentür gelten für beide. Papageien fliegen einzeln oder zu zweit hinaus
- **Bett:** Das zweite Tier bringt einen Schlafplatz mit (`mate_brings`). Passt er nicht hinein, liegt er bei „Meine Sachen“
- **Alte Spielstände:** Wer schon zwei Terrarien hat, behält beide
- **Noch offen:** Ein Hund, der im Garten rennt, ist kurz nach dem Besuchen manchmal nicht im Bild (auch schon in Prototyp 46)

Geprüft mit `tests/test_two_homes.gd` (fünf Teile) und allen früheren Prüfungen. Auf dem Handy nicht gemessen.

## Architektur in Kürze

| Teil | Wie es weitergeht |
|---|---|
| `PetHome` / `Enclosure` | je Tier ein Zuhause; Meerschweinchen und Katze benutzen dasselbe |
| `PetFlyer`, `FlightMap` | fliegen in Voliere und Zimmer; jedes Möbel mit `perches` ist ein Landeplatz, auch für spätere Vögel |
| `PetClimber` | springt und klettert auf jedes Möbel mit `perches`; ein Tier braucht dafür nur `climbs = true` und die Clips |
| `PetSlither`, `SnakeBody` | schlängelt und klettert auf Äste; der Körper folgt dem Kopf (`AnimalData.slithers`) |
| `Terrarium`, `HabitatData.each_own` | Wärmelampe; jedes Tier mit eigenem Möbel |
| `Aquarium`, `TankMate` | ein Becken mit mehreren Bewohnern; `PetHome.host()` und `inmates()` gelten für jedes Tier |
| `PetBook`, `Relationships` | arbeiten nur mit IDs, brauchen für neue Tiere nichts |
| `ToyData`, `PlayStyle`, `PlayMove` | ein Spielzeug und wie jede Tierart damit spielt; neue brauchen nur `.tres`-Dateien |
| `ToyGuide`, `ToyGround`, `LooseToy` | Hand, Boden mit Hindernissen, Bewegung des Spielzeugs |
| `PlayTime`, `ChaseToy`, `ChaseInWater` | wer etwas entdeckt und Lust hat; was es dann tut |
| `LookPart`, `PetLook`, `LookEditor` | Aussehen: was man aussuchen kann, wie es ans Modell kommt, das Fenster dazu |
| `WorldMap`, `Doorway` | mehrere Bereiche mit Türen; für die Tiere eine gewöhnliche `RoomMap` |
| `Outdoors`, `Outing`, `Garden` | welcher Bereich zu sehen ist; wie ein Tier hinausgeht (`AnimalData.goes_out`); Landschaft und Einrichtung |
| `GardenHome` | Tiere, die im Garten wohnen (`HabitatData.lives_outside`) |
| `CoatPainter`, `LookPortrait` | Fell aus Masken und Farben gemalt; Bild für den Knopf fotografiert |
| `WalkPath`, `Lead`, `LeadRope`, `LeadTrail` | Weg aus Punkten, Führen darauf, Strick, leuchtende Spuren |
| `RunCourse`, `PracticeTricks`, `TrickData` | Parcours aus beliebigen Stationen; Tricks üben |
| `OutdoorActivity` | was Tiere im Garten tun, für jede Tierart dasselbe |
| `Deeds`, `CoinBook`, `DailyTasks` | was geschah, was es wert ist (einzige Stelle, die Münzen verdienen lässt), Tagesaufgaben |
