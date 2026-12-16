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
