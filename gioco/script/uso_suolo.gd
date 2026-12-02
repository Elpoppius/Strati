class_name UsoSuolo
extends RefCounted
## Uso del suolo modificabile durante il gioco, sulla griglia fine della mappa (10 m, la stessa
## di bosco_fine). Dice dove gli alberi della mappa (classe Alberi) restano, spariscono o
## ricrescono, e cosa dipinge lo shader del terreno al loro posto.
##
## Regole di Fede (24/11/2026):
## - un'area disboscata resta nella memoria come ex area boschiva;
## - se attorno ci sono ancora alberi (è stata tagliata una parte del bosco) e il terreno resta
##   libero, nel tempo nascono nuovi alberi;
## - se il terreno viene edificato con materiali non invasivi (capanna d'argilla, legno), quando
##   l'edificio viene tolto e il terreno lasciato libero si torna alla condizione di prima: gli
##   alberi possono rinascere;
## - se viene edificato con materiali invasivi (cemento, asfalto, fondamenta, fognature) l'area
##   non accoglie più alberi, ma resta in memoria che era un bosco;
## - gli effetti del taglio sono quelli naturali, come i vantaggi (legname, terreno libero).
##
## Chiarimento di Fede (24/11/2026): invasivo o no non è una scelta del giocatore né una
## dinamica in più. È una qualità nascosta dei materiali di cui sono fatti edifici e strade:
## una casa lunga (legno e argilla) tolta lascia ricrescere il bosco, nelle condizioni giuste;
## un'autostrada (asfalto) no. Il catalogo è in COSTRUZIONI e MATERIALI, qui sotto.
##   Gli effetti sulla simulazione (erosione, piene, frane, selvaggina) arriveranno con il gioco.
##
## Tempi della ricrescita (proposta di Claude, da tarare): ceppi e terra nuda che si coprono
## d'erba in pochi anni; arbusti dopo 2–3 anni; alberi giovani dopo circa 8; il bosco torna
## maturo dopo 60 anni. Un'area in ricrescita fa da sorgente di semi dopo 15 anni, quindi il
## bosco si richiude dai margini verso l'interno.

## Materiali: invasivo = sigilla il suolo per sempre (proposta di Claude per l'elenco).
const MATERIALI := {
	"legno": false, "argilla": false, "paglia": false, "pietra a secco": false, "terra battuta": false,
	"ghiaia": false, "mattoni": false, "calce": false,
	"cemento": true, "asfalto": true, "fondamenta": true, "fognature": true,
}
## Costruzioni e loro materiali. Una costruzione è invasiva se lo è almeno uno dei materiali.
## Per ora quelle del villaggio; le altre si aggiungono con le epoche.
const COSTRUZIONI := {
	"casa_lunga": ["legno", "argilla", "paglia"],
	"capanna": ["legno", "argilla", "paglia"],
	"granaio": ["legno", "argilla", "paglia"],
	"legnaia": ["legno", "paglia"],
	"capanno_pesca": ["legno", "paglia"],
	"posta_caccia": ["legno"],
	"luogo_sacro": ["legno", "pietra a secco"],
	"torre_avvistamento": ["legno", "paglia"],
	"officina": ["legno", "paglia", "pietra a secco", "argilla"],
	"pozzo": ["legno", "pietra a secco", "argilla"],
	"tumulo": ["terra battuta", "pietra a secco"],
	"granaio_comune": ["legno", "argilla", "paglia"],
	"stabbio": ["legno"],
	"focolare": ["pietra a secco"],
	"sentiero": ["terra battuta"],
	"palizzata": ["legno"],
	"strada_asfaltata": ["asfalto", "fondamenta"],
	"palazzo_in_cemento": ["cemento", "fondamenta", "fognature"],
}

