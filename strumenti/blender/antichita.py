"""Prova di stile dell'Era dell'Antichità (epoca 3, la città-stato; proposta di Claude del 03/12/2026,
da guardare con Fede: "vai", dopo la domanda sui modelli della seconda era).

Riferimenti per la mappa pedecollinare (area emiliana):
- le case di Marzabotto (Kainua), la città fondata con il reticolo regolare: zoccolo di ciottoli di
  fiume, muri di mattoni crudi intonacati, tetti di tegole piane e coppi con le antefisse di cotto
  lungo la gronda, stanze attorno a una corte con il pozzo, ingresso dalla via per un corridoio;
- la casa ad atrio con l'apertura nel tetto e la vasca sotto, che raccoglie la pioggia;
- le mura di blocchi squadrati di selenite di Bologna (il gesso cristallino dei colli; sulla mappa
  sono i gessi), con il terrapieno dietro e le porte ad arco fra due torri.

Le case stanno su un lotto da 20 m (16 x 16 di casa, la porta sulla via verso +x); i tratti di mura
sono lunghi 10 m come quelli del recinto, la porta 20 m (due tratti), l'esterno verso -y.

Coordinate di Blender: x verso la via (la porta), z in alto (in Godot la porta guarda +x).

Uso:  blender-py strumenti/blender/antichita.py gioco/asset/antichita [nomi,separati,da,virgole]
Le texture nuove (tegole, mattoni crudi, intonaco di calce, ciottoli, selenite) si fanno prima con
`python3 strumenti/blender/texture_procedurali.py gioco/asset/texture antichita`.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prova_stile_verosimile as base  # noqa: E402  (legge la cartella d'uscita da sys.argv[1])
import villaggio  # noqa: E402
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

USCITA = base.USCITA
LATO_CASA = 8.0       # mezza larghezza della casa (16 m sul lotto da 20)
ALA = 4.5             # profondità delle stanze attorno alla corte
PIANO = 2.9           # altezza di un piano sopra lo zoccolo
ZOCCOLO = 0.7         # cima dello zoccolo di ciottoli
PENDENZA = math.radians(22)
LUNGO_TRATTO = 10.0


def materiali():
    m = villaggio.materiali()
    m["tegole"] = base.materiale("tegole", "tegole", ruvidezza=0.8)
    m["mattoni"] = base.materiale("mattoni_crudi", "mattoni_crudi")
    m["intonaco"] = base.materiale("intonaco_calce", "intonaco_calce")
    # Tinte delle case, perché la via non sia tutta uguale: ocra e rosa di terra.
    m["intonaco_ocra"] = base.materiale("intonaco_ocra", "intonaco_calce", tinta=(1.0, 0.86, 0.66))
    m["intonaco_rosa"] = base.materiale("intonaco_rosa", "intonaco_calce", tinta=(1.0, 0.84, 0.76))
    m["ciottoli"] = base.materiale("ciottoli", "ciottoli")
    m["selenite"] = base.materiale("selenite", "selenite", ruvidezza=0.7)
    m["cotto"] = base.materiale("cotto", "argilla", tinta=(1.05, 0.62, 0.45))
    m["terra"] = base.materiale("terra", "terra")
    m["acqua"] = base.materiale("acqua_vasca", "pietra", tinta=(0.22, 0.3, 0.32), ruvidezza=0.15)
    return m


# ---------- pezzi ----------
def _applica(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def anello(nome, ox, oy, ix, iy, z0, z1, mat, tile=2.5, tagli=4):
    """Prisma ad anello: il rettangolo esterno (mezze misure ox, oy) meno quello interno (ix, iy),
    da z0 a z1. Sono i muri di una casa a corte visti come un blocco: le stanze non si vedono."""
    bm = bmesh.new()
    def anello_v(hx, hy, z):
        return [bm.verts.new(p) for p in [(hx, hy, z), (-hx, hy, z), (-hx, -hy, z), (hx, -hy, z)]]
    eb, et = anello_v(ox, oy, z0), anello_v(ox, oy, z1)
    ib, it = anello_v(ix, iy, z0), anello_v(ix, iy, z1)
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new([eb[k], eb[j], et[j], et[k]])
        bm.faces.new([ib[j], ib[k], it[k], it[j]])
        bm.faces.new([et[k], et[j], it[j], it[k]])
        bm.faces.new([eb[j], eb[k], ib[k], ib[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if tagli:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=tagli, use_grid_fill=True)
    bm.normal_update()
    return base.da_bmesh(nome, bm, mat, tile=tile)


def uv_falde(ob, tile=2.0):
    """UV dei tetti di tegole: u attraverso la falda, v lungo la pendenza, con la gronda di ogni corso
    sempre verso valle (nella texture la gronda del corso è in basso)."""
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        for li in poly.loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co
            if abs(n.z) < 0.3:
                uv[li].uv = ((p.x + p.y) / tile, p.z / tile)  # bordi verticali
            elif abs(n.x) >= abs(n.y):
                uv[li].uv = (p.y / tile, -p.x * math.copysign(1, n.x) / tile)
            else:
                uv[li].uv = (p.x / tile, -p.y * math.copysign(1, n.y) / tile)


def tetto_anello(nome, est, colmo, inn, z_e, z_c, z_i, mat, spessore=0.16):
    """Tetto di tegole ad anello attorno alla corte: falde esterne dalla gronda (est) al colmo, falde
    interne dal colmo alla gronda sulla corte (inn). Agli angoli le falde si incontrano da sole nei
    displuvi e nei compluvi. Ogni rettangolo è dato dalle sue mezze misure (hx, hy)."""
    bm = bmesh.new()
    def anello_v(r, z):
        hx, hy = r
        return [bm.verts.new(p) for p in [(hx, hy, z), (-hx, hy, z), (-hx, -hy, z), (hx, -hy, z)]]
    E, C, I = anello_v(est, z_e), anello_v(colmo, z_c), anello_v(inn, z_i)
    Eb, Cb, Ib = anello_v(est, z_e - spessore), anello_v(colmo, z_c - spessore), anello_v(inn, z_i - spessore)
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new([E[k], E[j], C[j], C[k]])
        bm.faces.new([C[k], C[j], I[j], I[k]])
        bm.faces.new([Eb[j], Eb[k], Cb[k], Cb[j]])
        bm.faces.new([Cb[j], Cb[k], Ib[k], Ib[j]])
        bm.faces.new([E[j], E[k], Eb[k], Eb[j]])
        bm.faces.new([I[k], I[j], Ib[j], Ib[k]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    ob = base.da_bmesh(nome, bm, mat, uv=False)
    uv_falde(ob)
    return ob, (E, C, I)


def coppi_di_colmo(parti, m, est, colmo, inn, z_e, z_c, z_i, interno=True):
    """Coppi sul colmo, sui displuvi e sui compluvi: mezzi cilindri di cotto lungo gli spigoli."""
    def angolo(r, z, k):
        sx, sy = [(1, 1), (-1, 1), (-1, -1), (1, -1)][k]
        return (sx * r[0], sy * r[1], z)
    for k in range(4):
        j = (k + 1) % 4
        a, b = angolo(colmo, z_c, k), angolo(colmo, z_c, j)
        parti.append(base.cilindro_tra("coppo_colmo", a, b, 0.15, 0.15, m["cotto"], lati=6, uv_tile=0.5))
        parti.append(base.cilindro_tra("coppo_displuvio", angolo(est, z_e, k), a, 0.13, 0.13, m["cotto"], lati=6, uv_tile=0.5))
        if interno:
            parti.append(base.cilindro_tra("coppo_compluvio", a, angolo(inn, z_i, k), 0.1, 0.1, m["cotto"], lati=5, uv_tile=0.5))


def antefisse(parti, m, hx, hy, z, passo=1.0):
    """Antefisse di cotto lungo la gronda esterna: lastrine dritte alla testa di ogni fila di coppi,
    un po' sopra la gronda (le facce dipinte delle case etrusche, qui solo la sagoma)."""
    for asse, mezzo, altro in ((0, hx, hy), (1, hy, hx)):
        n = int(2 * altro / passo)
        for s in (-1, 1):
            for k in range(n + 1):
                t = -altro + k * 2 * altro / n
                if asse == 0:
                    c, d = (s * (mezzo + 0.02), t, z + 0.08), (0.05, 0.24, 0.3)
                else:
                    c, d = (t, s * (mezzo + 0.02), z + 0.08), (0.24, 0.05, 0.3)
                parti.append(base.scatola("antefissa", d, c, m["cotto"]))


