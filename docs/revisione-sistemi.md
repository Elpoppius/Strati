# Revisione dei sistemi (16/12/2026)

*Nata dalla definizione di Fede del 16/12/2026: **Strati è un city builder storico-urbanistico con elementi politici*** ("ho trovato il motivo per cui il gioco si sta complicando più del dovuto"). Prospetto di Claude approvato da Fede alle 10:33 ("per me le tue proposte sono a segno"), con la semplificazione dei campi decisa da lui. Qui **D** = deciso da Fede, **P** = proposta di Claude da confermare nei dettagli. Vale per il prototipo (epoche 1 e 2) e per le carte dell'Antichità (`era-antichita.md`, `epoca3-proposte.md`, `epoca4-proposte.md`), che vanno rilette con questa regola.*

**La domanda per ogni sistema:** *è costruire la città, o serve a dare senso a ciò che si costruisce?* Se non è né l'uno né l'altro, si taglia o si nasconde. Il codice esistente non si butta: molti calcoli restano, ma escono dalla vista del giocatore o diventano automatici.

## 1. I riferimenti (D, Fede, 16/12/2026; "non 1:1, come moodboard")
| Riferimento | Cosa prendiamo | Cosa no |
|---|---|---|
| **Cities: Skylines** (gameplay) | si tracciano le strade e le zone, la città cresce da sola dentro le zone, i servizi coprono un raggio, la città si legge con le mappe | la scala da metropoli fin dall'inizio |
| **Caesar** (gameplay) | le case **migliorano** se hanno vicino i servizi: crescere e abbellire è la ricompensa; filiere semplici e leggibili | la micro-gestione dei portatori |
| **Tropico** (gameplay) | gruppi che reagiscono a ciò che costruisci e decidi, e lo dicono | la crisi permanente, le elezioni ogni pochi anni |
| **The Witcher** (politica, idea di Fede) | le azioni definiscono la tua politica; scelte con conseguenze **differite**; nessuna barra da inseguire; "non deve essere una rincorsa alla crisi" | — |
| **Age of Empires** (grafica) | la linea grafica attuale "mi soddisfa"; da verificare sugli edifici più complessi | — |

## 2. Il ciclo di gioco (D)
1. **Costruisci:** tracci strade e isolati, segni le zone (abitare, campi, botteghe), posi servizi ed edifici.
2. **La città risponde:** arrivano famiglie, le case e i campi salgono di livello dove le condizioni sono buone, le strade si riempiono.
3. **La storia apre e chiude:** le tappe portano strumenti e stili nuovi, gli eventi soglia cambiano epoca; pochi eventi, con i presagi.
4. **La politica tiene il conto:** ogni scelta lascia un segno, e i segni decidono chi governa, chi chiede cosa e come la città sarà ricordata.

## 3. La politica "alla Witcher" (D nei principi, P nei dettagli)
- **Niente indicatori da tenere alti.** La città ha **tre tendenze**, che nascono solo da ciò che fai e si leggono come carattere, non come obiettivo:
  - **chi decide:** pochi ↔ molti;
  - **verso fuori:** chiusa ↔ aperta;
  - **di che cosa vive:** terra · commercio · sacro.
