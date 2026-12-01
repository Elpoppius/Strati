"""Proiezione di una partita intera in pochi millisecondi (30/11/2026, richiesta di Fede: "butta giù
calcoli e funzioni per crearti delle proiezioni, così dopo dobbiamo solo cambiare i numeri e non
tutto il gioco").

Non gioca la partita: segue i valori medi anno per anno (abitanti, campi, zona agricola, scorte,
case, legna) con le stesse regole di sim_villaggio.gd, lette in costanti.py. Le annate buone e
cattive non si giocano una per una: delle scorte si tiene la media e lo scarto, e la probabilità di
restare senza viene dalla curva normale (vedi cibo.py, controllata con una prova a caso).

Le variabili sono di tre tipi:
- i numeri del gioco (costanti.py, si possono cambiare per prova con `cambia`);
- il sito (resa della terra, zona agricola possibile, bosco): SITI, tarati sulle partite del 30/11;
- le abilità del giocatore: PROFILI (come i giocatori "umani" di test/giocatore_umano.gd).
"""
import math
from dataclasses import dataclass, field

import costanti

C = costanti.leggi()

# ---- siti (tarati sulle serie dei giocatori umani del 30/11/2026) ----
# y: cibo per pixel di campo a zappa con le vie dei giocatori di prova; zona: pixel di zona agricola
# possibili al contado massimo; altro: caccia e pesca per abitante; bosco: alberi entro 1 e 3 km.
# Legna: d0 distanza del primo bosco dalla legnaia (m), alberi per cella da 10 m (le paludi poco),
# g quanto il fronte si allontana con le celle tagliate (tarato sulla legna scarsa delle partite).
SITI = {
    "Terrazzo centrale": dict(y=2.20, zona=1172, altro=0.015, d0=16, alberi_cella=1.5, g=1.0),
    "Sbocco del fiume": dict(y=1.95, zona=1097, altro=0.04, d0=16, alberi_cella=1.7, g=1.4),
    "Sperone collinare": dict(y=1.55, zona=1257, altro=0.01, d0=7, alberi_cella=1.5, g=1.2),
    "Dosso nelle paludi": dict(y=2.95, zona=556, altro=0.065, d0=93, alberi_cella=0.09, g=0.4),
    "Area dei gessi": dict(y=0.68, zona=1187, altro=0.065, d0=414, alberi_cella=0.7, g=0.4),
    "Pianura aperta": dict(y=1.55, zona=1257, altro=0.01, d0=265, alberi_cella=1.3, g=1.0),
}
VALORE_ALBERO = 50.0
ALTRO_MINIMO = 18.0    # caccia e pesca dei primi secoli (cibo l'anno), dalle partite   # m³ medi per albero tagliato (capacità delle prime legnaie nelle partite)
PIXEL_CONTADO_MAX = math.pi * (800 / 40) ** 2   # 1257 pixel da 40 m entro 800 m
QUOTA_CAMPI = 0.88                              # parte della zona che diventa campo (case, acque)


@dataclass
class Profilo:
    """Le abilità in gioco."""
    nome: str
    zona: float = 0.5             # quota del contado dipinta all'inizio
    passo_zona: float = 0.1       # di quanto allarga la zona quando la vede piena
    ritardo_zona: float = 40.0    # anni medi fra "zona piena" e l'allargamento
    granaio: float = 120.0        # anno in cui ha il granaio (inf = mai)
    aratro: float = 30.0          # anni dopo il cambio d'epoca per avviare l'ammodernamento (inf = mai)
    vie: float = 0.0              # quota dei campi serviti da sentieri in più di quelli del sito (0–1)
    letame: float = 0.0           # quanto pascolo rispetto ai campi (0–1 del letame massimo)
    legnaia_presto: bool = True   # la prima legnaia subito
    legnaie_max: int = 4          # legnaie con alberi che tiene insieme
    reazione_legna: float = 30.0  # anni medi per fare una legnaia nuova quando la legna manca