def vano(parti, m, x, y, z, largo, alto, verso, architrave=True, soglia=False):
    """Apertura nel muro: il vano scuro appena sporgente, l'architrave di legno sopra e, per le porte,
    la soglia di pietra. verso: "+x", "-x", "+y", "-y" (dove guarda il muro)."""
    sx = {"+x": 1, "-x": -1}.get(verso, 0)
    sy = {"+y": 1, "-y": -1}.get(verso, 0)
    lungo_x = sy != 0
    d = (largo, 0.1, alto) if lungo_x else (0.1, largo, alto)
    parti.append(base.scatola("vano", d, (x + sx * 0.02, y + sy * 0.02, z + alto / 2), m["vano"]))
    if architrave:
        da = (largo + 0.4, 0.1, 0.18) if lungo_x else (0.1, largo + 0.4, 0.18)
        parti.append(base.scatola("architrave", da, (x + sx * 0.03, y + sy * 0.03, z + alto + 0.09), m["legno"]))
    if soglia:
        ds = (largo + 0.3, 0.6, 0.12) if lungo_x else (0.6, largo + 0.3, 0.12)
        parti.append(base.scatola("soglia", ds, (x + sx * 0.25, y + sy * 0.25, z - 0.04), m["pietra"]))


def dolio(parti, m, x, y, alto=1.0, sepolto=0.25):
    """Grande giara di cotto per le scorte, interrata per un terzo."""
    z0 = -sepolto
    r = alto * 0.42
    parti.append(base.cilindro_tra("dolio_basso", (x, y, z0), (x, y, z0 + alto * 0.55), r * 0.6, r, m["cotto"], lati=10, uv_tile=0.8))
    parti.append(base.cilindro_tra("dolio_alto", (x, y, z0 + alto * 0.55), (x, y, z0 + alto * 0.92), r, r * 0.55, m["cotto"], lati=10, uv_tile=0.8))
    parti.append(base.cilindro_tra("dolio_bocca", (x, y, z0 + alto * 0.92), (x, y, z0 + alto), r * 0.6, r * 0.6, m["cotto"], lati=10, uv_tile=0.8))
    parti.append(base.cilindro_tra("dolio_dentro", (x, y, z0 + alto * 0.95), (x, y, z0 + alto + 0.01), r * 0.45, r * 0.45, m["vano"], lati=10))


