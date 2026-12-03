# Proiezioni: i numeri del gioco senza giocare la partita

*30/11/2026. Richiesta di Fede: "buttati giù delle formule e dei calcoli per fare delle proiezioni invece che simulare il gioco, altrimenti ogni modifica sono risorse preziose"; "la formula tra i dati iniziali e le risorse per avere una proiezione dentro un delta, dove le variabili sono le abilità in gioco"; "così dopo dobbiamo solo cambiare i numeri e non tutto il gioco". Obiettivo: "gioco divertente, non punitivo o frustrante, ma che comunque riconosca un minimo di abilità (premi l'abile, non punire il non abile)".*

## Gli strumenti (`strumenti/proiezioni/`)
| File | Cosa fa | Tempo |
|---|---|---|
| `costanti.py` | Legge i numeri del gioco da `gioco/script/sim_villaggio.gd`: cambiato un numero nel gioco, le proiezioni lo vedono da sole | — |
| `cibo.py` | Le formule delle scorte in equilibrio (sicurezza) e della grandezza del villaggio, con una prova a caso di 200 000 anni per le code (flessioni, carestie) | 2 s |
| `modello.py` | Una partita media anno per anno (abitanti, campi, zona agricola, scorte, case, legna, legnaie, epoca) con le regole del gioco; le abilità sono i `PROFILI`, i siti i `SITI` | 10 ms a partita |
| `obiettivi.py` | Il "delta": controlla tutti i profili su tutti i siti contro le soglie del non punire e del premiare; con `NOME=valore` prova un numero diverso senza toccare il gioco | 1,5 s |
| `calibra.py` | Confronta il modello con le partite simulate (serie di `giocatore_umano.gd`): da rifare quando cambia una regola, non quando cambia un numero | 1 s |
| `divertimento.py` | Il modello del bilanciamento (01/12/2026): sfida, coinvolgimento, meditativo, frustrazione per profilo e sito, con il calendario di ciò che il giocatore vive; `dettaglio profilo sito` lo stampa anno per anno, `proposta` prova le novità dell'epoca 2 proposte | 1 s |

Esempi:
```
python3 strumenti/proiezioni/obiettivi.py                          # i numeri di oggi
python3 strumenti/proiezioni/obiettivi.py CRESCITA_MASSIMA=0.009   # e se la crescita fosse più lenta?
python3 strumenti/proiezioni/calibra.py /tmp/umano.txt.serie.csv legge
```