# Tarati sulle 72 partite brevi del 30/11 (zona: ritardo, passo, quota iniziale; errore medio sugli
# abitanti dei primi 500 anni: casual 32%, chi impara sbagliando 19%, chi legge 25%, chi conosce il
# genere 16%; il casual è il più vario da una partita all'altra).
PROFILI = {
    "casual": Profilo("casual", zona=0.5, passo_zona=0.05, ritardo_zona=40, granaio=400, aratro=300, legnaia_presto=False, reazione_legna=60),
    "sbaglia": Profilo("sbaglia", zona=0.5, passo_zona=0.25, ritardo_zona=10, granaio=200, aratro=120, legnaia_presto=False, reazione_legna=40),
    "legge": Profilo("legge", zona=0.5, passo_zona=0.25, ritardo_zona=20, granaio=130, aratro=30, vie=0.2, reazione_legna=25),
    "genere": Profilo("genere", zona=0.7, passo_zona=0.1, ritardo_zona=20, granaio=100, aratro=5, vie=0.5, letame=0.5, reazione_legna=10),
    "fede": Profilo("fede", zona=0.65, passo_zona=0.1, ritardo_zona=15, granaio=100, aratro=5, vie=0.5, letame=0.5, reazione_legna=15),
}

CLIMA_SD = 0.4 / math.sqrt(12) / 0.95   # scarto relativo del raccolto (clima uniforme 0,75–1,15)


def phi(x: float) -> float:
    return 0.5 * (1 + math.erf(x / math.sqrt(2)))


def cambia(**numeri):
    """Prova con altri numeri del gioco, senza toccare il gioco: cambia(MARGINE_RACCOLTO=1.2)."""
    C.update(numeri)


def raggio_contado(pop: float) -> float:
    return min(max(C["CONTADO_MIN"] + (pop - 30) * C["CONTADO_PER_ABITANTE"], C["CONTADO_MIN"]), C["CONTADO_MAX"])