const NATURALE := 0  ## come dice la mappa
const LIBERO := 1  ## alberi tolti, terreno libero
const COLTIVATO := 2  ## campi: terreno tenuto libero, non invasivo
const COSTRUITO := 3  ## edificato con materiali non invasivi (argilla, legno, paglia)
const SIGILLATO := 4  ## edificato con materiali invasivi: non accoglie più alberi
## Nomi mostrati al giocatore: la differenza tra costruito e sigillato è nascosta (si vede solo
## da ciò che succede dopo).
const NOMI_STATO := ["naturale", "libero", "coltivato", "costruito", "costruito"]
## Bit di memoria: la cella era un bosco (resta anche quando il bosco ricresce o è sigillato).
const MEMORIA_BOSCO := 0x80
const MASCHERA_STATO := 0x0f
## Bit: costruzione che non si dipinge sul terreno (la disegna un oggetto a parte, come i
## sentieri): conta per gli alberi e per la ricrescita, ma lo shader non mette terra battuta.
const NON_DIPINTA := 0x40

const ANNI_ERBA := 6
const ANNI_SEME := 15
const ANNI_MATURO := 60
## Ceduo (decisione di Fede del 25/11/2026): il bosco abbattuto dalle legnaie ricaccia dalle
## ceppaie, senza bisogno di semi vicini, e torna bosco in questi anni (60 dal 28/11/2026, prima 25:
## Fede, "la ricrescita è troppo rapida").
const ANNI_CEDUO := 60
## Distanza massima (in celle da 10 m) da cui arrivano i semi.
const RAGGIO_SEMI := 6

var alberi: Alberi
var n := 0
var passo := 10.0
## Per cella: stato (bit bassi) + MEMORIA_BOSCO.
var celle := PackedByteArray()
## Per cella: anni da quando il terreno è libero (fino a 255).
var anni := PackedByteArray()
## Immagine per lo shader del terreno: R bosco presente (1 = come la mappa), G terra nuda o
## battuta, B campo, A superficie sigillata.
var immagine: Image
## Memoria del suolo per la mappa tematica (voce 8 del todo, 25/11/2026): un byte per cella, 255
## dove c'era il bosco e la cella non è più com'era (campo, radura, costruzione, ricrescita).
var immagine_memoria: Image
var texture_memoria: ImageTexture
var texture: ImageTexture
## Tecnica di ogni campo (indice in SimVillaggio.TECNICHE: 0 zappa, 1 aratro in croce, 2
## centuriazione, 3 strisce medievali, 4 meccanica). Decisione di Fede del 24/11/2026: il campo
## cambia con l'epoca e i campi vecchi restano finché non si ammodernano. Lo shader del terreno
## la legge da una texture a parte (un byte per cella, senza filtro) e disegna il campo di quel tipo.
var tecniche := PackedByteArray()
var immagine_tecniche: Image
var texture_tecniche: ImageTexture
## Celle libere con memoria di bosco ancora in ricrescita.
var _in_ricrescita := {}
## Celle tagliate a ceduo (ricacciano dalle ceppaie) e celle in una zona di taglio attiva, dove
## non ricresce nulla finché la legnaia lavora (decisione di Fede del 25/11/2026).
var ceppaie := {}
var bloccate := {}
## Blocchi di alberi (Alberi.LATO_BLOCCO) toccati da modifiche, uno per byte: si leggono anche
## dai thread della vista, quindi niente dizionari (scriverci mentre un altro thread legge non
## è sicuro).
var _toccati := PackedByteArray()
var _nb := 0
var _cambiati: Array[Vector2i] = []
var _cambiati_insieme := {}  # gli stessi blocchi (indice y * _nb + x), per cercarli in fretta