## Le formule
- **Grandezza (dipende dalle abilità):** abitanti in equilibrio = C / (1 + R), con C = zona × resa del sito × tecnica × (1 + vie) × (1 + letame) + caccia e pesca. Le abilità contano qui: quanta zona agricola, quando l'aratro, quanti sentieri, quanto pascolo, quando il granaio.
- **Sicurezza (non dipende dalle abilità):** scorte medie m = k R / (1 − k) anni, scarto s = k σ / √(1 − k²), con k la conservazione (0,9 con il granaio, 0,7 senza) e σ ≈ 0,12 la variazione del raccolto col clima. Tempo con meno di tre mesi ≈ Φ((0,25 − m) / s). Da qui la riserva che dà le stesse scorte con e senza granaio: R = m (1 − k) / k.
- **Crescita:** come nel gioco (abbondanza con 15 anni di ritardo, crescita massima 1,2% l'anno, freni della terra e del tetto).
- **Legna:** capacità di una legnaia = alberi l'anno × 50 m³ / (1 + d / 150), con d il fronte di taglio che si allontana con le celle tagliate (per sito: distanza del primo bosco, alberi per cella, quanto il bosco è a macchie).

## Quanto sbaglia
Rifatte le partite di prima con i numeri di prima, il modello sbaglia gli abitanti del 11–21% in mediana nelle partite lunghe e del 16–32% nelle brevi (il casual è il più vario da una partita all'altra); le scorte e la legna scarsa tornano negli stessi ordini di grandezza. Basta per scegliere i numeri; prima di consegnare si conferma con una sola prova dei giocatori "umani".

## Il delta (proposta di Claude, da confermare con Fede)
- **Non punire** (ogni profilo, ogni sito): scorte sotto tre mesi al più il 10% del tempo; al più 3 flessioni e mezza carestia ogni mille anni; legna sotto 20 al più il 15% del tempo; famiglie senza casa al più il 10%; 60 abitanti entro 250 anni.
- **Premiare** (l'esperto è chi conosce il genere): a 500 anni il suo villaggio è da 1,5 a 3 volte quello del casual, alla fine da 1,3 a 3; chi legge almeno 1,15 volte il casual.

## Cosa dicono oggi (numeri del 30/11 sera)
- **Il margine del raccolto regola il ritmo, non la sicurezza.** Con 1,25 i primi 60 abitanti arrivavano in 150–170 anni (prova del 30/11, la proiezione diceva 140); con 1,35 in circa 95, dentro i 90–155 decisi il 28/11. La sicurezza in equilibrio la danno la riserva della terra e il granaio.
- Non punire: rispettato quasi ovunque (fuori solo la legna in Pianura aperta per l'esperto).
- Premiare: a 500 anni l'esperto ha circa 3 volte gli abitanti del casual (dentro il delta quasi ovunque); **alla fine appena 1,16 volte**: in 5000 anni tutti riempiono il contado e prendono l'aratro, e l'abilità conta solo per vie, letame e granaio. Da decidere con Fede se l'abilità debba contare di più alla fine (per esempio vie e pascolo che rendono di più, o un contado più grande per chi lo cura).

## Prova: crescita che rallenta con la grandezza (30/11/2026 notte)
Per il punto 3 di Fede ("bisogna calibrare il bilanciamento": oggi il villaggio è pieno 2000–2500 anni prima del metallo) `modello.py` conosce una crescita che rallenta oltre una grandezza: la spinta si moltiplica per (P0 / abitanti)^e sopra P0. Nel gioco non c'è: si prova con `cambia(ABITANTI_CRESCITA_PIENA=400, ESPONENTE_CRESCITA=3.0)`. Numeri nel diario del 30/11 notte (2).

## Il modello del bilanciamento: sfida e divertimento (01/12/2026)
*Richiesta di Fede: "tramite il modello matematico fare proiezioni sull'effettivo bilanciamento sfida/divertimento, dove divertimento vuol dire bilanciamento tra meditativo/coinvolgente e non frustrante"; "la cosa più importante: raffinare in maniera matematica il modello del bilanciamento delle dinamiche".*

`divertimento.py` parte dalla partita media di `modello.py` e ci mette sopra il **calendario** di ciò che il giocatore vive:
- **novità:** qualcosa di nuovo da scoprire (le tappe che aprono strumenti, le voci del metallo, l'evento soglia, le tecnologie dell'epoca 2);
- **decisioni:** qualcosa di utile da fare (allargare i campi, una legnaia nuova, il granaio, costruire ciò che una tappa ha aperto, l'officina, il recinto, l'aratro). Ogni profilo le fa con il suo ritardo (`RITARDO`: il casual 60 anni, chi conosce il genere 5);
- **imprevisti:** presagi, scorrerie, piene grandi, con le frequenze misurate nelle 72 partite dei giocatori "umani" (`IMPREVISTI`, da rifare con `leggi_imprevisti()` quando cambiano le regole).

Da qui cinque misure su tutta la partita, dal 4000 al 700 a.C.:

| Misura | Cosa conta | Fascia (decisa da Fede il 01/12/2026) |
|---|---|---|
| **Sfida** (tensione) | parte del tempo con almeno un bisogno scoperto: scorte sotto tre mesi, legna sotto 20, più del 10% delle famiglie senza casa | 5–20% ("via di mezzo" fra le due proposte; prima 3–25%): un po' di sfida, mai ansia |
| **Coinvolgimento** | cose da fare o da scoprire ogni mille anni | 8–25, una ogni 40–125 anni (scelta da Claude: "vedi tu"; prima 6–30) |
| | l'attesa più lunga senza niente da fare | al più 200 anni (3 minuti e 20 a un anno al secondo) |
| | lo **stallo**: la parte della partita dentro attese più lunghe di 150 anni | al più 10% |
| **Meditativo** | scelte che fermano il gioco ogni mille anni | 1–5 |
| **Frustrazione** | perdite improvvise (piene grandi, carestie vere) ogni mille anni | al più 1 |
| | la spirale più lunga: anni di fila con la legna sotto 20 | al più 50 |

**Decisione di Fede** (01/12/2026, 10:36): "fai via di mezzo, vedi tu, ok, ok, ok, ok, ok". Con le fasce nuove chi gioca bene sta appena sotto la sfida minima (4,6–4,7% del tempo con un bisogno scoperto, quasi tutto dalle scorte con il granaio): il villaggio di chi sa giocare è un po' troppo tranquillo. Da guardare quando si tarano le scorte, non urgente.

Il **premio all'abilità** resta in `obiettivi.py` (non punire, premiare; soglie confermate da Fede il 01/12/2026).

**Cosa dicono oggi** (numeri del 01/12/2026, scorrerie semplici fino al 3500 a.C.):
- **Sfida, meditativo, frustrazione: dentro le fasce** quasi ovunque. Tensione 5–16% (il casual in Pianura aperta il più alto), 3 pause ogni mille anni, perdite improvvise sotto una ogni mille anni (fuori solo il Dosso nelle paludi, che ha le piene: 1,2). La spirale della legna esce per il casual e chi impara sbagliando (60–180 anni; il modello della legna è il più grezzo, da guardare con le partite).
- **Il problema è lo stallo, ed è tutto nell'epoca 2.** Nel villaggio l'attesa più lunga è 160–350 anni (prima delle voci del metallo, dal 3300 a.C.) e lo stallo 0–10%: al limite, ma dentro. **Nell'abitato** dopo l'officina, il recinto, le zone e l'aratro (i primi 300 anni) non succede più niente fino al 700 a.C.: **1600–1950 anni senza niente da fare, stallo 70–83%** per tutti i profili. È lo stesso difetto che il 30/11 aveva fatto spostare l'inizio al 4000 a.C., ma più grande: l'epoca 2 dura 2300 anni e oggi ha contenuti per 300.
- **03/12/2026: la voce J è finita.** Le novità della proposta sono tutte nel gioco (pozzo, granaio comune, santuario, ponte, approdo, scambio o mercanti, capo di guerra, terramare, ciclo della terra e crollo, età del Ferro, abitati vicini, evento soglia 2): `divertimento.py` ora le conta da sé (`PROPOSTA = True`). Stallo fuori fascia in 9 partite proiettate su 30 (era 30 su 30); l'evento soglia 2 arriva al 900 a.C. per chi gioca bene, al 700 per il casual (partite lunghe).
- **Quanto serve per rientrare:** con un'attesa al più di 150–200 anni, all'epoca 2 servono 12–15 cose da fare o da scoprire distribuite nel tempo, contro le 5–6 di oggi. Con la proposta di Claude (`EPOCA2_PROPOSTA`, `divertimento.py proposta`: le voci che mancano all'epoca 2 messe sulle tappe storiche, `epoca2-proposte.md` § 5) lo stallo dell'abitato scende al 9–10% e l'attesa più lunga a 300 anni.

**Limiti:** il modello non gioca le annate una per una e ha l'errore di `modello.py` sugli abitanti (11–32%); gli imprevisti sono a intervalli medi; i ritardi dei profili sono stime. Basta per decidere *dove* manca qualcosa e *quanto*; i numeri fini si confermano con i giocatori "umani".