def pozzo_corte(parti, m, x, y):
    """Pozzo della corte: la vera tonda di pietra, la bocca scura, la trave con la carrucola."""
    parti.append(base.cilindro_tra("vera", (x, y, -0.2), (x, y, 0.8), 0.6, 0.58, m["selenite"], lati=12, uv_tile=1.0))
    parti.append(base.cilindro_tra("bocca", (x, y, 0.79), (x, y, 0.81), 0.45, 0.45, m["vano"], lati=12))
    for s in (-1, 1):
        parti.append(base.cilindro_tra("ritto", (x, y + s * 0.7, -0.1), (x, y + s * 0.7, 1.9), 0.07, 0.06, m["legno"], lati=6))
    parti.append(base.cilindro_tra("trave", (x, y - 0.8, 1.85), (x, y + 0.8, 1.85), 0.06, 0.06, m["legno"], lati=6))
    parti.append(base.cilindro_tra("carrucola", (x, y - 0.06, 1.7), (x, y + 0.06, 1.7), 0.14, 0.14, m["legno"], lati=8))


def focolare(parti, m, rnd, x, y, seme):
    for k in range(8):
        a = k / 8 * 2 * math.pi
        parti.append(villaggio.sasso("sasso_focolare", (0.3, 0.24, 0.18), (x + 0.55 * math.cos(a), y + 0.55 * math.sin(a), 0), m["pietra"], seme + k))
    parti.append(base.cilindro_tra("cenere", (x, y, -0.05), (x, y, 0.06), 0.45, 0.42, m["cenere"], lati=10))


