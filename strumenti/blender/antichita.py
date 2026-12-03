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
CAMINI = {}           # dove nasce il fumo (altare del tempio, fornace), come in protourbano.py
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
    # Intonaco d'argilla color terra chiara (verificato il 03/12/2026: niente calce nelle case
    # etrusche); due tinte di terra per variare la via: ocra e rossiccia.
    m["intonaco"] = base.materiale("intonaco_argilla", "intonaco_argilla")
    m["intonaco_ocra"] = base.materiale("intonaco_ocra", "intonaco_argilla", tinta=(1.0, 0.9, 0.7))
    m["intonaco_rosa"] = base.materiale("intonaco_rosa", "intonaco_argilla", tinta=(1.0, 0.84, 0.76))
    m["arenaria"] = base.materiale("arenaria", "arenaria")
    m["fregio"] = base.materiale("fregio_dipinto", "fregio_dipinto", ruvidezza=0.7)
    m["tela"] = base.materiale("tela", "tela")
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


def ruota_sul_posto(ob, rx=0.0, ry=0.0, rz=0.0):
    """Gira un pezzo attorno al suo centro (i pezzi nascono con l'origine nel centro del mondo)."""
    me = ob.data
    c = sum((v.co for v in me.vertices), Vector()) / max(1, len(me.vertices))
    for v in me.vertices:
        v.co -= c
    ob.rotation_euler = (rx, ry, rz)
    ob.location = c
    return _applica(ob)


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
def _sposta(parti, dx, dy, dz=0.0, gradi=0.0):
    """Sposta (e gira attorno all'asse z) un gruppo di parti già fatte, applicando la trasformazione."""
    for ob in parti:
        if gradi:
            ob.rotation_euler.z += math.radians(gradi)
            ob.location = Vector((ob.location.x * math.cos(math.radians(gradi)) - ob.location.y * math.sin(math.radians(gradi)),
                                  ob.location.x * math.sin(math.radians(gradi)) + ob.location.y * math.cos(math.radians(gradi)), ob.location.z))
        ob.location.x += dx
        ob.location.y += dy
        ob.location.z += dz
        _applica(ob)
    return parti


def corpo_a_corte(m, rnd, seme, ox=LATO_CASA, oy=LATO_CASA, ala=ALA, piani=1, atrio=False, tinta="intonaco",
                  porta_y=0.0, botteghe=False, corte=True):
    """Il corpo di una casa a corte di misure qualsiasi (mezze misure ox, oy; ali profonde ala),
    centrato nell'origine con la porta verso +x: zoccolo, muri, tetto ad anello con coppi, antefisse
    e teste delle travi, porta con soglia e corridoio, finestre piccole e alte ogni 4-5 m, la corte
    o l'atrio con la vasca. Restituisce le parti e la quota della gronda sulla corte."""
    parti = []
    ix, iy = ox - ala, oy - ala
    alto = ZOCCOLO + PIANO * piani
    parti.append(anello("zoccolo", ox + 0.08, oy + 0.08, ix - 0.08, iy - 0.08, -0.25, ZOCCOLO, m["ciottoli"], tile=1.6, tagli=3))
    parti.append(anello("muri", ox, oy, ix, iy, ZOCCOLO, alto, m[tinta], tile=2.5, tagli=5))
    if corte:
        parti.append(base.scatola("corte", (2 * ix - 0.1, 2 * iy - 0.1, 0.12), (0, 0, 0.0), m["terra"], tagli=3))
    z_e = alto - 0.05
    sporto, sporto_corte = 0.6, (2.0 if atrio else 0.45)
    mx, my = ox - ala / 2, oy - ala / 2
    z_c = z_e + math.tan(PENDENZA) * (ala / 2 + sporto)
    z_i = z_c - math.tan(PENDENZA) * (ala / 2 + sporto_corte)
    est, colmo, inn = (ox + sporto, oy + sporto), (mx, my), (ix - sporto_corte, iy - sporto_corte)
    tetto, _ = tetto_anello("tetto", est, colmo, inn, z_e, z_c, z_i, m["tegole"])
    parti.append(tetto)
    coppi_di_colmo(parti, m, est, colmo, inn, z_e + 0.02, z_c + 0.02, z_i + 0.02)
    antefisse(parti, m, ox + sporto, oy + sporto, z_e)
    for k in range(int(-oy) + 1, int(oy), 2):
        for sgn in (-1, 1):
            parti.append(base.scatola("testa_trave", (0.5, 0.16, 0.16), (sgn * (ox + 0.2), k, z_e - 0.22), m["legno"]))
    for k in range(int(-ox) + 1, int(ox), 2):
        for sgn in (-1, 1):
            parti.append(base.scatola("testa_trave", (0.16, 0.5, 0.16), (k, sgn * (oy + 0.2), z_e - 0.22), m["legno"]))
    vano(parti, m, ox, porta_y, ZOCCOLO, 1.5, 2.3, "+x", soglia=True)
    vano(parti, m, ix, porta_y, ZOCCOLO - 0.6, 1.5, 2.6, "-x", architrave=False)
    parti.append(base.scatola("battente", (0.08, 0.8, 2.2), (ox - 0.2, porta_y + 1.05, ZOCCOLO + 1.1), m["legno"]))
    botteghe_y = []
    if botteghe:
        botteghe_y = [-oy + 3.4, oy - 3.4]
        for yb in botteghe_y:
            vano(parti, m, ox, yb, ZOCCOLO - 0.5, 2.6, 2.6, "+x")
            parti.append(base.scatola("banco", (0.7, 2.4, 0.9), (ox + 0.4, yb, 0.45), m["legno"]))
            imposta = base.scatola("imposta", (1.3, 2.7, 0.07), (ox + 0.62, yb, ZOCCOLO + 2.25), m["legno"])
            ruota_sul_posto(imposta, ry=math.radians(-18))
            parti.append(_applica(imposta))
            for k in range(3):
                dolio(parti, m, ox + 0.35, yb - 0.8 + k * 0.8, alto=0.45, sepolto=-0.9)
    # Finestre piccole e alte, ogni 4-5 m, lontane dagli spigoli, dalla porta e dalle botteghe.
    r = random.Random(seme + 5)
    for piano in range(piani):
        zf = ZOCCOLO + piano * PIANO + 1.7
        for verso, pos, meta in (("+x", ox, oy), ("-x", -ox, oy), ("+y", oy, ox), ("-y", -oy, ox)):
            t = -meta + 2.2 + r.uniform(0, 1.5)
            while t < meta - 1.5:
                vicino = verso == "+x" and (abs(t - porta_y) < 1.6 or (piano == 0 and any(abs(t - yb) < 2.0 for yb in botteghe_y)))
                if not vicino:
                    x, y = (pos, t) if "x" in verso else (t, pos)
                    vano(parti, m, x, y, zf, 0.55, 0.6, verso)
                t += r.uniform(3.8, 5.2)
    if piani == 2:
        parti.append(anello("solaio", ox + 0.06, oy + 0.06, ox - 0.1, oy - 0.1, ZOCCOLO + PIANO - 0.1, ZOCCOLO + PIANO + 0.12, m["legno"], tile=1.5, tagli=0))
    if atrio:
        ax, ay = ix - sporto_corte, iy - sporto_corte
        parti.append(base.scatola("bordo_vasca", (2 * ax + 0.4, 2 * ay + 0.4, 0.25), (0, 0, 0.05), m["selenite"]))
        parti.append(base.scatola("acqua", (2 * ax - 0.2, 2 * ay - 0.2, 0.05), (0, 0, 0.16), m["acqua"]))
        for sx in (-1, 1):
            for sy in (-1, 1):
                parti.append(base.scatola("pilastro", (0.3, 0.3, z_i - 0.1), (sx * (ax + 0.15), sy * (ay + 0.15), (z_i - 0.1) / 2), m["legno"]))
        for sgn in (-1, 1):
            parti.append(base.scatola("trave_atrio", (2 * ax + 0.6, 0.28, 0.3), (0, sgn * (ay + 0.15), z_i - 0.2), m["legno"]))
            parti.append(base.scatola("trave_atrio", (0.28, 2 * ay + 0.6, 0.3), (sgn * (ax + 0.15), 0, z_i - 0.2), m["legno"]))
    return parti, z_i


