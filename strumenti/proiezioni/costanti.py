"""Legge le costanti del gioco da gioco/script/sim_villaggio.gd, così le proiezioni usano sempre i
numeri veri: cambiato un numero nel gioco, le proiezioni lo vedono da sole."""
import ast
import os
import re

FILE = os.path.join(os.path.dirname(__file__), "..", "..", "gioco", "script", "sim_villaggio.gd")
_RIGA = re.compile(r"^const\s+([A-Z_][A-Z0-9_]*)\s*(?::\s*[A-Za-z0-9_\[\]]+\s*)?:?=\s*(.+?)\s*(#.*)?$")


def _valuta(testo: str, noti: dict):
    t = testo.strip()
    t = re.sub(r"\btrue\b", "True", t)
    t = re.sub(r"\bfalse\b", "False", t)
    # Riferimenti ad altre costanti (per esempio 2.0 * ABITANTI_PER_CASA).
    for nome in sorted(noti, key=len, reverse=True):
        if re.search(r"\b" + nome + r"\b", t) and isinstance(noti[nome], (int, float)):
            t = re.sub(r"\b" + nome + r"\b", repr(noti[nome]), t)
    try:
        return ast.literal_eval(t)
    except Exception:
        try:
            return eval(t, {"__builtins__": {}}, {})
        except Exception:
            return None


def leggi(percorso: str = FILE) -> dict:
    noti = {}
    with open(percorso, encoding="utf-8") as f:
        for riga in f:
            m = _RIGA.match(riga.rstrip("\n"))
            if not m:
                continue
            v = _valuta(m.group(2), noti)
            if v is not None:
                noti[m.group(1)] = v
    # Le tappe stanno su più righe: si leggono a parte (nome, abitanti, cosa aprono).
    with open(percorso, encoding="utf-8") as f:
        testo = f.read()
    blocco = re.search(r"^const TAPPE := \[(.*?)^\]", testo, re.S | re.M)
    if blocco:
        noti["TAPPE"] = [{"nome": n, "abitanti": int(a), "apre": re.findall(r'"([a-z_]+)"', apre)}
                         for n, a, apre in re.findall(r'\{"nome": "([^"]+)", "abitanti": (\d+), "apre": \[([^\]]*)\]\}', blocco.group(1))]
    blocco2 = re.search(r"^const TAPPE_EPOCA2 := \[(.*?)^\]", testo, re.S | re.M)
    if blocco2:
        noti["TAPPE_EPOCA2"] = [{"nome": n, "anno": int(a), "condizione": c, "anni_comunque": int(k)}
                                for n, a, c, k in re.findall(r'\{"nome": "([^"]+)", "anno": (-?\d+), "condizione": "([^"]*)", "anni_comunque": (\d+)', blocco2.group(1))]
    return noti


if __name__ == "__main__":
    c = leggi()
    for k in ["CRESCITA_MASSIMA", "SOGLIA_CRESCITA", "ANNI_NASCITE", "MESI_PIENI", "PESI_ABBONDANZA", "MARGINE_RACCOLTO",
              "RISERVA_TERRA", "RISERVA_TERRA_SENZA_GRANAIO", "MARGINE_TERRA", "SENZA_CASA_FERMO", "RESA_TECNICA",
              "BRACCIA_TECNICA", "ABITANTI_PER_CASA", "COSTO_CASA", "ANNI_VITA_CASA", "ALBERI_TAGLIO", "VALORE_SPECIE",
              "DISTANZA_META_LEGNAIA", "BOSCAIOLI_LEGNAIA", "DISSODAMENTO_PER_ABITANTE", "CONCIME_MASSIMO", "BONUS_CAMPI",
              "BONUS_LEGNA_EPOCA2", "ANNO_INIZIO", "ANNO_SOGLIA", "ANNO_SOGLIA_COMUNQUE", "ANNO_FINE_EPOCA2", "SOGLIA_CARESTIA",
              "SOGLIA_CARESTIA_VERA", "ABITANTI_TERRITORIO_PIENO", "RAGGIO_LEGNAIA", "DISTANZA_MASSIMA_LEGNAIA"]:
        print(k, "=", c.get(k))