# ---------- case ----------
def casa_corte(nome, seme, piani=1, atrio=False, tinta="intonaco"):
    """Casa a corte su un lotto da 20 m: quattro ali di stanze profonde 4,5 m attorno a una corte di
    7 x 7, zoccolo di ciottoli, muri di mattoni crudi intonacati, tetto di tegole ad anello che
    scola verso fuori e verso la corte. La porta sulla via (+x) entra nella corte per un corridoio.
    piani=2: la casa della densità alta, con il piano sopra e due botteghe sulla via.
    atrio=True: la variante ad atrio, con il tetto che sporge sulla corte fino a lasciare solo
    un'apertura di 3 x 3 m sopra la vasca della pioggia, retto da quattro pilastri di legno."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    o, i = LATO_CASA, LATO_CASA - ALA
    alto = ZOCCOLO + PIANO * piani
    # Zoccolo di ciottoli, un po' più largo del muro, e i muri.
    parti.append(anello("zoccolo", o + 0.08, o + 0.08, i - 0.08, i - 0.08, -0.25, ZOCCOLO, m["ciottoli"], tile=1.6, tagli=3))
    parti.append(anello("muri", o, o, i, i, ZOCCOLO, alto, m[tinta], tile=2.5, tagli=5))
    # Corte: terra battuta.
    parti.append(base.scatola("corte", (2 * i - 0.1, 2 * i - 0.1, 0.12), (0, 0, 0.0), m["terra"], tagli=3))
    # Tetto.
    z_e = alto - 0.05
    sporto, sporto_corte = 0.6, (2.0 if atrio else 0.45)
    meta = (o + i) / 2
    z_c = z_e + math.tan(PENDENZA) * (o + sporto - meta)
    z_i = z_c - math.tan(PENDENZA) * (meta - (i - sporto_corte))
    est, colmo, inn = (o + sporto,) * 2, (meta,) * 2, (i - sporto_corte,) * 2
    tetto, _ = tetto_anello("tetto", est, colmo, inn, z_e, z_c, z_i, m["tegole"])
    parti.append(tetto)
    coppi_di_colmo(parti, m, est, colmo, inn, z_e + 0.02, z_c + 0.02, z_i + 0.02)
    antefisse(parti, m, o + sporto, o + sporto, z_e)
    # Travi che sporgono sotto la gronda (le teste dei correnti), sui quattro lati.
    for k in range(-7, 8, 2):
        for s in (-1, 1):
            parti.append(base.scatola("testa_trave", (0.5, 0.16, 0.16), (s * (o + 0.2), k, z_e - 0.22), m["legno"]))
            parti.append(base.scatola("testa_trave", (0.16, 0.5, 0.16), (k, s * (o + 0.2), z_e - 0.22), m["legno"]))
    # Porta sulla via, con il corridoio fino alla corte.
    yp = 0.0 if not atrio else -2.5
    vano(parti, m, o, yp, ZOCCOLO, 1.5, 2.3, "+x", soglia=True)
    vano(parti, m, i, yp, ZOCCOLO - 0.6, 1.5, 2.6, "-x", architrave=False)
    parti.append(base.scatola("battente", (0.08, 0.8, 2.2), (o - 0.2, yp + 1.05, ZOCCOLO + 1.1), m["legno"]))
    # Finestre: piccole e alte, una o due per lato e per piano.
    finestre = [("+x", o, 5.0), ("+x", o, -5.0), ("-x", -o, 3.0), ("-x", -o, -3.5), ("+y", o, 4.0), ("+y", o, -2.5),
                ("-y", -o, 1.5), ("-y", -o, -5.0)]
    for piano in range(piani):
        zf = ZOCCOLO + piano * PIANO + 1.7
        for verso, pos, t in finestre:
            if piani == 2 and piano == 0 and verso == "+x":
                continue  # al pian terreno sulla via ci sono le botteghe
            x, y = (pos, t) if "x" in verso else (t, pos)
            vano(parti, m, x, y, zf, 0.55, 0.6, verso)
    if piani == 2:
        # Botteghe sulla via: due aperture larghe con l'imposta di tavole alzata a tettoia, il banco.
        for yb in (-4.6, 4.6):
            vano(parti, m, o, yb, ZOCCOLO - 0.5, 2.6, 2.6, "+x")
            parti.append(base.scatola("banco", (0.7, 2.4, 0.9), (o + 0.4, yb, 0.45), m["legno"]))
            imposta = base.scatola("imposta", (1.3, 2.7, 0.07), (o + 0.62, yb, ZOCCOLO + 2.25), m["legno"])
            imposta.rotation_euler.y = math.radians(-18)
            parti.append(_applica(imposta))
            for k in range(3):
                dolio(parti, m, o + 0.35, yb - 0.8 + k * 0.8, alto=0.45, sepolto=-0.9)
        # La linea del solaio: una fascia di travi tutto attorno.
        parti.append(anello("solaio", o + 0.06, o + 0.06, o - 0.1, o - 0.1, ZOCCOLO + PIANO - 0.1, ZOCCOLO + PIANO + 0.12, m["legno"], tile=1.5, tagli=0))
    # Corte.
    if atrio:
        # Vasca della pioggia sotto l'apertura, i quattro pilastri di legno, le travi.
        ap = i - sporto_corte
        parti.append(base.scatola("bordo_vasca", (2 * ap + 0.4, 2 * ap + 0.4, 0.25), (0, 0, 0.05), m["selenite"]))
        parti.append(base.scatola("acqua", (2 * ap - 0.2, 2 * ap - 0.2, 0.05), (0, 0, 0.16), m["acqua"]))
        for sx in (-1, 1):
            for sy in (-1, 1):
                parti.append(base.scatola("pilastro", (0.3, 0.3, z_i - 0.1), (sx * (ap + 0.15), sy * (ap + 0.15), (z_i - 0.1) / 2), m["legno"]))
        for s in (-1, 1):
            parti.append(base.scatola("trave_atrio", (2 * ap + 0.6, 0.28, 0.3), (0, s * (ap + 0.15), z_i - 0.2), m["legno"]))
            parti.append(base.scatola("trave_atrio", (0.28, 2 * ap + 0.6, 0.3), (s * (ap + 0.15), 0, z_i - 0.2), m["legno"]))
        for k in range(3):
            dolio(parti, m, -i + 0.8, -2.0 + k * 1.1)
        focolare(parti, m, rnd, 2.6, 2.4, seme + 30)
    else:
        pozzo_corte(parti, m, -1.2, 1.3)
        for k in range(3):
            dolio(parti, m, -i + 0.8, -2.4 + k * 1.1)
        focolare(parti, m, rnd, 1.8, -1.8, seme + 30)
        # Canaletta di scolo della corte che esce sotto il muro verso la via.
        parti.append(base.scatola("canaletta", (i + 0.2, 0.3, 0.1), (i / 2 + 0.1, 2.5, 0.04), m["pietra"]))
    if piani == 1 and not atrio:
        # Sul retro, una tettoia di tegole per la legna appoggiata al muro.
        tettoia = base.scatola("tettoia", (1.8, 5.0, 0.12), (-o - 0.9, 0, 2.35), m["tegole"])
        tettoia.rotation_euler.y = math.radians(-14)
        parti.append(_applica(tettoia))
        for y in (-2.3, 2.3):
            parti.append(base.cilindro_tra("palo", (-o - 1.6, y, -0.1), (-o - 1.6, y, 2.05), 0.08, 0.07, m["legno"], lati=6))
        villaggio._catasta(parti, m, rnd, -o - 0.8, -1.0, lungo=2.0)
        villaggio._catasta(parti, m, rnd, -o - 0.8, 1.2, lungo=2.0)
    return base.unisci(nome, parti)


def cantiere_casa_corte(nome, seme):
    """Casa a corte in costruzione: lo zoccolo di ciottoli finito, i muri di mattoni crudi a
    metà (più alti verso la via, appena cominciati dietro), i ponteggi di pali, le prime travi del
    tetto su un'ala; accanto i mattoni stesi a seccare, la fossa del fango con la paglia, le tegole
    impilate."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    o, i = LATO_CASA, LATO_CASA - ALA
    parti.append(anello("zoccolo", o + 0.08, o + 0.08, i - 0.08, i - 0.08, -0.25, ZOCCOLO, m["ciottoli"], tile=1.6, tagli=3))
    # Muri a gradoni: ogni ala ha la sua altezza, e scende a scalini verso l'ala dopo.
    altezze = {"+x": 2.6, "+y": 1.9, "-x": 0.9, "-y": 1.4}
    for verso, h in altezze.items():
        if verso in ("+x", "-x"):
            s = 1 if verso == "+x" else -1
            parti.append(base.scatola("muro", (ALA, 2 * o - 3.0, h), (s * (o + i) / 2, 0, ZOCCOLO + h / 2), m["mattoni"], tagli=3))
            for sy in (-1, 1):
                parti.append(base.scatola("muro_gradino", (ALA, 1.5, h * 0.6), (s * (o + i) / 2, sy * (o - 0.75), ZOCCOLO + h * 0.3), m["mattoni"]))
        else:
            s = 1 if verso == "+y" else -1
            parti.append(base.scatola("muro", (2 * i, ALA, h), (0, s * (o + i) / 2, ZOCCOLO + h / 2), m["mattoni"], tagli=3))
    # Porta già aperta sulla via, con l'architrave.
    vano(parti, m, o, 0.0, ZOCCOLO, 1.5, 1.9, "+x", soglia=True, architrave=False)
    parti.append(base.scatola("architrave", (0.18, 2.0, 0.2), (o - 0.1, 0.0, ZOCCOLO + 2.5), m["legno"]))
    # Ponteggio di pali sul fronte, con le tavole.
    for y in (-6.0, -2.0, 2.0, 6.0):
        for dx in (0.6, 1.5):
            parti.append(base.cilindro_tra("palo_ponteggio", (o + dx, y, -0.2), (o + dx, y, 3.9), 0.07, 0.06, m["corteccia"], lati=6))
    for z in (1.6, 3.2):
        for dx in (0.6, 1.5):
            parti.append(base.cilindro_tra("traverso", (o + dx, -6.3, z), (o + dx, 6.3, z), 0.05, 0.05, m["corteccia"], lati=5))
        parti.append(base.scatola("tavolato", (1.1, 12.0, 0.06), (o + 1.05, 0, z + 0.08), m["legno"]))
    # Prime travi del tetto sull'ala verso la via.
    z_e = ZOCCOLO + 2.6
    for y in range(-6, 7, 2):
        parti.append(base.cilindro_tra("corrente", (o + 0.5, y, z_e), ((o + i) / 2, y, z_e + 1.2), 0.08, 0.08, m["legno"], lati=6))
        parti.append(base.cilindro_tra("corrente", ((o + i) / 2, y, z_e + 1.2), (i - 0.3, y, z_e + 0.1), 0.08, 0.08, m["legno"], lati=6))
    parti.append(base.cilindro_tra("trave_colmo", ((o + i) / 2, -7.0, z_e + 1.25), ((o + i) / 2, 7.0, z_e + 1.25), 0.12, 0.12, m["legno"], lati=6))
    # Fuori, davanti al lotto: i mattoni crudi stesi a seccare, a file.
    for r in range(4):
        for c in range(9):
            x = o + 2.6 + r * 0.6
            y = -7.5 + c * 0.55 + (r % 2) * 0.2
            parti.append(base.scatola("mattone", (0.42, 0.3, 0.11), (x, y, 0.05), m["mattoni"]))
    # Pile di mattoni secchi e di tegole nella corte.
    for k in range(3):
        for j in range(4):
            parti.append(base.scatola("mattoni_pila", (0.9, 0.45, 0.12), (-1.0 + k * 1.0, -2.2, 0.06 + j * 0.13), m["mattoni"]))
    for k in range(2):
        pila = base.scatola("tegole_pila", (0.6, 0.5, 0.7), (1.0 + k * 0.8, 1.8, 0.35), m["tegole"])
        pila.rotation_euler.z = math.radians(rnd.uniform(-10, 10))
        parti.append(_applica(pila))
    # La fossa del fango con un fascio di paglia.
    parti.append(base.cilindro_tra("fossa_fango", (o + 3.5, 5.5, -0.15), (o + 3.5, 5.5, 0.04), 1.2, 1.15, m["argilla"], lati=12))
    parti.append(base.cilindro_tra("fascio", (o + 2.2, 4.0, 0.18), (o + 3.6, 3.7, 0.18), 0.2, 0.18, m["paglia"], lati=8, uv_tile=0.8))
    villaggio.materiali_a_terra(parti, m, rnd, o + 4.5, -2.0, seme)
    return base.unisci(nome, parti)