def proietta(sito: str, p: Profilo, anni: int = None, stima_resa: float = 1.0, freno: bool = True) -> dict:
    """Una partita media, di norma dall'inizio (ANNO_INIZIO) alla fine dell'epoca 2. stima_resa < 1 rifà il gioco di prima del 30/11 sera (stima della terra
    più bassa del vero); freno=False quello di prima del freno "un campo e un tetto"."""
    if anni is None:
        anni = C["ANNO_FINE_EPOCA2"] - C["ANNO_INIZIO"]
    s = SITI[sito]
    pop, cibo_anni, salute = 30.0, 45.0 / 30.0, 70.0
    ab_lenta = 0.9   # il villaggio nasce con scorte e salute buone
    copertura = p.zona
    ridipingi = False
    zona = 0.0
    campi = 0.0
    case = 6.0
    legna = 60.0
    tecnica = 0
    arati = 0.0                    # quota dei campi con l'aratro
    epoca, anno_epoca = 1, None
    piena_da = None
    legnaie = []                   # [alberi tagliati]
    tagliati = 0.0
    legna_scarsa_da = None
    serie = []
    # Traccia per il modello del bilanciamento (01/12/2026, divertimento.py): un valore l'anno e gli
    # eventi che chiedono al giocatore di fare qualcosa (decisioni) o gli portano qualcosa di nuovo.
    traccia = {"pop": [], "scarse": [], "legna": [], "senza_casa": [], "epoca": []}
    eventi = []                    # (anno di gioco, tipo, cosa)
    tappe_viste = 0
    granaio_fatto = False
    aratro_avviato = False
    tot = {"scarse": 0.0, "flessioni": 0.0, "carestie": 0.0, "legna_scarsa": 0, "senza_casa": 0.0}
    k = 0.7
    for t in range(anni + 1):
        # Zona agricola: quota del contado di oggi (in pixel), allargata quando è piena.
        # Il giocatore dipinge la zona come un cerchio di raggio copertura × contado di quel momento.
        # Ridipinge la zona (al contado di oggi) ogni tanto, e quando la vede piena la allarga.
        if t % max(1, int(p.ritardo_zona)) == 0:
            ridipingi = True
        if t == 0 or ridipingi:
            zona_possibile = s["zona"] * (raggio_contado(pop) / 800.0) ** 2
            zona = max(zona, copertura ** 2 * zona_possibile)
            ridipingi = False
        campi_max = zona * QUOTA_CAMPI
        # Tecnica e resa per campo.
        if epoca == 2 and t - anno_epoca >= p.aratro:
            arati = min(1.0, arati + C["QUOTA_AMMODERNAMENTO"])
            if not aratro_avviato:
                aratro_avviato = True
                eventi.append((t, "decisione", "ammoderna i campi"))
        resa = s["y"] * (1 + p.vie * C["BONUS_SENTIERO"]) * (1 + p.letame * C["CONCIME_MASSIMO"]) * ((1 - arati) * C["RESA_TECNICA"][0] + arati * C["RESA_TECNICA"][1])
        k = 0.9 if t >= p.granaio else 0.7
        if k > 0.8 and not granaio_fatto:
            granaio_fatto = True
            eventi.append((t, "decisione", "granaio"))
        # Campi: le famiglie dissodano fino a M volte il bisogno.
        altro = max(s["altro"] * pop, ALTRO_MINIMO)   # caccia e pesca: all'inizio contano molto
        voluti = max(0.0, C["MARGINE_RACCOLTO"] * pop - altro) / max(resa, 1e-6)
        if campi < voluti:
            campi = min(voluti, campi_max, campi + max(2.0, pop * C["DISSODAMENTO_PER_ABITANTE"]))
        piena = campi >= campi_max - 1 and campi < voluti
        if piena:
            piena_da = t if piena_da is None else piena_da
            if t - piena_da >= p.ritardo_zona and (copertura < 1.0 or raggio_contado(pop) > math.sqrt(zona / max(s["zona"], 1)) * 800 + 40):
                copertura = min(1.0, copertura + p.passo_zona)
                ridipingi = True
                piena_da = None
                eventi.append((t, "decisione", "allarga i campi"))
        else:
            piena_da = None
        # Chi ammoderna non raccoglie quell'anno (braccia).
        costo_aratro = C["QUOTA_AMMODERNAMENTO"] * campi * C["COSTO_AMMODERNAMENTO"] if (epoca == 2 and 0 < arati < 1) else 0.0
        produzione = campi * resa + altro
        # Scorte (in anni di consumo): media; lo scarto dà la probabilità di restare senza.
        surplus = produzione / pop - 1
        cibo_anni = max(0.0, k * (cibo_anni + surplus))
        sd = k * CLIMA_SD * (produzione / pop) / math.sqrt(1 - k * k)
        tot["scarse"] += phi((0.25 - cibo_anni) / sd)
        tot["flessioni"] += phi((-cibo_anni - C["SOGLIA_CARESTIA"]) / sd) - phi((-cibo_anni - C["SOGLIA_CARESTIA_VERA"]) / sd)
        tot["carestie"] += phi((-cibo_anni - C["SOGLIA_CARESTIA_VERA"]) / sd)
        # Case e legna.
        servono = math.ceil(pop / C["ABITANTI_PER_CASA"])
        consumo_legna = case * C["COSTO_CASA"] / C["ANNI_VITA_CASA"]
        legna_presa = 0.0
        if p.legnaia_presto and not legnaie and t >= 3:
            legnaie.append(0.0)
            eventi.append((t, "decisione", "legnaia"))
        if legna < C["COSTO_CASA"] * 2:
            legna_scarsa_da = t if legna_scarsa_da is None else legna_scarsa_da
            if (not legnaie or t - legna_scarsa_da >= p.reazione_legna) and len(legnaie) < p.legnaie_max + 8:
                # Una legnaia col bosco ormai lontano non conta: il giocatore legge "vanno lontano".
                vive = sum(1 for x in legnaie if _fronte(x, s) <= C["RAGGIO_LEGNAIA"] * 0.6)
                if vive < p.legnaie_max:
                    legnaie.append(0.0)
                    legna_scarsa_da = None
                    eventi.append((t, "decisione", "legnaia"))
        else:
            legna_scarsa_da = None
        catasta = C["RISERVA_LEGNAME"] + 2 * C["COSTO_CASA"] + consumo_legna + C["MAGAZZINO_LEGNAIA"] * len(legnaie)
        rinforzo = C["FAMIGLIE_LEGNAIA_RINFORZO"] / C["FAMIGLIE_LEGNAIA"] if legna < catasta * C["SOGLIA_RINFORZO"] else 1.0
        capacita, quote = 0.0, []
        for fatti in legnaie:
            d = _fronte(fatti, s)
            c = 0.0 if d > C["RAGGIO_LEGNAIA"] else C["ALBERI_TAGLIO"] * rinforzo * VALORE_ALBERO * (C["BONUS_LEGNA_EPOCA2"] if epoca == 2 else 1.0) / (1 + d / C["DISTANZA_META_LEGNAIA"])
            quote.append(c)
            capacita += c
        serve = max(0.0, catasta - legna + consumo_legna + (servono - case) * C["COSTO_CASA"])
        legna_presa = min(capacita, serve)
        for i, c in enumerate(quote):
            if capacita > 0:
                legnaie[i] += legna_presa * c / capacita / VALORE_ALBERO * (1.0 / (C["BONUS_LEGNA_EPOCA2"] if epoca == 2 else 1.0))
        legna = min(legna + legna_presa - consumo_legna, catasta)
        while case < servono and legna >= C["COSTO_CASA"]:
            case += 1
            legna -= C["COSTO_CASA"]
        legna = max(legna, 0.0)
        if legna < 20:
            tot["legna_scarsa"] += 1
            case = max(case - case / C["ANNI_VITA_CASA"] * 0.5, 0)  # case che non si rifanno
        affollamento = max(0.0, 1 - case / max(servono, 1))
        tot["senza_casa"] += affollamento
        # Crescita: abbondanza in ritardo, freni della terra e del tetto.
        pesi = C["PESI_ABBONDANZA"]
        ab = pesi["cibo"] * min(1.0, cibo_anni * 12 / C["MESI_PIENI"]) + pesi["salute"] * salute / 100 + pesi["spazio"] * (1 - affollamento)
        ab_lenta += (ab - ab_lenta) / C["ANNI_NASCITE"]
        spinta = (ab_lenta - C["SOGLIA_CRESCITA"]) / (1 - C["SOGLIA_CRESCITA"])
        if freno and spinta > 0:
            capacita = (campi_max * resa) * stima_resa + altro
            riserva = C["RISERVA_TERRA"] if k > 0.8 else C.get("RISERVA_TERRA_SENZA_GRANAIO", C["RISERVA_TERRA"])
            ft = min(1.0, max(0.0, (capacita / pop - 1 - riserva) / C["MARGINE_TERRA"]))
            fc = min(1.0, max(0.0, 1 - affollamento / C["SENZA_CASA_FERMO"]))
            spinta *= min(ft, fc)
        # Crescita che rallenta con la grandezza (30/11/2026 notte, ESPONENTE_CRESCITA in sim_villaggio.gd).
        if spinta > 0 and C.get("ESPONENTE_CRESCITA", 0.0) > 0.0:
            spinta *= min(1.0, (C["ABITANTI_CRESCITA_PIENA"] / pop) ** C["ESPONENTE_CRESCITA"])
        pop *= 1 + C["CRESCITA_MASSIMA"] * spinta
        salute += (84 - salute) * 0.15
        # Epoca 2: dal 3000° anno se il villaggio è grande, comunque al 4200°.
        if epoca == 1 and ((t >= C["ANNO_SOGLIA"] - C["ANNO_INIZIO"] + 50 and pop >= C["ABITANTI_TERRITORIO_PIENO"]) or t >= C["ANNO_SOGLIA_COMUNQUE"] - C["ANNO_INIZIO"]):
            epoca, anno_epoca = 2, t
            eventi.append((t, "novita", "evento soglia: il metallo"))
        # Tappe: aprono strumenti nuovi (novità) che il giocatore poi costruisce (decisione).
        while tappe_viste + 1 < len(C["TAPPE"]) and pop >= C["TAPPE"][tappe_viste + 1]["abitanti"]:
            tappe_viste += 1
            eventi.append((t, "novita", "tappa: " + C["TAPPE"][tappe_viste]["nome"]))
        traccia["pop"].append(pop)
        traccia["scarse"].append(phi((0.25 - cibo_anni) / sd))
        traccia["legna"].append(legna)
        traccia["senza_casa"].append(affollamento)
        traccia["epoca"].append(epoca)
        if t % 10 == 0:
            serie.append({"eta": t, "pop": pop, "campi": campi, "zona": zona, "mesi": cibo_anni * 12, "case": case, "legna": legna,
                          "legnaie": len(legnaie), "epoca": epoca})
    n = anni + 1
    return {"serie": serie, "traccia": traccia, "eventi": eventi, "pop": pop, "scarse": tot["scarse"] / n, "flessioni": tot["flessioni"] / n * 1000,
            "carestie": tot["carestie"] / n * 1000, "legna_scarsa": tot["legna_scarsa"] / n, "senza_casa": tot["senza_casa"] / n,
            "legnaie": len(legnaie)}


def _fronte(fatti: float, s: dict) -> float:
    """Distanza del fronte di taglio dopo `fatti` alberi: le celle tagliate svuotano un semicerchio,
    allargato dal bosco a macchie (g)."""
    celle = fatti / max(s["alberi_cella"], 1e-6)
    return s["d0"] + s["g"] * math.sqrt(celle * 100 * 2 / math.pi)


def anno_a(serie: list, abitanti: float):
    for x in serie:
        if x["pop"] >= abitanti:
            return x["eta"]
    return None


def pop_a(serie: list, eta: int) -> float:
    for x in serie:
        if x["eta"] >= eta:
            return x["pop"]
    return serie[-1]["pop"]