def casa_corte(nome, seme, piani=1, atrio=False, tinta="intonaco"):
    """Casa a corte su un lotto da 20 m: quattro ali di stanze profonde 4,5 m attorno a una corte di
    7 x 7, zoccolo di ciottoli, muri di mattoni crudi intonacati d'argilla, tetto di tegole ad anello
    che scola verso fuori e verso la corte. La porta sulla via (+x) entra nella corte per un corridoio.
    piani=2: la casa della densità alta, con il piano sopra e due botteghe sulla via.
    atrio=True: la variante ad atrio, con il tetto che sporge sulla corte fino a lasciare solo
    un'apertura di 3 x 3 m sopra la vasca della pioggia, retto da quattro pilastri di legno."""
    m = materiali()
    rnd = random.Random(seme)
    o, i = LATO_CASA, LATO_CASA - ALA
    parti, _ = corpo_a_corte(m, rnd, seme, piani=piani, atrio=atrio, tinta=tinta, porta_y=(-2.5 if atrio else 0.0),
                             botteghe=(piani == 2))
    if atrio:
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
        ruota_sul_posto(tettoia, ry=math.radians(-14))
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
        ruota_sul_posto(pila, rz=math.radians(rnd.uniform(-10, 10)))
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
    """Mura di selenite (epoca 4: le mura di selenite di Bologna sono del III–IV secolo d.C.).
    Un tratto di mura lungo 10 m (asse x), fuori verso -y: blocchi di selenite alti 6 m con la
    scarpa, il parapetto merlato, il camminamento e il terrapieno dietro."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    L = LUNGO_TRATTO / 2 + 0.02
    _mura_blocco(parti, m, rnd, -L, L)
    _aggere(parti, m, rnd, -L, L)
    return base.unisci(nome, parti)


def torre(parti, m, rnd, cx, lato=6.0, alto=9.5, sporge=2.2, seme=0, stile="selenite"):
    """Torre quadrata della porta, che sporge fuori dalle mura (-y), con il tetto di tegole a
    padiglione e le feritoie. Stile "selenite" (epoca 4) o "mattoni" (epoca 3: zoccolo alto di
    ciottoli e mattoni crudi sopra)."""
    cy = -SPESSORE_MURA / 2 - sporge + lato / 2
    if stile == "selenite":
        parti.append(base.scatola("risega_torre", (lato + 0.6, lato + 0.6, 0.7), (cx, cy, 0.1), m["selenite"], tagli=2))
        parti.append(base.scatola("torre", (lato, lato, alto + 0.25), (cx, cy, (alto - 0.25) / 2), m["selenite"], tagli=4))
    else:
        parti.append(base.scatola("zoccolo_torre", (lato + 0.4, lato + 0.4, 1.9), (cx, cy, 0.7), m["ciottoli"], tagli=3))
        parti.append(base.scatola("torre", (lato, lato, alto - 1.6), (cx, cy, 1.6 + (alto - 1.6) / 2), m["mattoni"], tagli=4))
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
        ruota_sul_posto(blocco, rz=math.radians(rnd.uniform(-12, 12)))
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


# ---------- mura dell'epoca 3 (03/12/2026, Fede: le mura di selenite sono per un'epoca successiva) ----------
# Proposta di Claude: nella pianura le città etrusche si difendevano con il terrapieno, il fossato e
# muri di mattoni crudi su un alto zoccolo di pietre; qui lo zoccolo è di ciottoli di fiume (come le
# case), i mattoni crudi sono riparati dalla pioggia da una fila di tegole, il parapetto è di tavole.
ALTO_MURA3 = 4.6
ZOCCOLO_MURA3 = 1.5


def _mura_mattoni(parti, m, rnd, x0, x1, alto=ALTO_MURA3, finito=True):
    """Il corpo delle mura dell'epoca 3 fra x0 e x1, fuori verso -y: zoccolo di ciottoli con la
    scarpa, muro di mattoni crudi, la fila di tegole che lo copre, il camminamento di tavole e il
    parapetto di tavole su pali."""
    L, cx = x1 - x0, (x0 + x1) / 2
    bm = bmesh.new()
    z1 = min(ZOCCOLO_MURA3, alto)
    sezione = [(-SPESSORE_MURA / 2 - 0.45, -0.25), (-SPESSORE_MURA / 2 - 0.1, z1), (SPESSORE_MURA / 2 + 0.1, z1), (SPESSORE_MURA / 2 + 0.1, -0.25)]
    a = [bm.verts.new((x0, y, z)) for y, z in sezione]
    b = [bm.verts.new((x1, y, z)) for y, z in sezione]
    for k in range(3):
        bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
    bm.faces.new(a[::-1])
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=3, use_grid_fill=True)
    bm.normal_update()
    parti.append(base.da_bmesh("zoccolo_mura", bm, m["ciottoli"], tile=1.6))
    if alto > ZOCCOLO_MURA3:
        parti.append(base.scatola("muro_mattoni", (L, SPESSORE_MURA, alto - ZOCCOLO_MURA3), (cx, 0, (alto + ZOCCOLO_MURA3) / 2), m["mattoni"], tagli=3))
    if not finito:
        return
    # La copertina di tegole che sporge dai due lati, a due falde basse.
    for sgn in (-1, 1):
        falda = base.scatola("copertina", (L + 0.02, SPESSORE_MURA / 2 + 0.35, 0.1), (cx, sgn * (SPESSORE_MURA / 4 + 0.17), alto + 0.08), m["tegole"])
        ruota_sul_posto(falda, rx=math.radians(-10 * sgn))
        uv_falde(falda)
        parti.append(falda)
    # Camminamento di tavole su mensole, dietro (+y), e parapetto di tavole davanti (-y).
    parti.append(base.scatola("camminamento", (L, 1.4, 0.1), (cx, SPESSORE_MURA / 2 + 0.7, alto - 0.9), m["legno"]))
    n = max(2, int(L / 2.0))
    for k in range(n + 1):
        x = x0 + k * L / n
        parti.append(base.cilindro_tra("mensola", (x, SPESSORE_MURA / 2, alto - 1.0), (x, SPESSORE_MURA / 2 + 1.4, alto - 1.0), 0.07, 0.07, m["legno"], lati=5))
        parti.append(base.cilindro_tra("palo_parapetto", (x, -SPESSORE_MURA / 2 + 0.2, alto - 0.1), (x, -SPESSORE_MURA / 2 + 0.2, alto + 1.4), 0.08, 0.07, m["corteccia"], lati=6))
    parti.append(base.scatola("parapetto", (L, 0.1, 1.1), (cx, -SPESSORE_MURA / 2 + 0.32, alto + 0.75), m["legno"], tagli=2))


def tratto_mura3(nome, seme):
    """Tratto di mura dell'epoca 3 lungo 10 m (asse x), fuori verso -y: zoccolo di ciottoli, mattoni
    crudi coperti di tegole, parapetto di tavole, il terrapieno dietro."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    L = LUNGO_TRATTO / 2 + 0.02
    _mura_mattoni(parti, m, rnd, -L, L)
    _aggere(parti, m, rnd, -L, L, alto=ALTO_MURA3 - 1.0)
    return base.unisci(nome, parti)


def porta_mura3(nome, seme):
    """Porta delle mura dell'epoca 3, larga due tratti: due torri di mattoni crudi su zoccolo di
    ciottoli, con il tetto di tegole; fra loro il passaggio con la grande trave di legno (l'arco
    arriverà con le mura di pietra), sopra il ballatoio coperto; i battenti aperti verso la città."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    largo, lato = 4.4, 5.6
    xt = largo / 2 + lato / 2
    for s in (-1, 1):
        torre(parti, m, rnd, s * xt, lato=lato, alto=7.6, sporge=2.0, seme=seme + s, stile="mattoni")
        xa, xb = (largo / 2 + lato, 10.02) if s > 0 else (-10.02, -(largo / 2 + lato))
        _mura_mattoni(parti, m, rnd, xa, xb)
        _aggere(parti, m, rnd, xa, xb, alto=ALTO_MURA3 - 1.0)
    r = largo / 2
    # Trave sopra il passaggio, il muro di mattoni sopra, il ballatoio con il tetto.
    parti.append(base.scatola("trave_porta", (largo + 1.0, SPESSORE_MURA + 0.2, 0.6), (0, 0, 3.9), m["legno"]))
    parti.append(base.scatola("sopra_porta", (largo, SPESSORE_MURA, 1.3), (0, 0, 4.85), m["mattoni"]))
    parti.append(base.scatola("ballatoio", (largo, SPESSORE_MURA, 0.12), (0, 0, 5.55), m["legno"]))
    parti.append(base.scatola("parapetto", (largo, 0.1, 1.0), (0, -SPESSORE_MURA / 2 + 0.1, 6.1), m["legno"]))
    tetto, zc = tetto_capanna("tetto_porta", largo, SPESSORE_MURA, 6.9, 24, m, sporto_testate=0.2, sporto_lati=0.5)
    parti.append(tetto)
    for sgn in (-1, 1):
        for y in (-SPESSORE_MURA / 2 + 0.1, SPESSORE_MURA / 2 - 0.1):
            parti.append(base.cilindro_tra("palo_ballatoio", (sgn * (r - 0.15), y, 5.6), (sgn * (r - 0.15), y, 6.9), 0.09, 0.08, m["legno"], lati=6))
    parti.append(base.scatola("selciato", (largo, SPESSORE_MURA + 4.0, 0.12), (0, 0.6, 0.0), m["ciottoli"], tagli=3))
    for s in (-1, 1):
        parti.append(base.scatola("battente", (0.14, 2.0, 3.5), (s * (r - 0.1), SPESSORE_MURA / 2 + 1.0, 1.75), m["legno"], tagli=2))
        for z in (0.8, 2.6):
            parti.append(base.scatola("traversa", (0.16, 2.0, 0.12), (s * (r - 0.1), SPESSORE_MURA / 2 + 1.0, z), m["legno"]))
    return base.unisci(nome, parti)


def cantiere_tratto_mura3(nome, seme):
    """Tratto di mura dell'epoca 3 in costruzione: lo zoccolo di ciottoli finito, i mattoni crudi a
    due altezze, il terrapieno appena cominciato; davanti i mattoni stesi a seccare e il fango."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    L = LUNGO_TRATTO / 2 + 0.02
    _mura_mattoni(parti, m, rnd, -L, -1.0, alto=3.2, finito=False)
    _mura_mattoni(parti, m, rnd, -1.0, L, alto=ZOCCOLO_MURA3, finito=False)
    _aggere(parti, m, rnd, -L, -1.0, alto=1.6, largo=4.0)
    for r_ in range(3):
        for c in range(14):
            parti.append(base.scatola("mattone", (0.42, 0.3, 0.11), (-4.8 + c * 0.7, 4.8 + r_ * 0.5, 0.05), m["mattoni"]))
    parti.append(base.cilindro_tra("fossa_fango", (3.5, 7.0, -0.15), (3.5, 7.0, 0.04), 1.1, 1.0, m["argilla"], lati=12))
    ponteggio(parti, m, -L + 0.5, -1.5, SPESSORE_MURA / 2, 3.2, verso=1)
    return base.unisci(nome, parti)


