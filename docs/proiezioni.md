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