func _init(a: Alberi) -> void:
	alberi = a
	n = a.dati.lato_acqua
	passo = a.dati.metri_per_px * a.dati.lato / float(n)
	celle.resize(n * n)
	anni.resize(n * n)
	immagine = Image.create(n, n, false, Image.FORMAT_RGBA8)
	immagine.fill(Color(1, 0, 0, 0))
	texture = ImageTexture.create_from_image(immagine)
	immagine_memoria = Image.create(n, n, false, Image.FORMAT_R8)
	texture_memoria = ImageTexture.create_from_image(immagine_memoria)
	tecniche.resize(n * n)
	immagine_tecniche = Image.create(n, n, false, Image.FORMAT_R8)
	texture_tecniche = ImageTexture.create_from_image(immagine_tecniche)
	_nb = int(ceil(a.dati.lato_metri() / Alberi.LATO_BLOCCO))
	_toccati.resize(_nb * _nb)


# ---------- coordinate ----------

## Cella della griglia fine che contiene il punto (il texel k ha il centro in 10 k - 15 m).
func cella(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(roundi((x + 1.5 * passo) / passo), 0, n - 1), clampi(roundi((z + 1.5 * passo) / passo), 0, n - 1))


func centro(c: Vector2i) -> Vector2:
	return Vector2(c.x * passo - 1.5 * passo, c.y * passo - 1.5 * passo)


func stato(x: float, z: float) -> int:
	var c := cella(x, z)
	return celle[c.y * n + c.x] & MASCHERA_STATO


func memoria_bosco(x: float, z: float) -> bool:
	var c := cella(x, z)
	return celle[c.y * n + c.x] & MEMORIA_BOSCO != 0


func anni_libero(x: float, z: float) -> int:
	var c := cella(x, z)
	return anni[c.y * n + c.x]


