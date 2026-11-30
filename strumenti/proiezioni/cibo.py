"""Proiezioni del cibo senza giocare la partita (30/11/2026, richiesta di Fede: "buttati giù delle
formule e dei calcoli per fare delle proiezioni invece che simulare il gioco"; "la formula tra i
dati iniziali e le risorse, per avere una proiezione dentro un delta, con le abilità in gioco come
variabili; tutto però senza frustrazione").

Il modello in due pezzi:

1. Grandezza del villaggio (dipende dalle abilità). Con il freno "un campo e un tetto" il villaggio
   si ferma quando la terra può dare (1 + R) volte il bisogno:
       P* = C / (1 + R)
       C  = A * y * T * (1 + v) * (1 + c) + altro
   A pixel di zona agricola (0,16 ha), y resa media di un pixel a zappa nel sito (cibo/anno),
   T tecnica (1 zappa, 1,3 aratro), v bonus delle vie (0–0,15: sentieri e strade), c letame del
   pascolo (0–0,2), "altro" caccia, pesca e animali.

2. Sicurezza (non dipende dalle abilità se la stima della terra è giusta). Le scorte S, in anni di
   consumo, seguono
       S' = k * (S + y_t - 1)        y_t = (1 + R) * w_t / media(w)
   k conservazione (0,9 con il granaio, 0,7 senza), w_t clima dell'anno (uniforme 0,75–1,15) o
   siccità. Media e scarto delle scorte:
       m  = k R / (1 - k)           s = k σ / sqrt(1 - k²)
   La probabilità di scorte sotto tre mesi è circa Φ((0,25 - m) / s). Le code (flessioni e
   carestie) le conta una prova a caso di 200 000 anni (pochi secondi), perché lo zero taglia la
   distribuzione.

Uso: python3 strumenti/proiezioni/cibo.py
"""
import math
import random

# ---- numeri del gioco (sim_villaggio.gd) ----
CLIMA_MIN, CLIMA_MAX = 0.75, 1.15        # clima = 0.75 + randf() * 0.4
CLIMA_MEDIO = (CLIMA_MIN + CLIMA_MAX) / 2
SICCITA_ANNO = 1 / 150                   # una siccità ogni secolo e mezzo circa (dopo il presagio)
SICCITA_RESA = 0.65 / CLIMA_MEDIO        # 0,35 + 0,6 * acqua con acqua media 0,5
SOGLIA_FLESSIONE, SOGLIA_CARESTIA = 0.15, 0.4
MESI_PIENI = 12.0
SOGLIA_CRESCITA = 0.6
PESI = {"cibo": 0.45, "salute": 0.3, "spazio": 0.25}

# ---- tarature dalle partite (serie dei giocatori umani del 30/11) ----
RESA_PIXEL_ZAPPA = 1.73   # cibo per pixel di campo l'anno, media dei sei siti (epoca 1)
PIXEL_CONTADO = 1172      # zona agricola piena al contado massimo (800 m), come nelle partite di "fede"