# ---------- mura ----------
ALTO_MURA = 6.0
SPESSORE_MURA = 2.6   # in cima; alla base 3,0 (la scarpa)


def _mura_blocco(parti, m, rnd, x0, x1, merli=True, alto=ALTO_MURA):
    """Il corpo delle mura fra x0 e x1: blocchi di selenite con la scarpa verso fuori (-y), la riga
    di base sporgente, il camminamento di terra battuta in cima, il parapetto con i merli."""
    L = x1 - x0
    cx = (x0 + x1) / 2
    bm = bmesh.new()
    # Sezione: fuori (-y) la scarpa, dentro (+y) il muro dritto.
    sezione = [(-SPESSORE_MURA / 2 - 0.35, -0.25), (-SPESSORE_MURA / 2, alto), (SPESSORE_MURA / 2, alto), (SPESSORE_MURA / 2, -0.25)]
    a = [bm.verts.new((x0, y, z)) for y, z in sezione]
    b = [bm.verts.new((x1, y, z)) for y, z in sezione]
    for k in range(3):
        bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
    bm.faces.new(a[::-1])
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=4, use_grid_fill=True)
    bm.normal_update()
    parti.append(base.da_bmesh("mura", bm, m["selenite"], tile=2.5))
    parti.append(base.scatola("risega", (L, SPESSORE_MURA + 1.1, 0.6), (cx, -0.1, 0.05), m["selenite"], tagli=2))
    parti.append(base.scatola("camminamento", (L, SPESSORE_MURA - 0.7, 0.08), (cx, 0.3, alto + 0.03), m["terra"], tagli=2))
    # Parapetto verso fuori con i merli.
    yp = -SPESSORE_MURA / 2 + 0.3
    parti.append(base.scatola("parapetto", (L, 0.6, 0.9), (cx, yp, alto + 0.45), m["selenite"]))
    if merli:
        passo = 2.0
        n = int(round(L / passo))
        for k in range(n):
            x = x0 + (k + 0.5) * L / n
            parti.append(base.scatola("merlo", (1.1, 0.6, 0.9), (x, yp, alto + 1.35), m["selenite"]))