## Celle il cui centro sta nel cerchio.
func celle_nel_cerchio(cx: float, cz: float, raggio: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a := cella(cx - raggio, cz - raggio)
	var b := cella(cx + raggio, cz + raggio)
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			if centro(Vector2i(i, j)).distance_to(Vector2(cx, cz)) <= raggio:
				out.append(Vector2i(i, j))
	return out


# ---------- azioni ----------

## Vero se nella cella si può demolire (non è acqua né palude).
func demolibile(c: Vector2i) -> bool:
	var p := centro(c)
	return alberi.distanza_acqua(p.x, p.y) > 0.0 and alberi._campiona_fine(alberi.dati.palude_fine, p.x, p.y) < 128.0


## Abbatte gli alberi nelle celle (strumento Demolisci). Restituisce quanti alberi e arbusti sono
## stati tagliati (il legname), contando solo quelli che erano in piedi. Acqua e paludi non si
## toccano: sono elementi naturali che si gestiscono con altri strumenti, secondo l'epoca.
func abbatti(lista: Array[Vector2i]) -> int:
	lista = lista.filter(func(c: Vector2i) -> bool: return demolibile(c))
	var tagliati := _conta_alberi_in_piedi(lista)
	for c in lista:
		var i := c.y * n + c.x
		var s := celle[i] & MASCHERA_STATO
		if s == NATURALE or s == LIBERO:
			_imposta(c, LIBERO, true)
	_aggiorna_immagine(lista)
	return tagliati


## Taglio a ceduo delle legnaie: come abbatti, ma le celle ricacciano dalle ceppaie.
func abbatti_ceduo(lista: Array[Vector2i]) -> int:
	var t := abbatti(lista)
	for c in lista:
		if celle[c.y * n + c.x] & MASCHERA_STATO == LIBERO:
			ceppaie[c] = true
	return t


## Zona di taglio attiva: sulle celle bloccate non ricresce nulla (e chi stava ricrescendo torna
## a zero); sbloccate, la ricrescita riparte.
func blocca_ricrescita(lista: Array[Vector2i], bloccate_ora: bool) -> void:
	var cambiate: Array[Vector2i] = []
	for c in lista:
		if bloccate_ora:
			bloccate[c] = true
			var i := c.y * n + c.x
			if celle[i] & MASCHERA_STATO == LIBERO and anni[i] > 0:
				anni[i] = 0
				cambiate.append(c)
				_tocca_blocco(c)
		else:
			bloccate.erase(c)
	if not cambiate.is_empty():
		_aggiorna_immagine(cambiate)


## Vero se la costruzione (chiave di COSTRUZIONI) contiene almeno un materiale invasivo.
static func invasiva(costruzione: String) -> bool:
	for m in COSTRUZIONI.get(costruzione, []):
		if MATERIALI.get(m, false):
			return true
	return false


## Costruisce sulle celle: se la costruzione è invasiva (per i suoi materiali) il suolo resta
## sigillato per sempre, altrimenti tornerà libero quando la costruzione sarà tolta.
func costruisci(lista: Array[Vector2i], costruzione: String, dipinta := true) -> int:
	return edifica(lista, invasiva(costruzione), dipinta)


## Edifica: con materiali invasivi la cella è sigillata per sempre; altrimenti è costruita ma
## può tornare libera. In entrambi i casi gli alberi spariscono e la memoria del bosco resta.
## Da fuori si usa costruisci(), che ricava l'invasività dai materiali.
func edifica(lista: Array[Vector2i], invasivo: bool, dipinta := true) -> int:
	var tagliati := _conta_alberi_in_piedi(lista)
	for c in lista:
		var i := c.y * n + c.x
		if celle[i] & MASCHERA_STATO == SIGILLATO:
			continue
		var era_dipinta := celle[i] & MASCHERA_STATO == COSTRUITO and celle[i] & NON_DIPINTA == 0
		_imposta(c, SIGILLATO if invasivo else COSTRUITO, true)
		if not dipinta and not era_dipinta:
			celle[i] |= NON_DIPINTA
	_aggiorna_immagine(lista)
	return tagliati


## Campi: terreno tenuto libero dagli alberi finché è coltivato. `tecnica` dice come è lavorato;
## su un campo che c'è già la cambia soltanto (ammodernamento: niente si costruisce da zero).
func coltiva(lista: Array[Vector2i], tecnica := 0) -> int:
	var tagliati := _conta_alberi_in_piedi(lista)
	var cambiate := false
	for c in lista:
		var i := c.y * n + c.x
		var s := celle[i] & MASCHERA_STATO
		if s == NATURALE or s == LIBERO:
			_imposta(c, COLTIVATO, true)
		if (celle[i] & MASCHERA_STATO) == COLTIVATO and tecniche[i] != tecnica:
			tecniche[i] = tecnica
			immagine_tecniche.set_pixel(c.x, c.y, Color(tecnica / 255.0, 0, 0))
			cambiate = true
	if cambiate:
		texture_tecniche.update(immagine_tecniche)
	_aggiorna_immagine(lista)
	return tagliati


func tecnica(x: float, z: float) -> int:
	var c := cella(x, z)
	return tecniche[c.y * n + c.x]


## Toglie una costruzione o abbandona un campo: il terreno torna libero e, se era un bosco,
## può ricrescere. Le celle sigillate (materiali invasivi) restano sigillate.
func libera(lista: Array[Vector2i]) -> void:
	for c in lista:
		var s := celle[c.y * n + c.x] & MASCHERA_STATO
		if s == COSTRUITO or s == COLTIVATO:
			_imposta(c, LIBERO, false)
	_aggiorna_immagine(lista)


## Fa passare il tempo: le celle libere con memoria di bosco ricrescono se attorno ci sono
## alberi che portano semi. Le celle senza semi vicini aspettano.
func avanza_anni(quanti: int) -> void:
	var toccate: Array[Vector2i] = []
	var tornati := false
	for _a in quanti:
		# A turno (28/11/2026, prestazioni): ogni anno crescono di ANNI_VISTA_RICRESCITA anni le celle
		# di un quarto dei blocchi; in media il bosco ricresce alla stessa velocità di prima.
		_anno_vista += 1
		var fase := _anno_vista % ANNI_VISTA_RICRESCITA
		# Gli alberi ripiantati crescono: a turno si ridisegnano; cresciuti, escono dall'elenco.
		var rf: Dictionary = _ripiantati_fasi[fase]
		for k in rf.keys():
			var x := float(k.x) * 0.5
			var z := float(k.y) * 0.5
			if _anno_vista - int(alberi_tolti.get(k, _anno_vista)) >= ANNI_MATURO + 6:
				alberi_tolti.erase(k)
				rf.erase(k)
			_tocca_blocco(cella(x, z))
		var crescono: Array[Vector2i] = []
		for c in (_fasi[fase] as Dictionary).keys():
			if bloccate.has(c):
				continue
			if ceppaie.has(c) or _semi_vicini(c):
				crescono.append(c)
		for c in crescono:
			var i: int = c.y * n + c.x
			var eta := mini(int(anni[i]) + ANNI_VISTA_RICRESCITA, 255)
			anni[i] = eta
			if eta >= (ANNI_CEDUO if ceppaie.has(c) else ANNI_MATURO):
				# Il bosco è tornato: la cella torna naturale, con la memoria del taglio.
				celle[i] = NATURALE | MEMORIA_BOSCO
				anni[i] = 0
				_in_ricrescita.erase(c)
				(_fasi[fase] as Dictionary).erase(c)
				ceppaie.erase(c)
				tornati = true
			toccate.append(c)
	if toccate.is_empty():
		return
	var uniche := {}
	for c in toccate:
		uniche[c] = true
	var lista: Array[Vector2i] = []
	lista.assign(uniche.keys())
	for c in lista:
		_tocca_blocco(c)
	# La memoria del bosco cambia solo dove il bosco è tornato.
	_aggiorna_immagine(lista, tornati)


## La ricrescita va a turno (28/11/2026, prestazioni: con migliaia di celle in ricrescita ogni
## anno si rifacevano tutti i blocchi di alberi e l'immagine del suolo, oltre 40 ms l'anno): ogni
## blocco cresce e si ridisegna ogni ANNI_VISTA_RICRESCITA anni, un quarto dei blocchi l'anno.
const ANNI_VISTA_RICRESCITA := 4
var _anno_vista := 0
## Le celle in ricrescita divise per turno (lo stesso insieme di _in_ricrescita).
var _fasi: Array = [{}, {}, {}, {}]

## Alberi tagliati uno per uno dalle legnaie (30/11/2026, Fede: "un albero alla volta"): chiave
## `chiave_albero(x, z)` -> anno (contatore `_anno_vista`) in cui è stato ripiantato, o -1 se non si
## ripianta. Un albero ripiantato ricresce in ANNI_MATURO anni, poi esce dall'elenco.
var alberi_tolti := {}
var _ripiantati_fasi: Array = [{}, {}, {}, {}]


static func chiave_albero(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 2.0), roundi(z * 2.0))


