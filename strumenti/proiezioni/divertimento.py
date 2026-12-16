"""Il modello del bilanciamento: sfida e divertimento (01/12/2026, richiesta di Fede: "tramite il modello
matematico fare proiezioni sull'effettivo bilanciamento sfida/divertimento, dove divertimento vuol dire
bilanciamento tra meditativo/coinvolgente e non frustrante"; "la cosa più importante: raffinare in
maniera matematica il modello del bilanciamento delle dinamiche").

Parte dalla partita media di modello.py (abitanti, scorte, legna, case anno per anno) e aggiunge il
calendario di ciò che il giocatore vive:
- NOVITÀ: qualcosa di nuovo da scoprire (tappe che aprono strumenti, voci del metallo, evento soglia,
  tecnologie dell'epoca 2);
- DECISIONI: qualcosa di utile da fare (allargare i campi, una legnaia nuova, il granaio, costruire
  ciò che una tappa ha aperto, l'officina, il recinto, ammodernare i campi);
- IMPREVISTI: ciò che arriva da fuori (presagi, scorrerie, piene grandi), con le frequenze del gioco.

Da qui cinque misure, per ogni profilo di giocatore e ogni sito, su tutta la partita (dal 4000 al
700 a.C.):
1. SFIDA (tensione): parte del tempo con almeno un bisogno scoperto (scorte sotto tre mesi, legna
   sotto 20, famiglie senza casa oltre il 10%).
2. COINVOLGIMENTO: cose da fare o da scoprire ogni mille anni; l'attesa più lunga senza niente da
   fare; la parte della partita passata in attese lunghe (stallo).
3. MEDITATIVO: le pause (scelte che fermano il gioco) ogni mille anni.
4. FRUSTRAZIONE: perdite improvvise (piene grandi, carestie vere) ogni mille anni; la spirale più
   lunga (anni di fila con la legna sotto 20).
5. PREMIO all'abilità: lo controlla già obiettivi.py (non punire, premiare).

Le FASCE (cosa è "giusto") sono decise da Fede il 01/12/2026 (su proposta di Claude): stanno in FASCE.

Uso:
    python3 strumenti/proiezioni/divertimento.py                    # i numeri di oggi
    python3 strumenti/proiezioni/divertimento.py dettaglio legge     # il calendario di un profilo
    python3 strumenti/proiezioni/divertimento.py MAX_SENTIERO=320    # con un numero del gioco diverso
"""
import math
import sys

import modello as m

C = m.C

# ---- fasce (proposte di Claude, decise da Fede il 01/12/2026: "fai via di mezzo, vedi tu, ok, ok,
# ok, ok, ok"; tensione presa a metà fra le due proposte, cose da fare scelte da Claude) ----
FASCE = {
    "tensione": (0.05, 0.20),        # parte del tempo con un bisogno scoperto: un po' di sfida, mai ansia (prima 3–25%)
    "cose_1000": (8.0, 25.0),        # cose da fare o scoprire ogni mille anni: una ogni 40–125 anni (prima 6–30)
    "attesa_max": (0, 200),          # anni di fila senza niente da fare (200 anni = 3 minuti e 20 a un anno al secondo)
    "stallo": (0.0, 0.10),           # parte della partita dentro attese più lunghe di ATTESA_LUNGA
    "pause_1000": (1.0, 5.0),        # scelte che fermano il gioco ogni mille anni
    "perdite_1000": (0.0, 1.0),      # perdite improvvise (piene grandi, carestie vere) ogni mille anni
    "spirale": (0, 50),              # anni di fila con la legna sotto 20
}
ATTESA_LUNGA = 150
PROPOSTA = True                      # dal 03/12/2026 le novità di EPOCA2_PROPOSTA sono tutte nel gioco (voce J)                   # oltre questi anni senza niente da fare comincia lo stallo

