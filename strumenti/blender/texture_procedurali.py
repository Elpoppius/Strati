"""Genera texture procedurali ripetibili (tileable) per gli asset, senza scaricare nulla.

Uso:  python3 strumenti/blender/texture_procedurali.py gioco/asset/texture

Ogni texture è un PNG 512 x 512 in sRGB (la maschera delle chiazze 256 x 256).
Le foglie hanno il canale alfa (ritaglio): una texture per specie, foglie singole su rametti.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

LATO = 512


def rumore_valore(lato, freq, seme):
    """Rumore a valori, periodico sul bordo (ripetibile), valori 0-1."""
    rng = np.random.default_rng(seme)
    griglia = rng.random((freq, freq))
    t = np.arange(lato) / lato * freq
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % freq
    i0 = i0 % freq
    a = griglia[np.ix_(i0, i0)]; b = griglia[np.ix_(i0, i1)]
    c = griglia[np.ix_(i1, i0)]; d = griglia[np.ix_(i1, i1)]
    fy = f[:, None]; fx = f[None, :]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(lato, freq, ottave, seme, persistenza=0.5):
    tot = np.zeros((lato, lato)); amp = 1.0; somma = 0.0
    for o in range(ottave):
        tot += amp * rumore_valore(lato, freq * 2 ** o, seme + o * 101)
        somma += amp; amp *= persistenza
    return tot / somma


def rumore_anisotropo(lato, freq_x, freq_y, seme):
    """Rumore stirato: fibre verticali (freq_x alta, freq_y bassa)."""
    rng = np.random.default_rng(seme)
    griglia = rng.random((freq_y, freq_x))
    ty = np.arange(lato) / lato * freq_y; tx = np.arange(lato) / lato * freq_x
    y0 = np.floor(ty).astype(int); x0 = np.floor(tx).astype(int)
    fy = ty - y0; fx = tx - x0
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    y1 = (y0 + 1) % freq_y; x1 = (x0 + 1) % freq_x; y0 %= freq_y; x0 %= freq_x
    a = griglia[np.ix_(y0, x0)]; b = griglia[np.ix_(y0, x1)]
    c = griglia[np.ix_(y1, x0)]; d = griglia[np.ix_(y1, x1)]
    fy = fy[:, None]; fx = fx[None, :]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def salva(arr, percorso):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8)).save(percorso)


def colore(base, campo):
    return np.stack([base[0] * campo, base[1] * campo, base[2] * campo], axis=-1)


def paglia():
    """Tetto di paglia visto da vicino (rifatto il 24/11/2026 per lo zoom ravvicinato): corsi di
    steli sovrapposti, ogni stelo disegnato, le teste tagliate chiare in fondo a ogni corso e
    l'ombra del corso sopra; toni dal dorato al grigio della paglia invecchiata.
    Gli steli corrono lungo la verticale, che sul tetto segue la pendenza della falda."""
    rng = np.random.default_rng(1)
    s = 2
    corsi = 6
    alto = LATO / corsi
    img = Image.new("RGB", (LATO * s, LATO * s), (58, 46, 30))
    d = ImageDraw.Draw(img)
    dorati = [(186, 148, 88), (170, 132, 76), (198, 160, 98), (158, 122, 70), (176, 146, 96), (146, 116, 72)]
    grigi = [(142, 128, 104), (128, 114, 92), (152, 138, 112)]
    # Bordo inferiore di ogni corso un po' ondulato, ripetibile in orizzontale.
    onda = rumore_valore(LATO, 6, 7)[0] * alto * 0.25
    # Dal basso verso l'alto della texture: ogni corso copre la parte alta di quello sotto,
    # così si vedono le teste tagliate sopra gli steli del corso seguente.
    for c in reversed(range(corsi)):
        for _ in range(5200):
            x = rng.random() * LATO
            fondo = (c + 1) * alto + onda[int(x) % LATO] - rng.random() * alto * 0.12
            lung = alto * rng.uniform(0.75, 1.15)
            y0 = fondo - lung
            a = rng.normal(0, 0.07)
            palette = grigi if rng.random() < 0.18 else dorati
            base = palette[rng.integers(len(palette))]
            # Più scuri in alto, dove il corso sopra fa ombra; più chiari verso le teste.
            k = rng.uniform(0.85, 1.08)
            w = max(1, int(rng.uniform(0.9, 1.8) * s))
            pezzi = 4
            for j in range(pezzi):
                t0, t1 = j / pezzi, (j + 1) / pezzi
                luce = k * (0.62 + 0.42 * t1)
                col = tuple(int(min(255, ch * luce)) for ch in base)
                xa, ya = x + math.sin(a) * lung * t0, y0 + lung * t0
                xb, yb = x + math.sin(a) * lung * t1, y0 + lung * t1
                for ox in (-LATO, 0, LATO):
                    for oy in (-LATO, 0, LATO):
                        if -40 < xa + ox < LATO + 40 and -40 < ya + oy < LATO + 40:
                            d.line([((xa + ox) * s, (ya + oy) * s), ((xb + ox) * s, (yb + oy) * s)], fill=col, width=w)
            # Testa tagliata dello stelo: un punto chiaro in fondo.
            if rng.random() < 0.55:
                col = tuple(int(min(255, ch * 1.18 * k)) for ch in base)
                r = rng.uniform(0.6, 1.2) * s
                xb, yb = x + math.sin(a) * lung, fondo
                for ox in (-LATO, 0, LATO):
                    for oy in (-LATO, 0, LATO):
                        cx, cy = (xb + ox) * s, (yb + oy) * s
                        if -40 * s < cx < (LATO + 40) * s and -40 * s < cy < (LATO + 40) * s:
                            d.ellipse([cx - r, cy - r * 0.7, cx + r, cy + r * 0.7], fill=col)
    arr = np.asarray(img.resize((LATO, LATO), Image.LANCZOS)).astype(float) / 255
    # Ombra sotto le teste del corso precedente (subito sotto il bordo di ogni corso).
    y = np.arange(LATO)[:, None]
    fase = ((y - onda[None, :]) / alto) % 1.0
    ombra = 1.0 - 0.38 * np.exp(-fase / 0.08)
    arr = arr * ombra[..., None]
    # Invecchiamento a chiazze larghe: paglia ingrigita e qualche velo di muschio.
    vecchio = np.clip((fbm(LATO, 3, 4, 3) - 0.5) * 2.2, 0, 0.45)[..., None]
    arr = arr * (1 - vecchio) + (arr.mean(axis=-1, keepdims=True) * np.array([1.0, 0.97, 0.9])) * vecchio
    muschio = np.clip((fbm(LATO, 5, 3, 8) - 0.66) * 3.0, 0, 0.3)[..., None]
    arr = arr * (1 - muschio) + arr * np.array([0.72, 0.85, 0.55]) * muschio
    # Un po' più scura e calda: al sole del gioco la paglia chiara si sbiancava (prova del 24/11).
    arr = arr * np.array([0.86, 0.8, 0.7])
    return arr * (0.92 + 0.16 * fbm(LATO, 2, 3, 5))[..., None]


def argilla():
    """Muro d'argilla e paglia (incannicciato intonacato) visto da vicino (rifatto il 24/11/2026):
    stesure a mano a chiazze, crepe da ritiro, paglia tritata nell'impasto, tracce dei rami sotto."""
    rng = np.random.default_rng(10)
    n = fbm(LATO, 4, 6, 10)
    fine = fbm(LATO, 48, 3, 11)
    # Tracce dell'incannicciato sotto l'intonaco: righe orizzontali appena visibili.
    righe = 0.5 + 0.5 * np.sin(np.arange(LATO)[:, None] / LATO * 2 * math.pi * 14 + n * 3)
    campo = 0.8 + 0.28 * (n - 0.5) * 2 * 0.5 + 0.1 * (fine - 0.5) - 0.06 * righe
    base = np.array([0.60, 0.46, 0.31])
    asciutta = np.array([0.74, 0.62, 0.46])
    img = colore(base, campo)
    chiare = np.clip((fbm(LATO, 3, 3, 12) - 0.5) * 2.2, 0, 0.55)[..., None]
    img = img * (1 - chiare) + colore(asciutta, campo) * chiare
    # Stesure a mano: pennellate corte e curve, un po' più chiare o più scure dell'intorno.
    s = 2
    strato = Image.new("RGBA", (LATO * s, LATO * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(strato)
    for _ in range(900):
        x, y = rng.random() * LATO, rng.random() * LATO
        w, h = rng.uniform(14, 40), rng.uniform(5, 12)
        tono = (255, 236, 205, int(rng.uniform(8, 24))) if rng.random() < 0.65 else (70, 48, 30, int(rng.uniform(6, 16)))
        a0 = rng.uniform(0, 360)
        for ox in (-LATO, 0, LATO):
            for oy in (-LATO, 0, LATO):
                if -50 < x + ox < LATO + 50 and -50 < y + oy < LATO + 50:
                    d.arc([(x + ox - w) * s, (y + oy - h) * s, (x + ox + w) * s, (y + oy + h) * s], a0, a0 + rng.uniform(70, 160), fill=tono, width=int(h * 0.8 * s))
    strato = np.asarray(strato.resize((LATO, LATO), Image.LANCZOS)).astype(float) / 255
    img = img * (1 - strato[..., 3:]) + strato[..., :3] * strato[..., 3:]
    # Paglia tritata nell'impasto: pagliuzze chiare corte.
    pagliuzze = fili(rng, 1800, LATO, [(196, 164, 104), (178, 146, 90), (210, 182, 122)], lung=(2, 6), spessore=(0.7, 1.1),
                     luce=(0.9, 1.05), inclinazione=1.6, fondo=(0, 0, 0))
    maschera = (pagliuzze.max(axis=-1, keepdims=True) > 0.25) * 0.75
    img = img * (1 - maschera) + pagliuzze * maschera
    # Crepe da ritiro: bordi di celle irregolari (ripetibili), sottili e scure, solo a tratti.
    punti = rng.random((70, 2)) * LATO
    yy, xx = np.mgrid[0:LATO, 0:LATO].astype(float)
    d1 = np.full((LATO, LATO), 1e9); d2 = np.full((LATO, LATO), 1e9)
    for px, py in punti:
        for ox in (-LATO, 0, LATO):
            for oy in (-LATO, 0, LATO):
                dd = np.hypot(xx - px - ox, yy - py - oy)
                d2 = np.where(dd < d1, d1, np.minimum(d2, dd))
                d1 = np.minimum(d1, dd)
    bordo = np.clip(1.0 - (d2 - d1) / 1.4, 0, 1)
    a_tratti = np.clip((fbm(LATO, 6, 3, 13) - 0.55) * 4.0, 0, 1)
    crepe = (bordo * a_tratti)[..., None]
    img = img * (1 - 0.4 * crepe)
    return np.clip(img, 0, 1)


def intonaco():
    """Intonaco d'argilla chiara delle case dell'abitato protourbano (27/11/2026, proposta di Claude):
    la stessa stesura dell'argilla, schiarita verso il colore della terra calcarea dei gessi."""
    img = argilla()
    calce = np.array([0.80, 0.73, 0.60])
    return np.clip(img * 0.5 + calce * 0.5 + (img - img.mean(axis=(0, 1))) * 0.25, 0, 1)


def terra():
    """Terra battuta del terrapieno: zolle brune con chiazze d'erba rada (27/11/2026)."""
    n = fbm(LATO, 6, 5, 60)
    zolle = fbm(LATO, 24, 3, 61)
    campo = 0.75 + 0.35 * (n - 0.5) + 0.25 * (zolle - 0.5)
    img = colore(np.array([0.46, 0.37, 0.26]), campo)
    erba_img = erba()
    chiazze = np.clip((fbm(LATO, 5, 4, 62) - 0.48) * 3.0, 0, 1)[..., None]
    return np.clip(img * (1 - chiazze) + erba_img * chiazze * 0.9, 0, 1)


def legno():
    venature = rumore_anisotropo(LATO, 48, 4, 20)
    n = fbm(LATO, 8, 3, 21)
    campo = 0.7 + 0.4 * venature + 0.15 * n
    return colore(np.array([0.42, 0.29, 0.18]), campo)


def corteccia():
    solchi = rumore_anisotropo(LATO, 40, 5, 30)
    solchi = np.abs(solchi - 0.5) * 2
    n = fbm(LATO, 6, 4, 31)
    campo = 0.45 + 0.6 * (1 - solchi) * (0.7 + 0.5 * n)
    return colore(np.array([0.36, 0.30, 0.24]), campo)


def pietra():
    n = fbm(LATO, 4, 6, 40)
    granuli = np.random.default_rng(41).random((LATO, LATO))
    campo = 0.72 + 0.35 * n + 0.08 * granuli
    base = np.array([0.55, 0.53, 0.49])
    licheni = np.clip((fbm(LATO, 8, 3, 42) - 0.62) * 4, 0, 1)[..., None]
    return colore(base, campo) * (1 - 0.4 * licheni) + np.array([0.52, 0.55, 0.38]) * 0.4 * licheni


def fili(rng, n, lato, palette, lung=(5, 12), spessore=(1.4, 2.6), luce=(0.8, 1.15), inclinazione=0.5, fondo=(0, 0, 0)):
    """Disegna n fili d'erba (tratti corti quasi verticali) a risoluzione doppia, ripetibili sui bordi."""
    s = 2
    img = Image.new("RGB", (lato * s, lato * s), fondo)
    d = ImageDraw.Draw(img)
    for _ in range(n):
        x, y = rng.random() * lato, rng.random() * lato
        l = rng.uniform(*lung)
        a = -math.pi / 2 + rng.normal(0, inclinazione)
        base = palette[rng.integers(len(palette))]
        k = rng.uniform(*luce)
        col = tuple(int(min(255, c * k)) for c in base)
        w = max(1, int(rng.uniform(*spessore) * s))
        x2, y2 = x + l * math.cos(a), y + l * math.sin(a)
        # Il filo si ripete oltre i bordi, così la texture resta ripetibile.
        for ox in (-lato, 0, lato):
            for oy in (-lato, 0, lato):
                if -20 < x + ox < lato + 20 and -20 < y + oy < lato + 20:
                    d.line([((x + ox) * s, (y + oy) * s), ((x2 + ox) * s, (y2 + oy) * s)], fill=col, width=w)
    return np.asarray(img.resize((lato, lato), Image.LANCZOS)).astype(float) / 255


def erba():
    """Prato fine: migliaia di fili su un fondo scuro, con variazioni lente di tono."""
    rng = np.random.default_rng(50)
    verdi = [(96, 118, 52), (110, 128, 58), (84, 108, 46), (124, 134, 64), (102, 112, 50), (136, 138, 72)]
    img = fili(rng, 26000, LATO, verdi, luce=(0.9, 1.06), fondo=(78, 94, 44))
    n = fbm(LATO, 4, 4, 52)[..., None]
    img = img * (0.88 + 0.24 * n) + np.array([0.03, 0.01, -0.02]) * (n - 0.5)
    # Pochi fiori minuti.
    for col, soglia in (([0.93, 0.84, 0.38], 0.9992), ([0.92, 0.92, 0.88], 0.9994)):
        img[rng.random((LATO, LATO)) > soglia] = col
    return img


def erba_secca():
    """Erba alta secca, tra ocra e rossiccio, per le chiazze incolte (il sottobosco delle reference)."""
    rng = np.random.default_rng(55)
    secchi = [(160, 108, 62), (174, 122, 68), (142, 92, 54), (180, 138, 82), (134, 98, 58), (164, 102, 60)]
    img = fili(rng, 22000, LATO, secchi, lung=(7, 16), spessore=(1.3, 2.4), luce=(0.9, 1.06), inclinazione=0.65, fondo=(108, 74, 44))
    n = fbm(LATO, 4, 4, 56)[..., None]
    return img * (0.85 + 0.3 * n)


def macchie():
    """Maschera a bassa frequenza (grigi) che distribuisce le chiazze di erba secca sul terreno."""
    return np.repeat(fbm(256, 4, 5, 57, 0.55)[..., None], 3, axis=-1)


def foglia(d, cx, cy, lung, ang, col, s):
    """Una foglia a mandorla appuntita: bordo scuro, metà in luce più chiara, nervatura."""
    larg = lung * 0.5
    pts = []
    for k in range(16):
        t = k / 16 * 2 * math.pi
        px = lung * 0.5 * math.cos(t)
        # Più larga verso il picciolo, appuntita in cima.
        py = larg * 0.5 * math.sin(t) * (1 - 0.35 * math.cos(t))
        pts.append((px, py))

    def tr(px, py):
        return ((cx + px * math.cos(ang) - py * math.sin(ang)) * s, (cy + px * math.sin(ang) + py * math.cos(ang)) * s)

    scuro = tuple(int(c * 0.6) for c in col) + (255,)
    d.polygon([tr(px * 1.07, py * 1.18) for px, py in pts], fill=scuro)
    d.polygon([tr(px, py) for px, py in pts], fill=tuple(col) + (255,))
    chiaro = tuple(min(255, int(c * 1.17)) for c in col) + (255,)
    d.polygon([tr(px, py) for px, py in pts[8:] + [pts[0]]], fill=chiaro)
    nerv = tuple(int(c * 0.75) for c in col) + (255,)
    d.line([tr(-lung * 0.5, 0), tr(lung * 0.4, 0)], fill=nerv, width=max(1, int(lung * 0.05 * s)))


def foglie(seme, toni, rametti=(6, 7), per_rametto=(5, 6), dim=(78, 100)):
    """Ciuffo di foglie singole su rametti che partono dal centro: contorno lobato, non circolare.

    toni: colori RGB della specie; ogni foglia ne prende uno con piccole variazioni.
    """
    rng = np.random.default_rng(seme)
    s = 2  # disegno a risoluzione doppia, poi riduzione: bordi puliti
    img = Image.new("RGBA", (LATO * s, LATO * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = LATO / 2
    elenco = []
    rami = []
    n_r = int(rng.integers(rametti[0], rametti[1] + 1))
    for k in range(n_r):
        a = 2 * math.pi * k / n_r + rng.uniform(-0.35, 0.35)
        lung_r = LATO * rng.uniform(0.28, 0.36)
        curva = rng.uniform(-0.5, 0.5)
        punti = [(c + math.cos(a + curva * t) * lung_r * t, c + math.sin(a + curva * t) * lung_r * t)
                 for t in (j / 11 for j in range(12))]
        rami.append(punti)
        n_f = int(rng.integers(per_rametto[0], per_rametto[1] + 1))
        for j in range(n_f):
            t = 0.2 + 0.8 * j / max(n_f - 1, 1)
            px, py = punti[min(11, int(t * 11))]
            aa = a + curva * t + (1 if j % 2 else -1) * rng.uniform(0.5, 1.1)
            l = rng.uniform(*dim) * (1.0 - 0.2 * t)
            elenco.append((t, px + math.cos(aa) * l * 0.45, py + math.sin(aa) * l * 0.45, l, aa))
        px, py = punti[-1]
        elenco.append((1.0, px + math.cos(a + curva) * 14, py + math.sin(a + curva) * 14, rng.uniform(*dim), a + curva))
        # Rametti secondari a metà ramo: riempiono lo spazio tra un ramo e l'altro.
        for lato_s in (-1, 1):
            t0 = rng.uniform(0.35, 0.6)
            px, py = punti[int(t0 * 11)]
            a2 = a + curva * t0 + lato_s * rng.uniform(0.6, 0.9)
            l2 = lung_r * rng.uniform(0.35, 0.5)
            sec = [(px + math.cos(a2) * l2 * u, py + math.sin(a2) * l2 * u) for u in (0, 0.5, 1)]
            rami.append(sec)
            for j in range(2):
                u = 0.45 + 0.55 * j
                qx, qy = px + math.cos(a2) * l2 * u, py + math.sin(a2) * l2 * u
                aa = a2 + (1 if j % 2 else -1) * rng.uniform(0.4, 1.0)
                l = rng.uniform(*dim) * 0.85
                elenco.append((0.5 + 0.5 * u * t0, qx + math.cos(aa) * l * 0.45, qy + math.sin(aa) * l * 0.45, l, aa))
    # Foglie di riempimento attorno al centro.
    for _ in range(16):
        r = rng.random() ** 0.6 * LATO * 0.22
        a = rng.random() * 2 * math.pi
        elenco.append((0.0, c + r * math.cos(a), c + r * math.sin(a), rng.uniform(*dim), rng.random() * 2 * math.pi))
    # Rametti sottili, visibili tra le foglie.
    for punti in rami:
        d.line([(x * s, y * s) for x, y in punti[:-1]], fill=(70, 52, 36, 255), width=int(2.2 * s))
    # Prima le foglie interne (più scure), poi quelle esterne in luce.
    elenco.sort(key=lambda f: f[0] + rng.random() * 0.3)
    for t, fx, fy, l, aa in elenco:
        base = toni[int(rng.integers(len(toni)))]
        k = rng.uniform(0.88, 1.08) * (0.84 + 0.22 * t)
        foglia(d, fx, fy, l, aa, tuple(int(min(255, ch * k)) for ch in base), s)
    return img.resize((LATO, LATO), Image.LANCZOS)


# Una texture per specie: seme e toni delle foglie.
SPECIE_FOGLIE = {
    "foglie_quercia": (60, [(80, 106, 44), (92, 116, 50), (70, 96, 40)]),       # verde oliva profondo
    "foglie_carpino": (61, [(72, 124, 82), (84, 138, 92), (64, 112, 76)]),      # verde freddo
    "foglie_pioppo": (62, [(124, 146, 58), (138, 156, 64), (112, 136, 52)]),    # verde chiaro, quasi giallo
    "foglie_nocciolo": (63, [(88, 120, 54), (100, 130, 60), (78, 108, 48)]),    # arbusti, verde medio
    "foglie_autunno": (64, [(214, 160, 52), (226, 178, 64), (200, 128, 44), (190, 150, 54)]),  # acero in autunno
}


def _ciocca(d, rng, x0, y0, lung, larg, fili, scuro, chiaro, s, ang=0.0, curva=0.0, spessore=(1.2, 2.4)):
    """Una ciocca: un fascio di fili che parte stretto dalla radice (y0, in basso) e si apre verso
    la punta, scuro alla radice e chiaro in punta (la luce prende le punte)."""
    for _ in range(fili):
        off = rng.normal(0, larg * 0.22)
        punti = []
        segmenti = 6
        l = lung * rng.uniform(0.75, 1.0)
        for k in range(segmenti + 1):
            t = k / segmenti
            x = x0 + off * (0.35 + 0.65 * t) + math.sin(ang) * l * t + curva * l * t * t
            y = y0 - math.cos(ang) * l * t
            punti.append((x * s, y * s, t))
        w0 = rng.uniform(*spessore) * s
        for k in range(segmenti):
            w = max(1, int(w0 * (1.0 - 0.6 * punti[k][2])))
            t = punti[k][2]
            c = tuple(int(scuro[i] + (chiaro[i] - scuro[i]) * (t ** 0.8)) for i in range(3))
            d.line([punti[k][:2], punti[k + 1][:2]], fill=c + (255,), width=w)


def pelo():
    """Pelo degli animali (26/11/2026, sui riferimenti di Fede): ciocche fitte che scorrono lungo v
    (sul corpo, dal dorso verso la pancia), radici scure e punte chiare. Quasi grigio: il colore
    del manto sta nei vertici del modello."""
    rng = np.random.default_rng(60)
    s = 2
    img = Image.new("RGBA", (LATO * s, LATO * s), (138, 133, 126, 255))
    d = ImageDraw.Draw(img)
    for _ in range(4200):
        x, y = rng.random() * LATO, rng.random() * LATO
        lung = rng.uniform(30, 60)
        k = rng.uniform(0.85, 1.15)
        scuro = tuple(int(c * k) for c in (112, 107, 100))
        chiaro = tuple(int(min(255, c * k)) for c in (236, 230, 220))
        for ox in (-LATO, 0, LATO):
            for oy in (-LATO, 0, LATO):
                if -80 < x + ox < LATO + 80 and -20 < y + oy < LATO + 90:
                    _ciocca(d, np.random.default_rng(int(x * 1000 + y)), x + ox, y + oy, lung, rng.uniform(8, 16), 7, scuro, chiaro, s,
                            ang=rng.normal(0, 0.12), curva=rng.normal(0, 0.08))
    f = np.asarray(img.convert("RGB").resize((LATO, LATO), Image.LANCZOS)).astype(float) / 255
    lento = 0.9 + 0.15 * fbm(LATO, 4, 3, 61)[..., None]
    return np.clip(f * lento, 0, 1)


def lana():
    """Vello della pecora (26/11/2026): riccioli a spirale fitti, chiari in cima e scuri tra un
    bioccolo e l'altro. Come il pelo, quasi grigia: il colore è nei vertici."""
    rng = np.random.default_rng(62)
    s = 2
    img = Image.new("RGB", (LATO * s, LATO * s), (120, 116, 108))
    d = ImageDraw.Draw(img)
    for _ in range(6500):
        x, y = rng.random() * LATO, rng.random() * LATO
        r = rng.uniform(3.5, 8)
        k = rng.uniform(0.8, 1.12)
        col = tuple(int(min(255, c * k)) for c in (240, 235, 225))
        w = max(1, int(rng.uniform(1.0, 2.2) * s))
        a0 = rng.uniform(0, 360)
        for ox in (-LATO, 0, LATO):
            for oy in (-LATO, 0, LATO):
                cx, cy = x + ox, y + oy
                if -20 < cx < LATO + 20 and -20 < cy < LATO + 20:
                    for g, rr in ((0, r), (120, r * 0.62)):
                        d.arc([(cx - rr) * s, (cy - rr) * s, (cx + rr) * s, (cy + rr) * s], a0 + g, a0 + g + 250, fill=col, width=w)
    f = np.asarray(img.resize((LATO, LATO), Image.LANCZOS)).astype(float) / 255
    bioccoli = 0.78 + 0.3 * fbm(LATO, 16, 2, 63)[..., None]
    return np.clip(f * bioccoli, 0, 1)


def ciocche():
    """Carte di pelo per la sagoma degli animali (26/11/2026), come le foglie degli alberi: quattro
    ciocche affiancate (una per colonna da 128 px), radice in basso e punta in alto, con l'alfa
    per il ritaglio."""
    rng = np.random.default_rng(64)
    s = 2
    w, h = 512, 512
    img = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(4):
        cx = 64 + k * 128
        for _ in range(16):
            _ciocca(d, rng, cx + rng.normal(0, 7), h - 4, h * rng.uniform(0.6, 0.97), 50, 14, (120, 114, 106), (240, 234, 224), s,
                    ang=rng.normal(0, 0.07), curva=rng.normal(0, 0.07), spessore=(2.5, 4.5))
    img = img.resize((w, h), Image.LANCZOS)
    return img


def ciocche_lana():
    """Carte di lana per la pecora (26/11/2026): quattro bioccoli arricciati con l'alfa, uno per
    colonna da 128 px."""
    rng = np.random.default_rng(65)
    s = 2
    w, h = 512, 512
    img = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(4):
        cx = 64 + k * 128
        for _ in range(140):
            a = rng.uniform(0, 2 * math.pi)
            rad = 46 * math.sqrt(rng.random())
            x = cx + math.cos(a) * rad
            y = h * 0.5 + math.sin(a) * rad * 3.2
            r = rng.uniform(6, 14)
            t = 1.0 - (y / h)
            kk = rng.uniform(0.75, 1.05) * (0.7 + 0.3 * t)
            col = tuple(int(min(255, c * kk)) for c in (242, 237, 226)) + (255,)
            a0 = rng.uniform(0, 360)
            for g, rr in ((0, r), (110, r * 0.6), (220, r * 0.3)):
                d.arc([(x - rr) * s, (y - rr) * s, (x + rr) * s, (y + rr) * s], a0 + g, a0 + g + 260, fill=col, width=int(3.2 * s))
    return img.resize((w, h), Image.LANCZOS)


TEXTURE_ANIMALI = [("pelo", pelo), ("lana", lana)]
TEXTURE_CIOCCHE = [("ciocche", ciocche), ("ciocche_lana", ciocche_lana)]


# ---------- Era dell'Antichità (prova di stile del 03/12/2026, proposta di Claude) ----------
# Riferimenti: le case a corte di Marzabotto (zoccolo di ciottoli di fiume, muri di mattoni crudi
# intonacati, tetti di tegole piane e coppi) e le mura di blocchi di selenite di Bologna (i gessi
# della mappa). Ogni texture copre TILE_ANTICHITA metri e si ripete senza bordi.

def _voronoi(rng, n, lato):
    """Distanza dal punto più vicino e dal secondo, e indice del più vicino (ripetibile sui bordi)."""
    punti = rng.random((n, 2)) * lato
    yy, xx = np.mgrid[0:lato, 0:lato].astype(float)
    d1 = np.full((lato, lato), 1e9); d2 = np.full((lato, lato), 1e9); idx = np.zeros((lato, lato), int)
    for k, (px, py) in enumerate(punti):
        for ox in (-lato, 0, lato):
            for oy in (-lato, 0, lato):
                dd = np.hypot(xx - px - ox, yy - py - oy)
                vicino = dd < d1
                d2 = np.where(vicino, d1, np.minimum(d2, dd))
                idx = np.where(vicino, k, idx)
                d1 = np.minimum(d1, dd)
    return d1, d2, idx


def tegole():
    """Tetto di tegole piane e coppi visto dall'alto: quattro colonne e quattro corsi per ripetizione
    (u attraverso la falda, v lungo la pendenza, la gronda verso v alto). La tegola piana è larga e
    un po' concava, il coppo stretto e tondo copre il giunto fra due colonne. Ogni pezzo ha il suo
    tono di cotto: rossi, aranci, qualche bruno bruciato e qualche macchia di licheni."""
    rng = np.random.default_rng(70)
    L = LATO
    col_w, riga_h = L // 4, L // 4
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    u = xx % col_w / col_w            # 0-1 dentro la colonna
    v = yy % riga_h / riga_h          # 0-1 dentro il corso (0 in alto, 1 alla gronda del corso)
    ci = (xx // col_w).astype(int); ri = (yy // riga_h).astype(int)
    toni = np.array([[0.70, 0.36, 0.22], [0.74, 0.42, 0.25], [0.64, 0.32, 0.20], [0.78, 0.47, 0.30],
                     [0.55, 0.30, 0.20], [0.68, 0.40, 0.27]])
    scelta_t = rng.integers(len(toni), size=(4, 4)); scelta_c = rng.integers(len(toni), size=(4, 4))
    luce_t = rng.uniform(0.88, 1.1, size=(4, 4)); luce_c = rng.uniform(0.9, 1.12, size=(4, 4))
    n = fbm(L, 8, 4, 71); fine = fbm(L, 64, 2, 72)
    # Tegola piana: concava (più scura al centro), il bordo rialzato chiaro ai lati.
    tegola = toni[scelta_t[ri, ci]] * (luce_t[ri, ci] * (0.92 + 0.08 * np.abs(u - 0.5) * 2))[..., None]
    # Coppo: sta sul giunto (u vicino a 0 o 1), largo il 30% della colonna; tondo.
    w = np.minimum(u, 1 - u) / 0.19     # 0 sul giunto, 1 al bordo del coppo
    ci_c = np.where(u < 0.5, ci, (ci + 1) % 4)
    tondo = np.sqrt(np.clip(1 - w * w, 0, 1))
    coppo = toni[scelta_c[ri, ci_c]] * (luce_c[ri, ci_c] * (0.45 + 0.75 * tondo ** 1.5))[..., None]
    img = np.where((w < 1)[..., None], coppo, tegola)
    # Ombra del coppo sulla tegola accanto, e il corso sopra che si sovrappone (gronda di ogni corso).
    ombra = np.clip(1 - (w - 1) / 0.35, 0, 1) * (w >= 1)
    img = img * (1 - 0.28 * ombra)[..., None]
    gronda_corso = np.clip((v - 0.9) / 0.1, 0, 1)
    labbro = np.clip(1 - np.abs(v - 0.88) / 0.025, 0, 1)
    img = img * (1 - 0.45 * gronda_corso)[..., None] + 0.08 * labbro[..., None]
    # Terra e polvere, toni sparsi, licheni grigio-verdi a chiazze.
    img = img * (0.86 + 0.24 * n + 0.08 * (fine - 0.5))[..., None]
    licheni = np.clip((fbm(L, 10, 3, 73) - 0.68) * 5, 0, 1)[..., None] * 0.4
    img = img * (1 - licheni) + np.array([0.56, 0.58, 0.48]) * licheni * (0.8 + 0.3 * fine[..., None])
    return np.clip(img, 0, 1)


def mattoni_crudi(intonaco=False):
    """Muro di mattoni crudi (argilla e paglia seccate al sole), 0,42 x 0,12 m con giunti di fango;
    spigoli consumati, colature verticali della pioggia. Sei mattoni per fila, diciotto file."""
    rng = np.random.default_rng(80)
    L = LATO
    file, per_fila = 18, 6
    h, w = L / file, L / per_fila
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    r = (yy // h).astype(int)
    sx = xx + (r % 2) * w / 2
    c = (sx // w).astype(int) % per_fila
    fu = (sx % w) / w; fv = (yy % h) / h
    toni = rng.uniform(0.85, 1.12, size=(file, per_fila))
    tinte = np.array([[0.62, 0.48, 0.32], [0.58, 0.44, 0.29], [0.66, 0.53, 0.36], [0.55, 0.42, 0.30]])
    t = rng.integers(len(tinte), size=(file, per_fila))
    n = fbm(L, 6, 5, 81); fine = fbm(L, 48, 3, 82)
    mattone = tinte[t[r, c]] * (toni[r, c] * (0.86 + 0.22 * n + 0.12 * (fine - 0.5)))[..., None]
    # Giunti di fango un po' rientrati; spigoli arrotondati e irregolari.
    bordo = np.minimum(np.minimum(fu, 1 - fu) * w, np.minimum(fv, 1 - fv) * h)
    irregolare = 2.2 + 1.6 * fbm(L, 32, 2, 83)
    giunto = np.clip(1 - (bordo - 0.5) / irregolare, 0, 1)
    fango = np.array([0.50, 0.40, 0.29]) * (0.8 + 0.3 * fine[..., None])
    img = mattone * (1 - giunto[..., None]) + fango * giunto[..., None] * 0.85
    # Luce in alto sul mattone, ombra sotto (il giunto rientra).
    img = img * (1 + 0.08 * np.clip(1 - fv / 0.2, 0, 1) - 0.12 * np.clip((fv - 0.8) / 0.2, 0, 1))[..., None]
    # Paglia nell'impasto.
    pagliuzze = fili(rng, 1400, L, [(190, 160, 100), (176, 144, 88)], lung=(2, 5), spessore=(0.6, 1.0),
                     luce=(0.9, 1.05), inclinazione=1.6)
    maschera = (pagliuzze.max(axis=-1, keepdims=True) > 0.25) * 0.55
    img = img * (1 - maschera) + pagliuzze * maschera
    # Colature: strisce verticali appena più scure.
    colature = np.clip((rumore_anisotropo(L, 40, 3, 84) - 0.6) * 3, 0, 1)[..., None]
    img = img * (1 - 0.15 * colature)
    if not intonaco:
        return np.clip(img, 0, 1)
    # Intonaco d'argilla depurata sopra (verificato il 03/12/2026: a Marzabotto e nelle case etrusche
    # i mattoni crudi erano rivestiti d'argilla cruda, non di calce, che arriva più tardi): steso a
    # mano, color terra chiara, con le crepe, e a chiazze caduto dove si vedono i mattoni sotto.
    calce = np.array([0.80, 0.69, 0.53])
    stesa = calce * (0.9 + 0.16 * fbm(L, 5, 5, 85)[..., None] + 0.05 * (fine[..., None] - 0.5))
    tono = np.clip((fbm(L, 3, 3, 86) - 0.5) * 2.5, -1, 1)[..., None]
    stesa = stesa * (1 + 0.05 * tono) + np.array([0.06, 0.03, -0.01]) * np.clip(tono, 0, 1)
    caduto = np.clip((fbm(L, 5, 5, 87) - 0.71) * 9, 0, 1)
    bordo_caduto = np.clip(1 - np.abs(fbm(L, 5, 5, 87) - 0.71) / 0.012, 0, 1)
    d1, d2, _ = _voronoi(rng, 60, L)
    crepe = np.clip(1.0 - (d2 - d1) / 1.1, 0, 1) * np.clip((fbm(L, 6, 3, 88) - 0.62) * 4, 0, 1)
    stesa = stesa * (1 - 0.25 * crepe)[..., None]
    sporco = np.clip((fbm(L, 4, 4, 89) - 0.45) * 2, 0, 1)[..., None]
    stesa = stesa * (1 - 0.12 * sporco) + np.array([0.04, 0.02, 0.0]) * sporco
    img = stesa * (1 - caduto[..., None]) + img * caduto[..., None]
    img = img * (1 - 0.18 * bordo_caduto)[..., None]
    return np.clip(img, 0, 1)


def intonaco_argilla():
    return mattoni_crudi(intonaco=True)


def ciottoli():
    """Zoccolo di ciottoli di fiume murati con il fango: tondi, un po' allungati e posati di piatto,
    grigi, ocra e bianchicci, con la malta di fango che si vede fra uno e l'altro."""
    rng = np.random.default_rng(90)
    L = LATO
    # Griglia mossa (file sfalsate): i sassi stanno fitti, senza buchi di malta troppo larghi.
    file, per_fila = 12, 9
    punti = []
    for r_ in range(file):
        for c_ in range(per_fila):
            punti.append(((c_ + 0.5 * (r_ % 2) + rng.uniform(-0.3, 0.3)) * L / per_fila % L,
                          (r_ + rng.uniform(-0.25, 0.25)) * L / file % L))
    punti = np.array(punti)
    n_s = len(punti)
    # Distanze in uno spazio schiacciato in altezza: i sassi vengono più larghi che alti.
    sy = 1.3
    vicini = np.full(n_s, 1e9)
    for a in range(n_s):
        for b in range(n_s):
            if a == b:
                continue
            dx = (punti[a, 0] - punti[b, 0] + L / 2) % L - L / 2
            dy = ((punti[a, 1] - punti[b, 1] + L / 2) % L - L / 2) * sy
            vicini[a] = min(vicini[a], math.hypot(dx, dy))
    raggio = vicini / 2 * rng.uniform(1.15, 1.45, size=n_s)
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    d1 = np.full((L, L), 1e9); d2 = np.full((L, L), 1e9); idx = np.zeros((L, L), int)
    for k, (px, py) in enumerate(punti):
        dx = (xx - px + L / 2) % L - L / 2
        dy = ((yy - py + L / 2) % L - L / 2) * sy
        dd = np.hypot(dx, dy)
        vicino = dd < d1
        d2 = np.where(vicino, d1, np.minimum(d2, dd)); idx = np.where(vicino, k, idx); d1 = np.minimum(d1, dd)
    tinte = np.array([[0.58, 0.56, 0.52], [0.66, 0.62, 0.55], [0.52, 0.50, 0.48], [0.70, 0.66, 0.58],
                      [0.60, 0.52, 0.42], [0.46, 0.45, 0.44]])
    t = rng.integers(len(tinte), size=n_s); luce = rng.uniform(0.85, 1.15, size=n_s)
    r = raggio[idx]
    q = np.clip(d1 / r, 0, 1)
    tondo = np.sqrt(np.clip(1 - q * q, 0, 1))
    n = fbm(L, 16, 3, 91)
    sasso = tinte[t[idx]] * (luce[idx] * (0.45 + 0.6 * tondo) * (0.9 + 0.2 * n))[..., None]
    # Malta fuori dal sasso e sul confine fra due sassi.
    fuori = np.clip((q - 0.93) / 0.07, 0, 1)
    confine = np.clip(1 - (d2 - d1 - 2.0) / 2.5, 0, 1)
    giunto = np.maximum(fuori, confine)[..., None]
    malta = np.array([0.46, 0.38, 0.28]) * (0.7 + 0.35 * fbm(L, 24, 3, 92))[..., None]
    return np.clip(sasso * (1 - giunto) + malta * giunto, 0, 1)


def selenite(tinta_base=(0.70, 0.70, 0.69), seme=100, brilli_quota=0.25, ocra_forza=0.35):
    """Blocchi squadrati di selenite (il gesso cristallino dei colli), a secco: quattro corsi per
    ripetizione, blocchi di lunghezza diversa sfalsati; grigio chiaro lattiginoso (la "lucentezza
    lattiginosa" da cui il nome, verificato il 03/12/2026) con i riflessi del cristallo, vene, poche
    macchie ocra e il bordo di ogni blocco appena smussato. Con altri colori fa l'arenaria."""
    rng = np.random.default_rng(seme)
    L = LATO
    corsi = 4
    h = L / corsi
    img = np.zeros((L, L, 3))
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    n = fbm(L, 6, 5, 101); fine = fbm(L, 64, 2, 102)
    vene = np.abs(fbm(L, 12, 4, 103) - 0.5) * 2
    for k in range(corsi):
        # Lunghezze dei blocchi del corso (in pixel), che sommano al lato.
        lung = []
        while sum(lung) < L - 150:
            lung.append(int(rng.uniform(150, 260)))
        lung.append(L - sum(lung))
        sfasa = int(rng.uniform(0, L))
        x0 = 0
        for j, lj in enumerate(lung):
            tono = rng.uniform(0.86, 1.08)
            tinta = np.array(tinta_base) * tono + np.array([0.04, 0.02, -0.02]) * rng.uniform(-1, 1.5)
            fu = ((xx - sfasa - x0) % L) / lj
            dentro = (fu < 1) & (yy >= k * h) & (yy < (k + 1) * h)
            fv = (yy - k * h) / h
            bordo = np.minimum(np.minimum(fu, 1 - fu) * lj, np.minimum(fv, 1 - fv) * h)
            smusso = np.clip(bordo / 6.0, 0, 1)
            luce = 1 + 0.10 * np.clip(1 - fv * h / 8, 0, 1) - 0.18 * np.clip(1 - (1 - fv) * h / 8, 0, 1)
            blocco = tinta * ((0.55 + 0.45 * smusso) * luce)[..., None]
            img = np.where(dentro[..., None], blocco, img)
            x0 += lj
    img = img * (0.86 + 0.22 * n + 0.07 * (fine - 0.5))[..., None]
    img = img * (1 - 0.07 * np.clip(1 - vene / 0.04, 0, 1))[..., None]
    # Riflessi del cristallo: puntini chiari sparsi.
    brilli = (np.random.default_rng(104).random((L, L)) > 0.994) * brilli_quota
    img = img + brilli[..., None]
    ocra = np.clip((fbm(L, 5, 4, 105) - 0.5) * 3.0, 0, 1)[..., None] * ocra_forza
    img = img * (1 - ocra) + img * np.array([1.05, 0.9, 0.72]) * ocra
    # Colature scure dell'acqua sotto i giunti dei corsi.
    colature = np.clip((rumore_anisotropo(L, 36, 3, 106) - 0.58) * 3, 0, 1) * (0.4 + 0.6 * ((yy % h) / h))
    img = img * (1 - 0.07 * colature)[..., None]
    return np.clip(img, 0, 1)


def arenaria():
    """Blocchi di arenaria dei colli (la pietra delle stele e dei basamenti): giallo grigia, granulosa,
    senza i riflessi della selenite."""
    img = selenite(tinta_base=(0.70, 0.61, 0.46), seme=110, brilli_quota=0.0, ocra_forza=0.5)
    grana = np.random.default_rng(111).random((LATO, LATO))[..., None]
    return np.clip(img * (0.94 + 0.12 * grana), 0, 1)


def fregio_dipinto():
    """Lastre di cotto dipinte del rivestimento dei templi (rosso d'ocra, nero, bianco, un po' di blu
    egizio: i colori trovati al tempio di Marzabotto, verificato il 03/12/2026). La texture copre
    l'altezza di una lastra (v da 0 in basso a 1 in alto) e quattro lastre in larghezza: in basso il
    listello nero, la fascia a scacchiera, la fascia rossa con le linguette bianche e nere, in alto
    la cornice bianca e blu."""
    L = LATO
    img = np.zeros((L, L, 3))
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    v = 1 - yy / L     # 0 in basso
    rosso, nero, bianco, blu = np.array([0.62, 0.22, 0.14]), np.array([0.12, 0.10, 0.09]), np.array([0.86, 0.80, 0.68]), np.array([0.24, 0.34, 0.48])
    img[:] = rosso
    def fascia(a, b, col):
        m = (v >= a) & (v < b)
        img[m] = col
    fascia(0.0, 0.08, nero)
    # Scacchiera nera e bianca.
    m = (v >= 0.10) & (v < 0.30)
    sc = ((xx // (L / 32)).astype(int) + ((v - 0.10) // 0.10).astype(int)) % 2 == 0
    img[m & sc] = nero; img[m & ~sc] = bianco
    fascia(0.30, 0.33, nero)
    # Linguette: archetti bianchi e neri alternati sul rosso.
    m = (v >= 0.36) & (v < 0.74)
    passo = L / 16
    u = (xx % passo) / passo
    k = (xx // passo).astype(int)
    t = (v - 0.36) / 0.38                      # 0-1 dentro la fascia
    cima = np.clip((t - 0.55) / 0.4, 0, 1)      # la linguetta si arrotonda in alto
    dentro = (np.abs(u - 0.5) < 0.36 * np.sqrt(np.clip(1 - cima ** 2, 0, 1))) & (t > 0.06) & (t < 0.95)
    img[m & dentro & (k % 2 == 0)] = bianco
    img[m & dentro & (k % 2 == 1)] = nero
    fascia(0.76, 0.80, bianco)
    fascia(0.80, 0.92, blu)
    fascia(0.92, 1.01, bianco)
    # Il colore steso a mano e il cotto che affiora.
    n = fbm(L, 8, 4, 120)
    img = img * (0.88 + 0.2 * n)[..., None]
    consumato = np.clip((fbm(L, 6, 4, 121) - 0.66) * 4, 0, 1)[..., None]
    return np.clip(img * (1 - consumato) + np.array([0.70, 0.42, 0.28]) * consumato, 0, 1)


def tela():
    """Tela di lino delle tende del mercato, chiara con le righe d'ocra rossa."""
    L = LATO
    yy, xx = np.mgrid[0:L, 0:L].astype(float)
    trama = 0.94 + 0.06 * np.sin(xx * 1.3) * np.sin(yy * 1.3)
    img = np.array([0.82, 0.76, 0.62]) * (trama * (0.9 + 0.16 * fbm(L, 6, 4, 130)))[..., None]
    righe = ((xx // (L / 8)).astype(int) % 2 == 0) & ((xx % (L / 8)) < L / 20)
    img[righe] = img[righe] * np.array([0.82, 0.42, 0.30]) / 0.82
    return np.clip(img, 0, 1)


TEXTURE_ANTICHITA = [("tegole", tegole), ("mattoni_crudi", mattoni_crudi), ("intonaco_argilla", intonaco_argilla),
                     ("ciottoli", ciottoli), ("selenite", selenite), ("arenaria", arenaria),
                     ("fregio_dipinto", fregio_dipinto), ("tela", tela)]


TEXTURE_PROTOURBANO = [("intonaco", intonaco), ("terra", terra)]


def main(uscita):
    os.makedirs(uscita, exist_ok=True)
    for nome, fn in [("paglia", paglia), ("argilla", argilla), ("legno", legno), ("corteccia", corteccia),
                     ("pietra", pietra), ("erba", erba), ("erba_secca", erba_secca), ("macchie", macchie)] + TEXTURE_ANIMALI + TEXTURE_PROTOURBANO + TEXTURE_ANTICHITA:
        salva(fn(), os.path.join(uscita, nome + ".png"))
    for nome, fn in TEXTURE_CIOCCHE:
        fn().save(os.path.join(uscita, nome + ".png"))
    for nome, (seme, toni) in SPECIE_FOGLIE.items():
        foglie(seme, toni).save(os.path.join(uscita, nome + ".png"))
    print("Texture scritte in", uscita)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[2] == "protourbano":
        # Solo le texture nuove dell'abitato protourbano (27/11/2026).
        for nome, fn in TEXTURE_PROTOURBANO:
            salva(fn(), os.path.join(sys.argv[1], nome + ".png"))
    elif len(sys.argv) > 2 and sys.argv[2] == "antichita":
        # Solo le texture dell'Era dell'Antichità (prova di stile del 03/12/2026).
        for nome, fn in TEXTURE_ANTICHITA:
            salva(fn(), os.path.join(sys.argv[1], nome + ".png"))
    elif len(sys.argv) > 2 and sys.argv[2] == "animali":
        # Solo le texture degli animali, senza riscrivere le altre.
        for nome, fn in TEXTURE_ANIMALI:
            salva(fn(), os.path.join(sys.argv[1], nome + ".png"))
        for nome, fn in TEXTURE_CIOCCHE:
            fn().save(os.path.join(sys.argv[1], nome + ".png"))
    else:
        main(sys.argv[1] if len(sys.argv) > 1 else "gioco/asset/texture")