def scorte(R, k, anni=200_000, seme=1, razionare=False):
    """Prova a caso delle scorte a popolazione ferma: mesi di scorta (mediana), tempo con meno di
    tre mesi, flessioni e carestie ogni mille anni."""
    rnd = random.Random(seme)
    S = k * R / (1 - k)
    sotto, fless, car = 0, 0, 0
    valori = []
    siccita = 0
    for t in range(anni):
        if siccita == 0 and rnd.random() < SICCITA_ANNO:
            siccita = 1 + rnd.randrange(2)
        if siccita > 0:
            w = SICCITA_RESA
            siccita -= 1
        else:
            w = (CLIMA_MIN + rnd.random() * (CLIMA_MAX - CLIMA_MIN)) / CLIMA_MEDIO
        S = S + (1 + R) * w - 1
        if S < 0:
            manca = -S
            if manca >= SOGLIA_CARESTIA:
                car += 1
            elif manca >= SOGLIA_FLESSIONE:
                fless += 1
            S = 0.0
        else:
            S *= k
        valori.append(S)
        if S < 0.25:
            sotto += 1
    valori.sort()
    return {"mesi": valori[len(valori) // 2] * 12, "scarse": sotto / anni,
            "flessioni": fless / anni * 1000, "carestie": car / anni * 1000}


def formule(R, k):
    sigma = (CLIMA_MAX - CLIMA_MIN) / math.sqrt(12) / CLIMA_MEDIO * (1 + R)
    m = k * R / (1 - k)
    s = k * sigma / math.sqrt(1 - k * k)
    phi = 0.5 * (1 + math.erf((0.25 - m) / (s * math.sqrt(2))))
    return m * 12, s * 12, phi


def riserva_per(mesi, k):
    """La riserva che dà le scorte medie volute con quella conservazione: R = m (1 - k) / k."""
    return mesi / 12 * (1 - k) / k


def abitanti(A, T=1.0, vie=0.0, letame=0.0, altro=0.04, R=0.05, y=RESA_PIXEL_ZAPPA):
    C = A * y * T * (1 + vie) * (1 + letame)
    return C * (1 + altro) / (1 + R)


def crescita_possibile(mesi, salute=0.6, spazio=1.0):
    """Abbondanza a quelle scorte: sopra 0,6 il villaggio cresce."""
    a = PESI["cibo"] * min(1.0, mesi / MESI_PIENI) + PESI["salute"] * salute + PESI["spazio"] * spazio
    return a, a > SOGLIA_CRESCITA


if __name__ == "__main__":
    print("1. Sicurezza: scorte in equilibrio (villaggio fermo al limite della terra)")
    print("   R      k     mesi (formula)  mesi (prova)  tempo <3 mesi  flessioni/1000 anni  carestie/1000 anni")
    for k in (0.9, 0.7):
        for R in (0.05, 0.065, 0.08, 0.1, 0.15, 0.2, 0.25, 0.3):
            mf, sf, phi = formule(R, k)
            p = scorte(R, k)
            print(f"   {R:.3f}  {k:.1f}   {mf:5.1f} ± {sf:4.1f}    {p['mesi']:5.1f}        {p['scarse']*100:5.1f}%        {p['flessioni']:5.1f}             {p['carestie']:5.1f}")
    print()
    print("2. Riserva che dà le stesse scorte con e senza granaio (R = m (1 - k) / k)")
    for mesi in (6, 8, 10):
        r9, r7 = riserva_per(mesi, 0.9), riserva_per(mesi, 0.7)
        p9, p7 = scorte(r9, 0.9), scorte(r7, 0.7)
        print(f"   {mesi} mesi: granaio R={r9:.3f} ({p9['scarse']*100:.0f}% <3 mesi, {p9['flessioni']:.1f} fless.) · senza R={r7:.3f} ({p7['scarse']*100:.0f}% <3 mesi, {p7['flessioni']:.1f} fless.)")
    print()
    print("3. Grandezza del villaggio secondo le abilità (zona piena, R dal punto 2 con 8 mesi)")
    r9, r7 = riserva_per(8, 0.9), riserva_per(8, 0.7)
    giocatori = {
        "casual (metà contado, zappa, niente vie, niente granaio)": dict(A=PIXEL_CONTADO * 0.5, R=r7),
        "chi legge (contado pieno, aratro, qualche sentiero, granaio)": dict(A=PIXEL_CONTADO, T=1.3, vie=0.05, R=r9),
        "esperto (contado pieno, aratro, vie ovunque, pascolo, granaio)": dict(A=PIXEL_CONTADO, T=1.3, vie=0.12, letame=0.15, R=r9),
    }
    for nome, a in giocatori.items():
        print(f"   {nome}: {abitanti(**a):.0f} abitanti")
    print()
    print("4. Crescita prima del limite (zona libera): le famiglie coltivano M volte il bisogno")
    for M in (1.1, 1.15, 1.2, 1.25, 1.3, 1.4):
        for k in (0.7, 0.9):
            mesi = k * (M - 1) / (1 - k) * 12
            a, ok = crescita_possibile(mesi)
            print(f"   M={M:.2f} k={k:.1f}: scorte {mesi:5.1f} mesi, abbondanza {a:.2f} -> {'cresce' if ok else 'ferma'}")