## Toglie un albero dalla mappa; se `ripianta`, al suo posto cresce un albero nuovo.
func abbatti_albero(x: float, z: float, ripianta: bool) -> void:
	var k := chiave_albero(x, z)
	alberi_tolti[k] = _anno_vista if ripianta else -1
	if ripianta:
		(_ripiantati_fasi[_fase_blocco(cella(x, z))] as Dictionary)[k] = true
	_tocca_blocco(cella(x, z))


## Una radura vecchia ripiantata (risemina, 30/11/2026 notte): gli alberi tolti per sempre tornano
## come alberi giovani che crescono, e la cella ricresce dalle ceppaie.
func ripianta_cella(c: Vector2i) -> void:
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return
	bloccate.erase(c)
	ceppaie[c] = true
	var p := centro(c)
	var arr := alberi.alberi_nel_blocco(Vector2i(floori(p.x / Alberi.LATO_BLOCCO), floori(p.y / Alberi.LATO_BLOCCO))) if alberi else PackedFloat32Array()
	var k := Alberi.CAMPI
	for t in arr.size() / k:
		var x := arr[t * k]
		var z := arr[t * k + 1]
		if cella(x, z) != c:
			continue
		var ch := chiave_albero(x, z)
		if int(alberi_tolti.get(ch, 0)) < 0:
			alberi_tolti[ch] = _anno_vista
			(_ripiantati_fasi[_fase_blocco(c)] as Dictionary)[ch] = true
	_tocca_blocco(c)


