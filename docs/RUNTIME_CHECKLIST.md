# Checklist delle verifiche in gioco (pendenti)

Da eseguire sul client Forever ufficiale (`_forever_`, annotare `GetBuildInfo()`;
le prove fino al 2026-10-22 sono sul beta `_classic_beta_`).
Dalla 1.0.0 JustAC non serve: disattivarlo durante le prove, così i
suggerimenti visibili sono solo quelli del motore interno. Il primo test del
2026-10-15 (0.2.0, con JustAC) ha coperto solo parte di B e D
(`TEST_REPORT.md`); con il motore interno nessuna di queste prove è stata
eseguita. Annotare per ognuna: data, build, personaggio (classe/livello),
esito, screenshot o log. Non stampare valori segreti.

Preparazione: copiare `dist/ForeverOneButton-<versione>.zip` in `AddOns`,
`/console taintLog 1`, `/reload`. Sul client ufficiale `taintLog` e
`scriptErrors` non restano salvati: ridarli a ogni sessione e controllarli con
`/run print(GetCVar("taintLog"), GetCVar("scriptErrors"))`.

## A. Caricamento e stati

1. L'addon compare nella lista AddOns come *Forever One Button* senza "out of date".
2. `/fob status`: `suggestions: ok`, con albero e contesto (es. `tree arms, context st`); su una classe senza lista: `missing (no priority list for this class)`, pixel nero.
3. Nessun errore Lua (`/console scriptErrors 1`) al login e dopo `/reload`.

## B. Celle e binding

5. Al login le celle si riempiono da sole con le spell del motore (`/fob status`: `autofill: on, ok`); tasti `SHIFT-1…` visibili sulle celle. Imparare una spell o un rango nuovo (o mettere una spell in barra): compare nella prima cella libera / nella stessa cella, nessuna altra cella si sposta. Dopo `/reload` e su un altro personaggio: celle proprie.
5b. Trascinare una spell dal libro su una cella: icona visibile, `/fob bindings` la elenca.
6. Bind di un tasto dalla finestra opzioni; premere il tasto fuori combattimento: la spell viene lanciata **una volta** (provare con `ActionButtonUseKeyDown` 0 e 1).
7. Click sinistro sulla cella: lancia; click destro: nessun effetto.
8. Tasto già legato a un'azione WoW: compare `!`; togliendo il tasto l'azione WoW torna attiva.
9. In combattimento: il tasto funziona; `/fob assign`, `/fob bind`, opzioni → rifiutati senza errori `ADDON_ACTION_BLOCKED`.
10. `/reload` in combattimento: nessun errore; dopo il combattimento i tasti funzionano e la riga promemoria compare.

## C. Motore e griglia

11. In combattimento contro un mob: la cella con l'azione in posizione 1 ha bordo oro e "1"; la striscia mostra albero, contesto e coda; le voci non pronte sono attenuate.
12. Azione suggerita non presente nella griglia: "--" e messaggio; nessuna cella oro.
13. Cambio talenti (più punti in un altro albero): `/fob status` mostra il nuovo albero; icone aggiornate, nessun errore.

## D. Pixel

14. Ingrandire uno screenshot: quadrato 8×8 (× UI scale) nella posizione scelta, colore pieno.
15. Confrontare il colore del quadrato nello screenshot con la tabella del README (es. cella 3 → `#2460E0`); nero senza suggerimento o con wait, bianco con suggerimento non associato.
15b. Fuori combattimento il quadrato è nero anche con un suggerimento visibile nella griglia; al primo colpo/aggro diventa il colore della cella; a fine combattimento torna nero subito.
15c. Con l'icona di interruzione, la colonna difensiva o il bordo viola visibili il quadrato segue solo la posizione 1 della coda.
16a. Log: `/fob log on`, combattimento premendo più volte la stessa spell suggerita (istantanea e con tempo di lancio), `/fob log show`, poi `/reload` e `python scripts/analyze_log.py`. Atteso: un fronte per ogni lancio riuscito, nessuno sotto 60 ms, `secret spell ID: 0`; se gli ID sono segreti non ci sono fronti (limite da segnalare). `/fob log off` alla fine.
16. Dopo aver lanciato l'azione codificata: breve nero (≥ 60 ms) visibile in una registrazione a ≥ 50 fps.
17. Spostare, scalare, nascondere la griglia: il quadrato non cambia; mettere la griglia sopra il quadrato: compare "grid covers the pixel!".
18. Cambiare UI scale del client: annotare la dimensione in pixel fisici (comportamento identico a HCOB).

## E. Secret values, taint, prestazioni

20. In combattimento e in istanza: nessun errore "secret value" nei log.
21. `Logs\taint.log`: nessuna voce che citi ForeverOneButton.
22. `/fstack` sul quadrato: nessun frame della griglia sopra di esso.
23. Prestazioni: con il profiler di addon del client annotare il costo medio di ForeverOneButton in combattimento.

## F. Motore interno (Guerriero, 1.0.0)