# Ritardo con cui ogni profilo costruisce ciò che una tappa o l'epoca gli apre (anni; dai giocatori
# "umani" di test/giocatore_umano.gd: il casual guarda ogni 20–50 anni e non sempre costruisce).
RITARDO = {"casual": 60, "sbaglia": 30, "legge": 15, "genere": 5, "fede": 10}

# Cosa il giocatore costruisce dopo ogni tappa (dalle voci "apre" di TAPPE, solo quelle che si
# costruiscono o si stendono sulla mappa; il granaio lo segue già modello.py).
COSTRUIRE = {"luogo_sacro": "luogo sacro", "pascolo": "pascolo", "bosco_sacro": "bosco sacro",
             "strade": "sentieri verso i casali", "stranieri": "politica degli stranieri"}

# Epoca 2 (oggi nel gioco): cosa si apre dopo l'evento soglia e quando lo si fa (anni dall'evento,
# per il giocatore che legge; gli altri con il loro ritardo).
EPOCA2 = [(5, "novita", "tecnologie nuove: officina, risemina, recinto, abitato"),
          (10, "decisione", "officina del fabbro"), (12, "decisione", "risemina nelle legnaie"),
          (40, "decisione", "recinto"), (50, "decisione", "zone dell'abitato")]

# Proposta di Claude per riempire l'epoca 2 (01/12/2026, da discutere con Fede: `docs/epoca2-proposte.md`
# § 5): le cose che mancano, distribuite nel tempo con tappe storiche (anni a.C., negativi) o in anni
# dall'evento soglia (positivi piccoli). Si prova con `divertimento.py proposta`.
EPOCA2_PROPOSTA = [
    (20, "novita", "il governo conta: pannello dell'identità"),
    (60, "decisione", "santuario sul luogo sacro"),
    (150, "novita", "il centro attira: un casale chiede di entrare"),
    (160, "decisione", "pozzo e granaio comune"),
    (-2600, "novita", "il centro attira: un casale chiede di entrare"),
    (-2300, "novita", "tappa: Bronzo antico, ponte e approdo"),
    (-2280, "decisione", "ponte sul torrente largo"),
    (-2150, "novita", "scambio al guado (se aperti) o mercanti di passaggio"),
    (-2000, "novita", "il centro attira: un casale chiede di entrare"),
    (-1850, "novita", "capo di guerra (con le razzie forti)"),
    (-1650, "novita", "tappa: le terramare, recinto del bestiame e campi a strisce"),
    (-1630, "decisione", "recinto del bestiame"),
    (-1500, "novita", "il suolo sale: le case si rifanno sugli strati"),
    (-1350, "novita", "il centro attira: un casale chiede di entrare"),
    (-1200, "novita", "le case salgono: case grandi lungo le strade (revisione R.1)"),
    (-1050, "decisione", "una strada nuova o un servizio: dove far salire case e campi"),
    (-950, "novita", "tappa: età del Ferro, armi nuove e tumuli dei capi"),
    (-850, "novita", "presagi della città: i villaggi vicini si uniscono"),
    (-750, "novita", "il centro attira: i casali confluiscono"),
]


# Imprevisti per sito, dalle partite dei giocatori "umani" (a partita di 500 anni, 01/12/2026: 72
# partite brevi con le scorrerie semplici fino al 3500 a.C.; da rifare con leggi_imprevisti() quando
# cambiano le regole): piene grandi e scorrerie.
IMPREVISTI = {
    "Terrazzo centrale": {"piene": 0.42, "scorrerie": 1.17},
    "Sbocco del fiume": {"piene": 0.42, "scorrerie": 1.25},
    "Sperone collinare": {"piene": 0.08, "scorrerie": 1.08},
    "Dosso nelle paludi": {"piene": 0.58, "scorrerie": 0.67},
    "Area dei gessi": {"piene": 0.08, "scorrerie": 0.25},
    "Pianura aperta": {"piene": 0.17, "scorrerie": 1.33},
}
# Dopo ANNO_SCORRERIE_FREQUENTI le scorrerie sono il doppio, ma a decenni ne passano almeno
# ANNI_TRA_SCORRERIE_DECENNI fra l'una e l'altra: al più SCORRERIE_DOPO ogni 500 anni (le partite
# lunghe del 30/11 ne contavano 3–12 in 3300 anni).
SCORRERIE_DOPO = 1.2