## Una cella le cui piante sono state tagliate tutte senza risemina: diventa radura e resta tale.
func cella_spoglia(c: Vector2i) -> void:
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return
	var i := c.y * n + c.x
	var s := celle[i] & MASCHERA_STATO
	if s != NATURALE and s != LIBERO:
		return
	ceppaie.erase(c)
	bloccate[c] = true
	_imposta(c, LIBERO, true)
	_tocca_blocco(c)
	_aggiorna_immagine([c] as Array[Vector2i])


## Crescita di un albero ripiantato (0 appena tagliato, 1 cresciuto), o -1 se non è stato tolto.
func _crescita_ripiantato(x: float, z: float, modello: int, caso: float) -> float:
	var k := chiave_albero(x, z)
	if not alberi_tolti.has(k):
		return -1.0
	var t: int = alberi_tolti[k]
	if t < 0:
		return 0.0
	var eta := float(_anno_vista - t) - caso * 6.0
	var f := (eta - 8.0) / float(ANNI_MATURO - 15)
	if modello >= Alberi.VARIANTI[Alberi.CESPUGLIO][0]:
		f = (eta - 2.0) / 10.0
	return 0.0 if f < 0.12 else clampf(f, 0.12, 1.0)


func _fase_blocco(c: Vector2i) -> int:
	var p := centro(c)
	var b := Vector2i(floori(p.x / Alberi.LATO_BLOCCO), floori(p.y / Alberi.LATO_BLOCCO))
	return absi(b.x * 7 + b.y * 13) % ANNI_VISTA_RICRESCITA


## Blocchi di alberi cambiati dall'ultima chiamata (per la vista).
func prendi_cambiati() -> Array[Vector2i]:
	var out := _cambiati
	_cambiati = []
	_cambiati_insieme = {}
	return out


func blocco_toccato(b: Vector2i) -> bool:
	return b.x >= 0 and b.y >= 0 and b.x < _nb and b.y < _nb and _toccati[b.y * _nb + b.x] != 0


# ---------- alberi ----------

## Fattore di grandezza con cui disegnare un albero della mappa in (x, z): 1 come da mappa,
## 0 se non c'è (tagliato o non ancora cresciuto), in mezzo se sta ricrescendo.
## `caso` è un numero in [0, 1) proprio dell'albero, `modello` l'indice in Alberi.MODELLI.
func fattore_albero(x: float, z: float, modello: int, caso: float) -> float:
	if not alberi_tolti.is_empty():
		var r := _crescita_ripiantato(x, z, modello, caso)
		if r >= 0.0:
			return r
	var c := cella(x, z)
	var v := celle[c.y * n + c.x]
	var s := v & MASCHERA_STATO
	if s == NATURALE:
		return 1.0
	if s != LIBERO or v & MEMORIA_BOSCO == 0:
		return 0.0
	# Ricrescita: ogni pianta parte con un ritardo suo, così non spuntano tutte insieme.
	var eta := float(anni[c.y * n + c.x]) - caso * 6.0
	var f := 0.0
	if modello >= Alberi.VARIANTI[Alberi.CANNA][0]:
		f = (eta - 1.0) / 3.0
	elif modello >= Alberi.VARIANTI[Alberi.CESPUGLIO][0]:
		f = (eta - 2.0) / 10.0
	else:
		f = (eta - 8.0) / float(ANNI_MATURO - 15)
	if f < 0.12:
		return 0.0
	return clampf(f, 0.12, 1.0)