24. `/fob status` riporta albero e contesto corretti: albero con più punti (senza punti: default della classe); `context st` con un nemico, `cleave` con due, `aoe` con tre o più (nameplate attive).
25. Nessun ciclo di posture: Arms in Postura da battaglia non vede mai Postura difensiva in coda; Protection vede Postura difensiva solo finché non è attiva; nessuna alternanza nel log (`head`).
26. Carica fuori dalla mischia: con un bersaglio ostile oltre 8 m la Carica è in posizione 1; non viene riproposta nei 3 s dopo il lancio; in mischia non compare.
27. Senza nulla di pronto (rabbia esaurita) in combattimento: striscia "wait", pixel nero.
28. Il bersaglio lancia un incantesimo: icona di Pummel o Shield Bash a sinistra della griglia con il cast nell'angolo e il tasto; bordo rosso e "!" sulla cella; icona nascosta a fine cast; nessun cambiamento del pixel.
29. Burst: con Death Wish pronta in combattimento (Arms), la sua cella è in posizione 2 con bordo viola; non su un mob singolo non boss sotto il 20 %; `/fob feature burstCue off` lo disattiva.
30. Colonna difensiva: sotto il 50 % di salute in combattimento compaiono i difensivi (es. Last Stand, Shield Wall) a destra della griglia, bordo arancione e "D" sulla cella della prima voce pronta; sopra l'80 % fuori combattimento la colonna è nascosta.
31. Oggetto di cura: con una pozione di cura nelle borse una cella automatica la contiene; con una pozione migliore la cella cambia oggetto; dopo l'uso in combattimento la voce resta "in cooldown" fino alla fine del combattimento e la cella è desaturata con lo swipe dei due minuti.
32. Riga promemoria: fuori combattimento, con un elisir di forza o una pietra per armi nelle borse e nessun effetto di quella categoria attivo, compare sotto la striscia (il Guerriero non ha buff di classe nei dati); il clic lancia la spell o usa l'oggetto; nessun tasto la attiva; all'ingaggio la riga sparisce e riappare dopo il combattimento; nessun errore `ADDON_ACTION_BLOCKED`.
33. Dopo un combattimento con salute sotto il 70 %: la riga propone cibo (o una benda se non c'è cibo e non si è "Recently Bandaged"); mentre si mangia non viene riproposto.
34. Cooldown sulle celle (2026-10-19): dopo Bloodrage (o un'altra abilità con cooldown) la cella diventa subito desaturata con lo swipe e il suo numero di coda passa in grigio senza bordo; resta così fino alla fine del cooldown anche in combattimento; il GCD non desatura le altre celle. Senza rabbia sufficiente l'icona è blu, in postura sbagliata o con Execute non disponibile grigia. Dopo una pozione la cella oggetto è desaturata, con il numero di pezzi aggiornato.
35. Suggerimento evidente: la cella in posizione 1 ha bordo oro, "1" grande e glow pulsante; la prima icona della striscia è più grande e incorniciata; con "wait" nessun glow.
36. Bersagli immuni (2026-10-20): con il Paladino, Esorcismo non è mai proposto su bestie o umanoidi (cella grigia) ed è proposto su non morti e demoni; una spell rifiutata dal client con "Invalid target" non viene più proposta su quel tipo di creatura fino al /reload (riga `refused` nel log diagnostico).
38. Hamstring su un bersaglio in fuga (branch `feat/hamstring-fleeing`, 2026-11-06): con un Guerriero Arms o Fury sotto il 60, Hamstring ha una cella (verificato il 2026-11-06); quando un umanoide scappa ("%s attempts to run away in fear!" in chat) Hamstring è in posizione 1 per quel bersaglio, una volta per fuga, e sparisce dopo il lancio. Annotare la lingua del messaggio in chat (con un client non inglese conta qualsiasi emote del bersaglio sotto il 35 % di salute). Pendente: a livello 8 i mob morivano prima di scappare.
40. Coating delle armi con un tasto (branch `feat/weapon-coatings`, 2026-11-11): Ladro con due armi, Instant e Deadly Poison e una pietra nelle borse, nessun coating attivo. In Key Bindings > AddOns > Forever One Button assegnare "Apply the next weapon coating". Premendo il tasto, attendendo ogni volta la fine del lancio: Instant sulla mano principale, Deadly sulla secondaria, pietra sulla principale, pietra sulla secondaria (quattro pressioni, nessun clic sull'arma, nessuna finestra di conferma); veleno e pietra restano entrambi sulla stessa arma. Lo stesso dal pulsante della riga promemoria (tooltip con la mano). Durante il lancio il tasto non fa nulla; in combattimento non fa nulla. Da verificare in particolare: l'oggetto va sull'arma giusta con `target-slot` (se si apre il cursore di selezione, il meccanismo va cambiato), la mano secondaria letta da `C_Item.GetWeaponEnchantInfo(1)`, il tempo restante in millisecondi (a 5 minuti dalla fine, in gruppo, il veleno torna proposto).
42. Charge di Forever (1.2.7, 2026-11-20, dalla share di un altro giocatore): con un Guerriero che conosce la Charge 1240287 (/dump IsPlayerSpell(1240287)), la cella Charge viene assegnata, fuori mischia fra 8 e 25 metri Charge è in posizione 1 e dopo la Charge Defensive Stance aspetta circa 1,5 s. Se il proprio Guerriero conosce invece 100, annotarlo: il comportamento deve restare quello di prima.
43. Stun e fear (1.2.12, 2026-11-24): in battleground, quando si viene storditi, impauriti o charmati, il log ha `control|lost|loc` (o `full`) e la riga `head` con la `x`, nessun "Can't do that while stunned" o "while fleeing" durante il CC, `control|back` alla fine e la prima mossa subito dopo. Con root o slow il pixel continua.
44. Celle 21-30 (2026-11-25): in Layout & pixel portare le celle a 30: compare la terza riga, Cells & keys mostra 1-15 e 16-30, le celle 21-30 hanno CTRL-1...CTRL-0. Mettere una spell in una cella 21-30 e verificare che (a) premendo CTRL-n parta, (b) quando è in posizione 1 il pixel mostri il colore del secondo banco (riga `pixel|2x` nel log dell'addon).
45. Protection contro i giocatori (1.2.13, 2026-11-25): Warrior Protection in Defensive Stance, bersaglio giocatore in mischia, rabbia fra 10 e quella conservata + 10 (Tactical Mastery 10, talento Improved Tactical Mastery +15): Battle Stance in posizione 1, poi Hamstring, poi subito Defensive Stance; non più di una volta ogni 12 s; se il giocatore esce dalla mischia dopo il cambio, Defensive Stance dopo 2 s. Disarm in posizione 1 contro Warrior, Rogue, Paladin o Shaman con salute sotto il 60 %. Contro i mostri nulla cambia. Verificare con `/dump IsPlayerSpell(1310185), IsPlayerSpell(12295)` quanta rabbia conserva il personaggio.
46. Stun e fear, seconda correzione (1.2.14, 2026-11-26; il punto 43 è fallito nel log del 2026-11-25: nessuna riga `control`, 351 pressioni rifiutate): in battleground, durante stun, fear, incapacitate o sap il log ha `control|lost|<loc, full o refused>` e poi `control|back`; i rifiuti "Can't do that while stunned/fleeing/incapacitated" sono al più circa uno al secondo per la durata del controllo. Annotare quale fonte compare (`refused` da sola vuol dire che le due letture del client non rispondono su Forever). Con un root ("while frozen") il pixel continua.
47. Rifiniture 1.2.14 (2026-11-26): (a) vita critica con la pozione appena usata e una Healthstone su una cella: viene proposta la Healthstone; se il gioco risponde "Item is not ready yet" (cooldown condiviso, da annotare) non viene più proposta fino a fine combattimento, riga `refused|-<item>|cooldown`; (b) Rend rifiutato con "A more powerful spell is already active": riga `refused|6547|stronger-here`, Rend torna sugli altri bersagli; (c) Protection contro un giocatore con Heroic Strike in coda: Battle Stance aspetta il colpo; (d) due nemici con Rend su entrambi: tornando sul primo Rend non è riproposto finché dura.
37. Icona (2026-10-21): dopo un riavvio completo del client, nella lista AddOns della selezione personaggio "Forever One Button" mostra l'infinito dorato su fondo blu (`## IconTexture`, `Media/icon.tga`) invece del punto di domanda.

Esito al 2026-10-16 (Guerriero Fury livello 13, `TEST_REPORT.md`): 24, 25, 27,
32 (cibo), 33 verificati; 26 (Carica) visto nei lanci, non come suggerimento
in posizione 1; 28, 29, 30 non verificati (nessun incantatore, Death Wish non
appresa, nessuna pozione); 31 parzialmente (cella svuotata senza pozioni).

Esito al 2026-10-19: 34 e 35 verificati in gioco dal proprietario sulla build 1.1.0 ("funziona").

Esito al 2026-10-20: 36 verificato in gioco dal proprietario sulla build 1.1.1 ("funziona").

Esito al 2026-10-21: 37 verificato in gioco dal proprietario sulla build dell'icona, pubblicata come 1.1.2 ("funziona").

Esito al 2026-11-06, client ufficiale 1.60.1.70790, 1.1.5, Guerriero Arms
livello 7 (contesto `arms+leveling`, `st`),
log dell'addon (`scripts/analyze_log.py`), 11 combattimenti, 63 lanci:
- 3: nessun errore Lua (proprietario, `scriptErrors 1`).
- 16a: 36 lanci suggeriti (Heroic Strike 15, Rend 14, Thunder Clap 5,
  Battle Shout 2), nessuna cella visibile meno di 50 ms, nessuno stato del
  pixel sotto 20 ms; ID segreti 0. Nessun fronte dopo il lancio, come atteso
  dalla 1.1.5: la spell premuta è in attesa (`C_Spell.IsCurrentSpell`) e
  lascia il pixel prima del lancio. Le istantanee partono 25–150 ms dopo che
  il pixel le lascia (3 su 21 a 460–500 ms); Heroic Strike al colpo
  successivo (0,5–2,5 s). Lo script ora dà il verdetto su questo schema.
- 20: nessun ID segreto nei lanci (solo mondo aperto, non istanza).
- 21: verificata in mondo aperto. Con `GetCVar("taintLog")` e
  `GetCVar("scriptErrors")` a `1` (controllati in gioco), 27 combattimenti e
  138 lanci, poi `/reload` alle 21:44: `Logs\taint.log` non esiste, quindi
  nessuna contaminazione registrata. Nota: Forever non salva queste due
  impostazioni in `Config.wtf`; vanno date a ogni sessione.
- Rabbia al massimo con Heroic Strike grigio (segnalazione 1.1.5): non
  vista dal proprietario; il log non registra la rabbia.

Esito al 2026-11-07, client ufficiale 1.60.1.70862, 1.1.5 (ramo Hamstring),
Ladro livelli 1-10 (contesto `combat+leveling`, `st`), log dell'addon: il
buffer da 5000 righe teneva solo gli ultimi 76 minuti (dal livello 8 circa),
68 combattimenti, 480 lanci:
- 16a: 327 lanci suggeriti (Sinister Strike 279, Eviscerate 48), dal pixel
  al lancio mediana 96-115 ms, massimo 685 ms; ID segreti 0; verdetto OK.
- Eviscerate a 5 punti combo o con 2+ sotto il 20% di salute del bersaglio,
  come da lista; Minor Healing Potion suggerita 5 volte, bevuta 4.
- Slice and Dice (livello 10) mai suggerito né lanciato: da verificare.
  Verificato il 2026-11-08 (1.1.6, Ladro, 117 combattimenti): suggerito con
  1+ punti combo e buff assente, lanciato 107 volte.
- 2026-11-08: Slice and Dice compare durante il GCD subito dopo Sinister
  Strike e viene premuto durante il GCD (151 raffiche, 3081
  "Ability is not ready yet"); a fine GCD il pixel alterna Sinister Strike,
  Slice and Dice e nero ogni 50-100 ms e in 61 raffiche su 151 parte
  Sinister Strike. Causa da leggere nel log: dopo la 1.1.6 ogni riga `queue`
  dice perché ogni voce aspetta (`5171-res`, `1757-cd`...), riassunto da
  `scripts/analyze_log.py` ("readiness per spell").
  Causa trovata il 2026-11-08 (log inviato con /fob share, Ladro 13): la
  spell premuta durante il GCD resta "current" (in coda nel client), FOB
  la saltava e suggeriva la successiva (`5171-cur` -> head 1757), che
  premuta prendeva il posto di Slice and Dice nel client.
  Corretto: una spell in coda trattiene quelle sotto (`held`) per al
  massimo 1,5 s. Verificato in gioco il 2026-11-08: Slice and Dice
  lanciato 14 volte su 14 suggerimenti, nessun "Another action is in
  progress" e nessun Sinister Strike al posto di Slice and Dice.
- 5 momenti in cui Sinister Strike compare e sparisce ogni 50-150 ms per
  0,5-2,4 s prima di partire (pressione rifiutata dal gioco, motivo non
  registrato): dalla 1.1.6 il log registra `error` e `failed`.
- Hamstring sul bersaglio in fuga (Guerriero): pubblicato in 1.1.6 senza
  aver ancora visto un mob in fuga in gioco.
- 2026-11-14, log del 2026-11-13 (1.2.0, Ladro Combat, 168 combattimenti,
  durata mediana 6,5 s): 174 Slice and Dice contro 25 Eviscerate; Slice and
  Dice a 1 punto apriva quasi ogni combattimento e in 100 lanci su 174 il
  bersaglio moriva prima che il buff scadesse (44 entro 3 s); in circa 44
  combattimenti il bersaglio moriva con 2-4 punti non spesi (punti
  ricostruiti dai lanci: il log non li registra). Cambiato: Slice and Dice
  da 2 punti e con il bersaglio al 50% o più; Eviscerate a 5 punti, 3+
  sotto il 35%, 2+ sotto il 20% (`test_rogue_leveling`). Verifica in gioco
  da fare: rapporto Slice and Dice / Eviscerate e punti non spesi.
- 2026-11-14, richieste del proprietario (Ladro): dalla stealth Garrote
  (anche Combat), Cheap Shot quando il gioco rifiuta Garrote con "You must
  be behind your target" (trattenuto solo su quel bersaglio) o quando non
  è ancora appreso; Expose Armor solo su elite e boss, a 5 punti, una volta
  per 30 s; Gouge (e Blind) nel riempimento automatico come interruzione di
  riserva; Feint escluso (solo minaccia in gruppo). Il pixel solo in
  combattimento pubblica comunque l'apertura dalla stealth su un bersaglio
  attaccabile (richiesta dello stesso giorno). Le interruzioni (Kick,
  Gouge) con una cella passano davanti alla rotazione nel pixel, dopo la
  sola cura d'emergenza.
- 2026-11-14, log dello stesso giorno (74 combattimenti, durata mediana
  11 s): 52 Slice and Dice contro 29 Eviscerate, ma 26 Slice and Dice su 52
  ancora entro 9 s dalla fine del combattimento. Su scelta del proprietario
  Slice and Dice ora parte solo da 3 punti (sempre con il bersaglio al 50% o
  più). Visti in gioco: Garrote dalla stealth sul pixel, rifiuto "behind"
  seguito da Sinister Strike, Kick sul pixel (26 suggerimenti su 27 premuti;
  13 pressioni rifiutate con "Out of range."). Non ancora visti: Expose
  Armor su un elite, Gouge.
- 2026-11-14 sera, log 1.2.1 (75 combattimenti): Slice and Dice entro 9 s
  dalla fine 16 su 47, ancora 14 su 47 a 5 punti; i punti combo restano tra
  un combattimento e l'altro (ricostruzione dai lanci senza azzerarli).
  In stealth per Pick Pocket o Sap il pixel mostrava Garrote appena a
  portata. Scelte del proprietario: a 5 punti Eviscerate prima di Slice and
  Dice (Slice and Dice a 3-4 punti); dopo un Pick Pocket o Sap tentato su
  un bersaglio l'apertura non va sul pixel per quel bersaglio
  (`test_rogue_leveling`). Verifica in gioco da fare.
  Difensivi, rotazione fuori combattimento e promemoria restano suggeriti.
  Verifica in gioco da fare: Garrote alle spalle, Cheap Shot di
  fronte, cella di Gouge, Expose Armor su un elite.
- 2026-11-14 notte, log (91 combattimenti) girato con la 1.2.1: i file
  installati erano stati sostituiti dalla versione pubblicata, reinstallati.
  Garrote rifiutato "behind" 5 volte di fila senza essere trattenuto (il
  rifiuto non era stato registrato) e il mob attaccato. Ora il rifiuto
  "behind" trattiene la mossa fino al cambio di bersaglio anche se il GUID
  non è leggibile (log `refused|703|behind-noguid`, `test_rogue_leveling`).
  Verifica in gioco da fare.
- 2026-11-15, log Guerriero protection (15 combattimenti, 396 s): in attesa
  l'81% del tempo, quasi sempre per mancanza di rage; Heroic Strike mai
  lanciato (Sunder fino a 5 prende la rage); dopo il Charge la Defensive
  Stance arrivava 0,1 s dopo, prima di spendere la rage del Charge (3
  combattimenti, primo attacco a 1,1 s). Ora la Defensive Stance chiede
  meno di 5 di rage (`test_leveling`). Nessuna riga `interrupt`: il log non
  diceva se il bersaglio lanciava né perché Shield Bash restava fuori; ora
  la riga `interrupt` ha un quinto campo con il motivo (`72-use`,
  `72-range`, `none`, `noslot`...). Verifica in gioco da fare: stance dopo
  il Charge, Shield Bash su un incantatore.
- 2026-11-15, secondo log Guerriero (42 combattimenti, 865 s): 30 cast
  nemici; Shield Bash sul pixel 14 volte, riuscito 11; gli altri 16 senza
  rage (tutte le mosse in attesa di rage) o fuori combattimento. La Defensive
  Stance è arrivata ancora 13 ms dopo il Charge (2 volte): la rage letta era
  quella di prima del pull. Ora attende 1,5 s dopo il Charge; il motivo
  `res` separa "senza rage" da "non utilizzabile". Verifica in gioco da fare.
- 2026-11-15, richiesta del proprietario: in protection le mosse lasciano
  10 di rage per Shield Bash contro i tipi di creatura visti lanciare in
  questa sessione (`npc:<id>`), finché Shield Bash è pronto e usabile (scudo);
  gate `reserve` in `Engine/Gates.lua`, `bashRage` in `Data/Leveling.lua`
  (`test_leveling`). Nel log la mossa trattenuta appare come `-gate`.
  Verifica in gioco da fare: più cast interrotti, quanta attesa in più.
- 2026-11-15 pomeriggio, log 1.2.2 (113 combattimenti, 38 min): 88 cast
  nemici in combattimento, Shield Bash riuscito 35, suggerito ma bloccato
  dal GCD 7, in cooldown 40 (37 registrati come `res` perché la rage era
  controllata prima del cooldown: ordine corretto, `test_interrupts`),
  senza rage 4, fuori portata 2. Defensive Stance mai subito dopo il Charge
  (40 Charge). Revenge 146 su 196 finestre.
- 2026-11-15 sera, log 1.2.2 (50 combattimenti, 935 s, molti pack in aoe):
  Demoralizing Shout lanciato 94 volte, 54 entro 30 s dal precedente nello
  stesso combattimento: il debuff era contato per bersaglio e ogni cambio
  di bersaglio lo richiedeva (9 volte in un solo combattimento). Ora i
  debuff attorno al giocatore (`Dots.AREA`: Demoralizing Shout, Demoralizing
  Roar) valgono per tutto il pack fino alla scadenza o alla fine del
  combattimento (`test_queue`). Shield Bash: 12 cast nemici, 6 interrotti.
  Revenge 74 su 100 finestre. Taunt lanciato senza suggerimento di FOB.
- 2026-11-21, log 1.2.7 Guerriero protection (due sessioni, 48
  combattimenti, client 1.60.1.70959): 41 verificata e chiusa. Victory Rush
  in posizione 1 quattro volte, sempre sotto il 50% di salute, e lanciato
  quattro volte su quattro (una attesa di 1,5 s per il GCD);
  nessun "Out of range." o "Invalid target" per 402927, nessuna riga
  `refused|402927`. 42 non superata: Charge 1240287 lanciato senza suggerimento 15
  volte (13 il 2026-11-20), mai in posizione 1 in tutto il log (nessuna riga
  `head` di Charge). Causa: per un Guerriero `State.TargetWithin(8)` ha solo
  i riferimenti di Charge (25 m), Rend e Sunder Armor (5 m); fra 8 e 25 m
  risponde "non so" e il gap closer non parte mai. `test_queue` passava
  perché dava al Guerriero anche spell di altre classi (riferimento a 10 m).
  Probabilmente lo stesso motivo del 26 (Carica vista nei lanci, non come
  suggerimento, 2026-10-16). Da correggere.
- 2026-11-24: 42 corretta in 1.2.12 senza prova in gioco. Se il riferimento a
  8 m non risponde decidono i riferimenti di mischia (5 m); la Charge stessa
  esclude la fascia 5-8 m. `test_queue` ora prova anche i soli riferimenti
  del Guerriero. Da verificare in gioco (42).
- 2026-11-27 sera, due log 1.2.14 dello stesso Guerriero protection 29 in
  battleground (log condiviso delle 21:02, 73 combattimenti; log salvato
  delle 23:20, 76 combattimenti; client 1.60.1.71139; installazione uguale
  al repository):
  - 42 superata sulla griglia: Charge (1240288) in posizione 1 fuori dal
    combattimento 77 e 81 volte, lanciato 49 e 43 volte, 45 e 39 entro 1,5 s
    dalla proposta. Gli "Out of range." di Charge (132 e 98) sono pressioni
    oltre i 25 m, con Charge non proposto.
  - 44 superata per le celle 21 e 22: Disarm (CTRL-1) e Battle Stance
    (CTRL-2) in posizione 1 e lanciati, in tutto 39 e 182 volte.
  - 45 superata: Battle Stance 108 e 74 volte, mai a meno di 12,1 s dalla
    precedente; Hamstring subito dopo 82 e 59 volte, Defensive Stance di
    ritorno dopo 1,06 s (mediana). Senza Hamstring (bersaglio uscito dalla
    mischia) Defensive Stance torna comunque. Disarm 28 e 11 volte, solo su
    giocatori.
  - 46 superata: 98 e 41 episodi `control|lost` chiusi da `control|back`.
    Con gli stun compare quasi solo `refused` (64 e 9 episodi), un rifiuto al
    secondo: le due letture del client non rispondono agli stun su Forever.
    `full` compare 34 e 32 volte, con 3 rifiuti in tutto durante gli episodi.
    I rifiuti in più dentro un episodio sono Shield Block, non suggerito.
    "while frozen" (root): il pixel continua, come previsto.
  - 47 non esercitata: nessuna riga `refused|` in tutti e due i log.
  - Nuovo: Heroic Strike proposto con il bersaglio fuori mischia (Rend e
    Sunder Armor in `range`): 61 e 227 rifiuti "Target needs to be in front
    of you.", fino a 126 in 6,6 s. `IsSpellInRange` non risponde per gli
    attacchi sul prossimo colpo. Correzione sul branch
    `fix/heroic-strike-melee-range`: fuori dalla mischia aspettano
    (`range`), `test_queue`. Da verificare in gioco.
- 2026-11-28 17:38, log 1.2.15 (43 combattimenti in gruppo): la correzione
  non scatta. Nessuna riga `1608-range`; Heroic Strike pronto o in coda in
  52 righe con Sunder Armor e Rend in `range`. Seconda correzione in 1.2.16:
  basta un attacco di mischia conosciuto fuori portata.
- 2026-11-29 15:55, log 1.2.16 (42 combattimenti in gruppo, 46 minuti,
  Guerriero protection con Heroic Strike 11564): correzione verificata.
  Heroic Strike in `range` 164 volte e Cleave 122; con Sunder Armor o Rend
  fuori portata Heroic Strike è sempre `range` o `res`; nessun Heroic Strike
  rifiutato in tutto il log. Restano i rifiuti "Target needs to be in front
  of you." con il bersaglio in mischia ma alle spalle (Sunder Armor 90, una
  raffica di 60 in 9,3 s): non riguardano la distanza. "Item is not ready
  yet." (19) è un oggetto usato senza che fosse proposto.
- 2026-12-05, Revenge (1.2.18). Nei log del 3 e 4 dicembre (1.2.17,
  Guerriero protection in leveling, 53 combattimenti) Revenge era rifiutato
  13 volte con "You can't do that yet": proposto 5,0-6,2 s dopo l'ultimo
  lancio, quando il blocco, la schivata o la parata che lo abilita era già
  scaduto; fino a 3 rifiuti in 0,3 s prima che il client lo desse non
  usabile. Correzione in 1.2.18: dopo quel rifiuto la spell aspetta 1 s su
  ogni bersaglio, riga `refused|<id>|notyet`. Verificata nel log delle
  14:59 (1.2.18, 29 combattimenti, 28 minuti): un solo rifiuto, riga
  `refused|7379|notyet`, nessun'altra pressione di Revenge per 1,05 s
  (nel frattempo lanciati Shield Block, Sunder Armor e Cleave), poi Revenge
  di nuovo in posizione 1 e lanciato a +1,75 s. Chiusa. Il primo rifiuto
  resta: la finestra della schivata non si può leggere.
- 2026-12-07, Concussion Blow (1.2.19). Nei battleground del 7 dicembre
  (1.2.18, Guerriero protection) Concussion Blow non era in nessuna lista:
  premuto solo a mano, 5 volte. Aggiunto in 1.2.19 contro un giocatore
  sicuramente in mischia, su un mob solo se elite. Verificato nel log delle
  17:00 (circa 91 minuti di battleground): 60 lanci, uno ogni 45-50 s, cioè
  appena pronto. Chiusa.
- 2026-12-08, Concussion Blow sugli elite (1.2.20). Nel log di ARIANOLOVER
  (1.2.19, 70 minuti di PvE in gruppo) Concussion Blow mai proposto contro i
  mob: la seconda voce (elite) non era marcata `again` e la coda la
  scartava. Corretta in 1.2.20 con un test. Pubblicata senza prova in
  gioco; verificata nel log di ARIANOLOVER delle 14:56 (codice 1.2.20, 44
  combattimenti, 157 minuti): la voce elite compare dopo Revenge, pronta 3
  volte, proposta e lanciata 2 volte (192908, 193407); su mob normali
  sempre in attesa. Chiusa.
- 2026-12-08, buff più forte senza bersaglio (1.2.21). Nel log di
  ARIANOLOVER delle 17:14 (1.2.20, protection in gruppo, 53 minuti) Battle
  Shout rifiutato 149 volte con "A more powerful spell is already active",
  a raffiche ogni 0,1 s: l'attesa di 60 s valeva solo con un nemico
  attaccabile come bersaglio. Corretta in 1.2.21 (`Targets.Held` nella
  coda, anche per l'attesa breve di Revenge) con un test. Pubblicata senza
  prova in gioco: da verificare un solo rifiuto per minuto.
- 2026-12-09, nuova grafica delle finestre opzioni e condivisione
  (1.2.22): stile piatto scuro, interruttori al posto delle caselle, un
  solo pulsante "Set key" per cella con i link "Clear" e
  "Default"/"Unbind", impostazioni del pixel nel pannello "Pixel
  settings" della pagina Layout. Pubblicata senza prova in gioco (nuovo
  file `UI/Style.lua` nel TOC: riavviare il client, /reload non basta).
  Da verificare: testi leggibili e non tagliati su tutte e quattro le
  pagine, interruttori e -/+ che cambiano davvero le impostazioni, righe
  figlie attenuate con il genitore spento, cattura del tasto (anche
  rotella e tasti mouse 3-5), Esc e chiusura all'inizio del
  combattimento, pannello del pixel, finestra /fob share con le due
  caselle a riga singola (Ctrl+A / Ctrl+C) e "I sent it".
- 2026-12-09, warrior in leveling (1.2.24): Death Wish, Recklessness e
  le racial di danno (Blood Fury, Berserking, Elune's Light, Eureka!) solo
  nei combattimenti duri (elite o boss, giocatore, 2 o più nemici, bersaglio
  di 3 o più livelli sopra) e con il nemico in mischia; Sweeping Strikes
  per Arms con 2 o più nemici in mischia; Reckless Swings (Fury) con meno di
  10 di rabbia, salute sopra il 50 %, nemico in mischia e sopra il 20 %;
  Sunder Armor per Protection fino a 5 solo su elite o in gruppo, da solo
  contro un mob normale una volta. Gate nuovo `hard`, test
  `tests/test_warrior_burst.lua`. Pubblicata senza prova in gioco. Da
  verificare: Death Wish non proposto su un mob normale del proprio
  livello, proposto su un elite in mischia; Reckless Swings mai sotto metà
  salute; un solo Sunder sui mob normali da soli.
- 2026-12-09, tutte le classi (1.2.25): racial di danno in tutte le liste
  di leveling e cooldown lunghi (Adrenaline Rush, Rapid Fire, Bestial Wrath,
  Arcane Power, Combustion, Power Infusion) solo nei combattimenti duri
  (gate `hard`); gate nuovo `equip` (Shield Slam e Shield Block con lo
  scudo, Ambush con il pugnale); DoT non più scartati su un elite sotto il
  35 %; oggetto di cura saltato se `IsUsableItem` dice di no; Mage
  Fireball finché Frostbolt non è appreso; Shadow Word: Death solo sopra il
  40 % di salute; Enhancement Flame Shock solo in gruppo o su elite; Feral
  in Bear Form prima di Cat Form. Test `tests/test_class_tuning.lua`.
  Pubblicata senza prova in gioco. Da verificare: Feral 10-19 in Bear
  Form usa la lista dell'orso; pozione di livello troppo alto non proposta;
  Shield Slam non proposto senza scudo.
- 2026-12-09, distanze (1.2.26): `State.TargetWithin` incrocia i
  riferimenti degli incantesimi (Charge e Arcane Shot, che hanno una
  distanza minima, non provano più "oltre"), gli oggetti di riferimento di
  Forever (`C_Item.IsItemInRange`, 8149/15826 a 5 yd, 9606/9618 a 10 yd,
  non serve possederli), la distanza del duello (`CheckInteractDistance`
  indice 3, 8 yd su Forever) e la portata del colpo
  (`C_SwingTimer.IsTargetWithinSwingRange`); fonti in contraddizione:
  distanza sconosciuta. Warrior: Thunder Clap su un bersaglio fuori dalla
  mischia ma entro 8 yd (o in fuga), non entro 1,5 s da Charge/Intercept.
  Pubblicata senza prova in gioco; i valori delle fonti di Forever non
  sono stati misurati da noi. Da verificare: Thunder Clap su un mob che
  scappa appena fuori mischia e mai oltre gli 8 yd; Frost Nova / Arcane
  Explosion / Fire Nova proposti solo con i nemici vicini; nessun errore
  Lua.
  Verificata in gioco dal proprietario la sera del 2026-12-09 con il
  warrior (Thunder Clap sul bersaglio appena fuori mischia): funziona, nessun
  log salvato. Chiusa.
- 2026-12-10, tempo di recupero globale (non pubblicata, sul Mac dal
  commit di oggi): la cella resta nera finché al GCD mancano più della
  finestra di coda del client (`SpellQueueWindow`, 0,4 s di base); timer
  segreti: contati dall'ultimo lancio. Motivo: log del Mac di oggi, 1.751
  "Ability is not ready yet" su 1.065 lanci (Rend mostrata 34 ms dopo Sunder,
  rifiutata 7 volte in 1,1 s). Test `tests/test_pixel_global_cooldown.lua`.
  Da verificare: pochi "not ready" nel log (`analyze_log.py`), nessun
  rallentamento della rotazione (Shield Slam/Revenge subito a fine GCD),
  head con flag `g` nel log durante il GCD.
  Verificata in gioco sul Mac il 2026-12-10 (19 combattimenti, warrior
  Protection 41, 311 lanci): "not ready" da 1,86 a 0,29 per lancio, ritmo
  invariato (40 lanci al minuto, intervallo mediano 1,50 s contro 1,49);
  363 head con flag `g`; Rend e Sunder senza rifiuti. Restano Shield Slam
  (38), Shield Bash (25, le interruzioni non aspettano) e Revenge (19).
- 2026-12-11, rifiuti a tempo, errori contenuti, GCD senza colpi al
  turno (non pubblicata): (a) una spell rifiutata con "Immune"/"Invalid
  target" torna proposta su quel tipo di creatura dopo 2 minuti, su un
  giocatore dopo 12 s o a fine combattimento, e dopo un cambio di zona o
  d'istanza (riga `refused` nel log, poi di nuovo la spell); (b) con i
  timer segreti Heroic Strike o Auto Shot non allungano l'attesa del GCD
  (nessun flag `g` in più dopo di essi); (c) nessun errore Lua nella
  finestra del client; righe `fault|...` nel log e `errors in ...` in
  `/fob status` solo se qualcosa si rompe. Da verificare.
- 2026-12-24, log di ARIANOLOVER delle 16:24 (1.2.29, identica al
  repository; warrior Protection, 81 minuti, 63 combattimenti, 1.297
  lanci, verdetto OK). (a) A cavallo (1.2.29): 21 volte la coda passa a
  `mounted` e il pixel resta nero, nessuna pressione; mai visto a cavallo
  in combattimento. (b) Nessuna riga `fault`. (c) "Ability is not ready
  yet" 0,20 per lancio (0,29 il 2026-12-10). Restano Shield Bash (72,
  premuto durante il GCD: le interruzioni non aspettano), Revenge (61),
  Thunder Clap (47) e Shield Slam (36): queste tre sono date pronte da
  0,1 a 1,5 s prima della fine del cooldown reale (misurato dagli
  intervalli fra i lanci: Revenge 5 s, Shield Slam 6 s, Thunder Clap 6 s),
  anche senza GCD in corso. (d) Le 113 Charge fallite (fuori portata, a
  cavallo) non sono di FOB: mai proposte sul pixel. (e) Battle Shout mai
  rifiutato; non è detto che nel gruppo ci fosse uno Shout più forte, la
  verifica di 1.2.21 resta aperta.
- 2026-12-24, cooldown imparati e interruzioni con il GCD (1.2.30): dopo
  un rifiuto "Ability is not ready yet" fuori dal GCD la riga
  `learned|<spell>|<secondi>` e poi niente più rifiuti per quella spell
  (Revenge verso 5 s, Shield Slam e Thunder Clap verso 6 s); Shield Bash
  non più rifiutato durante il GCD, interruzioni ancora puntuali.
  Verificato il 2026-12-28 (log ARIANOLOVER, 181 min, 87 combattimenti,
  1.223 cast, install identico alla 1.2.30): rifiuti "not ready" su spell
  suggerite da 210 a 26 (Shield Bash 69 -> 0, Revenge 59 -> 4, Thunder
  Clap 44 -> 2, Shield Slam 36 -> 10); 38 righe `learned` (Revenge 4,76,
  Shield Slam 6,00, Thunder Clap 6,00, Concussion Blow 44,43). Difetto
  trovato: un rifiuto di Sunder 45,9 s dopo l'ultimo cast (non è una
  ricarica) è stato imparato come 8,99 s perché il tetto è il gap più breve
  visto, così Sunder è rimasto fermo circa 8 s dopo ogni cast per 5 minuti.
  Correzione da fare: non imparare quando il tempo dal cast supera già il
  gap più breve (la spell era pronta prima). Rifiuti "not ready" molto
  dopo il cast (Shield Slam 112 s e 200 s, Revenge 149 s) restano senza
  spiegazione; non vengono imparati (oltre 60 s). Log in
  local/logs/fob-2026-12-28-1203.lua.
- 2026-12-28, nessun cooldown imparato da rifiuti arrivati dopo il
  riutilizzo più breve visto (1.2.31): niente righe `learned` per Sunder e
  nessuna pausa di Sunder dopo il lancio (`11596-cd` assente).
  Verificato il 2026-12-31 (log ARIANOLOVER, 121 min, 58 combattimenti,
  1.489 cast, install identico alla 1.2.31): nessuna riga `learned` per
  Sunder, nessuna pausa (191 Sunder suggeriti). Rifiuti "not ready" su
  spell suggerite: 61 su 1.159 cast; circa 40 sono Shield Slam e Thunder
  Clap rifiutati a 6,00-6,07 s, un soffio dopo il riutilizzo più breve
  visto (6,00 s), quindi non imparati. Demoralizing Shout imparato 9,50 s
  (rifiuti a 6,0 e 9,25 s dal lancio): fermo circa 9 s dopo ogni lancio,
  innocuo (dura 30 s). Log in local/logs/fob-2026-12-31-1044.lua.
- 2027-01-01, rabbia in dungeon (1.2.32): nel log ARIANOLOVER del
  2027-01-01 (dungeon da protezione, 27 pull in 45 minuti) Heroic Strike
  era pronto nel 60 % delle letture, dietro Sunder Armor sempre pronto, e
  premuto 0 volte: la rabbia si accumulava. Con la 1.2.32, da 40 di rabbia,
  Heroic Strike (o Cleave) compare durante il GCD. Da verificare: cast di
  11566/11567 in gruppo, Sunder/Shield Slam/Revenge senza "Not enough
  rage" in più.
- 2027-01-02, cella 20 (1.2.33): con la doppia specializzazione
  (protezione + furia) la griglia di Dolcissimo-Cacao aveva 29 celle su 30
  occupate e Challenging Shout nella cella 20, che il pixel non nomina mai:
  mai suggerito. Con la 1.2.33 il riempimento automatico salta la cella 20
  e svuota la cella 20 automatica, spostandone l'abilità. 1.2.32 verificata
  nello stesso log (local/logs/fob-2027-01-02-1128.lua): Heroic Strike
  premuto 57 volte (0 il giorno prima), 8 "Not enough rage" tutti su Cleave
  nello stesso istante. Da verificare: cella 20 vuota, Challenging Shout in
  un'altra cella, abilità furia nuove (Berserker Stance, Whirlwind, Pummel,
  Intercept) con la loro cella.
- 2027-01-02, furia (1.2.34): log ARIANOLOVER delle 12:09
  (local/logs/fob-2027-01-02-b.lua, 26 minuti, 68 combattimenti in furia,
  1.2.33). Berserker Stance presa dopo ogni Charge; Intercept mostrato
  0,1-0,2 s dopo ognuno dei 7 Charge e premuto. Nel log delle 11:43
  Bloodthirst imparato 17,77 s da un rifiuto 0,13 s prima della fine del
  GCD con Sunder in coda. Con la 1.2.34 nessuno scatto nei 3 s dopo un
  altro scatto, e nessuna ricarica imparata finché il GCD non è finito.
  Da verificare: niente Intercept subito dopo Charge, nessun valore
  imparato per Bloodthirst sopra i 6 s.

Condivisione del log (`/fob share`, branch feat/share-log), 2026-11-08,
client 1.60.1.70862, Ladro 13 in locanda:
- Finestra: riga compressa con `C_EncodingUtil` (19.873 righe, 143 KB),
  incollata su trace.lucabottani.dev e ricevuta intera (analisi identica
  a quella del file).
- Promemoria in chat al rientro in locanda con il link [Share the log]; il
  link apre la finestra; "I sent it" ha tolto 19.887 righe e il log salvato
  è vuoto, `remindedAt` scritto.
- Correzione della spell in coda (`held`) verificata il 2026-11-08 (log
  condiviso, Ladro 13, 13 combattimenti): Slice and Dice parte in 14
  raffiche su 14 (prima 86 su 151, 61 volte Sinister Strike al suo posto),
  "Another action is in progress" 0 (prima 254). Restano gli "Ability is
  not ready yet": pressioni durante il GCD, non suggerimenti di FOB.