def leggi_imprevisti(percorso: str) -> None:
    """Aggiorna IMPREVISTI dai risultati di giocatore_umano.gd (file principale, non le serie)."""
    import csv
    somma = {}
    for x in csv.DictReader(open(percorso)):
        d = somma.setdefault(x["sito"], {"piene": 0.0, "scorrerie": 0.0, "n": 0, "anni": 0.0})
        anni = float(x["anno_fine"]) - C["ANNO_INIZIO"] if x.get("anno_fine") else 500.0
        d["piene"] += float(x["piene_grandi"])
        d["scorrerie"] += float(x["scorrerie"])
        d["anni"] += max(anni, 1.0)
        d["n"] += 1
    for sito, d in somma.items():
        if sito in IMPREVISTI:
            IMPREVISTI[sito] = {"piene": d["piene"] / d["anni"] * 500, "scorrerie": d["scorrerie"] / d["anni"] * 500}


def presagi_attesi(anni: int) -> list:
    """Anni (dall'inizio) dei presagi attesi, con il ritmo del gioco: nei primi secoli uno ogni
    ANNI_TRA_PRESAGI più l'attesa media della probabilità, poi più radi (ANNO_DECENNI)."""
    fuori = []
    t = 20
    decenni = C["ANNO_DECENNI"] - C["ANNO_INIZIO"]
    while t < anni:
        if t < decenni:
            t += C["ANNI_TRA_PRESAGI"] + 1.0 / C["PROB_PRESAGIO"]
        else:
            t += C["ANNI_TRA_PRESAGI_DECENNI"] + 1.0 / C["PROB_PRESAGIO_DECENNI"]
        if t < anni:
            fuori.append(int(t))
    return fuori