func _conta_alberi_in_piedi(lista: Array[Vector2i]) -> int:
	var dentro := {}
	var blocchi := {}
	for c in lista:
		dentro[c] = true
		var p := centro(c)
		blocchi[Vector2i(floori(p.x / Alberi.LATO_BLOCCO), floori(p.y / Alberi.LATO_BLOCCO))] = true
	var k := Alberi.CAMPI
	var conta := 0
	for b in blocchi:
		var arr := alberi.alberi_nel_blocco(b)
		for t in arr.size() / k:
			var x := arr[t * k]
			var z := arr[t * k + 1]
			if dentro.has(cella(x, z)) and fattore_albero(x, z, int(arr[t * k + 4]), (arr[t * k + 5] - 0.84) / 0.24) > 0.0:
				conta += 1
	return conta


func _imposta(c: Vector2i, nuovo: int, taglio: bool) -> void:
	var i := c.y * n + c.x
	var memoria := celle[i] & MEMORIA_BOSCO
	if taglio and celle[i] & MASCHERA_STATO == NATURALE:
		var p := centro(c)
		if alberi.valore_bosco(p.x, p.y) >= 0.5:
			memoria = MEMORIA_BOSCO
	# Un bosco in ricrescita tagliato di nuovo ha già la memoria: riparte da zero anni.
	celle[i] = nuovo | memoria
	anni[i] = 0
	# (NON_DIPINTA si azzera qui: lo rimette edifica() quando serve.)
	if nuovo == LIBERO and memoria != 0:
		_in_ricrescita[c] = true
		(_fasi[_fase_blocco(c)] as Dictionary)[c] = true
	else:
		_in_ricrescita.erase(c)
		(_fasi[_fase_blocco(c)] as Dictionary).erase(c)
	_tocca_blocco(c)


func _tocca_blocco(c: Vector2i) -> void:
	var p := centro(c)
	# Un albero può stare fino a mezza cella fuori dal centro: si toccano anche i blocchi vicini
	# (quasi sempre è uno solo: si guardano solo quelli diversi, 28/11/2026).
	var x0 := floori((p.x - passo) / Alberi.LATO_BLOCCO)
	var x1 := floori((p.x + passo) / Alberi.LATO_BLOCCO)
	var y0 := floori((p.y - passo) / Alberi.LATO_BLOCCO)
	var y1 := floori((p.y + passo) / Alberi.LATO_BLOCCO)
	for by in range(maxi(y0, 0), mini(y1, _nb - 1) + 1):
		for bx in range(maxi(x0, 0), mini(x1, _nb - 1) + 1):
			var k := by * _nb + bx
			if _toccati[k] != 0 and _cambiati_insieme.has(k):
				continue
			_toccati[k] = 1
			_cambiati_insieme[k] = true
			_cambiati.append(Vector2i(bx, by))


## Semi: entro RAGGIO_SEMI celle c'è un bosco naturale in piedi o un'area in ricrescita che
## ha già almeno ANNI_SEME anni. Si controllano 16 punti su due cerchi.
func _semi_vicini(c: Vector2i) -> bool:
	for r in [RAGGIO_SEMI * 0.5, RAGGIO_SEMI]:
		for k in 8:
			var a := k * TAU / 8.0 + (0.4 if r < RAGGIO_SEMI else 0.0)
			var q := Vector2i(clampi(c.x + roundi(cos(a) * r), 0, n - 1), clampi(c.y + roundi(sin(a) * r), 0, n - 1))
			var v := celle[q.y * n + q.x]
			var s := v & MASCHERA_STATO
			if s == NATURALE:
				var p := centro(q)
				if alberi.valore_bosco(p.x, p.y) >= 0.5:
					return true
			elif s == LIBERO and v & MEMORIA_BOSCO != 0 and anni[q.y * n + q.x] >= ANNI_SEME:
				return true
	return false