# ---------- pezzi per gli edifici della città ----------
def tetto_capanna(nome, lungo, largo, z_g, pendenza, m, sporto_testate=0.6, sporto_lati=0.6, spessore=0.16, cx=0.0, cy=0.0):
    """Tetto di tegole a due falde, colmo lungo x: lungo e largo sono le misure del muro sotto.
    Restituisce il tetto e la quota del colmo."""
    L, W = lungo / 2 + sporto_testate, largo / 2 + sporto_lati
    z_c = z_g + W * math.tan(math.radians(pendenza))
    bm = bmesh.new()
    sez = [(-W, z_g), (0.0, z_c), (W, z_g)]
    sez_b = [(-W, z_g - spessore), (0.0, z_c - spessore), (W, z_g - spessore)]
    a = [bm.verts.new((cx - L, cy + y, z)) for y, z in sez]
    b = [bm.verts.new((cx + L, cy + y, z)) for y, z in sez]
    ab = [bm.verts.new((cx - L, cy + y, z)) for y, z in sez_b]
    bb = [bm.verts.new((cx + L, cy + y, z)) for y, z in sez_b]
    for k in range(2):
        bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
        bm.faces.new([ab[k + 1], bb[k + 1], bb[k], ab[k]])
    for k in (0, 2):
        bm.faces.new([a[k], ab[k], bb[k], b[k]])
    bm.faces.new([a[0], a[1], a[2], ab[2], ab[1], ab[0]])
    bm.faces.new([b[2], b[1], b[0], bb[0], bb[1], bb[2]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    ob = base.da_bmesh(nome, bm, m["tegole"], uv=False)
    uv_falde(ob)
    return ob, z_c


def coppi_capanna(parti, m, lungo, largo, z_g, z_c, sporto_testate=0.6, sporto_lati=0.6, cx=0.0, cy=0.0, antefisse_passo=0.0):
    L, W = lungo / 2 + sporto_testate, largo / 2 + sporto_lati
    parti.append(base.cilindro_tra("coppo_colmo", (cx - L, cy, z_c + 0.02), (cx + L, cy, z_c + 0.02), 0.15, 0.15, m["cotto"], lati=6, uv_tile=0.5))
    if antefisse_passo:
        n = int(2 * L / antefisse_passo)
        for k in range(n + 1):
            x = cx - L + k * 2 * L / n
            for sgn in (-1, 1):
                parti.append(base.scatola("antefissa", (0.24, 0.05, 0.3), (x, cy + sgn * (W + 0.02), z_g + 0.08), m["cotto"]))


def timpano(parti, m, x, largo, z0, z_c, mat, spessore=0.3, cy=0.0):
    """Il triangolo di muro sotto la testata del tetto a due falde."""
    bm = bmesh.new()
    W = largo / 2
    fa = [bm.verts.new((x - spessore / 2, cy + y, z)) for y, z in ((-W, z0), (W, z0), (0.0, z_c))]
    fb = [bm.verts.new((x + spessore / 2, cy + y, z)) for y, z in ((-W, z0), (W, z0), (0.0, z_c))]
    bm.faces.new(fa)
    bm.faces.new(fb[::-1])
    for k in range(3):
        bm.faces.new([fa[k], fb[k], fb[(k + 1) % 3], fa[(k + 1) % 3]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    parti.append(base.da_bmesh("timpano", bm, mat, tile=2.5))


def blocco_muri(parti, m, x0, x1, y0, y1, alto, tinta="intonaco", zoccolo=True):
    """Un edificio pieno a pianta rettangolare: zoccolo di ciottoli e muri intonacati."""
    cx, cy, lx, ly = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    if zoccolo:
        parti.append(base.scatola("zoccolo", (lx + 0.16, ly + 0.16, ZOCCOLO + 0.25), (cx, cy, (ZOCCOLO - 0.25) / 2), m["ciottoli"], tagli=2))
    parti.append(base.scatola("muri", (lx, ly, alto - ZOCCOLO), (cx, cy, (alto + ZOCCOLO) / 2), m[tinta], tagli=4))


def colonna(parti, m, x, y, z0, alto, r, mat=None):
    """Colonna tuscanica: base tonda, fusto che si rastrema, echino e abaco quadrato."""
    mat = mat or m["arenaria"]
    parti.append(base.cilindro_tra("base_colonna", (x, y, z0), (x, y, z0 + 0.28), r * 1.3, r * 1.2, mat, lati=12, uv_tile=1.0))
    parti.append(base.cilindro_tra("fusto", (x, y, z0 + 0.28), (x, y, z0 + alto - 0.45), r, r * 0.82, mat, lati=12, uv_tile=2.0))
    parti.append(base.cilindro_tra("echino", (x, y, z0 + alto - 0.45), (x, y, z0 + alto - 0.22), r * 0.85, r * 1.25, mat, lati=12, uv_tile=1.0))
    parti.append(base.scatola("abaco", (r * 2.8, r * 2.8, 0.22), (x, y, z0 + alto - 0.11), mat))


def lastre_dipinte(parti, m, x0, x1, y0, y1, z0, alto, spessore=0.12):
    """Fascia di lastre di cotto dipinte attorno a un rettangolo (le travi del tetto rivestite):
    le UV mettono l'altezza della lastra su tutta la texture."""
    for (a, b, sgn, asse) in (((x0, y0), (x1, y0), -1, "y"), ((x0, y1), (x1, y1), 1, "y"), ((x0, y0), (x0, y1), -1, "x"), ((x1, y0), (x1, y1), 1, "x")):
        if asse == "y":
            ob = base.scatola("lastre", (abs(b[0] - a[0]) + spessore, spessore, alto), ((a[0] + b[0]) / 2, a[1] + sgn * spessore / 2, z0 + alto / 2), m["fregio"])
        else:
            ob = base.scatola("lastre", (spessore, abs(b[1] - a[1]) + spessore, alto), (a[0] + sgn * spessore / 2, (a[1] + b[1]) / 2, z0 + alto / 2), m["fregio"])
        me = ob.data
        uvd = me.uv_layers.active.data
        for poly in me.polygons:
            for li in poly.loop_indices:
                p = me.vertices[me.loops[li].vertex_index].co
                lungo = p.x if asse == "y" else p.y
                uvd[li].uv = (lungo / 2.0, (p.z - z0) / alto)
        parti.append(ob)


def anfora(parti, m, x, y, z=0.0, alto=0.7):
    r = alto * 0.22
    parti.append(base.cilindro_tra("anfora_basso", (x, y, z), (x, y, z + alto * 0.25), 0.03, r, m["cotto"], lati=8, uv_tile=0.6))
    parti.append(base.cilindro_tra("anfora_corpo", (x, y, z + alto * 0.25), (x, y, z + alto * 0.75), r, r * 0.8, m["cotto"], lati=8, uv_tile=0.6))
    parti.append(base.cilindro_tra("anfora_collo", (x, y, z + alto * 0.75), (x, y, z + alto), r * 0.35, r * 0.3, m["cotto"], lati=6, uv_tile=0.6))


def sacco(parti, m, x, y, seme):
    parti.append(villaggio.sasso("sacco", (0.55, 0.45, 0.6), (x, y, 0), m["tela"], seme))


def cesta(parti, m, x, y, r=0.3, alto=0.4):
    parti.append(base.cilindro_tra("cesta", (x, y, 0.0), (x, y, alto), r * 0.85, r, m["paglia"], lati=10, uv_tile=0.6))


def carro(parti, m, x, y, gradi=0.0):
    """Carro a due ruote con il pianale di tavole e le sponde basse, il timone a terra."""
    pp = []
    pp.append(base.scatola("pianale", (2.6, 1.4, 0.12), (0, 0, 0.8), m["legno"]))
    for sgn in (-1, 1):
        pp.append(base.scatola("sponda", (2.6, 0.08, 0.35), (0, sgn * 0.68, 1.02), m["legno"]))
        pp.append(base.cilindro_tra("ruota", (0, sgn * 0.82, 0.62), (0, sgn * 0.94, 0.62), 0.62, 0.62, m["legno"], lati=14))
    pp.append(base.cilindro_tra("asse", (0, -0.95, 0.62), (0, 0.95, 0.62), 0.06, 0.06, m["legno"], lati=6))
    pp.append(base.cilindro_tra("timone", (1.3, 0, 0.75), (3.6, 0, 0.05), 0.07, 0.06, m["legno"], lati=6))
    _sposta(pp, x, y, gradi=gradi)
    parti.extend(pp)


def muretto(parti, m, punti, alto=1.4, spessore=0.5, varchi=(), mat=None):
    """Muro di cinta basso fra punti, con i varchi (indice del lato, centro, larghezza)."""
    mat = mat or m["intonaco"]
    for k in range(len(punti) - 1):
        a, b = Vector((*punti[k], 0)), Vector((*punti[k + 1], 0))
        lung = (b - a).length
        d = (b - a).normalized()
        tagli = [(0.0, lung)]
        for (lato, centro, largo) in varchi:
            if lato == k:
                nuovi = []
                for (t0, t1) in tagli:
                    c0, c1 = centro - largo / 2, centro + largo / 2
                    if c1 <= t0 or c0 >= t1:
                        nuovi.append((t0, t1))
                    else:
                        if c0 > t0:
                            nuovi.append((t0, c0))
                        if c1 < t1:
                            nuovi.append((c1, t1))
                tagli = nuovi
        for (t0, t1) in tagli:
            c = a + d * (t0 + t1) / 2
            ob = base.scatola("muretto", (t1 - t0 + (spessore if t0 == 0 else 0), spessore, alto + 0.2), (0, 0, (alto - 0.2) / 2), mat, tagli=1)
            ob.rotation_euler.z = math.atan2(d.y, d.x)
            ob.location = (c.x, c.y, 0)
            parti.append(_applica(ob))
            cop = base.scatola("copertina", (t1 - t0 + (spessore if t0 == 0 else 0) + 0.1, spessore + 0.16, 0.12), (0, 0, alto + 0.05), m["cotto"])
            cop.rotation_euler.z = math.atan2(d.y, d.x)
            cop.location = (c.x, c.y, 0)
            parti.append(_applica(cop))


def ponteggio(parti, m, x0, x1, y, alto, verso=1):
    """Ponteggio di pali e tavole lungo un muro (asse x), a una distanza di 0,6 m verso `verso`."""
    passo = 3.0
    n = max(1, int((x1 - x0) / passo))
    for k in range(n + 1):
        x = x0 + k * (x1 - x0) / n
        for d in (0.6, 1.5):
            parti.append(base.cilindro_tra("palo_ponteggio", (x, y + verso * d, -0.2), (x, y + verso * d, alto + 0.6), 0.07, 0.06, m["corteccia"], lati=6))
    z = 1.6
    while z < alto:
        parti.append(base.scatola("tavolato", (x1 - x0, 1.1, 0.06), ((x0 + x1) / 2, y + verso * 1.05, z + 0.08), m["legno"]))
        z += 1.6


def capra(parti, m, x, y, alto=6.0, carico=None):
    cima = (x, y, alto)
    for a in (0, 2.1, 4.2):
        parti.append(base.cilindro_tra("palo_capra", (x + 1.7 * math.cos(a), y + 1.7 * math.sin(a), -0.2), cima, 0.11, 0.09, m["corteccia"], lati=6))
    parti.append(base.cilindro_tra("fune", cima, (x, y, alto * 0.4), 0.025, 0.025, m["legno"], lati=4))
    if carico:
        parti.append(base.scatola("carico", (1.2, 0.62, 0.6), (x, y, alto * 0.4 - 0.3), carico))


# ---------- tempio ----------
def tempio(nome, seme, cantiere=False):
    """Tempio sul modello tuscanico (Vitruvio; i templi di Marzabotto): alto podio di arenaria con la
    scalinata solo sul fronte, pronao profondo con due file di quattro colonne, cella divisa in tre,
    tetto di tegole basso e sporgente con le travi rivestite di lastre di cotto dipinte (rosso d'ocra,
    nero, bianco, blu egizio, i colori trovati al tempio di Uni), il frontone aperto con le teste
    delle travi, gli acroteri; davanti l'altare, attorno il recinto sacro con l'ingresso.
    Su due lotti per due, fronte verso +x."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    lx, ly, hp = 21.0, 16.0, 1.8          # podio
    x0, x1, y0, y1 = -13.0, 8.0, -ly / 2, ly / 2
    # Podio: zoccolo, dado, cornice.
    parti.append(base.scatola("podio_base", (lx + 0.6, ly + 0.6, 0.5), ((x0 + x1) / 2, 0, 0.0), m["arenaria"], tagli=2))
    parti.append(base.scatola("podio", (lx, ly, hp), ((x0 + x1) / 2, 0, hp / 2), m["arenaria"], tagli=4))
    parti.append(base.scatola("podio_cornice", (lx + 0.4, ly + 0.4, 0.3), ((x0 + x1) / 2, 0, hp - 0.1), m["arenaria"], tagli=2))
    # Scalinata sul fronte, fra le ante del podio.
    gradini = 9
    for k in range(gradini):
        h = hp * (k + 1) / gradini
        parti.append(base.scatola("gradino", (0.4, 9.0, h), (x1 + 3.6 - k * 0.4 - 0.2, 0, h / 2 - 0.05), m["arenaria"]))
    for sgn in (-1, 1):
        parti.append(base.scatola("anta", (3.6, 1.0, hp), (x1 + 1.8, sgn * 5.0, hp / 2), m["arenaria"]))
    xc = x0 + 9.0                          # fronte della cella
    alto = 6.2
    zt = hp + alto                         # sopra le colonne
    if cantiere:
        # Il podio è finito; la cella è a metà, le colonne sono a rocchi, un ponteggio sul fianco.
        blocco_muri(parti, m, x0 + 0.5, xc, y0 + 0.5, y1 - 0.5, hp + 2.8, tinta="intonaco", zoccolo=False)
        parti[-1].data.materials[0] = m["mattoni"]
        for kx, xx in enumerate((xc + 3.0, x1 - 1.3)):
            for ky, yy in enumerate((-6.3, -2.1, 2.1, 6.3)):
                h = [alto, 2.4, 1.2, alto][(kx * 4 + ky) % 4] if kx == 0 else [1.2, alto, 0.6, 2.4][ky]
                if h >= alto:
                    colonna(parti, m, xx, yy, hp, alto, 0.48)
                else:
                    parti.append(base.cilindro_tra("rocchi", (xx, yy, hp), (xx, yy, hp + h), 0.62, 0.55, m["arenaria"], lati=12, uv_tile=2.0))
        ponteggio(parti, m, x0 + 1.0, xc - 1.0, y1 - 0.5, hp + 3.2, verso=1)
        capra(parti, m, x1 + 5.5, 7.0, alto=7.5, carico=m["arenaria"])
        for k in range(6):
            parti.append(base.cilindro_tra("rocchio_a_terra", (x1 + 5.0 + (k % 3) * 1.6, -9.0 - (k // 3) * 1.6, 0.0),
                                           (x1 + 5.0 + (k % 3) * 1.6, -9.0 - (k // 3) * 1.6, 0.9), 0.6, 0.6, m["arenaria"], lati=12, uv_tile=1.0))
        for k in range(5):
            parti.append(base.scatola("tegole_pila", (0.6, 0.5, 0.7), (x0 - 2.0, -6.0 + k * 1.2, 0.35), m["tegole"]))
        return base.unisci(nome, parti)
    # Cella con le tre porte.
    blocco_muri(parti, m, x0 + 0.5, xc, y0 + 0.5, y1 - 0.5, zt, tinta="intonaco_rosa", zoccolo=False)
    for yy, largo in ((-5.0, 1.6), (0.0, 2.4), (5.0, 1.6)):
        vano(parti, m, xc, yy, hp, largo, 3.8 if largo > 2 else 3.2, "+x", soglia=False)
    # Colonne del pronao: due file di quattro.
    for xx in (xc + 3.0, x1 - 1.3):
        for yy in (-6.3, -2.1, 2.1, 6.3):
            colonna(parti, m, xx, yy, hp, alto, 0.48)
    # Trabeazione di legno rivestita di lastre dipinte, tutto attorno.
    parti.append(base.scatola("architrave", (x1 - xc, ly - 0.6, 0.5), ((xc + x1) / 2 - 0.3, 0, zt + 0.25), m["legno"]))
    lastre_dipinte(parti, m, x0 + 0.3, x1 - 0.2, y0 + 0.3, y1 - 0.3, zt, 0.9)
    # Tetto basso e molto sporgente (le gronde larghe dei templi tuscanici).
    tetto, z_c = tetto_capanna("tetto", lx - 0.4, ly - 0.6, zt + 0.95, 20, m, sporto_testate=1.2, sporto_lati=2.0, cx=(x0 + x1) / 2)
    parti.append(tetto)
    coppi_capanna(parti, m, lx - 0.4, ly - 0.6, zt + 0.95, z_c, sporto_testate=1.2, sporto_lati=2.0, cx=(x0 + x1) / 2, antefisse_passo=0.9)
    # Frontone aperto sul fronte: il fondo scuro, la testa della trave di colmo e delle travi
    # laterali rivestite di lastre; il timpano chiuso dietro.
    xf = x1 + 0.8
    timpano(parti, m, xf - 1.2, ly - 1.0, zt + 0.95, z_c - 0.25, m["vano"], spessore=0.2)
    for yy, h in ((0.0, z_c - 0.6), (-3.8, zt + 1.9), (3.8, zt + 1.9)):
        parti.append(base.scatola("testa_trave", (2.2, 0.7, 0.7), (xf - 0.1, yy, h), m["legno"]))
        parti.append(base.scatola("lastra_testa", (0.08, 0.8, 0.8), (xf + 1.0, yy, h), m["fregio"]))
    timpano(parti, m, x0 + 0.3, ly - 1.0, zt + 0.95, z_c - 0.25, m["intonaco_rosa"], spessore=0.4)
    # Acroteri: figure di cotto dipinto sul colmo e agli angoli del fronte.
    for (xx, yy, zz, h) in ((x1 + 1.2, 0.0, z_c, 1.6), (x0 - 1.2, 0.0, z_c, 1.2), (x1 + 1.2, -(ly / 2 + 1.7), zt + 0.95, 0.9), (x1 + 1.2, ly / 2 + 1.7, zt + 0.95, 0.9)):
        parti.append(base.scatola("base_acroterio", (0.5, 0.5, 0.25), (xx, yy, zz + 0.1), m["cotto"]))
        parti.append(base.cilindro_tra("acroterio", (xx, yy, zz + 0.2), (xx, yy, zz + 0.2 + h), 0.28, 0.1, m["fregio"], lati=6))
        parti.append(base.cilindro_tra("testa_acroterio", (xx, yy, zz + 0.2 + h), (xx, yy, zz + 0.45 + h), 0.16, 0.12, m["cotto"], lati=6))
    # Altare davanti alla scalinata, con il fuoco.
    xa = x1 + 5.6
    parti.append(base.scatola("altare_base", (3.0, 2.0, 0.3), (xa, 0, 0.05), m["arenaria"]))
    parti.append(base.scatola("altare", (2.4, 1.5, 1.0), (xa, 0, 0.6), m["arenaria"]))
    parti.append(base.scatola("altare_cornice", (2.7, 1.8, 0.2), (xa, 0, 1.15), m["arenaria"]))
    parti.append(base.cilindro_tra("braci", (xa, 0, 1.2), (xa, 0, 1.32), 0.5, 0.4, m["cenere"], lati=8))
    CAMINI[nome] = (xa, 0.0, 1.5, 0.5, 0.7)
    # Recinto sacro con l'ingresso sul fronte.
    R = 16.4
    muretto(parti, m, [(R, -R), (R, R), (-R, R), (-R, -R), (R, -R)], alto=1.6, varchi=[(0, R, 5.0)], mat=m["intonaco"])
    for sgn in (-1, 1):
        parti.append(base.scatola("pilastro_ingresso", (0.8, 0.8, 2.4), (R, sgn * 2.9, 1.1), m["arenaria"]))
    # Il lastricato davanti al tempio, fino all'ingresso.
    parti.append(base.scatola("lastricato", (R - x1, 10.0, 0.1), ((x1 + R) / 2, 0, 0.0), m["pietra"], tagli=3))
    return base.unisci(nome, parti)


# ---------- domus ----------
def domus(nome, seme):
    """Domus signorile su due lotti per due: una grande casa ad atrio (24 x 18 m, intonaco rossiccio)
    con due botteghe ai lati dell'ingresso, e dietro l'orto chiuso da un muro, con la pergola, le
    aiuole, il pozzo e le giare. La ricchezza che si vede dalla via."""
    m = materiali()
    rnd = random.Random(seme)
    corpo, z_i = corpo_a_corte(m, rnd, seme, ox=11.5, oy=9.0, ala=5.0, atrio=True, tinta="intonaco_rosa", botteghe=True)
    parti = _sposta(corpo, 4.5, 0.0)
    # Il fondo dell'atrio: focolare, giare, un tavolo di pietra.
    focolare(parti, m, rnd, 4.5 - 4.0, 2.2, seme + 30)
    for k in range(3):
        dolio(parti, m, 4.5 - 5.3, -2.4 + k * 1.1)
    # L'orto dietro, chiuso dal muro.
    xo0, xo1 = -16.4, -7.0
    muretto(parti, m, [(xo1, -9.0), (xo0, -9.0), (xo0, 9.0), (xo1, 9.0)], alto=2.0, mat=m["intonaco_rosa"])
    villaggio._orto(parti, m, rnd, xo0 + 1.5, -7.5, xo0 + 6.0, -1.0)
    for k in range(4):
        y = 1.5 + k * 1.8
        parti.append(base.cilindro_tra("palo_pergola", (xo0 + 2.0, y, -0.1), (xo0 + 2.0, y, 2.5), 0.08, 0.07, m["legno"], lati=6))
        parti.append(base.cilindro_tra("palo_pergola", (xo1 - 1.5, y, -0.1), (xo1 - 1.5, y, 2.5), 0.08, 0.07, m["legno"], lati=6))
        parti.append(base.cilindro_tra("trave_pergola", (xo0 + 2.0, y, 2.5), (xo1 - 1.5, y, 2.5), 0.06, 0.06, m["legno"], lati=5))
    for k in range(9):
        parti.append(villaggio.sasso("vite", (1.0, 1.4, 0.35), (xo0 + 2.4 + k * 0.8, 3.0 + (k % 3) * 1.6, 2.5), m["foglie_nocciolo"], seme + 60 + k, appoggiato=False))
    pozzo_corte(parti, m, xo0 + 4.5, 6.8)
    for k in range(2):
        dolio(parti, m, xo1 - 1.0, -7.8 + k * 1.1)
    return base.unisci(nome, parti)


# ---------- fornace ----------
def _forno(parti, m, rnd, x, y, r, seme, cantiere=False):
    """Fornace a tiraggio verticale: la camera tonda di mattoni e argilla, il pilastro, la bocca del
    forno davanti con la cenere, la volta d'argilla aperta in cima (si chiude a ogni cottura)."""
    alto = 1.0 if cantiere else 2.2
    parti.append(base.cilindro_tra("camera", (x, y, -0.2), (x, y, alto), r + 0.5, r + 0.4, m["mattoni"], lati=16, uv_tile=1.5))
    if not cantiere:
        parti.append(base.cilindro_tra("volta", (x, y, alto), (x, y, alto + 0.9), r + 0.4, r * 0.55, m["argilla"], lati=16, uv_tile=1.5))
        parti.append(base.cilindro_tra("bocca_alta", (x, y, alto + 0.88), (x, y, alto + 0.92), r * 0.45, r * 0.45, m["vano"], lati=12))
    parti.append(base.scatola("prefurnio", (2.4, 1.2, 1.1), (x + r + 1.0, y, 0.45), m["mattoni"]))
    parti.append(base.scatola("bocca", (0.1, 0.7, 0.6), (x + r + 2.21, y, 0.4), m["vano"]))
    parti.append(base.cilindro_tra("cenere", (x + r + 3.0, y, -0.05), (x + r + 3.0, y, 0.08), 0.9, 0.8, m["cenere"], lati=10))
    return alto + 0.9


def fornace(nome, seme, cantiere=False):
    """Fornace delle tegole e dei vasi su due lotti per due (la "fornace dei mattoni crudi" della
    scaletta: i mattoni crudi si seccano al sole, qui si cuociono tegole, coppi e vasi). Due forni
    tondi, la tettoia lunga con le rastrelliere delle tegole a seccare, le pile di tegole e coppi
    cotti, l'aia dei mattoni crudi stesi al sole, la fossa dell'argilla, la vasca dell'acqua, la
    legna. Fuma dal forno grande."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    alto = _forno(parti, m, rnd, -2.0, -6.0, 2.0, seme, cantiere)
    if not cantiere:
        CAMINI[nome] = (-2.0, -6.0, alto + 0.2, 1.0, 1.0)
        _forno(parti, m, rnd, -3.0, 4.0, 1.4, seme + 1)
    # Tettoia lunga sul fondo (-x) con le rastrelliere.
    tx0, tx1, ty0, ty1 = -15.0, -9.0, -12.0, 12.0
    for y in range(-12, 13, 4):
        for x in (tx0, tx1):
            parti.append(base.cilindro_tra("palo", (x, y, -0.1), (x, y, 3.2), 0.12, 0.1, m["legno"], lati=6))
    if not cantiere:
        tetto, zc = tetto_capanna("tettoia", ty1 - ty0, tx1 - tx0, 3.2, 22, m, sporto_testate=0.5, sporto_lati=0.6, cx=0.0)
        tetto.rotation_euler.z = math.radians(90)
        tetto.location = ((tx0 + tx1) / 2, 0, 0)
        parti.append(_applica(tetto))
        for y in range(-10, 11, 4):
            for k in range(3):
                parti.append(base.scatola("rastrelliera", (4.6, 1.6, 0.06), ((tx0 + tx1) / 2, y, 0.5 + k * 0.6), m["legno"]))
                for j in range(5):
                    parti.append(base.scatola("tegola_cruda", (0.5, 0.42, 0.05), ((tx0 + tx1) / 2 - 1.8 + j * 0.9, y, 0.56 + k * 0.6), m["argilla"]))
    # Pile di tegole e coppi cotti.
    for k in range(6):
        pila = base.scatola("tegole_pila", (0.6, 0.5, 0.8), (5.0 + (k % 3) * 1.0, -12.0 + (k // 3) * 1.0, 0.4), m["tegole"])
        ruota_sul_posto(pila, rz=math.radians(rnd.uniform(-8, 8)))
        parti.append(_applica(pila))
    for k in range(4):
        anfora(parti, m, 9.0 + (k % 2) * 0.7, -12.0 + (k // 2) * 0.7)
    # L'aia dei mattoni crudi al sole, verso il fronte.
    for r_ in range(5 if not cantiere else 2):
        for c in range(12):
            parti.append(base.scatola("mattone", (0.42, 0.3, 0.11), (7.0 + r_ * 0.6, -4.0 + c * 0.55 + (r_ % 2) * 0.2, 0.05), m["mattoni"]))
    # Fossa dell'argilla, vasca dell'acqua, cataste.
    parti.append(base.cilindro_tra("fossa_argilla", (6.0, 9.0, -0.15), (6.0, 9.0, 0.05), 2.6, 2.5, m["argilla"], lati=14))
    parti.append(base.scatola("vasca", (3.0, 1.4, 0.6), (10.0, 6.0, 0.25), m["mattoni"]))
    parti.append(base.scatola("acqua", (2.6, 1.0, 0.05), (10.0, 6.0, 0.55), m["acqua"]))
    villaggio._catasta(parti, m, rnd, 0.0, 12.0, lungo=4.0)
    villaggio._catasta(parti, m, rnd, 5.0, 13.0, lungo=3.0)
    if cantiere:
        villaggio.materiali_a_terra(parti, m, rnd, -12.0, 0.0, seme)
    # Il recinto basso del cortile, ai quattro angoli (i paletti del due per due).
    villaggio._paletti_angoli(parti, m, rnd, -16.5, -15.0, 15.0, 15.0)
    return base.unisci(nome, parti)


# ---------- mercato ----------
def banco_tenda(parti, m, rnd, x, y, gradi, merce, seme):
    """Banco di tavole sotto una tenda di tela a una falda su quattro pali, con la merce."""
    pp = []
    for (dx, dy, h) in ((-1.1, -1.4, 2.2), (-1.1, 1.4, 2.2), (1.1, -1.4, 1.8), (1.1, 1.4, 1.8)):
        pp.append(base.cilindro_tra("palo_tenda", (dx, dy, -0.1), (dx, dy, h), 0.05, 0.05, m["legno"], lati=5))
    tenda = base.scatola("tenda", (2.6, 3.2, 0.03), (0, 0, 2.02), m["tela"])
    ruota_sul_posto(tenda, ry=math.radians(-10))
    pp.append(_applica(tenda))
    pp.append(base.scatola("banco", (0.9, 2.6, 0.85), (0.6, 0, 0.42), m["legno"]))
    if merce == "vasi":
        for k in range(4):
            anfora(pp, m, 0.6, -1.0 + k * 0.65, 0.85, 0.45)
    elif merce == "ceste":
        for k in range(3):
            cesta(pp, m, 0.6, -0.8 + k * 0.8, 0.3, 0.3)
            pp[-1].location.z += 0.85
            _applica(pp[-1])
    else:
        for k in range(3):
            sacco(pp, m, -0.4, -0.9 + k * 0.9, seme + k)
    _sposta(pp, x, y, gradi=gradi)
    parti.extend(pp)


def mercato(nome, seme, cantiere=False):
    """Mercato in piazza su due lotti per due: il lastricato, il portico lungo sul fondo con i banchi
    al coperto, due file di banchi sotto le tende di tela, la pesa pubblica con la bilancia, le
    anfore, le ceste e i sacchi."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    lato = 32.0 if not cantiere else 20.0
    parti.append(base.scatola("lastricato", (lato, lato if not cantiere else 32.0, 0.12), (0 if not cantiere else -6.0, 0, 0.0), m["pietra"], tagli=4))
    # Portico sul fondo (-x): colonne di legno su basi di pietra, tetto di tegole a una falda.
    px0, px1 = -15.5, -10.5
    for y in range(-14, 15, 4):
        parti.append(base.scatola("base_palo", (0.5, 0.5, 0.3), (px1, y, 0.1), m["arenaria"]))
        parti.append(base.cilindro_tra("palo_portico", (px1, y, 0.2), (px1, y, 3.4), 0.16, 0.14, m["legno"], lati=8))
    parti.append(base.scatola("muro_fondo", (0.6, 30.0, 4.2), (px0, 0, 2.0), m["intonaco"], tagli=3))
    if not cantiere:
        falda = base.scatola("falda", (6.2, 30.6, 0.16), ((px0 + px1) / 2 + 0.3, 0, 3.95), m["tegole"])
        ruota_sul_posto(falda, ry=math.radians(9))
        _applica(falda)
        uv_falde(falda)
        parti.append(falda)
        for y in (-12.0, -6.0, 0.0, 6.0, 12.0):
            parti.append(base.scatola("banco", (1.0, 4.0, 0.9), (px1 - 1.6, y, 0.45), m["legno"]))
            for k in range(3):
                anfora(parti, m, px1 - 1.6, y - 1.2 + k * 1.2, 0.9, 0.45)
        merci = ["vasi", "ceste", "sacchi"]
        for k, (x, y) in enumerate([(-3.0, -10.0), (-3.0, -3.5), (-3.0, 3.5), (-3.0, 10.0), (6.0, -10.0), (6.0, -3.5), (6.0, 3.5), (6.0, 10.0)]):
            banco_tenda(parti, m, rnd, x, y, 0 if x < 0 else 180, merci[k % 3], seme + k)
        # La pesa: un palo con la trave e i piatti, il ceppo dei pesi.
        parti.append(base.cilindro_tra("pesa", (12.0, 0, -0.1), (12.0, 0, 2.6), 0.1, 0.09, m["legno"], lati=6))
        parti.append(base.cilindro_tra("giogo", (12.0, -1.1, 2.5), (12.0, 1.1, 2.5), 0.05, 0.05, m["legno"], lati=5))
        for sgn in (-1, 1):
            parti.append(base.cilindro_tra("piatto", (12.0, sgn * 1.0, 1.2), (12.0, sgn * 1.0, 1.26), 0.35, 0.35, m["cotto"], lati=10))
        parti.append(base.scatola("ceppo_pesi", (0.8, 0.8, 0.7), (13.2, 0, 0.35), m["arenaria"]))
        for k in range(6):
            sacco(parti, m, 13.0 + (k % 2) * 0.7, -4.0 - (k // 2) * 0.7, seme + 40 + k)
    else:
        for k in range(8):
            parti.append(base.scatola("lastre_pila", (1.2, 0.8, 0.12 * (k % 3 + 1)), (8.0 + (k % 4) * 1.5, -8.0 + (k // 4) * 2.0, 0.06 * (k % 3 + 1)), m["pietra"]))
        villaggio.materiali_a_terra(parti, m, rnd, 8.0, 6.0, seme)
    return base.unisci(nome, parti)


# ---------- osteria ----------
def osteria(nome, seme):
    """Osteria sulla via (spontanea, su due lotti per due): la casa a corte con il portico di legno
    davanti, sotto le panche e i tavoli, le anfore del vino; dietro il cortile chiuso con la stalla
    per le bestie dei viaggiatori, un carro e la mangiatoia."""
    m = materiali()
    rnd = random.Random(seme)
    corpo, _ = corpo_a_corte(m, rnd, seme, ox=8.0, oy=9.0, ala=4.5, tinta="intonaco_ocra", porta_y=-3.0)
    parti = _sposta(corpo, 5.5, 0.0)
    pozzo_corte(parti, m, 5.5 - 1.5, 1.5)
    # Portico sulla via.
    xp = 13.5 + 3.2
    for y in (-8.0, -4.0, 0.0, 4.0, 8.0):
        parti.append(base.cilindro_tra("palo_portico", (xp, y, -0.1), (xp, y, 3.0), 0.14, 0.12, m["legno"], lati=8))
    falda = base.scatola("falda_portico", (3.8, 19.0, 0.14), (xp - 1.5, 0, 3.25), m["tegole"])
    ruota_sul_posto(falda, ry=math.radians(12))
    _applica(falda)
    uv_falde(falda)
    parti.append(falda)
    for y in (-6.0, 2.0):
        parti.append(base.scatola("tavolo", (1.0, 2.6, 0.08), (xp - 1.5, y, 0.8), m["legno"]))
        parti.append(base.scatola("gamba", (0.7, 2.2, 0.75), (xp - 1.5, y, 0.4), m["legno"]))
        for sgn in (-1, 1):
            parti.append(base.scatola("panca", (0.35, 2.6, 0.45), (xp - 1.5 + sgn * 0.9, y, 0.22), m["legno"]))
    for k in range(5):
        anfora(parti, m, 14.0, 5.5 + k * 0.5, 0.0, 0.8)
    # Cortile dietro con la stalla e il carro.
    muretto(parti, m, [(-2.0, -9.0), (-16.0, -9.0), (-16.0, 9.0), (-2.0, 9.0)], alto=2.0, varchi=[(1, 9.0, 3.6)], mat=m["intonaco_ocra"])
    for y in range(-8, 9, 4):
        parti.append(base.cilindro_tra("palo_stalla", (-11.0, y, -0.1), (-11.0, y, 3.2), 0.12, 0.1, m["legno"], lati=6))
    stalla = base.scatola("tetto_stalla", (5.2, 18.0, 0.14), (-13.5, 0, 2.85), m["tegole"])
    ruota_sul_posto(stalla, ry=math.radians(-10))
    _applica(stalla)
    uv_falde(stalla)
    parti.append(stalla)
    parti.append(base.scatola("mangiatoia", (0.8, 12.0, 0.7), (-15.2, 0, 0.35), m["legno"]))
    for k in range(4):
        parti.append(base.cilindro_tra("fieno", (-14.0, -7.0 + k * 0.8, 0.3), (-12.8, -7.0 + k * 0.8, 0.3), 0.35, 0.35, m["paglia"], lati=8, uv_tile=0.8))
    carro(parti, m, -6.0, 4.0, gradi=20)
    return base.unisci(nome, parti)


# ---------- cisterna ----------
def cisterna(nome, seme, cantiere=False):
    """Cisterna pubblica su due lotti per due: la camera sotto terra, di cui si vede il dorso coperto
    di lastre di arenaria con due vere di pozzo, la vasca dove l'acqua dei tetti si decanta prima di
    entrare, la canaletta che la porta, l'abbeveratoio, il lastricato attorno e il parapetto."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    parti.append(base.scatola("lastricato", (26.0, 22.0, 0.1), (0, 0, 0.0), m["pietra"], tagli=4))
    if cantiere:
        # Lo scavo aperto (il fondo scuro), le pareti di blocchi a metà, la terra scavata, la scala.
        parti.append(base.scatola("scavo", (14.0, 9.0, 0.05), (0, 0, 0.08), m["vano"]))
        for (cx, cy, lx, ly) in ((0, -4.7, 14.8, 0.8), (0, 4.7, 14.8, 0.8), (-7.4, 0, 0.8, 9.0), (7.4, 0, 0.8, 9.0)):
            parti.append(base.scatola("parete", (lx, ly, 0.9), (cx, cy, 0.4), m["arenaria"]))
        for k in range(3):
            parti.append(villaggio.sasso("terra_scavata", (5.0, 3.5, 1.6), (-9.0 + k * 9.0, 10.5, 0), m["terra"], seme + k))
        for dx in (-0.25, 0.25):
            parti.append(base.cilindro_tra("staggio", (2.0 + dx, 0.0, 0.1), (2.0 + dx, -3.5, 2.2), 0.04, 0.04, m["legno"], lati=5))
        capra(parti, m, -4.0, 0.0, alto=5.0, carico=m["arenaria"])
        for k in range(6):
            parti.append(base.scatola("blocco", (1.2, 0.62, 0.6), (10.0 + (k % 2) * 1.4, -6.0 + (k // 2) * 1.0, 0.3), m["arenaria"]))
        return base.unisci(nome, parti)
    # Il dorso della cisterna: un basso dado di blocchi con il coperchio di lastre.
    parti.append(base.scatola("dorso", (15.0, 9.6, 0.9), (0, 0, 0.4), m["arenaria"], tagli=3))
    for k in range(6):
        parti.append(base.scatola("lastra", (2.45, 9.8, 0.16), (-6.25 + k * 2.5, 0, 0.92), m["arenaria"]))
    for x in (-3.5, 3.5):
        parti.append(base.cilindro_tra("vera", (x, 0, 0.9), (x, 0, 1.8), 0.65, 0.62, m["arenaria"], lati=12, uv_tile=1.0))
        parti.append(base.cilindro_tra("bocca", (x, 0, 1.79), (x, 0, 1.81), 0.48, 0.48, m["vano"], lati=12))
        for sgn in (-1, 1):
            parti.append(base.cilindro_tra("ritto", (x, sgn * 0.75, 0.9), (x, sgn * 0.75, 2.8), 0.07, 0.06, m["legno"], lati=6))
        parti.append(base.cilindro_tra("trave", (x, -0.85, 2.75), (x, 0.85, 2.75), 0.06, 0.06, m["legno"], lati=6))
    # Vasca di decantazione e canaletta che arriva dalla via (+x).
    parti.append(base.scatola("vasca", (3.2, 3.2, 0.7), (9.5, -2.5, 0.3), m["arenaria"]))
    parti.append(base.scatola("acqua", (2.6, 2.6, 0.05), (9.5, -2.5, 0.62), m["acqua"]))
    parti.append(base.scatola("canaletta", (3.0, 0.5, 0.15), (12.0, -2.5, 0.06), m["arenaria"]))
    parti.append(base.scatola("acqua_canaletta", (3.0, 0.25, 0.03), (12.0, -2.5, 0.14), m["acqua"]))
    # Abbeveratoio e qualche brocca.
    parti.append(base.scatola("abbeveratoio", (4.0, 1.0, 0.6), (0, 7.5, 0.3), m["arenaria"]))
    parti.append(base.scatola("acqua", (3.6, 0.6, 0.05), (0, 7.5, 0.58), m["acqua"]))
    for k in range(4):
        anfora(parti, m, -5.5 + k * 0.6, -6.2, 0.0, 0.6)
    # Parapetto basso su tre lati, aperto verso la via.
    muretto(parti, m, [(13.0, -11.0), (-13.0, -11.0), (-13.0, 11.0), (13.0, 11.0)], alto=0.9, mat=m["arenaria"])
    return base.unisci(nome, parti)


# ---------- porto fluviale ----------
def chiatta(parti, m, x, y, lungo=10.0, largo=3.0, gradi=0.0, carico=True):
    """Barca da carico a fondo piatto per il fiume: lo scafo con le punte rialzate, il piano, il palo."""
    pp = []
    bm = bmesh.new()
    L, W = lungo / 2, largo / 2
    pianta = [(-L, 0), (-L + 1.6, -W), (L - 1.6, -W), (L, 0), (L - 1.6, W), (-L + 1.6, W)]
    fondo = [bm.verts.new((px * 0.92, py * 0.8, 0.0)) for px, py in pianta]
    bordo = [bm.verts.new((px, py, 0.7 + (0.25 if abs(px) == L else 0))) for px, py in pianta]
    bm.faces.new(fondo[::-1])
    bm.faces.new(bordo)
    for k in range(6):
        bm.faces.new([fondo[k], fondo[(k + 1) % 6], bordo[(k + 1) % 6], bordo[k]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    pp.append(base.da_bmesh("scafo", bm, m["legno"], tile=1.5))
    pp.append(base.scatola("piano", (lungo - 3.0, largo - 0.4, 0.06), (0, 0, 0.72), m["legno"]))
    pp.append(base.cilindro_tra("pertica", (L - 2.0, 0.6, 0.7), (-L + 2.0, 0.3, 1.0), 0.04, 0.04, m["legno"], lati=5))
    if carico:
        for k in range(6):
            anfora(pp, m, -2.0 + (k % 3) * 0.7, -0.5 + (k // 3) * 0.8, 0.75, 0.7)
        for k in range(2):
            pp.append(base.scatola("blocco", (1.1, 0.6, 0.55), (2.0, -0.6 + k * 1.1, 1.0), m["arenaria"]))
    _sposta(pp, x, y, dz=-0.15, gradi=gradi)
    parti.extend(pp)


def porto(nome, seme, cantiere=False):
    """Porto fluviale su due lotti per tre (Fede, 03/12/2026: "allarga il porto"), lungo 54 m sulla
    riva (asse x) con l'acqua verso +y: la banchina di tavole su pali, tre chiatte ormeggiate, due
    gru a capra con l'argano, il magazzino a tettoia e quello chiuso con i muri, la casetta del dazio
    con la pesa, le cataste di anfore, i blocchi di pietra, i sacchi e i carri."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    yb0, yb1 = 6.0, 11.0
    X = 26.0
    for x in range(-26, 27, 3):
        for y in (yb0 + 0.3, (yb0 + yb1) / 2, yb1 - 0.2):
            parti.append(base.cilindro_tra("palo_banchina", (x, y, -0.2), (x, y, 1.0), 0.14, 0.13, m["corteccia"], lati=6))
    if cantiere:
        for x in range(-26, -2, 3):
            parti.append(base.scatola("tavolato", (3.0, yb1 - yb0, 0.12), (x + 1.5, (yb0 + yb1) / 2, 1.05), m["legno"]))
        villaggio.materiali_a_terra(parti, m, rnd, 6.0, 0.0, seme, pali=6, lungo=5.0)
        villaggio.materiali_a_terra(parti, m, rnd, 16.0, -3.0, seme + 1, pali=6, lungo=5.0)
        capra(parti, m, 2.0, 8.5, alto=5.0)
        for k in range(5):
            parti.append(base.scatola("tegole_pila", (0.6, 0.5, 0.7), (-14.0 + k * 0.9, -9.0, 0.35), m["tegole"]))
        return base.unisci(nome, parti)
    parti.append(base.scatola("banchina", (2 * X + 0.6, yb1 - yb0, 0.14), (0, (yb0 + yb1) / 2, 1.05), m["legno"], tagli=4))
    for x in (-X, -9.0, 9.0, X):
        parti.append(base.cilindro_tra("bitta", (x, yb1 - 0.4, 1.0), (x, yb1 - 0.4, 1.7), 0.15, 0.15, m["legno"], lati=8))
    chiatta(parti, m, -17.0, yb1 + 2.2)
    chiatta(parti, m, -2.5, yb1 + 2.2, lungo=9.0, gradi=180)
    chiatta(parti, m, 16.0, yb1 + 2.2, lungo=11.0)
    # Due gru a capra sul bordo della banchina, una con il blocco appeso sopra la chiatta.
    for (xg, carico) in ((-2.5, m["arenaria"]), (16.0, None)):
        cima = (xg, yb1 + 1.0, 7.0)
        for (px, py) in ((xg - 1.7, yb0 + 0.5), (xg + 1.7, yb0 + 0.5), (xg, yb0 - 2.0)):
            parti.append(base.cilindro_tra("palo_gru", (px, py, -0.2 if py < yb0 else 1.05), cima, 0.13, 0.1, m["corteccia"], lati=6))
        parti.append(base.cilindro_tra("fune", cima, (xg, yb1 + 1.0, 3.2), 0.025, 0.025, m["legno"], lati=4))
        if carico:
            parti.append(base.scatola("carico", (1.2, 0.62, 0.6), (xg, yb1 + 1.0, 2.9), carico))
        parti.append(base.cilindro_tra("argano", (xg - 1.3, yb0 - 1.2, 0.8), (xg + 1.3, yb0 - 1.2, 0.8), 0.3, 0.3, m["legno"], lati=10))
    # Magazzino a tettoia (-x).
    for x in range(-25, -8, 4):
        for y in (-13.0, -7.0):
            parti.append(base.cilindro_tra("palo", (x, y, -0.1), (x, y, 3.2), 0.13, 0.11, m["legno"], lati=6))
    tetto, _ = tetto_capanna("tettoia", 16.0, 6.0, 3.2, 22, m, cx=-17.0, cy=-10.0)
    parti.append(tetto)
    for k in range(10):
        anfora(parti, m, -24.0 + (k % 5) * 0.7, -12.0 + (k // 5) * 0.7, 0.0, 0.8)
    for k in range(8):
        sacco(parti, m, -17.0 + (k % 4) * 0.8, -11.5 + (k // 4) * 0.8, seme + k)
    villaggio._catasta(parti, m, rnd, -12.0, -9.0, lungo=3.0)
    # Magazzino chiuso con i muri, la porta di carico verso la banchina.
    blocco_muri(parti, m, 0.0, 16.0, -14.0, -6.5, 3.8, tinta="intonaco")
    tetto, zc = tetto_capanna("tetto_magazzino", 16.0, 7.5, 3.8, 22, m, cx=8.0, cy=-10.25)
    parti.append(tetto)
    coppi_capanna(parti, m, 16.0, 7.5, 3.8, zc, cx=8.0, cy=-10.25)
    for xx in (0.0, 16.0):
        timpano(parti, m, xx, 7.5, 3.8, zc - 0.1, m["intonaco"], cy=-10.25)
    vano(parti, m, 8.0, -6.5, ZOCCOLO, 2.4, 2.6, "+y", soglia=True)
    for x in (2.5, 5.0, 11.0, 13.5):
        vano(parti, m, x, -6.5, 2.7, 0.5, 0.4, "+y", architrave=False)
    # Casetta del dazio con la pesa e il banco.
    blocco_muri(parti, m, 20.0, 25.5, -6.5, -1.5, 3.2, tinta="intonaco_ocra")
    tetto, zc = tetto_capanna("tetto_dazio", 5.5, 5.0, 3.2, 24, m, sporto_testate=0.5, sporto_lati=0.5, cx=22.75, cy=-4.0)
    parti.append(tetto)
    vano(parti, m, 22.75, -1.5, ZOCCOLO, 1.2, 2.1, "+y")
    parti.append(base.scatola("banco_dazio", (2.0, 0.7, 0.9), (22.75, -0.5, 0.45), m["legno"]))
    parti.append(base.scatola("pesa", (2.2, 2.2, 0.25), (19.0, 1.5, 0.1), m["arenaria"]))
    parti.append(base.cilindro_tra("palo_pesa", (19.0, 0.4, 0.2), (19.0, 0.4, 2.6), 0.08, 0.08, m["legno"], lati=6))
    parti.append(base.cilindro_tra("giogo", (18.0, 0.4, 2.5), (20.0, 0.4, 2.5), 0.05, 0.05, m["legno"], lati=5))
    # Blocchi, anfore, sacchi sulla riva; due carri.
    for k in range(6):
        parti.append(base.scatola("blocco", (1.2, 0.62, 0.6), (-6.5 + (k % 3) * 1.4, -3.0 - (k // 3) * 1.0, 0.3), m["arenaria"]))
    for k in range(12):
        anfora(parti, m, 9.0 + (k % 6) * 0.6, 2.5 + (k // 6) * 0.6, 0.0, 0.8)
    for k in range(6):
        sacco(parti, m, -22.0 + (k % 3) * 0.8, 2.5 + (k // 3) * 0.8, seme + 20 + k)
    carro(parti, m, 3.0, -2.0, gradi=-30)
    carro(parti, m, -12.0, 1.0, gradi=200)
    return base.unisci(nome, parti)


# ---------- magazzini pubblici ----------
def magazzini(nome, seme, cantiere=False):
    """Magazzini pubblici su due lotti per due (dal granaio comune): due corpi lunghi con il pavimento
    alzato su pilastrini, perché il grano non prenda umido, i tetti di tegole, la rampa di carico;
    in mezzo il cortile con la pesa, i carri e i sacchi; il muro di cinta con il portone e la casa
    del custode."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    for cy in (-8.5, 8.5):
        x0, x1, y0, y1 = -13.0, 11.0, cy - 3.5, cy + 3.5
        # Pilastrini e solaio.
        for x in range(-13, 12, 3):
            for y in (y0 + 0.3, cy, y1 - 0.3):
                parti.append(base.scatola("pilastrino", (0.5, 0.5, 0.9), (x, y, 0.35), m["arenaria"]))
        if cantiere and cy > 0:
            continue
        parti.append(base.scatola("solaio", (x1 - x0 + 0.6, y1 - y0 + 0.6, 0.25), ((x0 + x1) / 2, cy, 0.9), m["legno"]))
        if cantiere:
            for x in range(-13, 12, 4):
                for y in (y0, y1):
                    parti.append(base.cilindro_tra("montante", (x, y, 1.0), (x, y, 3.8), 0.1, 0.09, m["legno"], lati=6))
            continue
        parti.append(base.scatola("muri", (x1 - x0, y1 - y0, 3.0), ((x0 + x1) / 2, cy, 2.5), m["intonaco"], tagli=4))
        tetto, zc = tetto_capanna("tetto", x1 - x0, y1 - y0, 4.0, 24, m, cx=(x0 + x1) / 2, cy=cy)
        parti.append(tetto)
        coppi_capanna(parti, m, x1 - x0, y1 - y0, 4.0, zc, cx=(x0 + x1) / 2, cy=cy)
        for xx in (x0, x1):
            timpano(parti, m, xx, y1 - y0, 4.0, zc - 0.1, m["intonaco"], spessore=0.3, cy=cy)
        # Finestrelle d'aria e porta di carico verso il cortile con la rampa.
        lato = -1 if cy > 0 else 1
        for x in range(-11, 10, 3):
            vano(parti, m, x, cy + lato * 3.5, 3.0, 0.5, 0.35, "+y" if lato > 0 else "-y", architrave=False)
        vano(parti, m, -1.0, cy + lato * 3.5, 1.0, 2.0, 2.4, "+y" if lato > 0 else "-y")
        rampa = base.scatola("rampa", (2.2, 2.6, 0.2), (-1.0, cy + lato * 4.6, 0.5), m["legno"])
        ruota_sul_posto(rampa, rx=math.radians(-18 * lato))
        parti.append(_applica(rampa))
    # Cortile: pesa, sacchi, carro.
    parti.append(base.scatola("cortile", (24.0, 10.0, 0.1), (-1.0, 0, 0.0), m["terra"], tagli=3))
    if not cantiere:
        parti.append(base.scatola("pesa", (2.2, 2.2, 0.25), (6.0, 0, 0.1), m["arenaria"]))
        parti.append(base.cilindro_tra("palo_pesa", (6.0, -1.0, 0.2), (6.0, -1.0, 2.6), 0.08, 0.08, m["legno"], lati=6))
        parti.append(base.cilindro_tra("giogo", (5.0, -1.0, 2.5), (7.0, -1.0, 2.5), 0.05, 0.05, m["legno"], lati=5))
        for k in range(10):
            sacco(parti, m, -8.0 + (k % 5) * 0.8, -1.5 + (k // 5) * 0.8, seme + k)
        carro(parti, m, 0.0, 2.0, gradi=180)
    else:
        villaggio.materiali_a_terra(parti, m, rnd, 0.0, 0.0, seme, pali=6, lungo=5.0)
        for k in range(4):
            parti.append(base.scatola("tegole_pila", (0.6, 0.5, 0.7), (5.0 + k * 0.9, 2.0, 0.35), m["tegole"]))
    # Cinta con il portone verso la via (+x) e la casetta del custode.
    if not cantiere:
        muretto(parti, m, [(15.5, -2.5), (15.5, -15.5), (-15.5, -15.5), (-15.5, 15.5), (15.5, 15.5), (15.5, 2.5)], alto=2.4, mat=m["intonaco"])
        for sgn in (-1, 1):
            parti.append(base.scatola("pilastro_portone", (0.9, 0.9, 3.2), (15.5, sgn * 2.7, 1.5), m["arenaria"]))
            parti.append(base.scatola("battente", (0.12, 2.0, 2.6), (14.6, sgn * 3.4, 1.3), m["legno"]))
        blocco_muri(parti, m, 12.0, 15.0, -14.5, -10.5, 3.0, tinta="intonaco")
        tetto, zc = tetto_capanna("tetto_custode", 3.0, 4.0, 3.0, 24, m, sporto_testate=0.4, sporto_lati=0.4, cx=13.5, cy=-12.5)
        parti.append(tetto)
        vano(parti, m, 13.5, -10.5, ZOCCOLO, 1.0, 2.0, "+y")
    return base.unisci(nome, parti)


# ---------- cava ----------
def cava(nome, seme):
    """Cava di selenite sui gessi, su due lotti per due: il banco di roccia tagliato a gradoni (le
    facce lisce dei tagli, la roccia grezza in cima), i blocchi squadrati pronti, la capra che li
    solleva, la slitta per trascinarli, le scaglie di scarto, la tettoia degli attrezzi."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    grezza = base.materiale("selenite_grezza", "pietra", tinta=(1.25, 1.24, 1.2))
    # Il banco di roccia sul fondo (-x), a tre gradoni che salgono verso il fondo. Ogni gradone è
    # fatto di tratti di fronte diverso (la cava avanza a pezzi), con la faccia del taglio liscia e
    # la terra con l'erba in cima.
    gradoni = [(-15.5, -9.0, 7.5), (-9.0, -4.0, 5.0), (-4.0, 0.5, 2.4)]
    tratti = [(-15.0, -7.0), (-7.0, 1.0), (1.0, 8.0), (8.0, 15.0)]
    for g, (x0, x1, h) in enumerate(gradoni):
        for t, (ya, yb) in enumerate(tratti):
            avanza = rnd.uniform(-1.6, 1.2) if g < 2 else rnd.uniform(-2.5, 0.0)
            xe = x1 + avanza if g < 2 else x1 + avanza
            hh = h + rnd.uniform(-0.3, 0.3)
            parti.append(base.scatola("gradone", (xe - x0, yb - ya, hh + 0.25), ((x0 + xe) / 2, (ya + yb) / 2, (hh - 0.25) / 2), grezza, tagli=2))
            parti.append(base.scatola("cappellaccio", (xe - x0 + 0.1, yb - ya + 0.05, 0.35), ((x0 + xe) / 2, (ya + yb) / 2, hh + 0.1), m["terra"], tagli=2))
        for k in range(3):
            y = -10.0 + k * 9.0 + rnd.uniform(-2, 2)
            parti.append(villaggio.sasso("masso", (rnd.uniform(1.0, 1.8), rnd.uniform(1.0, 1.8), rnd.uniform(0.5, 0.9)), ((x0 + x1) / 2 + rnd.uniform(-1, 0), y, h + 0.2), grezza, seme + k + int(h * 10)))
    # Sul gradone basso, i blocchi tracciati e già in parte staccati (squadrati, con i giunti).
    parti.append(base.scatola("blocchi_tracciati", (1.3, 6.0, 1.25), (0.0, -4.0, 0.6), m["selenite"], tagli=1))
    # Tagli in corso sul gradone basso: blocchi ancora attaccati, separati da solchi scuri.
    for k in range(4):
        parti.append(base.scatola("solco", (0.08, 1.4, 0.6), (0.52, -6.0 + k * 1.5, 2.1), m["vano"]))
    # Blocchi squadrati pronti, sparsi e impilati.
    for k in range(9):
        b = base.scatola("blocco", (1.2, 0.62, 0.6), (4.0 + (k % 3) * 1.5, -10.0 + (k // 3) * 1.2, 0.3 + (0.62 if k == 4 else 0)), m["selenite"])
        ruota_sul_posto(b, rz=math.radians(rnd.uniform(-15, 15)))
        parti.append(_applica(b))
    capra(parti, m, 2.5, 4.0, alto=6.5, carico=m["selenite"])
    # Slitta con un blocco sopra, e le scaglie di scarto.
    parti.append(base.scatola("slitta", (2.4, 1.2, 0.15), (9.0, 6.0, 0.15), m["legno"]))
    for sgn in (-1, 1):
        parti.append(base.cilindro_tra("pattino", (7.6, 6.0 + sgn * 0.5, 0.1), (10.4, 6.0 + sgn * 0.5, 0.1), 0.08, 0.08, m["legno"], lati=5))
    parti.append(base.scatola("blocco", (1.2, 0.62, 0.6), (9.0, 6.0, 0.55), m["selenite"]))
    for k in range(14):
        parti.append(villaggio.sasso("scaglia", (rnd.uniform(0.3, 0.7), rnd.uniform(0.3, 0.6), rnd.uniform(0.15, 0.3)),
                                     (2.0 + rnd.uniform(0, 4), 10.0 + rnd.uniform(-2, 3), 0), grezza, seme + 100 + k))
    # Tettoia degli attrezzi.
    for (x, y) in ((10.0, -13.0), (14.0, -13.0), (10.0, -9.0), (14.0, -9.0)):
        parti.append(base.cilindro_tra("palo", (x, y, -0.1), (x, y, 2.6), 0.1, 0.09, m["legno"], lati=6))
    tetto, _ = tetto_capanna("tettoia", 4.0, 4.0, 2.6, 22, m, sporto_testate=0.4, sporto_lati=0.4, cx=12.0, cy=-11.0)
    parti.append(tetto)
    villaggio._catasta(parti, m, rnd, 12.0, -11.0, lungo=2.0)
    return base.unisci(nome, parti)


# ---------- luogo delle assemblee ----------
def assemblee(nome, seme, cantiere=False):
    """Luogo delle assemblee su due lotti per due: gradini di pietra in cerchio dove si sta in piedi
    o seduti (il comizio), aperti verso la via, la tribuna di chi parla al centro con il fronte
    rivestito; dietro la sala del consiglio con il tetto di tegole."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    anelli = 5 if not cantiere else 2
    for k in range(anelli):
        r0, r1 = 5.5 + k * 1.4, 5.5 + (k + 1) * 1.4
        h = 0.4 * (k + 1)
        bm = bmesh.new()
        a0, a1 = math.radians(40), math.radians(320)
        n = 24
        dentro_b = [bm.verts.new((r0 * math.cos(a0 + (a1 - a0) * j / n), r0 * math.sin(a0 + (a1 - a0) * j / n), -0.2)) for j in range(n + 1)]
        fuori_b = [bm.verts.new((r1 * math.cos(a0 + (a1 - a0) * j / n), r1 * math.sin(a0 + (a1 - a0) * j / n), -0.2)) for j in range(n + 1)]
        dentro_t = [bm.verts.new((v.co.x, v.co.y, h)) for v in dentro_b]
        fuori_t = [bm.verts.new((v.co.x, v.co.y, h)) for v in fuori_b]
        for j in range(n):
            bm.faces.new([dentro_t[j], fuori_t[j], fuori_t[j + 1], dentro_t[j + 1]])
            bm.faces.new([dentro_b[j + 1], dentro_t[j + 1], dentro_t[j], dentro_b[j]])
            bm.faces.new([fuori_b[j], fuori_t[j], fuori_t[j + 1], fuori_b[j + 1]])
        for (q0, q1, q2, q3) in ((dentro_b[0], fuori_b[0], fuori_t[0], dentro_t[0]), (dentro_b[n], dentro_t[n], fuori_t[n], fuori_b[n])):
            bm.faces.new([q0, q1, q2, q3])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.normal_update()
        parti.append(base.da_bmesh("gradino", bm, m["arenaria"], tile=2.5))
    # Il piano al centro e la tribuna verso la via (+x).
    parti.append(base.cilindro_tra("piano", (0, 0, -0.1), (0, 0, 0.08), 5.5, 5.5, m["arenaria"], lati=24))
    if not cantiere:
        parti.append(base.scatola("tribuna", (2.4, 4.0, 1.4), (-2.5, 0, 0.7), m["arenaria"]))
        lastre_dipinte(parti, m, -3.7, -1.3, -2.0, 2.0, 0.6, 0.7)
        for sgn in (-1, 1):
            parti.append(base.scatola("scaletta_tribuna", (1.6, 0.9, 0.7), (-1.8, sgn * 2.3, 0.35), m["arenaria"]))
    else:
        capra(parti, m, 6.0, 9.0, alto=5.0, carico=m["arenaria"])
        for k in range(8):
            parti.append(base.scatola("blocco", (1.2, 0.62, 0.4), (10.0 + (k % 2) * 1.4, -8.0 + (k // 2) * 1.0, 0.2), m["arenaria"]))
    # La sala del consiglio dietro i gradini (-x).
    x0, x1, y0, y1 = -16.0, -13.6, -6.0, 6.0
    if not cantiere:
        blocco_muri(parti, m, -16.5, -12.5, -6.5, 6.5, 4.0, tinta="intonaco_rosa")
        tetto, zc = tetto_capanna("tetto_sala", 13.0, 4.0, 4.0, 22, m, sporto_testate=0.5, sporto_lati=0.5)
        tetto.rotation_euler.z = math.radians(90)
        tetto.location = (-14.5, 0, 0)
        parti.append(_applica(tetto))
        vano(parti, m, -12.5, 0.0, ZOCCOLO, 2.0, 2.6, "+x", soglia=True)
    else:
        blocco_muri(parti, m, -16.5, -12.5, -6.5, 6.5, 1.6, tinta="intonaco")
        parti[-1].data.materials[0] = m["mattoni"]
    return base.unisci(nome, parti)


# ---------- confine sacro e necropoli ----------
def cippo(nome, seme):
    """Cippo del confine sacro: un dado di arenaria con la cima arrotondata e la croce incisa
    sopra, che orienta il reticolo (come i cippi di fondazione di Marzabotto)."""
    m = materiali()
    parti = []
    parti.append(base.scatola("dado", (0.6, 0.6, 1.05), (0, 0, 0.32), m["arenaria"]))
    parti.append(base.cilindro_tra("cima", (0, 0, 0.84), (0, 0, 1.0), 0.42, 0.3, m["arenaria"], lati=12))
    for gradi in (0, 90):
        inc = base.scatola("croce", (0.5, 0.05, 0.03), (0, 0, 1.0), m["vano"])
        inc.rotation_euler.z = math.radians(gradi)
        parti.append(_applica(inc))
    return base.unisci(nome, parti)


def stele(parti, m, x, y, alto=1.6, largo=0.85, gradi=0.0):
    """Stele a ferro di cavallo di arenaria (le stele della pianura, con la cima tonda), con le fasce
    scolpite a rilievo in due riquadri."""
    pp = []
    bm = bmesh.new()
    r = largo / 2
    contorno = [(-r, 0.0), (r, 0.0)] + [(r * math.cos(math.pi * k / 10), alto - r + r * math.sin(math.pi * k / 10)) for k in range(11)]
    fa = [bm.verts.new((-0.11, px, pz)) for px, pz in contorno]
    fb = [bm.verts.new((0.11, px, pz)) for px, pz in contorno]
    bm.faces.new(fa)
    bm.faces.new(fb[::-1])
    for k in range(len(contorno)):
        j = (k + 1) % len(contorno)
        bm.faces.new([fa[k], fb[k], fb[j], fa[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    pp.append(base.da_bmesh("stele", bm, m["arenaria"], tile=1.2))
    for z in (0.5, 0.95):
        pp.append(base.scatola("fascia", (0.03, largo - 0.2, 0.06), (0.12, 0, z), m["arenaria"]))
    pp[0].location.z -= 0.2
    _applica(pp[0])
    _sposta(pp, x, y, gradi=gradi)
    parti.extend(pp)


def necropoli(nome, seme):
    """Un pezzo di necropoli lungo la via fuori dal confine sacro, su due lotti per due: la strada
    di terra battuta nel mezzo, ai lati le tombe con le stele a ferro di cavallo che guardano la
    via, piccoli cippi, i coperchi delle tombe a cassa e qualche tumulo basso, il muretto di fondo."""
    m = materiali()
    rnd = random.Random(seme)
    parti = []
    parti.append(base.scatola("via", (32.0, 5.0, 0.1), (0, 0, 0.0), m["terra"], tagli=4))
    for sgn in (-1, 1):
        for k in range(7):
            x = -14.0 + k * 4.6 + rnd.uniform(-0.4, 0.4)
            y = sgn * (4.0 + rnd.uniform(0, 1.2))
            tipo = rnd.random()
            if tipo < 0.5:
                stele(parti, m, x, y, alto=rnd.uniform(1.3, 1.9), gradi=90 * sgn + rnd.uniform(-6, 6))
                parti.append(base.scatola("coperchio", (1.0, 2.0, 0.25), (x, y + sgn * 1.4, 0.05), m["arenaria"]))
            elif tipo < 0.8:
                parti.append(base.scatola("cippo_tomba", (0.45, 0.45, 0.8), (x, y, 0.3), m["arenaria"]))
                parti.append(base.cilindro_tra("cippo_cima", (x, y, 0.7), (x, y, 0.95), 0.3, 0.05, m["arenaria"], lati=8))
            else:
                parti.append(villaggio.sasso("tumulo", (3.0, 3.0, 0.7), (x, y + sgn * 1.5, 0), m["terra"], seme + k * 7 + sgn))
            # Le offerte: una ciotola o un vaso davanti.
            if rnd.random() < 0.5:
                anfora(parti, m, x + 0.5, y - sgn * 0.7, 0.0, 0.35)
        muretto(parti, m, [(-16.0, sgn * 10.5), (16.0, sgn * 10.5)], alto=0.9, spessore=0.5, mat=m["ciottoli"])
    return base.unisci(nome, parti)


ASSET = [
    ("casa_corte", lambda n: casa_corte(n, 201)),
    ("casa_corte_b", lambda n: casa_corte(n, 202, atrio=True, tinta="intonaco_ocra")),
    ("casa_corte_alta", lambda n: casa_corte(n, 203, piani=2, tinta="intonaco_rosa")),
    ("cantiere_casa_corte", lambda n: cantiere_casa_corte(n, 204)),
    # Mura dell'epoca 3 (mattoni crudi su ciottoli) e, per l'epoca 4, quelle di selenite (Fede,
    # 03/12/2026: "le mura di selenite sono per un'epoca successiva").
    ("mura_tratto", lambda n: tratto_mura3(n, 205)),
    ("mura_porta", lambda n: porta_mura3(n, 206)),
    ("cantiere_mura_tratto", lambda n: cantiere_tratto_mura3(n, 207)),
    ("mura_selenite_tratto", lambda n: tratto_mura(n, 208)),
    ("mura_selenite_porta", lambda n: porta_mura(n, 209)),
    ("cantiere_mura_selenite_tratto", lambda n: cantiere_tratto_mura(n, 230)),
    ("tempio", lambda n: tempio(n, 210)),
    ("cantiere_tempio", lambda n: tempio(n, 211, cantiere=True)),
    ("domus", lambda n: domus(n, 212)),
    ("fornace", lambda n: fornace(n, 213)),
    ("cantiere_fornace", lambda n: fornace(n, 214, cantiere=True)),
    ("mercato", lambda n: mercato(n, 215)),
    ("cantiere_mercato", lambda n: mercato(n, 216, cantiere=True)),
    ("osteria", lambda n: osteria(n, 217)),
    ("cisterna", lambda n: cisterna(n, 218)),
    ("cantiere_cisterna", lambda n: cisterna(n, 219, cantiere=True)),
    ("porto", lambda n: porto(n, 220)),
    ("cantiere_porto", lambda n: porto(n, 221, cantiere=True)),
    ("magazzini", lambda n: magazzini(n, 222)),
    ("cantiere_magazzini", lambda n: magazzini(n, 223, cantiere=True)),
    ("cava", lambda n: cava(n, 224)),
    ("assemblee", lambda n: assemblee(n, 225)),
    ("cantiere_assemblee", lambda n: assemblee(n, 226, cantiere=True)),
    ("cippo", lambda n: cippo(n, 227)),
    ("necropoli", lambda n: necropoli(n, 228)),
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
    _salva_camini()


def _salva_camini():
    """Come in protourbano.py: dove nasce il fumo (coordinate di Godot), fuso con quello già scritto."""
    import json
    percorso = os.path.join(USCITA, "camini.json")
    dati = {}
    if os.path.exists(percorso):
        with open(percorso) as f:
            dati = json.load(f)
    for nome, v in CAMINI.items():
        x, y, z = v[:3]
        dati[nome] = [round(x, 3), round(z, 3), round(-y, 3)] + [round(a, 3) for a in v[3:]]
    if dati:
        with open(percorso, "w") as f:
            json.dump(dati, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