- **Cosa decidono:** la forma di governo alle soglie, quali edifici e varianti si aprono, cosa chiedono i gruppi, l'aspetto della città e il giudizio della cronaca a fine epoca ("la città dei mercanti", "la città del tempio").
- **Cosa le muove (P):** ogni edificio, zona, politica e decisione ha un piccolo peso sulle tendenze (un granaio comune verso "molti", la casa del capo verso "pochi", un approdo e lo scambio verso "aperta" e "commercio", il santuario verso "sacro"). Il peso si mostra nel pannello "Conseguenze" quando si posa.
- **Conseguenze differite (P):** una scelta di oggi semina un evento che torna fra 50 e 200 anni. Chi affida la guerra a un capo, un secolo dopo vede la sua casata chiedere il potere; chi apre ai forestieri, più avanti vede nascere il loro quartiere; chi demolisce il luogo sacro lo ritrova nella memoria. Ogni semina si scrive nella cronaca, così il ritorno si capisce.
- **Gruppi:** due o tre per epoca (villaggio: anziani, famiglie, sacerdote; poi quelli dell'epoca). Reagiscono a ciò che costruisci e lo dicono (pannello "Conseguenze", "Rapporti di forza"). **Il consenso è una lettura sola.**
- **Consenso basso rallenta, non distrugge (D, "non una rincorsa alla crisi"):** cantieri più lenti, meno famiglie che arrivano, case che non salgono di livello. La crisi vera (abbandono, colpo di mano) arriva solo se lo si ignora a lungo, con avvisi prima.
- **Decisioni:** poche e grandi, quasi solo alle soglie e alle tappe. Il ritmo resta meditativo.

## 4. Le cose che migliorano con le condizioni (D per i campi, P per le case)
Lo stesso principio per case e campi: **esistono, non si consumano, rendono e crescono secondo le condizioni attorno**. Le condizioni si vedono sulla mappa e dicono al giocatore cosa fare.

### 4.1 I campi (D, Fede, 16/12/2026: "il campo esiste, non si stanca, e rende in base alle condizioni, come il miglioramento delle case")
- Un campo non si stanca: **via la fatica dei campi, il maggese, la terra che si consuma e il crollo** che ne veniva (voce J.8).
- Rende secondo **condizioni** (P):
  - **il suolo** (terra buona di pianura e dei terrazzi, argilla, gessi poveri);
  - **l'acqua** (vicino al fiume o a un canale rende di più, ma le piene lo rovinano per una stagione: il vantaggio con il suo rischio, come dai pilastri);
  - **l'accesso** (una strada o un sentiero vicino e il granaio a portata);
  - **la tecnica dell'epoca** (bastone, aratro, aratro di ferro, poi rotazione e così via);
  - **il letame** (un pascolo o un recinto del bestiame vicino).
- Tre o quattro **livelli di resa**, visibili sulla mappa (il colore e la fitta del grano) e su una mappa tematica "Resa dei campi". Come le case: si capisce subito perché un campo rende poco e cosa serve.

### 4.2 Le case (P)
- Tre o quattro livelli per epoca (capanna → casa → casa grande, poi le densità delle epoche dopo). Una casa sale se ha vicino **acqua** (pozzo, fontana), **sacro** (santuario, tempio), **commercio** (scambio, mercato), **strada**; scende se perde i servizi o se il consenso è basso a lungo.
- Il livello porta più abitanti e più prestigio, e si vede: è la ricompensa del costruire bene.

## 5. Revisione sistema per sistema
| Sistema | Esito | Perché e come |
|---|---|---|
| Fondazione, zone, campi, pascolo, edifici, demolizione | **tiene** (D) | È il costruire |
| Strade nate solo dal traffico | **cambia** (D) | Le tracci tu; il traffico le fa crescere di grado (sentiero → strada → lastricato) |
| Case e casali spontanei | **tiene** (D) | Come le zone: la città cresce da sola, con i livelli del § 4.2 |
| Servizi (pozzo, santuario, poi mercato, tempio, cisterna) | **rafforza** (D) | Raggio di copertura visibile; fanno salire le case |
| Campi: fatica, maggese, terra, crollo | **taglia** (D) | Sostituiti dalla resa per condizioni (§ 4.1) |
| Cibo | **semplifica** (D) | Filiera leggibile (campi, pascolo, pesca, caccia → granaio → case). Se manca la città rallenta; carestie rare e con causa chiara |
| Legna | **semplifica** (D) | Filiera per i cantieri (legnaia → catasta → cantieri); la risemina resta |
| Politiche "mandria" e "maggese" | **taglia** (D) | Non servono più senza la stanchezza |
| Pesce e selvaggina a riquadri | **semplifica** (D) | Una resa per luogo, senza conti nascosti |
| Metallo, attrezzi, armi | **semplifica** (D) | L'officina migliora la resa dei campi e la difesa |
| Scorrerie, piene, febbri | **tiene, più rari** (D) | Eventi con presagi e preparazione, come dai pilastri |
| Consenso a tre gruppi, eminenti e comuni, disuguaglianza, prestigio | **unisce** (D) | Due o tre gruppi per epoca, una lettura sola; la disuguaglianza si vede sulla mappa (case grandi e piccole) |
| Identità a quattro assi nascosti, deriva del governo | **diventa** (D) | Le tre tendenze del § 3, visibili |
| Politiche (oggi sette) | **riduce** (D) | Tre o quattro per epoca, ciascuna con un effetto sulla città che si vede |
| Decisioni (capo di guerra, mercanti, unione, stranieri…) | **diventa** (D) | Conseguenze differite (§ 3) |
| Tappe, soglie, presagi, tutorial | **tiene** (D) | Sono la storia |
| Antichità sulla carta (quattro gruppi, peso latente, favore dell'impero, debito, curatore) | **da rivedere** (D) | Con la stessa regola: tenere ciò che si costruisce e si vede |
| Grafica | **tiene** (D) | La linea attuale; verifica sugli edifici complessi |

## 6. Ordine di lavoro (P)
1. **Il ciclo base dell'epoca 1:** strade tracciate dal giocatore (con la crescita di grado dal traffico), campi con la resa per condizioni (via la stanchezza), case con i livelli e i servizi con il raggio. Mappe tematiche "Resa dei campi" e "Livello delle case".
2. **Cibo e legna come filiere** leggibili, carestie rare con la causa scritta.
3. **La politica:** tre tendenze, gruppi con una lettura sola, consenso che rallenta; le decisioni di oggi diventano conseguenze differite.
4. **L'epoca 2 con la stessa regola**, sistema per sistema (§ 5).
5. **Le carte dell'Antichità** riscritte con la stessa regola.
Ogni passo si prova con le proiezioni e i giocatori "umani"; i traguardi del ritmo (`era-origini.md` § 9) restano.

## 7. La voce R.1 nel dettaglio: il ciclo base dell'epoca 1 (D, 16/12/2026: Fede ha confermato il dettaglio e risposto alle domande del § 7.6)
Proposta di Claude, da confermare prima del codice. Parte da quello che il gioco fa già: molto c'è, va reso visibile e tolto il superfluo.

### 7.1 Strade
- **Oggi:** i sentieri li traccia già il giocatore (con l'anteprima); il traffico li fa diventare strade dall'epoca 2 (`_aggiorna_strade`). Le case e i campi vicino a un sentiero collegato rendono di più.
- **Proposta:** si tiene così. Si aggiungono: il **grado** di ogni tratto visibile sulla mappa e nella scheda (sentiero → strada battuta → strada); dall'epoca 2 la **strada tracciabile direttamente** (costa più legna, nasce già al secondo grado). La strada vicina diventa una delle condizioni delle case (§ 7.3).

### 7.2 Campi che rendono per condizioni (D nel principio)
- **Si toglie:** la fatica dei campi e dei pascoli, il bosco perso, la terra (0–100), il crollo, le politiche "maggese" e "mandria", il pannello "Terra", gli avvisi della terra, la texture della stanchezza. Il raccolto non si moltiplica più per `fattore_terra`.
- **Le condizioni** (oggi quasi tutte già nel calcolo della resa, ma nascoste):
  | Condizione | Da dove | Già nel codice |
  |---|---|---|
  | **Suolo** | la fertilità della mappa (terra di pianura e terrazzi buona, argilla media, gessi poveri) | sì (`fert`) |
  | **Acqua** | vicino al fiume o a una sorgente | sì (`acqua_qualsiasi`) |
  | **Accesso** | un sentiero collegato o una strada vicini, il granaio entro 400 m | in parte (sentiero e strada sì, granaio no) |
  | **Letame** | un pascolo, uno stabbio o il recinto del bestiame entro 200 m | oggi è un bonus unico per tutti i campi (`concime`): diventa **locale** |
  | **Tecnica** | la tecnica dell'epoca (bastone, aratro, aratro di ferro…) | sì (`resa_tecnica`) |
  E due cose dell'annata, che non sono livelli ma eventi: il **clima** (annate buone e cattive, siccità) e la **piena** (il campo allagato perde l'anno, poi il limo lo rende più fertile: il vantaggio con il suo rischio). La selvaggina che rovina i campi al margine del bosco si toglie (semplificazione) o resta come condizione negativa: **domanda per Fede**.
- **Quattro livelli di resa:** magro, discreto, buono, ottimo, secondo quante condizioni ha il campo e quanto è buono il suolo. Si vedono sul campo (il grano più fitto e più dorato) e sulla mappa tematica **"Resa dei campi"**. Clic su un campo: le cinque condizioni con un segno ✓ o ✗ e cosa manca ("lontano dal granaio", "niente letame vicino").
- Le famiglie continuano a dissodare da sole nella zona agricola: scelgono già la terra migliore, quindi dissodano dove il livello è più alto.

### 7.3 Case con i livelli
- **Oggi:** il modello della casa è scelto a caso (capanna tonda piccola o grande, casa lunga piccola, media o grande); nell'epoca 2 c'è la casa delle famiglie eminenti, che dipende dal prestigio.
- **Proposta:** i modelli che abbiamo diventano **i livelli**:
  | Livello | Epoca 1 (villaggio) | Epoca 2 (abitato) | Condizioni (P) |
  |---|---|---|---|
  | 1 | capanna tonda piccola | casa su impalcato piccola | appena arrivata |
  | 2 | capanna tonda / casa lunga piccola | casa su impalcato media | **acqua** vicina (fiume, sorgente; dall'epoca 2 il pozzo) e un **sentiero** collegato entro un lotto |
  | 3 | casa lunga media | casa su impalcato grande (da fare) | le due di prima più il **luogo sacro** (epoca 2: il santuario) e il **granaio** entro il loro raggio |
  | 4 | casa lunga grande | casa delle famiglie eminenti | le tre di prima più un **servizio dell'epoca** (epoca 2: lo scambio o l'officina) e una **strada** (epoca 2) |
- **Salire e scendere:** una casa sale di un livello dopo 10–20 anni con le condizioni; scende piano se le perde, o se il consenso resta basso a lungo (il consenso che rallenta, § 3).
- **Cosa dà il livello (P):** più prestigio e più attrattiva (arrivano più famiglie), e nel livello 4 le **famiglie eminenti**: si unisce così il sistema degli eminenti e dei comuni a quello dei livelli. La disuguaglianza si vede sulla mappa, come case grandi e piccole. Abitanti per casa: restano 5 per non rifare tutti i conti (**domanda per Fede**).
- **Mappa tematica "Livello delle case"**; clic su una casa: il livello, le condizioni ✓ / ✗, cosa le serve per salire.

### 7.4 Servizi con il raggio
- **Epoca 1:** granaio (400 m: serve campi e case), luogo sacro (300 m), acqua naturale (fiume e sorgenti, senza edificio). **Epoca 2:** pozzo (150 m, già oggi), santuario, granaio comune, scambio, officina.
- **Quando si posa un servizio:** l'anteprima mostra il cerchio del raggio e **quante case e quanti campi salirebbero di livello**, come in "Conseguenze".
- Il pannello "Conseguenze" aggiunge la riga "Case servite / campi serviti".

### 7.5 Cosa resta nascosto nel codice
- Il calcolo della resa resta quello di oggi (meno la terra): cambiano la presentazione (livelli, scheda, mappa) e il letame locale.
- I numeri del cibo vanno ritarati: togliere la terra alza la resa (la voce J.8 la abbassava del 5–25%). Prima le proiezioni (`divertimento.py`, `obiettivi.py`), poi i giocatori "umani"; i traguardi del ritmo restano.

### 7.6 Risposte di Fede (16/12/2026, 11:01) — D
1. **Selvaggina:** resta, come **condizione negativa** del campo (il campo al margine del bosco perde un livello finché la selvaggina c'è; la posta di caccia la tiene lontana).
2. **Livelli delle case:** quattro; il livello dà prestigio e attrattiva, **non** più abitanti per casa (restano 5).
3. **Famiglie eminenti = case al livello 4:** sì, i due sistemi coincidono.
4. **Strada tracciabile** direttamente dal giocatore dall'epoca 2: sì.

### 7.7 Fatto nel codice (16/12/2026; numeri di Claude, P)
- **Campi:** tolti la terra, la fatica, il crollo, le politiche Il maggese e Le mandrie, il pannello Terra e le loro schede del tutorial. Il letame concima solo i campi entro 200 m da un pascolo o dal recinto del bestiame (`_campi_letame`, fino a +20% con un capo ogni quattro campi concimati); il granaio finito (del villaggio o comune) fa rendere +5% i campi entro 400 m (`_campi_granaio`). Livello del campo (`livello_campo`) dalle condizioni: terra buona, acqua, via, granaio, letame (+1 col limo, −1 al margine del bosco con la selvaggina oltre 0,2); fino a una magro, due discreto, tre buono, quattro ottimo. Scheda con un clic sul campo (`Partita.dati_campo`), mappa **Resa dei campi (9)**, campo disegnato dal suo livello (magro polveroso e a chiazze, buono e ottimo più dorati). Scheda del tutorial "La resa dei campi" alla tappa dei 60 abitanti.
- **Case:** `livello_case`, `livello_possibile`, `condizioni_casa`, `_aggiorna_livelli_case`: si sale di un livello ogni 15 anni con le condizioni, si scende dopo 10 senza; con la legittimità sotto 35 non si sale. Livello 2: acqua (fiume, sorgente; nell'abitato anche il pozzo a 150 m) e via (sentiero, strada o centro entro 200 m); 3: luogo sacro o santuario entro 300 m e granaio entro 400; 4: una strada vicina e, nell'abitato, lo scambio o un'officina entro 300 m. Nell'abitato il livello 4 è delle famiglie eminenti: possono diventarlo solo le case che hanno tutto, poi le sceglie il prestigio (tetto di una su sei). Effetti: prestigio (+0,25 per livello sopra il primo), attrattiva (fino a +15), umore (+2 e +4 ai livelli 3 e 4, −3 a chi scende). Modelli: capanna tonda piccola → capanna tonda o casa lunga piccola → casa lunga media → casa lunga grande; nell'abitato casa su impalcato piccola → media → **grande** (modello nuovo, `casa_impalcato_grande` e `_b`). Riga Casa nella scheda della famiglia (livello, quando sale o scende, cosa le manca), mappa **Livello delle case (0)**, scheda del tutorial "Le case migliorano" alla tappa dei 100 abitanti.
- **Servizi:** con granaio, granaio comune, luogo sacro, santuario, pozzo, scambio e officina il cerchio tratteggiato mostra il raggio, e le Conseguenze hanno la riga **Serve** ("nel raggio di 400 m: 12 case in più e 30 campi").
- **Strade:** opzione **Strada** dello strumento Vie dall'epoca 2: il tracciato nasce già strada, anche sopra un sentiero, e costa 1 di legna ogni 40 m (`traccia_strada_da`); scheda del tutorial "Strade" con le tecnologie del metallo. Il grado intermedio (strada battuta) non è ancora disegnato.
- **Prove:** 12 verifiche superate; 24 partite brevi: abitanti finali in media 949 contro 978 (−3%: chi non mette il pascolo vicino ai campi perde il letame), carestie e pause uguali; campi magri dal 0 al 77% secondo il sito e il giocatore, ottimi fino al 73%. Proiezioni del divertimento invariate (tolti dal calendario il rischio del crollo e i suoi rimedi, messe le case che salgono e la scelta di una strada o di un servizio). Partite lunghe fino al 700 a.C. (profili fede e genere, 12): abitanti finali +8% (2184→2356 e 2257→2442), **carestie dimezzate** (28,5→10,3 e 19,5→10,5), livello medio delle case alla fine fra 2,3 e 3,0. La divisione in eminenti e comuni scatta ancora all'inizio dell'epoca 2 (l'officina e le strade danno subito il livello 4 alle case migliori): resta la scelta di Fede già aperta in `todo.md`. Foto: `docs/immagini/r1-resa-campi-16-12.jpg`, `r1-livello-case-16-12.jpg`.

## 8. La voce R.2 nel dettaglio: cibo e legna come filiere leggibili (D, 16/12/2026: Fede, 12:20, "le 4 proposte sono ok")
Proposta di Claude, da confermare prima del codice. Come per la R.1, molto c'è già: va mostrato come una catena (da dove viene, dove va, cosa manca) e va tolto quello che non è costruire.

### 8.1 Il cibo
- **La filiera in un pannello** (Cibo): a sinistra le entrate dell'anno per fonte (campi, animali, pesca, caccia), al centro le scorte con i mesi che coprono e il granaio, a destra le uscite (mangiato, guastato, macellato per passare l'inverno). Il saldo dell'anno in una riga ("+120: le scorte crescono", "−80: da tre anni si mangia più di quanto si raccoglie"). Oggi il pannello mostra solo campi, caccia e pesca: mancano gli animali, il guasto e il consumo.
- **Gli interruttori delle fonti** (agricoltura, caccia, pesca accese o spente) **si tolgono**: spostano braccia senza costruire niente. Le braccia vanno da sole dove c'è lavoro; il giocatore sceglie le fonti costruendo poste, capanni, pascoli e campi. **Domanda per Fede.**
- **Caccia e pesca con una resa per luogo** (D nel principio, § 5): il riquadro di bosco o di fiume ha un livello come i campi (ricco, medio, scarso), detto alla posa della posta o del capanno e nella loro scheda; troppe poste o capanni vicini lo impoveriscono, a riposo si riprende. I conti a riquadri restano sotto, ma non si leggono più come numeri.
- **Carestie rare e con la causa scritta:**
  - *Flessione* (manca fino al 40% del cibo): la città **rallenta** e basta (nessuno muore: la crescita si ferma e le case non salgono quell'anno). Oggi una flessione toglie già abitanti.
  - *Carestia* (oltre il 40%): perdite come oggi, ma con **la causa** nella cronaca e nell'avviso: "la siccità ha dimezzato il raccolto", "la piena ha preso i campi bassi", "le bocche sono cresciute più dei campi", "la scorreria ha portato via le scorte", "senza granaio un terzo delle scorte si guasta".
  - *Il presagio prima:* quando da tre anni si mangia più di quanto si produce e le scorte coprono meno di sei mesi, una notifica (senza pause) con la causa e il rimedio, una volta sola finché non si torna in pari.
- **Granaio:** resta com'è (senza granaio si guasta il 30% l'anno, con il granaio il 10%, con il granaio comune il 5%), ma il guasto si vede nella filiera.

### 8.2 La legna
- **La filiera in un pannello** (Legna): legnaie che tagliano (quanti alberi, da quanto lontano), catasta e sua capienza, e le uscite divise per voce (case nuove, case da rifare, cantieri). Oggi ci sono la catasta, i tronchi e le case da rifare; mancano i cantieri e le case nuove.
- **Senza legna** (catasta vuota): i cantieri si fermano e lo dicono sulla barra ("fermo: manca legna"); le case **non salgono di livello** finché la legna non torna (la legna diventa una condizione della salita, come il consenso). Niente case che scendono: è la regola "rallenta, non distrugge" (rivisto da Claude il 16/12 sui pilastri, vedi § 8.5). Oggi una catasta vuota frena solo la crescita, senza farsi vedere.
- La risemina resta com'è.

### 8.3 Cosa resta nascosto
- I calcoli del raccolto, della caccia, della pesca e del taglio restano quelli di oggi. Cambiano la presentazione (filiere, livelli, cause), la flessione che non uccide, gli interruttori che spariscono e le case che scendono senza legna.
- Prove: le proiezioni (`divertimento.py`, `obiettivi.py`) e i giocatori "umani" brevi e lunghi; i traguardi restano quelli di `era-origini.md` § 9.

### 8.4 Domande per Fede
1. **Interruttori delle fonti di cibo:** si tolgono?
2. **Flessione che rallenta soltanto** (niente morti fino al 40% di cibo mancante), carestia vera con la causa scritta e il presagio: va bene?
3. **Caccia e pesca** con il livello del luogo (ricco, medio, scarso) al posto dei numeri: va bene?
4. **Senza legna** le case da rifare scendono di un livello e i cantieri si fermano dicendolo: va bene?

### 8.5 Le risposte proposte da Claude sui pilastri (16/12/2026, 12:14; Fede: "fammi tu una proposta sulla base dei pilastri"; **D** alle 12:20: "le 4 proposte sono ok")
I pilastri che decidono: il gioco è **costruire** la città (definizione del 16/12); **ritmo meditativo**, "poso le cose e vedo che succede", niente angoscia di gestione (24/11 e 27/11; la legna fu rifatta perché era "troppo angosciante"); **leggere la città è giocare** (pilastro 6); **nessuna soluzione giusta, solo conseguenze** (pilastro 7); **le necessità spingono la trasformazione** (pilastro 2); la politica e le crisi "non devono essere una rincorsa" (16/12).
1. **Interruttori delle fonti: si tolgono.** Non costruiscono niente e chiedono di essere sorvegliati. Le fonti si scelgono costruendo (campi, pascoli, poste, capanni), e la filiera dice quanto rende ognuna.
2. **Flessione che rallenta soltanto: sì.** È la stessa regola del consenso basso: la mancanza ferma la crescita e la salita delle case, e si vede, ma non toglie abitanti. La **carestia vera** resta, rara: è la necessità che spinge a trasformare (più campi, il granaio, l'acqua), con il presagio prima e la causa scritta dopo, senza fermare il gioco.
3. **Caccia e pesca con il livello del luogo: sì.** Si legge come i campi, sulla mappa Caccia e pesca (5) con tre colori al posto delle sfumature, e alla posa: si sceglie dove costruire guardando, non facendo conti.
4. **Senza legna le case non scendono:** semplicemente **non salgono** e i cantieri si fermano dicendolo. Far scendere le case per la legna tornerebbe all'angoscia che Fede ha già tolto; fermare la salita è una conseguenza visibile e reversibile.
In più, per il pilastro 6: dal pannello della filiera un clic porta alla mappa che spiega la fonte (Resa dei campi per i campi, Caccia e pesca per poste, capanni e legnaie).

### 8.6 Il pannello gestionale (Fede, 16/12/2026, 12:20: "è importante che il pannello delle politiche si strutturi come un pannello gestionale, in modo da gestire le varie politiche"; D il principio, P la forma)
- La finestra di Gestione (P) è fatta per aree: **Riepilogo**, **Cibo**, **Legna**, **Persone e case**, **Gruppi di potere**, **Pericoli e presagi**, **Proiezioni**. Non c'è più la scheda Politiche a parte: ogni area mostra i suoi dati (la filiera, i livelli, i rischi) e, accanto, **le sue regole** (Cibo: la divisione del raccolto; Persone e case: stranieri e villaggio affollato; Pericoli e presagi: ai segni di pericolo e le sorgenti). Si decide guardando i dati che la regola tocca.
- Il **Riepilogo** ha una tessera per area: il dato che conta, come va (in rosso se c'è da intervenire) e le regole in vigore, con "Apri" per entrare nell'area.
- Un clic su una fonte di cibo nel blocco Info apre l'area Cibo.
- La forma è una proposta di Claude (P); con la voce R.3 (le tre tendenze) le aree accoglieranno anche le regole nuove.

### 8.7 Fatto nel codice (16/12/2026; numeri di Claude, P)
- **Fonti:** interruttori tolti (restano tutte accese, anche nei salvataggi di prima); tolta la scheda del tutorial.
- **Flessione** (15–40% di cibo mancante): nessun abitante perso, consenso un terzo di prima, la crescita si ferma e le case non salgono quell'anno e il successivo (`anno_flessione`). **Carestia** (oltre il 40%): come prima, con la causa (`_causa_fame`: siccità, piena, scorreria, annata cattiva, granaio che manca, bocche cresciute più dei campi) nella cronaca e nell'avviso. **Avviso prima**: da tre anni si produce meno di quanto si mangia e le scorte coprono meno di sei mesi → una notifica con causa e rimedio (`_rimedio_fame`), una volta finché non si torna in pari (al posto del "primo cattivo raccolto", che c'era una volta sola).
- **Caccia e pesca:** livelli del luogo (`livello_luogo`, `nome_luogo`: scarsa/discreta/ricca, scarso/medio/ricco) nella lettura sotto il puntatore e nella filiera; la mappa Caccia e pesca (5) a tre colori.
- **Legna:** con la catasta sotto il costo di una casa le case non salgono di livello (non scendono).
- **Filiere:** pannello Cibo con campi, animali, pesca, caccia, mangiato, va a male (`ultimo_guasto`), macellati e saldo; pannello Legna con legnaie, catasta, case da rifare, case nuove e cantieri, bosco attorno; ognuno porta alla sua mappa.
- **Pannello gestionale** (§ 8.6): `Hud.SCHEDE_GESTIONE`, `TEMI_AREE`, `Partita.dati_riepilogo`, `dati_case`, `dati_pericoli`, `regola_in_parole`.
- **Avviso delle scorte** al più una volta ogni 100 anni (`ANNI_AVVISO_FAME`): senza il limite arrivava ogni 5–10 anni a una città ferma al limite dei suoi campi.
- **Prove:** 12 verifiche superate. 24 partite brevi: abitanti 938 contro 949 (−1%), il resto uguale. Registro degli avvisi (5 partite): 36 notifiche grigie contro 34, pause e notifiche rosse uguali. Partite lunghe fino al 700 a.C. (fede e genere): abitanti +1%, carestie gravi sempre 0; gli **anni di flessione** salgono (da 10 a 40 a partita, contati con le carestie nella colonna `carestie`): senza perdite la città resta più spesso al limite dei suoi campi e si ferma, invece di calare. È la regola "rallenta, non distrugge"; se in prova pesa, si può aggiungere qualche famiglia che parte in cerca di terra (P).

## 9. La voce R.3 nel dettaglio: la politica a tre tendenze (P, 17/12/2026; Fede: "ok procedi oltre")
Proposta di Claude, ragionata sui pilastri come il § 8.5 (costruire la città; ritmo meditativo; leggere la città è giocare; nessuna soluzione giusta, solo conseguenze; "non una rincorsa alla crisi"). Da confermare prima del codice.

### 9.1 Le tre tendenze, visibili
Oggi l'identità ha quattro assi nascosti (`terra`, `apertura`, `decide`, `governo`) mossi quasi solo dalle politiche. Diventano **tre tendenze che si vedono** e che nascono da ciò che si costruisce:
| Tendenza | Da un capo all'altro | Cosa la muove (pesi P) |
|---|---|---|
| **Chi decide** | pochi ↔ molti | granaio comune con le chiavi alle comuni, raccolto in comune → molti; casa del capo, tumuli, chiavi del granaio alle eminenti, raccolto alle famiglie, case di livello 4 molto più grandi delle altre → pochi |
| **Verso fuori** | chiusa ↔ aperta | approdo, ponte, scambio, mercanti accolti, stranieri accolti → aperta; recinto, torre, stranieri respinti, tributo ai mercanti → chiusa |
| **Di che cosa vive** | terra · commercio · sacro (tre pesi che fanno cento) | la parte del cibo e del lavoro che viene da campi, pascoli e recinto del bestiame (terra); da scambio, approdo, officine e mercanti (commercio); da luogo sacro, santuario, tumuli e necropoli (sacro) |
- Si muovono piano (decenni), con una freccia che dice dove vanno.
- **Dove si leggono:** una tessera "Carattere della città" nel Riepilogo della Gestione e l'area **Gruppi di potere**, che diventa **Politica**: tre barre e una frase ("una città di pochi, chiusa, che vive della terra"). Nelle **Conseguenze**, quando si posa qualcosa, una riga "Tendenze" ("verso molti · verso aperta").

### 9.2 Cosa decidono
- **La forma di governo alle soglie** viene da "chi decide" (molti → Comunità, nel mezzo → Consiglio dei clan, pochi → Casa dominante); la deriva del governo nell'abitato (un secolo di spinta) resta, letta sulla stessa tendenza.
- **Il giudizio della cronaca** a fine epoca e ogni secolo ("la città dei mercanti", "la città del tempio", "la città dei campi").
- **Cosa chiedono i gruppi** (§ 9.3).
- **Piccoli effetti visibili**, mai edifici bloccati: aperta → più famiglie arrivano e più mercanti, ma più febbri; chiusa → meno scorrerie riuscite, meno arrivi; molti → opere comuni più rapide; pochi → case più grandi in fretta (livelli) e prestigio. Le tendenze **colorano** la città, non chiudono strade.

### 9.3 Gruppi e consenso
- **Gruppi:** villaggio anziani, famiglie, sacerdote; abitato eminenti, comuni, sacerdote. Ognuno dice **cosa vuole**, in una riga che nasce dalle tendenze e dalla città ("le comuni chiedono un pozzo nel quartiere basso", "gli eminenti vogliono la strada fino allo scambio"), e cosa pensa di ciò che si posa (Conseguenze e Rapporti di forza come oggi).
- **Il consenso è una lettura sola** (la legittimità); gli umori dei gruppi stanno nei Rapporti di forza.
- **Consenso basso rallenta, non distrugge** (D): sotto 35 i cantieri vanno più lenti di metà, arrivano meno famiglie e le case non salgono (già fatto). La crisi vera solo **sotto 20 per trent'anni**, con **due avvisi prima** (a 20 anni e a 10): nel villaggio alcune famiglie se ne vanno (l'emigrazione di un terzo), nell'abitato il governo passa di mano.

### 9.4 Politiche: tre o quattro per epoca, ognuna con un effetto che si vede
| Epoca | Politiche (P) | Cosa si toglie |
|---|---|---|
| Villaggio | **Divisione del raccolto** (in comune / alle famiglie), **Accoglienza degli stranieri** (aperta / chiusa), **Ai segni di pericolo** (andare avanti / raccogliere le case / vegliare) | "Villaggio affollato": quando il villaggio è pieno, le famiglie vanno nei casali (lo decide la zona agricola che disegni); "Sorgenti" diventa un avviso con il rimedio; tutte le opzioni "caso per caso", che fermavano il gioco a ogni presagio |
| Abitato | le tre di prima, con **Le chiavi del granaio comune** (comuni / eminenti) al posto della divisione del raccolto quando c'è il granaio comune, e **I mercanti** (accoglierli / chiedere un tributo) dalla tappa del bronzo | le decisioni una tantum che diventano politiche o semi (§ 9.5) |
Ogni politica nella sua area della Gestione mostra la tendenza che muove e l'effetto sulla città.

### 9.5 Conseguenze differite: i semi
Una scelta di oggi **semina** un ritorno fra 50 e 200 anni. La semina si scrive nella cronaca ("se ne parlerà ancora"), il ritorno cita la scelta ("cent'anni fa si accolsero i forestieri: oggi hanno il loro quartiere"). I ritorni sono avvisi, **senza pausa**; una scelta si chiede solo alle soglie.
| Seme (quando) | Ritorno (P) |
|---|---|
| Capo di guerra a lungo al comando | 100 anni dopo la sua casata chiede il potere: verso pochi, e il governo scivola alla Casa dominante se "chi decide" non è già verso molti |
| Stranieri accolti (molti) | 80–150 anni dopo nasce il loro quartiere (case raccolte con un nome loro), più aperta e più commercio |
| Stranieri respinti | 100 anni dopo la valle vi conosce come chiusi: meno mercanti, più segni di pericolo |
| Luogo sacro o bosco sacro demoliti | la memoria: il sacerdote non dimentica (consenso più basso per un secolo), e il luogo torna nei racconti |
| Mercanti con il tributo | 80 anni dopo le carovane girano al largo: lo scambio rende meno per mezzo secolo |
| Chiavi del granaio alle eminenti | 100 anni dopo le eminenti sono più forti: verso pochi, case di livello 4 più facili |
| Abitato vicino accolto (unione) | 100 anni dopo i suoi clan chiedono un posto nel consiglio: verso molti se si concede, malumore se no (una scelta, perché arriva a una tappa) |

### 9.6 Cosa si toglie e cosa resta
- **Si toglie:** gli assi nascosti `terra` e `governo`; le politiche "Villaggio affollato" e "Sorgenti"; le opzioni "caso per caso"; le decisioni una tantum fuori dalle soglie (diventano politiche o semi).
- **Resta:** le soglie con la loro scelta, i gruppi e i Rapporti di forza, il capo di guerra, i mercanti, l'unione (come semi), la disuguaglianza (che si vede nei livelli delle case).
- **Prove:** proiezioni (`divertimento.py`: pause e attese) e giocatori "umani"; il conto delle pause deve scendere.

### 9.7 Le domande per Fede (con la risposta che Claude propone)
1. **Le tendenze colorano soltanto** (governo, giudizio, richieste, piccoli effetti), senza bloccare edifici: sì?
2. **Via "Villaggio affollato", "Sorgenti" e i "caso per caso"**: sì?
3. **I semi della tabella**, con ritorni senza pausa: sì?
4. **La crisi solo sotto 20 per trent'anni**, con due avvisi prima: sì?
