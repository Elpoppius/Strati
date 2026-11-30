"""Il "delta" che cerchiamo (30/11/2026, Fede: "gioco divertente, non punitivo o frustrante, ma che
comunque riconosca un minimo di abilità. Premi l'abile, non punire il non abile").

Due famiglie di obiettivi, misurati sulle proiezioni di modello.py per ogni profilo e ogni sito:
- NON PUNIRE: valgono per tutti, anche per il casual (soglie proposte da Claude, da confermare);
- PREMIARE: il giocatore abile deve avere un villaggio chiaramente più grande, non uno più sicuro.

Uso:
    python3 strumenti/proiezioni/obiettivi.py                      # i numeri di oggi
    python3 strumenti/proiezioni/obiettivi.py MARGINE_RACCOLTO=1.2 # cosa succede cambiando un numero
"""
import statistics as st
import sys

import modello as m

NON_PUNIRE = {
    "scarse": 0.10,        # tempo con meno di tre mesi di scorte
    "flessioni": 3.0,      # flessioni ogni mille anni
    "carestie": 0.5,       # carestie vere ogni mille anni
    "legna_scarsa": 0.15,  # tempo con la legna sotto 20
    "senza_casa": 0.10,    # famiglie senza casa (media)
    "anni_60": 250,        # anni per arrivare a 60 abitanti (Fede, 28/11: 90–155 va bene per chi legge)
}
PREMIARE = {
    # abitanti dell'esperto diviso quelli del casual: almeno, al massimo (non schiacciare il casual)
    "esperto_casual_500": (1.5, 3.0),
    "esperto_casual_fine": (1.3, 3.0),
    "legge_casual_500": (1.15, 2.5),
}
ESPERTO = "genere"


def valuta(anni: int = None, stampa: bool = True) -> dict:
    righe = {}
    for nome, prof in m.PROFILI.items():
        for sito in m.SITI:
            r = m.proietta(sito, prof, anni=anni)
            righe[(nome, sito)] = r
    esiti = {"non_punire": [], "premiare": []}
    if stampa:
        print(f"{'profilo':8} {'sito':18} {'ab.500':>7} {'ab.fine':>7} {'60 ab.':>6} {'<3 mesi':>7} {'fless.':>6} {'legna<20':>8} {'senza casa':>10}")
    for (nome, sito), r in righe.items():
        a60 = m.anno_a(r["serie"], 60)
        fuori = []
        for k, soglia in NON_PUNIRE.items():
            v = (a60 if a60 is not None else 9999) if k == "anni_60" else r[k]
            if v > soglia:
                fuori.append(k)
        esiti["non_punire"].append(((nome, sito), fuori))
        if stampa:
            print(f"{nome:8} {sito[:18]:18} {m.pop_a(r['serie'], 500):7.0f} {r['pop']:7.0f} {a60 if a60 is not None else '-':>6} {r['scarse'] * 100:6.1f}% {r['flessioni']:6.1f} {r['legna_scarsa'] * 100:7.0f}% {r['senza_casa'] * 100:9.0f}%" + ("   FUORI: " + ", ".join(fuori) if fuori else ""))
    for sito in m.SITI:
        e, c, l = righe[(ESPERTO, sito)], righe[("casual", sito)], righe[("legge", sito)]
        rapporti = {
            "esperto_casual_500": m.pop_a(e["serie"], 500) / max(1, m.pop_a(c["serie"], 500)),
            "esperto_casual_fine": e["pop"] / max(1, c["pop"]),
            "legge_casual_500": m.pop_a(l["serie"], 500) / max(1, m.pop_a(c["serie"], 500)),
        }
        fuori = [k for k, (lo, hi) in PREMIARE.items() if not lo <= rapporti[k] <= hi]
        esiti["premiare"].append((sito, rapporti, fuori))
    if stampa:
        print()
        print("Premiare l'abile (esperto = chi conosce il genere):")
        for sito, rap, fuori in esiti["premiare"]:
            print(f"  {sito[:18]:18} " + "  ".join(f"{k} {v:.2f}" for k, v in rap.items()) + ("   FUORI: " + ", ".join(fuori) if fuori else ""))
        n_np = sum(1 for _, f in esiti["non_punire"] if f)
        n_pr = sum(1 for _, _, f in esiti["premiare"] if f)
        print()
        print(f"Fuori dal delta: {n_np} partite su {len(esiti['non_punire'])} (non punire), {n_pr} siti su {len(esiti['premiare'])} (premiare).")
    return esiti


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        nome, valore = arg.split("=")
        m.cambia(**{nome: float(valore)})
    valuta()
