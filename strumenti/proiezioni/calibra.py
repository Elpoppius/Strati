"""Confronta la proiezione con le partite simulate (serie dei giocatori umani): dice quanto sbaglia il
modello, sito per sito. Si rifà quando si cambia una regola del gioco (non quando si cambia un
numero: per quello basta il modello).

Uso: python3 strumenti/proiezioni/calibra.py /tmp/umano.txt.serie.csv profilo [numeri=valore ...]
     numeri vecchi per rifare una prova di prima, per esempio MARGINE_RACCOLTO=1.4 RISERVA_TERRA=0.15
     stima_resa=0.83 (la stima della terra di prima del 30/11 sera) freno=0 (senza il freno).
"""
import csv
import statistics as st
import sys

import modello as m

ANNI = [100, 200, 300, 500, 1000, 2000, 3000, 4000, 5000]


def leggi_serie(percorso, profilo):
    per_sito = {}
    for x in csv.DictReader(open(percorso)):
        if x["profilo"] == profilo:
            per_sito.setdefault(x["sito"], []).append(x)
    return per_sito


def confronta(percorso, profilo, stima_resa=1.0, freno=True):
    per_sito = leggi_serie(percorso, profilo)
    errori = []
    print(f"{'sito':18} {'anno':>5} {'abitanti sim':>12} {'modello':>8}   {'scorte sim':>10} {'modello':>8}")
    for sito, righe in per_sito.items():
        ultimo = max(int(x["eta"]) for x in righe)
        r = m.proietta(sito, m.PROFILI[profilo], anni=ultimo, stima_resa=stima_resa, freno=freno)
        for a in ANNI:
            if a > ultimo:
                continue
            sim = [x for x in righe if a - 50 <= int(x["eta"]) <= a + 50]
            if not sim:
                continue
            p_sim = st.mean(float(x["pop"]) for x in sim)
            mesi_sim = st.median(float(x["cibo"]) / max(1.0, float(x["consumo"])) * 12 for x in sim)
            mod = [x for x in r["serie"] if a - 50 <= x["eta"] <= a + 50]
            p_mod = st.mean(x["pop"] for x in mod)
            mesi_mod = st.median(x["mesi"] for x in mod)
            errori.append(abs(p_mod - p_sim) / max(p_sim, 1))
            print(f"{sito[:18]:18} {a:5d} {p_sim:12.0f} {p_mod:8.0f}   {mesi_sim:10.0f} {mesi_mod:8.0f}")
        ls = 100 * sum(float(x["legna"]) < 20 for x in righe if int(x["eta"]) >= 100) / max(1, sum(1 for x in righe if int(x["eta"]) >= 100))
        sc = 100 * st.mean(float(x["affollamento"]) for x in righe)
        print(f"{'':18} legna scarsa sim {ls:.0f}% modello {r['legna_scarsa'] * 100:.0f}% · senza casa sim {sc:.0f}% modello {r['senza_casa'] * 100:.0f}%")
    print(f"errore medio sugli abitanti: {100 * st.mean(errori):.0f}% (mediana {100 * st.median(errori):.0f}%)")


if __name__ == "__main__":
    percorso, profilo = sys.argv[1], sys.argv[2]
    stima, freno = 1.0, True
    for arg in sys.argv[3:]:
        nome, valore = arg.split("=")
        if nome == "stima_resa":
            stima = float(valore)
        elif nome == "freno":
            freno = valore not in ("0", "no", "false")
        else:
            m.cambia(**{nome: float(valore)})
    confronta(percorso, profilo, stima, freno)