def _aggere(parti, m, rnd, x0, x1, alto=ALTO_MURA - 1.2, largo=6.0):
    """Il terrapieno dietro le mura (+y): terra appoggiata al muro, che scende verso la città."""
    bm = bmesh.new()
    y0 = SPESSORE_MURA / 2 - 0.05
    sezione = [(y0, -0.2), (y0, alto), (y0 + 1.2, alto), (y0 + largo, -0.2)]
    a = [bm.verts.new((x0, y, z)) for y, z in sezione]
    b = [bm.verts.new((x1, y, z)) for y, z in sezione]
    for k in range(3):
        bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
    bm.faces.new(a[::-1])
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=4, use_grid_fill=True)
    for v in bm.verts:
        if y0 + 0.1 < v.co.y and 0.05 < v.co.z < alto - 0.05:
            v.co.z += rnd.uniform(-0.12, 0.12)
    bm.normal_update()
    parti.append(base.da_bmesh("aggere", bm, m["terra"], tile=3.5))


def tratto_mura(nome, seme):
    """Un tratto di mura lungo 10 m (asse x), fuori verso -y: blocchi di selenite alti 6 m con la
    scarpa, il parapetto merlato, il camminamento e il terrapieno dietro."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    L = LUNGO_TRATTO / 2 + 0.02
    _mura_blocco(parti, m, rnd, -L, L)
    _aggere(parti, m, rnd, -L, L)
    return base.unisci(nome, parti)


def torre(parti, m, rnd, cx, lato=6.0, alto=9.5, sporge=2.2, seme=0):
    """Torre quadrata della porta, che sporge fuori dalle mura (-y), con il tetto di tegole a
    padiglione e le feritoie."""
    cy = -SPESSORE_MURA / 2 - sporge + lato / 2
    parti.append(base.scatola("risega_torre", (lato + 0.6, lato + 0.6, 0.7), (cx, cy, 0.1), m["selenite"], tagli=2))
    parti.append(base.scatola("torre", (lato, lato, alto + 0.25), (cx, cy, (alto - 0.25) / 2), m["selenite"], tagli=4))
    for verso, x, y in (("-y", cx, cy - lato / 2), ("+x", cx + lato / 2, cy), ("-x", cx - lato / 2, cy)):
        for z in (3.5, 6.5):
            vano(parti, m, x, y, z, 0.3, 1.1, verso, architrave=False)
    tetto = base.tetto_a_padiglione("tetto_torre", lato, lato, alto, 24, 0.5, 0.16, m["tegole"], seme)
    tetto.location = (cx, cy, 0)
    _applica(tetto)
    uv_falde(tetto)
    parti.append(tetto)
    z_c = alto + (lato / 2 + 0.5) * math.tan(math.radians(24))
    for sx in (-1, 1):
        for sy in (-1, 1):
            parti.append(base.cilindro_tra("coppo_displuvio", (cx + sx * (lato / 2 + 0.5), cy + sy * (lato / 2 + 0.5), alto + 0.02),
                                           (cx, cy, z_c + 0.02), 0.12, 0.12, m["cotto"], lati=6, uv_tile=0.5))


def arco(parti, m, cx, largo, imposta, spessore, y0, conci=11):
    """Arco a tutto sesto di conci di selenite sul fronte (y0) e la volta del passaggio, scura."""
    r = largo / 2
    for k in range(conci):
        a0, a1 = math.pi * k / conci, math.pi * (k + 1) / conci
        bm = bmesh.new()
        pts = []
        for a, rr in ((a0, r), (a1, r), (a1, r + 0.8), (a0, r + 0.8)):
            pts.append((cx + rr * math.cos(a), imposta + rr * math.sin(a)))
        fa = [bm.verts.new((x, y0 - 0.12, z)) for x, z in pts]
        fb = [bm.verts.new((x, y0 + 0.5, z)) for x, z in pts]
        bm.faces.new(fa)
        bm.faces.new(fb[::-1])
        for j in range(4):
            bm.faces.new([fa[j], fb[j], fb[(j + 1) % 4], fa[(j + 1) % 4]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.normal_update()
        parti.append(base.da_bmesh("concio", bm, m["selenite"], tile=1.2))
    # Volta del passaggio: mezzo cilindro con le facce verso dentro.
    bm = bmesh.new()
    n = 10
    fronte = [bm.verts.new((cx + r * math.cos(math.pi * k / n), y0, imposta + r * math.sin(math.pi * k / n))) for k in range(n + 1)]
    retro = [bm.verts.new((cx + r * math.cos(math.pi * k / n), y0 + spessore, imposta + r * math.sin(math.pi * k / n))) for k in range(n + 1)]
    for k in range(n):
        bm.faces.new([fronte[k], retro[k], retro[k + 1], fronte[k + 1]])
    bm.normal_update()
    parti.append(base.da_bmesh("volta", bm, m["selenite"], tile=2.5))


def porta_mura(nome, seme):
    """Porta delle mura, larga due tratti (20 m): due torri quadrate di 6 m che sporgono fuori, fra
    loro il passaggio largo 4,4 m con l'arco di conci; sopra l'arco il muro merlato; i battenti di
    legno aperti verso la città; dietro, il terrapieno si interrompe per lasciare passare la strada."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    largo, lato = 4.4, 6.0
    imposta = 3.0
    xt = largo / 2 + lato / 2
    for s in (-1, 1):
        torre(parti, m, rnd, s * xt, lato=lato, seme=seme + s)
        # Moncone di mura fino al bordo dei 20 m, con il terrapieno.
        _mura_blocco(parti, m, rnd, s * (largo / 2 + lato) if s > 0 else -10.02, 10.02 if s > 0 else -(largo / 2 + lato))
        _aggere(parti, m, rnd, s * (largo / 2 + lato) if s > 0 else -10.02, 10.02 if s > 0 else -(largo / 2 + lato))
    # Il muro sopra il passaggio: pieno dall'imposta in su, con il vuoto dell'arco.
    y_f = -SPESSORE_MURA / 2
    bm = bmesh.new()
    r = largo / 2
    n = 10
    # La parte sopra l'arco, come faccia del fronte estrusa nello spessore.
    pezzi = [
        [(-r, ALTO_MURA)] + [(r * math.cos(math.pi - math.pi * k / n), imposta + r * math.sin(math.pi - math.pi * k / n)) for k in range(n + 1)] + [(r, ALTO_MURA)],
    ]
    for poli in pezzi:
        fa = [bm.verts.new((x, y_f, z)) for x, z in poli]
        fb = [bm.verts.new((x, y_f + SPESSORE_MURA, z)) for x, z in poli]
        bm.faces.new(fa)
        bm.faces.new(fb[::-1])
        for j in range(len(poli)):
            k2 = (j + 1) % len(poli)
            bm.faces.new([fa[j], fb[j], fb[k2], fa[k2]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.normal_update()
    parti.append(base.da_bmesh("sopra_arco", bm, m["selenite"], tile=2.5))
    # Gli stipiti fino all'imposta sono le facce delle torri; sotto, il lastricato.
    arco(parti, m, 0.0, largo, imposta, SPESSORE_MURA, y_f)
    parti.append(base.scatola("lastricato", (largo, SPESSORE_MURA + 4.0, 0.12), (0, 0.6, 0.0), m["pietra"], tagli=3))
    # Parapetto merlato sopra la porta.
    yp = -SPESSORE_MURA / 2 + 0.3
    parti.append(base.scatola("parapetto", (largo, 0.6, 0.9), (0, yp, ALTO_MURA + 0.45), m["selenite"]))
    parti.append(base.scatola("merlo", (1.1, 0.6, 0.9), (0, yp, ALTO_MURA + 1.35), m["selenite"]))
    parti.append(base.scatola("camminamento", (largo, SPESSORE_MURA - 0.7, 0.08), (0, 0.3, ALTO_MURA + 0.03), m["terra"]))
    # Battenti aperti verso la città (+y), girati contro le torri.
    for s in (-1, 1):
        parti.append(base.scatola("battente", (0.14, 2.0, imposta + 1.2), (s * (r - 0.1), SPESSORE_MURA / 2 + 1.0, (imposta + 1.2) / 2), m["legno"], tagli=2))
        for z in (0.8, 2.6):
            parti.append(base.scatola("ferro", (0.16, 2.0, 0.08), (s * (r - 0.1), SPESSORE_MURA / 2 + 1.0, z), m["vano"]))
    return base.unisci(nome, parti)


def cantiere_tratto_mura(nome, seme):
    """Tratto di mura in costruzione: i primi corsi di blocchi, una rampa di terra per salirci, i
    blocchi squadrati in attesa e la capra (il paranco di tre pali) per alzarli."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    L = LUNGO_TRATTO / 2 + 0.02
    _mura_blocco(parti, m, rnd, -L, -1.0, merli=False, alto=2.4)
    _mura_blocco(parti, m, rnd, -1.0, L, merli=False, alto=1.3)
    # Blocchi in attesa, dentro (+y).
    for k in range(7):
        x = -3.5 + k * 1.3 + rnd.uniform(-0.15, 0.15)
        blocco = base.scatola("blocco", (1.2, 0.62, 0.6), (x, 3.0 + rnd.uniform(-0.3, 0.3), 0.3 + (0.62 if k in (2, 3) else 0)), m["selenite"])
        blocco.rotation_euler.z = math.radians(rnd.uniform(-12, 12))
        parti.append(_applica(blocco))
    # La capra: tre pali legati in cima, la fune.
    cima = (2.5, 0.0, 6.0)
    for px, py in ((1.0, -1.6), (4.2, -1.2), (2.6, 2.0)):
        parti.append(base.cilindro_tra("palo_capra", (px, py, -0.2), cima, 0.11, 0.09, m["corteccia"], lati=6))
    parti.append(base.cilindro_tra("fune", cima, (2.5, 0.0, 2.0), 0.025, 0.025, m["legno"], lati=4))
    parti.append(base.scatola("blocco_appeso", (1.2, 0.62, 0.6), (2.5, 0.0, 1.7), m["selenite"]))
    # Rampa di terra verso il primo tratto.
    _aggere(parti, m, rnd, -L, -1.0, alto=2.0, largo=5.0)
    return base.unisci(nome, parti)


ASSET = [
    ("casa_corte", lambda n: casa_corte(n, 201)),
    ("casa_corte_b", lambda n: casa_corte(n, 202, atrio=True, tinta="intonaco_ocra")),
    ("casa_corte_alta", lambda n: casa_corte(n, 203, piani=2, tinta="intonaco_rosa")),
    ("cantiere_casa_corte", lambda n: cantiere_casa_corte(n, 204)),
    ("mura_tratto", lambda n: tratto_mura(n, 205)),
    ("mura_porta", lambda n: porta_mura(n, 206)),
    ("cantiere_mura_tratto", lambda n: cantiere_tratto_mura(n, 207)),
]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(USCITA, exist_ok=True)
    bpy.context.scene.world = bpy.data.worlds.new("Mondo")
    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0))
    solo = sys.argv[2].split(",") if len(sys.argv) > 2 and sys.argv[2] else None
    for nome, fabbrica in ASSET:
        if solo and nome not in solo:
            continue
        ob = fabbrica(nome)
        base.cuoci_occlusione(ob, 0.45)
        base.esporta(ob, os.path.join(USCITA, nome + ".glb"))
        d = ob.dimensions
        print(f"{nome}: {d.x:.1f} x {d.y:.1f} x {d.z:.1f} m, {len(ob.data.polygons)} facce")
        bpy.data.objects.remove(ob, do_unlink=True)


if __name__ == "__main__":
    main()