def calendario(nome: str, sito: str, r: dict = None) -> tuple:
    """La partita media di un profilo con tutto ciò che il giocatore vive, in ordine."""
    p = m.PROFILI[nome]
    if r is None:
        r = m.proietta(sito, p)
    anni = len(r["traccia"]["pop"])
    rit = RITARDO.get(nome, 15)
    ev = list(r["eventi"])
    for t, tipo, cosa in r["eventi"]:
        if tipo == "novita" and cosa.startswith("tappa: "):
            tappa = next(x for x in C["TAPPE"] if x["nome"] == cosa[7:])
            for k, (voce, testo) in enumerate((v, COSTRUIRE[v]) for v in tappa["apre"] if v in COSTRUIRE):
                if nome == "casual" and voce in ("bosco_sacro", "strade", "stranieri"):
                    continue  # il casual non rivede le politiche e non traccia sentieri nuovi
                ev.append((t + rit + 5 * k, "decisione", testo))
        if cosa.startswith("evento soglia"):
            for dt, tipo2, testo in EPOCA2:
                ev.append((t + (dt if tipo2 == "novita" else dt * max(1, rit) // 15), tipo2, testo))
            # Le tappe dell'epoca 2 che il gioco ha già (voce J.1): si leggono dal gioco. Si conta
            # la data; la condizione del recinto il giocatore la soddisfa quasi sempre prima.
            for tp in C.get("TAPPE_EPOCA2", [])[1:]:
                tq = tp["anno"] - C["ANNO_INIZIO"]
                if t < tq < anni:
                    ev.append((tq, "novita", "tappa: " + tp["nome"].lower()))
            if PROPOSTA:
                for quando, tipo2, testo in EPOCA2_PROPOSTA:
                    tq = (quando - C["ANNO_INIZIO"]) if quando < 0 else t + quando
                    if tq > t and tq < anni:
                        ev.append((tq + (rit if tipo2 == "decisione" else 0), tipo2, testo))
    # Le voci del metallo (presagi della soglia): dal 3300 a.C., una ogni 60–140 anni fino all'evento.
    soglia = next((t for t, _, c in ev if c.startswith("evento soglia")), anni)
    t = C["ANNO_PRESAGI_SOGLIA"] - C["ANNO_INIZIO"]
    while t < soglia:
        ev.append((t, "novita", "voci del metallo"))
        t += 100
    # Imprevisti: presagi (fermano il gioco), scorrerie dalla tappa dei 100, piene grandi.
    for t in presagi_attesi(anni):
        ev.append((t, "pausa", "presagio"))
    imp = IMPREVISTI[sito]
    t100 = next((t for t, _, c in r["eventi"] if c == "tappa: Villaggio"), None)
    if t100 is not None and imp["scorrerie"] > 0:
        dopo = C["ANNO_SCORRERIE_FREQUENTI"] - C["ANNO_INIZIO"]
        ogni = 500.0 / imp["scorrerie"]
        ev.append((t100 + int(ogni / 2), "pausa", "primi segni di pericolo"))
        t = t100 + ogni / 2
        while t < anni:
            ev.append((int(t), "imprevisto", "scorreria"))
            t += ogni if t < dopo else 500.0 / min(2 * imp["scorrerie"], SCORRERIE_DOPO)
    if imp["piene"] > 0:
        ogni = 500.0 / imp["piene"]
        t = ogni / 2
        while t < anni:
            ev.append((int(t), "perdita", "piena grande"))
            t += ogni
    if soglia < anni:
        ev.append((soglia, "pausa", "scelta del metallo"))
        ev.append((soglia + 1, "pausa", "nuove tecnologie: tutorial?"))
    ev.sort()
    return r, ev


def misura(nome: str, sito: str) -> dict:
    r, ev = calendario(nome, sito)
    tr = r["traccia"]
    anni = len(tr["pop"])
    mille = anni / 1000.0
    tensione = sum(1 for k in range(anni) if max(tr["scarse"][k], 1.0 if tr["legna"][k] < 20 else 0.0,
                                                  1.0 if tr["senza_casa"][k] > 0.10 else 0.0) > 0.5) / anni
    tensione = max(tensione, sum(tr["scarse"]) / anni)
    da_fare = sorted({t for t, tipo, _ in ev if tipo in ("novita", "decisione")})
    soste = [b - a for a, b in zip([0] + da_fare, da_fare + [anni])]
    attesa_max = max(soste)
    stallo = sum(s - ATTESA_LUNGA for s in soste if s > ATTESA_LUNGA) / anni
    dove = 0
    for a, b in zip([0] + da_fare, da_fare + [anni]):
        if b - a == attesa_max:
            dove = a
    # Le stesse misure per epoca: villaggio (fino all'evento soglia) e abitato (dopo).
    soglia = next((t for t, _, c in ev if c.startswith("evento soglia")), anni)
    per_epoca = {}
    for nome_e, (a0, a1) in (("e1", (0, soglia)), ("e2", (soglia, anni))):
        punti = [t for t in da_fare if a0 <= t < a1]
        ss = [b - a for a, b in zip([a0] + punti, punti + [a1])] if a1 > a0 else [0]
        per_epoca["attesa_" + nome_e] = max(ss)
        per_epoca["stallo_" + nome_e] = sum(x - ATTESA_LUNGA for x in ss if x > ATTESA_LUNGA) / max(1, a1 - a0)
    spirale, fila = 0, 0
    for x in tr["legna"]:
        fila = fila + 1 if x < 20 else 0
        spirale = max(spirale, fila)
    perdite = sum(1 for _, tipo, _ in ev if tipo == "perdita") + r["carestie"] * mille
    return {
        "tensione": tensione,
        "cose_1000": len(da_fare) / mille,
        "attesa_max": attesa_max,
        "attesa_dove": dove,
        "stallo": stallo,
        "pause_1000": sum(1 for _, tipo, _ in ev if tipo == "pausa") / mille,
        "perdite_1000": perdite / mille,
        "spirale": spirale,
        "imprevisti_1000": sum(1 for _, tipo, _ in ev if tipo in ("imprevisto", "perdita")) / mille,
        **per_epoca,
        "pop": r["pop"],
        "anni": anni,
        "soste": soste,
        "da_fare": da_fare,
    }


def anno_storico(t: int) -> str:
    a = C["ANNO_INIZIO"] + t
    return f"{-a} a.C." if a < 0 else f"{a} d.C."


def valuta(stampa: bool = True) -> dict:
    righe = {}
    for nome in m.PROFILI:
        for sito in m.SITI:
            righe[(nome, sito)] = misura(nome, sito)
    if stampa:
        print(f"{'profilo':8} {'sito':18} {'tensione':>8} {'cose/1000':>9} {'attesa max':>17} {'stallo':>6} {'pause/1000':>10} {'perdite/1000':>12} {'spirale':>7}")
        for (nome, sito), x in righe.items():
            fuori = [k for k, (lo, hi) in FASCE.items() if not lo <= x[k] <= hi]
            print(f"{nome:8} {sito[:18]:18} {x['tensione'] * 100:7.0f}% {x['cose_1000']:9.1f} {x['attesa_max']:5d} ({anno_storico(x['attesa_dove']):>9}) {x['stallo'] * 100:5.0f}% {x['pause_1000']:10.1f} {x['perdite_1000']:12.2f} {x['spirale']:7d}"
                  + ("   FUORI: " + ", ".join(fuori) if fuori else ""))
        print()
        print("Per epoca (villaggio fino all'evento soglia, abitato dopo):")
        for nome in m.PROFILI:
            xs = [righe[(nome, sito)] for sito in m.SITI]
            print(f"  {nome:8} villaggio: attesa max {max(x['attesa_e1'] for x in xs):4d} anni, stallo {100 * sum(x['stallo_e1'] for x in xs) / len(xs):3.0f}%"
                  f"   abitato: attesa max {max(x['attesa_e2'] for x in xs):4d} anni, stallo {100 * sum(x['stallo_e2'] for x in xs) / len(xs):3.0f}%")
        print()
        print("Fasce (decise da Fede il 01/12/2026): " + "; ".join(f"{k} {lo}–{hi}" for k, (lo, hi) in FASCE.items()))
        for k in FASCE:
            n = sum(1 for x in righe.values() if not FASCE[k][0] <= x[k] <= FASCE[k][1])
            print(f"  {k:13} fuori in {n:2d} partite su {len(righe)}")
    return righe


def dettaglio(nome: str, sito: str = "Terrazzo centrale") -> None:
    r, ev = calendario(nome, sito)
    ultimo = 0
    for t, tipo, cosa in ev:
        if tipo in ("novita", "decisione") and t - ultimo > ATTESA_LUNGA:
            print(f"        ··· {t - ultimo} anni senza niente da fare ···")
        print(f"{anno_storico(t):>10}  {tipo:10} {cosa}  ({r['traccia']['pop'][min(t, len(r['traccia']['pop']) - 1)]:.0f} abitanti)")
        if tipo in ("novita", "decisione"):
            ultimo = t
    if len(r["traccia"]["pop"]) - ultimo > ATTESA_LUNGA:
        print(f"        ··· {len(r['traccia']['pop']) - ultimo} anni senza niente da fare, fino alla fine ···")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "proposta":
        PROPOSTA = True
        args = args[1:]
    if args and args[0] == "dettaglio":
        dettaglio(args[1] if len(args) > 1 else "legge", args[2] if len(args) > 2 else "Terrazzo centrale")
        sys.exit()
    for arg in args:
        if arg.startswith("imprevisti="):
            leggi_imprevisti(arg.split("=", 1)[1])
            continue
        nome, valore = arg.split("=")
        m.cambia(**{nome: float(valore)})
    valuta()