func _aggiorna_immagine(lista: Array[Vector2i], memoria := true) -> void:
	if lista.is_empty():
		return
	for c in lista:
		var i := c.y * n + c.x
		var v := celle[i]
		var s := v & MASCHERA_STATO
		var eta := float(anni[i])
		var bosco := 1.0
		var nuda := 0.0
		var campo := 0.0
		var sigillo := 0.0
		match s:
			LIBERO:
				bosco = clampf((eta - ANNI_SEME) / float(ANNI_MATURO - ANNI_SEME), 0.0, 1.0) if v & MEMORIA_BOSCO else 0.0
				nuda = 1.0 - clampf(eta / ANNI_ERBA, 0.0, 1.0)
			COLTIVATO:
				bosco = 0.0
				campo = 1.0
			COSTRUITO:
				bosco = 0.0
				nuda = 0.0 if v & NON_DIPINTA else 1.0
			SIGILLATO:
				bosco = 0.0
				sigillo = 1.0
		immagine.set_pixel(c.x, c.y, Color(bosco, nuda, campo, sigillo))
		immagine_memoria.set_pixel(c.x, c.y, Color(1.0 if s != NATURALE and v & MEMORIA_BOSCO else 0.0, 0, 0))
	texture.update(immagine)
	if memoria:
		texture_memoria.update(immagine_memoria)


# ---------- salvataggio (todo voce 9, 26/11/2026) ----------

## Lo stato da salvare: celle, anni, tecniche, ricrescita, ceppaie, zone bloccate, blocchi toccati e
## le immagini per lo shader (rifarle da capo pixel per pixel richiederebbe secondi).
func stato_salvato() -> Dictionary:
	return {"n": n, "celle": celle, "anni": anni, "tecniche": tecniche, "in_ricrescita": _in_ricrescita,
		"ceppaie": ceppaie, "bloccate": bloccate, "toccati": _toccati, "anno_vista": _anno_vista, "alberi_tolti": alberi_tolti,
		"immagine": immagine.get_data(), "memoria": immagine_memoria.get_data(), "immagine_tecniche": immagine_tecniche.get_data()}


## Rimette uno stato salvato. I blocchi di alberi toccati ora o nel salvataggio si segnano come
## cambiati, così la vista rifiltra gli alberi di entrambi.
func ripristina(d: Dictionary) -> void:
	if int(d.get("n", 0)) != n:
		return
	var prima := _toccati.duplicate()
	celle = d["celle"]
	anni = d["anni"]
	tecniche = d["tecniche"]
	_in_ricrescita = d["in_ricrescita"]
	_anno_vista = int(d.get("anno_vista", 0))
	_fasi = [{}, {}, {}, {}]
	for c in _in_ricrescita:
		(_fasi[_fase_blocco(c)] as Dictionary)[c] = true
	ceppaie = d["ceppaie"]
	bloccate = d["bloccate"]
	alberi_tolti = d.get("alberi_tolti", {})
	_ripiantati_fasi = [{}, {}, {}, {}]
	for k in alberi_tolti:
		if int(alberi_tolti[k]) >= 0:
			(_ripiantati_fasi[_fase_blocco(cella(float(k.x) * 0.5, float(k.y) * 0.5))] as Dictionary)[k] = true
	_toccati = d["toccati"]
	immagine.set_data(n, n, false, Image.FORMAT_RGBA8, d["immagine"])
	immagine_memoria.set_data(n, n, false, Image.FORMAT_R8, d["memoria"])
	immagine_tecniche.set_data(n, n, false, Image.FORMAT_R8, d["immagine_tecniche"])
	texture.update(immagine)
	texture_memoria.update(immagine_memoria)
	texture_tecniche.update(immagine_tecniche)
	_cambiati = []
	_cambiati_insieme = {}
	for k in _toccati.size():
		if _toccati[k] != 0 or prima[k] != 0:
			_cambiati.append(Vector2i(k % _nb, k / _nb))

