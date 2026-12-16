class_name VistaVillaggio
extends Node3D
## Disegna lo stato di SimVillaggio sulla mappa: case e granaio con i modelli del villaggio,
## campi e sentieri attraverso l'uso del suolo (campi = suolo coltivato, sentieri e attorno alle
## case = terra battuta), rovine dei villaggi abbandonati. La simulazione non sa nulla di tutto
## questo: la vista confronta lo stato con quello che ha già disegnato e aggiorna solo le
## differenze (sincronizza()).

const CARTELLA := "res://asset/villaggio/"
## Modelli delle case con il loro peso (abitato spontaneo: tipi misti).
const QUOTA_VARIANTI := 0.5
const CASE := [["casa_lunga_piccola", 35], ["casa_lunga_media", 30], ["capanna_tonda", 18], ["capanna_tonda_piccola", 12], ["casa_lunga_grande", 5]]
const RAGGIO_CORTILE := 9.0

var sim: SimVillaggio
var uso: UsoSuolo
var terreno: Terreno
var _case := {}  # lotto -> nodo
var _celle_campi := {}  # cella da 10 m -> tecnica del campo disegnato
var _celle_sentieri := {}  # celle sotto i nastri segnate come costruite (fuori dai campi)
var _celle_nastro := {}  # tutte le celle sotto i nastri
var _firma_sentieri := ""
var _firma_campi := 0
var _nastri: MeshInstance3D
var _nastri_strada: MeshInstance3D
var _passerelle: Node3D
var _focolare: Node3D
var _centro := Vector2i(-1, -1)
var _rovine := 0
var _scene := {}


func prepara(s: SimVillaggio, u: UsoSuolo, t: Terreno) -> void:
	sim = s
	uso = u
	terreno = t
	# Gli edifici e i loro cantieri si caricano subito: la prima volta che si sceglie uno strumento
	# il gioco non si ferma un attimo (registro del 26/11/2026: 130–150 ms).
	for k in CANTIERI:
		for nome in [k, CANTIERI[k]]:
			if not _scene.has(nome):
				_scene[nome] = load((CARTELLA_EPOCA2 if nome in MODELLI_EPOCA2 else CARTELLA) + nome + ".glb")
	_scene["passerella"] = load(CARTELLA + "passerella.glb")
	for voce in CASE:
		for nome in [voce[0], voce[0] + "_b"]:
			if not _scene.has(nome):
				_scene[nome] = load(CARTELLA + nome + ".glb")
	# Zona agricola: un byte per punto della mappa, letto dallo shader del terreno (si vede mentre
	# si destina la terra).
	_immagine_zona = Image.create(sim.n, sim.n, false, Image.FORMAT_L8)
	_texture_zona = ImageTexture.create_from_image(_immagine_zona)
	terreno.materiale.set_shader_parameter("zona_agricola", _texture_zona)
	# Popolazione visibile (voce 7 del todo, 26/11/2026).
	persone = VistaPersone.new()
	persone.name = "Persone"
	add_child(persone)
	persone.prepara(sim, terreno, self)
	# Fumo dei camini (27/11/2026): officine ed edifici comunitari finiti (`camini.json`).
	fumo = VistaFumo.new()
	add_child(fumo)
	# Recinto e zona dell'abitato (epoca 2, 27/11/2026).
	recinto = VistaRecinto.new()
	add_child(recinto)
	recinto.prepara(sim, terreno)


## Le figure delle persone (script/vista_persone.gd).
var persone: VistaPersone
## Il fumo dei camini (script/vista_fumo.gd): c'è finché l'edificio è finito, senza legami con la
## simulazione (decisione di Fede del 27/11/2026).
var fumo: VistaFumo
## Il recinto e la zona dell'abitato (script/vista_recinto.gd).
var recinto: VistaRecinto


func numero_case() -> int:
	return _case.size()


var _immagine_zona: Image
var _texture_zona: ImageTexture
var _firma_zona := 0


func _sincronizza_zona() -> void:
	var firma := sim.zona.hash()
	if firma == _firma_zona:
		return
	_firma_zona = firma
	_immagine_zona.fill(Color(0, 0, 0))
	for i in sim.zona:
		var p := sim.px_di(i)
		_immagine_zona.set_pixel(p.x, p.y, Color(1, 1, 1))
	_texture_zona.update(_immagine_zona)


## Bosco sacro: un byte per punto della mappa, letto dallo shader del terreno.
var _immagine_sacro: Image
var _texture_sacro: ImageTexture
var _firma_sacro := -1


## Bestiame visibile (decisioni di Fede del 25/11/2026): tanti animali quanti i capi della
## simulazione (fino a MASSIMO_ANIMALI), un misto che si vede: pecore e capre soprattutto, maiali
## vicino al bosco, qualche bue. Stanno in greggi, uno per stabbio (uno ogni 30 capi, sparsi nella
## zona di pascolo): il gregge pascola attorno a un punto che si sposta piano nel pascolo vicino allo
## stabbio, e ogni animale va da un ciuffo all'altro attorno a quel punto. Senza zona di pascolo
## stanno attorno alle case.
static var MASSIMO_ANIMALI := 400  # cambia con la qualità (Impostazioni)
const SPECIE_ANIMALI := ["pecora", "capra", "maiale", "bue"]
const CAPI_PER_STABBIO := 30
## Movimento (26/11/2026, Fede): gli animali partono e si fermano con calma, girano piano verso la
## meta, muovono le zampe alla velocità a cui avanzano; i tragitti lunghi (il gregge che cambia
## posto, dal maggese al pascolo) li fanno a passo lungo, avviandosi uno dopo l'altro.
const VELOCITA_ANIMALI := 0.5  # passo tranquillo, metri al secondo
const VELOCITA_LUNGA := 0.95  # passo lungo, per i tragitti oltre TRAGITTO_LUNGO
const TRAGITTO_LUNGO := 25.0
const ACCELERAZIONE_ANIMALI := 0.35  # metri al secondo per secondo
const GIRATA_ANIMALI := 75.0  # gradi al secondo
## Livelli di dettaglio, come gli alberi (VistaAlberi.DIM_COMPLETI).
const DIM_ANIMALI_COMPLETI := 220.0
var cam: CameraIsometrica  # se manca (verifiche senza camera), modelli completi
## "specie:manto" -> {completo, leggero} (MultiMeshInstance3D, con i dati personalizzati per lo shader).
var _mandria := {}
var _completi := true
## Animali: {specie, manto, pos, meta, verso (gradi), vel, fase, bruca, sosta, ritardo, lungo,
## alza (testa alta durante la sosta), testa (secondi al prossimo cambio), seme, gregge}.
var _animali: Array = []
var _stabbi := {}  # punto -> nodo
var _caso_animali := RandomNumberGenerator.new()
var _pixel_pascolo: Array[int] = []
## Greggi: {stabbio (Vector2), centro (Vector2), cambio (secondi al prossimo spostamento)}.
var _greggi: Array = []
const RAGGIO_GREGGE := 30.0
const GIRO_GREGGE := 160.0


func _mesh_di(nome: String) -> Mesh:
	var nodo := _istanza(nome)
	var mi := nodo.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := mi.mesh
	nodo.free()
	return mesh


## Un punto attorno al centro del gregge `g` (o a caso, se non ci sono greggi).
func _punto_nel_gregge(g: int) -> Vector2:
	if g < 0 or g >= _greggi.size():
		return _punto_animale()
	var c: Vector2 = _greggi[g]["centro"]
	return c + Vector2.from_angle(_caso_animali.randf() * TAU) * _caso_animali.randf_range(2.0, RAGGIO_GREGGE)


## Un nuovo centro di pascolo per il gregge: un pixel del pascolo entro GIRO_GREGGE m dal suo stabbio.
func _nuovo_centro(stabbio: Vector2) -> Vector2:
	var mezzo := sim.dati.metri_per_px * 0.5
	for _k in 20:
		var q := stabbio + Vector2.from_angle(_caso_animali.randf() * TAU) * _caso_animali.randf_range(0.0, GIRO_GREGGE)
		if sim.pascolo.has(sim.px(sim.px_da_mondo(q.x, q.y))):
			return q + Vector2(_caso_animali.randf_range(-mezzo, mezzo), _caso_animali.randf_range(-mezzo, mezzo)) * 0.3
	return stabbio + Vector2(8.0, 6.0)


## Un punto a caso dove stanno gli animali: un pixel del pascolo, o attorno alle case.
func _punto_animale() -> Vector2:
	var mezzo := sim.dati.metri_per_px * 0.5
	if not _pixel_pascolo.is_empty():
		var i := _pixel_pascolo[_caso_animali.randi() % _pixel_pascolo.size()]
		return sim.mondo_di_px(sim.px_di(i)) + Vector2(_caso_animali.randf_range(-mezzo, mezzo), _caso_animali.randf_range(-mezzo, mezzo))
	var a := _caso_animali.randf() * TAU
	return sim.mondo_di_px(sim.centro) + Vector2(cos(a), sin(a)) * _caso_animali.randf_range(30.0, 70.0)


## La specie di un animale nuovo: i maiali vicino al bosco, altrove pecore e capre, qualche bue.
func _specie_in(p: Vector2) -> String:
	var r := _caso_animali.randf()
	var q := sim.px_da_mondo(p.x, p.y)
	var bosco := false
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var k: Vector2i = q + d
		if k.x >= 0 and k.y >= 0 and k.x < sim.n and k.y < sim.n and sim.bosco_in_piedi(sim.px(k)):
			bosco = true
	if bosco and r < 0.6:
		return "maiale"
	if r < 0.07:
		return "bue"
	return "pecora" if r < 0.55 else "capra"


func _sincronizza_mandria() -> void:
	if _mandria.is_empty():
		_caso_animali.seed = 7
		for sp in SPECIE_ANIMALI:
			for m in range(1, Asset.MANTI_ANIMALI + 1):
				var coppia := {}
				for livello in ["completo", "leggero"]:
					var mmi := MultiMeshInstance3D.new()
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D
					mm.use_custom_data = true
					# Con i soli dati personalizzati il renderer Compatibilità disegnava gli
					# animali neri: si attivano anche i colori per istanza (bianchi, neutri).
					mm.use_colors = true
					mm.mesh = Asset.mesh_animale(sp, m, livello == "leggero")
					mmi.multimesh = mm
					add_child(mmi)
					coppia[livello] = mmi
				_mandria["%s:%d" % [sp, m]] = coppia
		_aggiorna_livello_animali(true)
	_pixel_pascolo.assign(sim.pascolo.keys())
	var voluti := mini(roundi(sim.capi), MASSIMO_ANIMALI) if sim.fondato else 0
	while _animali.size() > voluti:
		_animali.pop_back()
	_sincronizza_stabbi()
	# Un gregge per stabbio; chi cambia gregge (stabbi nuovi o tolti) ci va, e se è lontano ci arriva subito.
	var stabbi: Array = _stabbi.keys()
	if _greggi.size() != stabbi.size() or (not _greggi.is_empty() and not _stabbi.has(_greggi[0]["stabbio"])):
		_greggi = []
		for st in stabbi:
			_greggi.append({"stabbio": st, "centro": _nuovo_centro(st), "cambio": _caso_animali.randf_range(20.0, 60.0)})
	while _animali.size() < voluti:
		var g := _animali.size() % maxi(_greggi.size(), 1) if not _greggi.is_empty() else -1
		var p := _punto_nel_gregge(g)
		_animali.append(_nuovo_animale(_specie_in(p), p, g))
	for k in _animali.size():
		var a: Dictionary = _animali[k]
		var g := k % _greggi.size() if not _greggi.is_empty() else -1
		if int(a["gregge"]) != g:
			a["gregge"] = g
			var nuovo := _punto_nel_gregge(g)
			a["meta"] = nuovo
			a["sosta"] = 0.0
			a["lungo"] = nuovo.distance_to(a["pos"]) > TRAGITTO_LUNGO
			if nuovo.distance_to(a["pos"]) > 150.0:
				a["pos"] = nuovo
	var per_tipo := {}
	for chiave in _mandria:
		per_tipo[chiave] = 0
	for a in _animali:
		per_tipo[_chiave(a)] += 1
	for chiave in _mandria:
		for livello in ["completo", "leggero"]:
			(_mandria[chiave][livello] as MultiMeshInstance3D).multimesh.instance_count = per_tipo[chiave]
	_muovi_animali(0.0)


func _nuovo_animale(specie: String, p: Vector2, g: int) -> Dictionary:
	# Manti: il primo più comune, il terzo più raro.
	var r := _caso_animali.randf()
	var manto := 1 if r < 0.5 else (2 if r < 0.8 else 3)
	return {"specie": specie, "manto": manto, "pos": p, "meta": p, "verso": _caso_animali.randf() * 360.0,
		"vel": 0.0, "fase": _caso_animali.randf() * TAU, "bruca": 1.0, "sosta": _caso_animali.randf() * 10.0,
		"ritardo": 0.0, "lungo": false, "alza": false, "testa": _caso_animali.randf_range(2.0, 10.0),
		"seme": _caso_animali.randf(), "gregge": g}


func _chiave(a: Dictionary) -> String:
	return "%s:%d" % [a["specie"], a["manto"]]


## Modelli completi da vicino, leggeri da lontano (come gli alberi).
func _aggiorna_livello_animali(forza: bool = false) -> void:
	var completi := cam == null or cam.dimensione < DIM_ANIMALI_COMPLETI
	if completi == _completi and not forza:
		return
	_completi = completi
	for chiave in _mandria:
		(_mandria[chiave]["completo"] as MultiMeshInstance3D).visible = completi
		(_mandria[chiave]["leggero"] as MultiMeshInstance3D).visible = not completi


## Stabbi: uno ogni CAPI_PER_STABBIO capi, sui pixel del pascolo, ad almeno 120 m l'uno dall'altro.
func _sincronizza_stabbi() -> void:
	var voluti := mini(ceili(sim.capi / CAPI_PER_STABBIO), 12) if not _pixel_pascolo.is_empty() else 0
	for p in _stabbi.keys():
		if _stabbi.size() > voluti or not sim.pascolo.has(sim.px(sim.px_da_mondo(p.x, p.y))):
			(_stabbi[p] as Node3D).queue_free()
			uso.libera(uso.celle_nel_cerchio(p.x, p.y, 5.0))
			_stabbi.erase(p)
	var prove := 0
	while _stabbi.size() < voluti and prove < 60:
		prove += 1
		var i := _pixel_pascolo[_caso_animali.randi() % _pixel_pascolo.size()]
		var p := sim.mondo_di_px(sim.px_di(i))
		if sim.campi.has(i) or sim.bosco_in_piedi(i):
			continue
		var lontano := true
		for q in _stabbi:
			if (q as Vector2).distance_to(p) < 120.0:
				lontano = false
		if not lontano:
			continue
		var nodo := _istanza("stabbio")
		_posa(nodo, p, _caso_animali.randf() * 360.0)
		_stabbi[p] = nodo
		uso.costruisci(uso.celle_nel_cerchio(p.x, p.y, 5.0), "stabbio")


## Gli animali camminano verso la loro meta: accelerano e rallentano piano, girano verso la meta
## curvando, e arrivati sostano brucando (con la testa che ogni tanto si alza); poi scelgono un ciuffo
## vicino. Quando il gregge cambia posto si avviano uno dopo l'altro, a passo lungo se è lontano.
## Lo stato di ogni animale va allo shader (animali.gdshader) nei dati personalizzati della MultiMesh.
func _muovi_animali(dt: float) -> void:
	if _animali.is_empty():
		return
	for gr_i in _greggi.size():
		var gr: Dictionary = _greggi[gr_i]
		gr["cambio"] = float(gr["cambio"]) - dt
		if float(gr["cambio"]) <= 0.0:
			gr["centro"] = _nuovo_centro(gr["stabbio"])
			gr["cambio"] = _caso_animali.randf_range(40.0, 90.0)
			_sposta_gregge(gr_i)
	var indici := {}
	for chiave in _mandria:
		indici[chiave] = 0
	for a in _animali:
		var pos: Vector2 = a["pos"]
		if dt > 0.0:
			_passo_animale(a, dt)
			pos = a["pos"]
		var chiave := _chiave(a)
		var mmi: MultiMeshInstance3D = _mandria[chiave]["completo" if _completi else "leggero"]
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(a["verso"]))), Vector3(pos.x, terreno.quota_mondo(pos.x, pos.y), pos.y))
		var i: int = indici[chiave]
		mmi.multimesh.set_instance_transform(i, t)
		mmi.multimesh.set_instance_color(i, Color.WHITE)
		mmi.multimesh.set_instance_custom_data(i, Color(float(a["fase"]), float(a["vel"]) / VELOCITA_ANIMALI, float(a["bruca"]), float(a["seme"])))
		indici[chiave] = i + 1


## Il gregge `g` va verso il suo nuovo centro: chi è più vicino parte per primo, gli altri lo
## seguono a pochi secondi l'uno dall'altro.
func _sposta_gregge(g: int) -> void:
	var centro: Vector2 = _greggi[g]["centro"]
	var membri := _animali.filter(func(a: Dictionary) -> bool: return int(a["gregge"]) == g)
	membri.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).distance_to(centro) < (b["pos"] as Vector2).distance_to(centro))
	for k in membri.size():
		var a: Dictionary = membri[k]
		var meta := _punto_nel_gregge(g)
		a["meta"] = meta
		a["sosta"] = 0.0
		a["ritardo"] = k * 0.6 + _caso_animali.randf_range(0.0, 1.5)
		a["lungo"] = meta.distance_to(a["pos"]) > TRAGITTO_LUNGO


func _passo_animale(a: Dictionary, dt: float) -> void:
	var pos: Vector2 = a["pos"]
	var meta: Vector2 = a["meta"]
	var dist := pos.distance_to(meta)
	var obiettivo := 0.0
	var fermo := true
	if float(a["ritardo"]) > 0.0:
		a["ritardo"] = float(a["ritardo"]) - dt
	elif float(a["sosta"]) > 0.0:
		a["sosta"] = float(a["sosta"]) - dt
	elif dist < 0.4:
		a["sosta"] = _caso_animali.randf_range(4.0, 20.0)
		a["lungo"] = false
		a["meta"] = _ciuffo_vicino(a)
	else:
		fermo = false
		var massima := VELOCITA_LUNGA if bool(a["lungo"]) else VELOCITA_ANIMALI
		if a["specie"] == "bue":
			massima *= 0.9
		# Rallenta arrivando, così si ferma senza scatti.
		obiettivo = minf(massima, sqrt(2.0 * ACCELERAZIONE_ANIMALI * maxf(dist - 0.25, 0.0)))
		# Gira verso la meta poco alla volta; se deve girare molto, rallenta.
		var dir := (meta - pos) / dist
		var voluto := rad_to_deg(atan2(-dir.x, -dir.y))
		var diff := wrapf(voluto - float(a["verso"]), -180.0, 180.0)
		a["verso"] = float(a["verso"]) + clampf(diff, -GIRATA_ANIMALI * dt, GIRATA_ANIMALI * dt)
		obiettivo *= clampf(cos(deg_to_rad(diff)), 0.12, 1.0)
	var vel := move_toward(float(a["vel"]), obiettivo, ACCELERAZIONE_ANIMALI * dt)
	a["vel"] = vel
	if vel > 0.0:
		var r := deg_to_rad(float(a["verso"]))
		var avanti := Vector2(-sin(r), -cos(r))
		a["pos"] = pos + avanti * vel * dt
		# Le zampe seguono la strada fatta: a passo lungo il passo si allunga (lo shader ne allarga
		# l'ampiezza nella stessa misura), così gli zoccoli non scivolano sull'erba.
		var allunga := maxf(1.0, vel / VELOCITA_ANIMALI)
		a["fase"] = fmod(float(a["fase"]) + vel * dt / (Asset.passo_animale(a["specie"]) * allunga) * TAU, TAU)
	# Testa: alta camminando; in sosta nell'erba, alzandosi ogni tanto per guardarsi attorno.
	a["testa"] = float(a["testa"]) - dt
	if float(a["testa"]) <= 0.0:
		a["alza"] = not bool(a["alza"])
		a["testa"] = _caso_animali.randf_range(1.5, 4.0) if bool(a["alza"]) else _caso_animali.randf_range(4.0, 12.0)
	var bruca := 1.0 if fermo and vel < 0.05 and not bool(a["alza"]) else 0.0
	a["bruca"] = move_toward(float(a["bruca"]), bruca, dt * 0.9)


## Il prossimo ciuffo: qualche metro più in là; chi si è allontanato dal gregge ci torna.
func _ciuffo_vicino(a: Dictionary) -> Vector2:
	var g := int(a["gregge"])
	var pos: Vector2 = a["pos"]
	if g >= 0 and g < _greggi.size() and pos.distance_to(_greggi[g]["centro"]) > RAGGIO_GREGGE:
		return _punto_nel_gregge(g)
	if g < 0 and _pixel_pascolo.is_empty() and pos.distance_to(sim.mondo_di_px(sim.centro)) > 80.0:
		return _punto_animale()
	return pos + Vector2.from_angle(_caso_animali.randf() * TAU) * _caso_animali.randf_range(1.5, 7.0)


func _process(delta: float) -> void:
	_anima_piena(delta)
	if _animali.is_empty():
		return
	_aggiorna_livello_animali()
	_muovi_animali(minf(delta, 0.1))


## Quanti animali sono disegnati (per le verifiche).
func animali_disegnati() -> int:
	return _animali.size()


## Zona di pascolo: come il bosco sacro, un byte per punto della mappa.
var _immagine_pascolo: Image
var _texture_pascolo: ImageTexture
var _firma_pascolo := -1


func _sincronizza_pascolo() -> void:
	if _immagine_pascolo == null:
		_immagine_pascolo = Image.create(sim.n, sim.n, false, Image.FORMAT_L8)
		_texture_pascolo = ImageTexture.create_from_image(_immagine_pascolo)
		terreno.materiale.set_shader_parameter("pascolo_mappa", _texture_pascolo)
	var firma := sim.pascolo.hash()
	if firma == _firma_pascolo:
		return
	_firma_pascolo = firma
	_immagine_pascolo.fill(Color(0, 0, 0))
	for i in sim.pascolo:
		var p := sim.px_di(i)
		_immagine_pascolo.set_pixel(p.x, p.y, Color(1, 1, 1))
	_texture_pascolo.update(_immagine_pascolo)


## Piene visibili (todo voce 9, 26/11/2026; proposta di Claude): quando arriva una piena l'acqua
## torbida sale piano sulle terre basse (shader del terreno, `livello_piena`), resta un poco e si
## ritira. Tempi veri, non del gioco: si vede anche a velocità alta. Di stagione arriva a 0,55
## (le terre più basse), disastrosa a 1.
const SALITA_PIENA := 3.0
const SOSTA_PIENA := 5.0
const DISCESA_PIENA := 7.0
var _piena_vista := {}
var _t_piena := -1.0
var _picco_piena := 0.0


func _anima_piena(delta: float) -> void:
	if not sim.ultima_piena.is_empty() and sim.ultima_piena != _piena_vista:
		_piena_vista = sim.ultima_piena.duplicate()
		if sim.anno - int(_piena_vista["anno"]) <= 1:
			_t_piena = 0.0
			_picco_piena = 1.0 if _piena_vista["disastrosa"] else 0.35  # di stagione: solo le terre più basse (27/11 sera)
	if _t_piena < 0.0:
		return
	_t_piena += delta
	var f := 0.0
	if _t_piena < SALITA_PIENA:
		f = smoothstep(0.0, 1.0, _t_piena / SALITA_PIENA)
	elif _t_piena < SALITA_PIENA + SOSTA_PIENA:
		f = 1.0
	elif _t_piena < SALITA_PIENA + SOSTA_PIENA + DISCESA_PIENA:
		f = 1.0 - smoothstep(0.0, 1.0, (_t_piena - SALITA_PIENA - SOSTA_PIENA) / DISCESA_PIENA)
	else:
		_t_piena = -1.0
	terreno.materiale.set_shader_parameter("livello_piena", f * _picco_piena)


## Livello della piena che si vede ora (per le verifiche).
func livello_piena() -> float:
	return float(terreno.materiale.get_shader_parameter("livello_piena"))


## Livelli dei campi (revisione R.1, 16/12/2026; decisione di Fede: il campo non si stanca e rende
## secondo le condizioni): R = livello / 4 (0 senza campo), un punto da 40 m per campo. Lo shader del
## terreno disegna il campo magro polveroso e a chiazze d'erba, quello ottimo fitto e dorato; la mappa
## Resa dei campi (9) li colora. Sostituisce la texture dei campi stanchi.
var _immagine_livelli: Image
var _texture_livelli: ImageTexture
var _firma_livelli := -1


func _sincronizza_livelli_campi() -> void:
	if _immagine_livelli == null:
		_immagine_livelli = Image.create(sim.n, sim.n, false, Image.FORMAT_R8)
		_texture_livelli = ImageTexture.create_from_image(_immagine_livelli)
		terreno.materiale.set_shader_parameter("livelli_campi", _texture_livelli)
		terreno.materiale.set_shader_parameter("lato_livelli", sim.n * sim.dati.metri_per_px)
	sim._aggiorna_campi_serviti()
	var firma := hash([sim.anno, sim.campi.size(), sim._firma_serviti, sim.concime > 0.005, snappedf(sim.concime, 0.01), sim.selvaggina > 0.2, sim.limo.hash()])
	if firma == _firma_livelli:
		return
	_firma_livelli = firma
	_immagine_livelli.fill(Color(0, 0, 0))
	for i in sim.campi:
		var p := sim.px_di(i)
		_immagine_livelli.set_pixel(p.x, p.y, Color(sim.livello_campo(i) / 4.0, 0, 0))
	_texture_livelli.update(_immagine_livelli)


## Livelli delle case (revisione R.1, 16/12/2026) per la mappa Livello delle case (0): R = livello / 4
## sulla griglia dei lotti da 20 m.
var _immagine_case: Image
var _texture_case: ImageTexture
var _firma_livelli_case := -1


func _sincronizza_livelli_case() -> void:
	if _immagine_case == null:
		var nl := ceili(sim.n * sim.dati.metri_per_px / SimVillaggio.LOTTO)
		_immagine_case = Image.create(nl, nl, false, Image.FORMAT_R8)
		_texture_case = ImageTexture.create_from_image(_immagine_case)
		terreno.materiale.set_shader_parameter("livelli_case", _texture_case)
		terreno.materiale.set_shader_parameter("lato_lotti", nl * SimVillaggio.LOTTO)
	var firma := hash([sim.anno, sim.case.size(), sim.livello_case.size()])
	if firma == _firma_livelli_case:
		return
	_firma_livelli_case = firma
	_immagine_case.fill(Color(0, 0, 0))
	var nl := _immagine_case.get_width()
	for l in sim.case:
		if l.x >= 0 and l.y >= 0 and l.x < nl and l.y < nl:
			_immagine_case.set_pixel(l.x, l.y, Color(sim.livello_casa(l) / 4.0, 0, 0))
	_texture_case.update(_immagine_case)


## Il livello disegnato del campo nel punto `i` (per le verifiche), da 0 a 4.
func livello_disegnato(i: int) -> int:
	if _immagine_livelli == null:
		return 0
	var p := sim.px_di(i)
	return roundi(_immagine_livelli.get_pixel(p.x, p.y).r * 4.0)


func _sincronizza_bosco_sacro() -> void:
	if _immagine_sacro == null:
		_immagine_sacro = Image.create(sim.n, sim.n, false, Image.FORMAT_L8)
		_texture_sacro = ImageTexture.create_from_image(_immagine_sacro)
		terreno.materiale.set_shader_parameter("bosco_sacro_mappa", _texture_sacro)
	var firma := sim.bosco_sacro.hash()
	if firma == _firma_sacro:
		return
	_firma_sacro = firma
	_immagine_sacro.fill(Color(0, 0, 0))
	for i in sim.bosco_sacro:
		var p := sim.px_di(i)
		_immagine_sacro.set_pixel(p.x, p.y, Color(1, 1, 1))
	_texture_sacro.update(_immagine_sacro)


func sincronizza() -> void:
	_sincronizza_zona()
	_sincronizza_bosco_sacro()
	_sincronizza_pascolo()
	_sincronizza_livelli_campi()
	_sincronizza_livelli_case()
	_sincronizza_mandria()
	_sincronizza_centro()
	_sincronizza_campi_e_sentieri()
	_sincronizza_case()
	_sincronizza_edifici()
	_sincronizza_rovine()
	recinto.sincronizza()
	recinto.sincronizza_zona()
	persone.sincronizza()


func mostra_bozza_recinto(punti: Array) -> void:
	recinto.mostra_bozza(punti)


func sincronizza_zona_abitato() -> void:
	recinto.sincronizza_zona()


func mostra_zona_abitato(si: bool) -> void:
	recinto.mostra_zona(si)


## Quarto di giro fisso per un edificio di due lotti per due (stesso punto, stessa rotazione).
static func _quarto(p: Vector2) -> float:
	return float((int(p.x * 7.0 + p.y * 13.0) / 20) % 4) * 90.0


## Modelli dell'epoca 2 (strumenti/blender/protourbano.py), caricati dalla loro cartella.
const CARTELLA_EPOCA2 := "res://asset/protourbano/"
const MODELLI_EPOCA2 := ["officina_fabbro", "cantiere_officina_fabbro", "casa_impalcato_piccola", "casa_impalcato_piccola_b",
	"casa_impalcato_media", "casa_impalcato_media_b", "recinto_porta", "pozzo", "cantiere_pozzo", "granaio_comune",
	"cantiere_granaio_comune", "santuario", "cantiere_santuario", "ponte", "cantiere_ponte", "approdo", "cantiere_approdo",
	"scambio", "cantiere_scambio", "tumulo", "recinto_bestiame", "cantiere_recinto_bestiame", "casa_del_capo"]


func _istanza(nome: String) -> Node3D:
	if not _scene.has(nome):
		_scene[nome] = load((CARTELLA_EPOCA2 if nome in MODELLI_EPOCA2 else CARTELLA) + nome + ".glb")
	var nodo: Node3D = (_scene[nome] as PackedScene).instantiate()
	Asset.prepara(nodo)
	return nodo


func _posa(nodo: Node3D, punto: Vector2, gradi: float) -> void:
	nodo.position = Vector3(punto.x, terreno.quota_mondo(punto.x, punto.y), punto.y)
	nodo.rotation_degrees.y = gradi
	add_child(nodo)


## Numero tra 0 e 1 legato a un lotto (stesso lotto, stessa casa e stessa rotazione).
static func _caso(l: Vector2i, sale: int) -> float:
	var h := (l.x * 73856093) ^ (l.y * 19349663) ^ (sale * 83492791)
	h &= 0x7fffffff
	h = ((h >> 13) ^ h) * 1274126177 & 0x7fffffff
	return float(h & 0xffff) / 65536.0


func _sincronizza_centro() -> void:
	if sim.centro == _centro:
		return
	if _focolare:
		_focolare.queue_free()
		_focolare = null
		uso.libera(uso.celle_nel_cerchio(sim.mondo_di_px(_centro).x, sim.mondo_di_px(_centro).y, 14.0))
	_centro = sim.centro
	if sim.fondato:
		var c := sim.mondo_di_px(sim.centro)
		_focolare = _istanza("focolare")
		_posa(_focolare, c, 0.0)
		uso.costruisci(uso.celle_nel_cerchio(c.x, c.y, 14.0), "focolare")


func _celle_px(i: int) -> Array[Vector2i]:
	var p := sim.px_di(i)
	var c := sim.mondo_di_px(p)
	var m := sim.dati.metri_per_px * 0.5
	var a := uso.cella(c.x - m + 1.0, c.y - m + 1.0)
	var b := uso.cella(c.x + m - 1.0, c.y + m - 1.0)
	var out: Array[Vector2i] = []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			out.append(Vector2i(x, y))
	return out


## Campi e sentieri insieme, cella per cella (10 m). Un sentiero che passa tra i campi non deve
## lasciare un corridoio d'erba a scalini largo un punto della mappa (40 m): Fede l'ha segnalato
## il 24/11/2026. Per questo le celle di un punto di sentiero confinante con dei campi si
## coltivano dalla parte dei campi rispetto alla linea vera del sentiero, e sotto il nastro dentro
## i campi non si segna niente come costruito (il campo tiene già lontani gli alberi; il nastro è
## disegnato sopra).
func _sincronizza_campi_e_sentieri() -> void:
	var nastri_cambiati := _aggiorna_nastri()
	var firma := hash([sim.campi.hash(), sim._tecnica_campi.hash(), sim.sentieri.hash()])
	if firma == _firma_campi and not nastri_cambiati:
		return
	_firma_campi = firma
	var campi_ora := _calcola_celle_campi()
	# Sotto i nastri: costruito solo fuori dai campi.
	var nastro_ora := {}
	for c in _celle_nastro:
		if not campi_ora.has(c):
			nastro_ora[c] = true
	var nuove: Array[Vector2i] = []
	for c in nastro_ora:
		if not _celle_sentieri.has(c):
			nuove.append(c)
	var tolte: Array[Vector2i] = []
	for c in _celle_sentieri:
		if not nastro_ora.has(c):
			tolte.append(c)
	if not tolte.is_empty():
		uso.libera(tolte)
	if not nuove.is_empty():
		uso.costruisci(nuove, "sentiero", false)
	_celle_sentieri = nastro_ora
	# Campi: nuovi o con una tecnica diversa (ammodernati), raggruppati per tecnica.
	var per_tecnica := {}
	for c in campi_ora:
		if not _celle_campi.has(c) or _celle_campi[c] != campi_ora[c]:
			if not per_tecnica.has(campi_ora[c]):
				per_tecnica[campi_ora[c]] = [] as Array[Vector2i]
			(per_tecnica[campi_ora[c]] as Array[Vector2i]).append(c)
	for t in per_tecnica:
		uso.coltiva(per_tecnica[t], t)
	# Campi tolti: tornano liberi, tranne le celle ora sotto un nastro o non coltivate (cortili).
	var via: Array[Vector2i] = []
	for c in _celle_campi:
		if not campi_ora.has(c) and not nastro_ora.has(c) and (uso.celle[c.y * uso.n + c.x] & UsoSuolo.MASCHERA_STATO) == UsoSuolo.COLTIVATO:
			via.append(c)
	if not via.is_empty():
		uso.libera(via)
	_celle_campi = campi_ora


func _calcola_celle_campi() -> Dictionary:
	var out := {}
	var campi := {}
	for i in sim.campi:
		campi[i] = true
		var t := sim.tecnica_campo(i)
		for c in _celle_px(i):
			out[c] = t
	for s in sim.sentieri:
		if campi.has(s):
			continue
		var p := sim.px_di(s)
		var vicini: Array[Vector2i] = []
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				var q := p + Vector2i(ox, oy)
				if q.x >= 0 and q.y >= 0 and q.x < sim.n and q.y < sim.n and campi.has(sim.px(q)):
					vicini.append(q)
		if vicini.is_empty():
			continue
		var tratto := _tratto_vicino(sim.mondo_di_px(p))
		var t := sim.tecnica_campo(sim.px(vicini[0]))
		for c in _celle_px(s):
			var lato := _lato(tratto, uso.centro(c))
			for f in vicini:
				var lf := _lato(tratto, sim.mondo_di_px(f))
				if lato == 0 or lf == 0 or lf == lato:
					out[c] = t
					break
	return out


## Il tratto di sentiero (linea vera, in metri) più vicino a un punto.
func _tratto_vicino(w: Vector2) -> Array:
	var migliore := [w, w + Vector2(1, 0)]
	var d_min := INF
	for t in sim.tratti_sentiero:
		var a := sim.mondo_di_px(t[0])
		var b := sim.mondo_di_px(t[1])
		var d := w.distance_to(Geometry2D.get_closest_point_to_segment(w, a, b))
		if d < d_min:
			d_min = d
			migliore = [a, b]
	return migliore


## Da che parte della linea del tratto sta un punto: 1, -1, oppure 0 se ci sta quasi sopra.
func _lato(tratto: Array, w: Vector2) -> int:
	var a: Vector2 = tratto[0]
	var b: Vector2 = tratto[1]
	var d := (b - a).normalized()
	var x := d.cross(w - a)
	return 0 if absf(x) < 3.0 else (1 if x > 0.0 else -1)


## Sentieri (rifatti il 24/11/2026: prima erano celle di terra battuta da 10 m, una fascia scura
## e frastagliata che Fede ha bocciato). Ora ogni tratto è un nastro di terra largo 3 m posato
## sul terreno lungo la sua linea vera; dove attraversa un torrente il nastro si interrompe (guado).
## Sotto il nastro le celle contano come costruite (niente alberi), ma non si dipingono.
const LARGHEZZA_SENTIERO := 3.5
const PASSO_SENTIERO := 4.0

## Ricalcola i nastri quando cambiano i sentieri; restituisce vero se sono cambiati.
func _aggiorna_nastri() -> bool:
	var firma := "%d|%d|%d|%d" % [sim.sentieri.hash(), sim.tratti_sentiero.size(), sim.centro.x, sim.strade.size()]
	if firma == _firma_sentieri:
		return false
	_firma_sentieri = firma
	var presenti := {}
	for i in sim.sentieri:
		presenti[i] = true
	var celle_ora := {}
	var pezzi: Array = []  # liste di punti (Vector2) consecutivi da disegnare
	var pezzi_strada: Array = []
	var passerelle: Array = []  # [inizio, fine] (metri) dei tratti di strada su tronchi
	for t in sim.tratti_sentiero:
		var strada := sim.strade.has(SimVillaggio.chiave_tratto(t))
		var lista := pezzi_strada if strada else pezzi
		var umido_da := Vector2(INF, INF)
		var sull_acqua := false
		var ultimo_buono := Vector2(INF, INF)
		var a := sim.mondo_di_px(t[0])
		var b := sim.mondo_di_px(t[1])
		var passi := maxi(1, ceili(a.distance_to(b) / PASSO_SENTIERO))
		var pezzo: Array[Vector2] = []
		# Un sentiero battuto a piedi non è mai dritto: lo si fa serpeggiare di qualche metro con
		# un'onda fissa per ogni tratto (stesso disegno a ogni avvio), nulla agli estremi.
		var normale := (b - a).normalized().orthogonal()
		var fase := float(hash(t) % 1000) * 0.0063
		for k in passi + 1:
			var f := float(k) / passi
			var s_m := f * a.distance_to(b)
			var onda := sin(PI * f) * (4.0 * sin(s_m / 41.0 + fase) + 1.5 * sin(s_m / 13.0 + fase * 2.7))
			var q := a.lerp(b, f) + normale * onda
			var pxq := sim.px_da_mondo(q.x, q.y)
			# Il pixel del punto o uno vicino è sentiero: la linea dritta e i pixel a scalini non
			# coincidono sempre, e senza questa tolleranza il nastro veniva tratteggiato.
			var su_sentiero := SimVillaggio.cheb(pxq, sim.centro) <= 1
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if presenti.has(sim.px(pxq + Vector2i(ox, oy))):
						su_sentiero = true
			var acqua := uso.alberi.distanza_acqua(q.x, q.y) <= 1.0
			# Una strada attraversa torrenti e terreni fradici su una passerella di tronchi.
			var umido := strada and su_sentiero and (acqua or sim.dati.valore_fine(sim.dati.palude_fine, q.x, q.y) > SOGLIA_FRADICIO * 255.0)
			if strada and su_sentiero:
				if umido and umido_da.x == INF:
					umido_da = ultimo_buono if ultimo_buono.x != INF else q
					sull_acqua = false
				if umido and acqua:
					sull_acqua = true
				elif not umido and umido_da.x != INF:
					# Sui torrenti larghi niente passerella (Fede, 26/11/2026: servirà il ponte
					# nell'epoca dopo): la strada si ferma al guado, come il sentiero.
					if not sull_acqua or umido_da.distance_to(q) <= LARGHEZZA_MAX_PASSERELLA:
						passerelle.append([umido_da, q, sull_acqua])
					umido_da = Vector2(INF, INF)
			var buono := su_sentiero and not acqua and not umido
			if buono:
				pezzo.append(q)
				ultimo_buono = q
				celle_ora[uso.cella(q.x, q.y)] = true
			else:
				if not su_sentiero:
					umido_da = Vector2(INF, INF)
					ultimo_buono = Vector2(INF, INF)
				if pezzo.size() > 1:
					lista.append(pezzo)
				pezzo = []
		if pezzo.size() > 1:
			lista.append(pezzo)
	_celle_nastro = celle_ora
	_disegna_nastri(pezzi)
	_disegna_strade(pezzi_strada)
	_disegna_passerelle(passerelle)
	return true


## Strade (voce 5, 26/11/2026): lo stesso sentiero allargato a 5 m e consumato in terra compatta.
const LARGHEZZA_STRADA := 5.0
const SOGLIA_FRADICIO := 0.6
const LARGHEZZA_MAX_PASSERELLA := 14.0  # metri d'acqua: oltre, guado senza passerella  # palude_fine sopra cui la strada passa su tronchi
const LUNGO_PASSERELLA := 6.0

func _disegna_strade(pezzi: Array) -> void:
	if _nastri_strada:
		_nastri_strada.queue_free()
		_nastri_strada = null
	if pezzi.is_empty():
		return
	_nastri_strada = MeshInstance3D.new()
	_nastri_strada.name = "Strade"
	_nastri_strada.mesh = _mesh_nastro(pezzi, LARGHEZZA_STRADA, 0.4)
	_nastri_strada.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/sentiero.gdshader")
	m.set_shader_parameter("macchie", load("res://asset/texture/macchie.png"))
	m.set_shader_parameter("evidenzia", 1.0 if _evidenzia else 0.0)
	m.set_shader_parameter("strada", 1.0)
	_nastri_strada.material_override = m
	add_child(_nastri_strada)


## Passerelle di tronchi dove una strada passa sull'acqua o sul fradicio: pezzi da 6 m in fila.
func _disegna_passerelle(tratti: Array) -> void:
	if _passerelle:
		_passerelle.queue_free()
		_passerelle = null
	if tratti.is_empty():
		return
	_passerelle = Node3D.new()
	_passerelle.name = "Passerelle"
	add_child(_passerelle)
	if _scene.get("passerella") == null:
		return
	for tr in tratti:
		var a: Vector2 = tr[0]
		var b: Vector2 = tr[1]
		var lungo := maxf(a.distance_to(b), LUNGO_PASSERELLA * 0.8)
		var dir := (b - a).normalized() if a.distance_to(b) > 0.1 else Vector2(0, 1)
		var c := (a + b) * 0.5
		a = c - dir * lungo * 0.5
		b = c + dir * lungo * 0.5
		var pezzi := maxi(1, roundi(lungo / LUNGO_PASSERELLA))
		var scala := lungo / (pezzi * LUNGO_PASSERELLA)
		# Sopra l'acqua la passerella resta all'altezza delle due rive; sul fradicio segue il terreno.
		var sull_acqua: bool = tr[2]
		var quota := maxf(terreno.quota_mondo(a.x, a.y), terreno.quota_mondo(b.x, b.y)) if sull_acqua else -INF
		for k in pezzi:
			var p := a.lerp(b, (k + 0.5) / pezzi)
			var nodo: Node3D = _scene["passerella"].instantiate()
			Asset.prepara(nodo)
			var z := Vector3(dir.x, 0, dir.y)
			nodo.transform = Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z).scaled_local(Vector3(1, 1, scala)), Vector3(p.x, maxf(quota - 0.1, terreno.quota_mondo(p.x, p.y) - 0.05), p.y))
			_passerelle.add_child(nodo)


## Quante passerelle di tronchi ci sono (per le verifiche).
func numero_passerelle() -> int:
	return _passerelle.get_child_count() if _passerelle else 0


func _disegna_nastri(pezzi: Array) -> void:
	if _nastri:
		_nastri.queue_free()
		_nastri = null
	if pezzi.is_empty():
		return
	_nastri = MeshInstance3D.new()
	_nastri.mesh = _mesh_nastro(pezzi, LARGHEZZA_SENTIERO, 0.35)
	_nastri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/sentiero.gdshader")
	m.set_shader_parameter("macchie", load("res://asset/texture/macchie.png"))
	m.set_shader_parameter("evidenzia", 1.0 if _evidenzia else 0.0)
	_nastri.material_override = m
	add_child(_nastri)


## Nastro che segue il terreno lungo liste di punti (metri), largo `larghezza`, alzato di `alzo`.
func _mesh_nastro(pezzi: Array, larghezza: float, alzo: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pezzo in pezzi:
		var lungo := 0.0
		for k in pezzo.size() - 1:
			var a: Vector2 = pezzo[k]
			var b: Vector2 = pezzo[k + 1]
			var d := (b - a).normalized()
			var lato := Vector2(-d.y, d.x) * larghezza * 0.5
			var l2 := lungo + a.distance_to(b)
			var punti := [a - lato, a + lato, b + lato, b - lato]
			var uv := [Vector2(0, lungo / 3.0), Vector2(1, lungo / 3.0), Vector2(1, l2 / 3.0), Vector2(0, l2 / 3.0)]
			var v3 := []
			for p in punti:
				v3.append(Vector3(p.x, terreno.quota_mondo(p.x, p.y) + alzo, p.y))
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[idx])
				st.add_vertex(v3[idx])
			lungo = l2
	return st.commit()


# ---------- anteprima dei sentieri (come in Cities: Skylines) ----------
var _anteprima: MeshInstance3D
var _etichetta: Label3D
var _segno_inizio: MeshInstance3D
var _evidenzia := false

## Nastro trasparente da `a` a `b` (metri) che segue il terreno: bianco se si può tracciare,
## rosso se no; accanto alla fine la lunghezza o il motivo. Con a == b solo il punto d'inizio.
func mostra_anteprima(a: Vector2, b: Vector2, valido: bool, testo: String) -> void:
	if _anteprima == null:
		_anteprima = MeshInstance3D.new()
		_anteprima.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		m.render_priority = 2
		_anteprima.material_override = m
		add_child(_anteprima)
		_segno_inizio = MeshInstance3D.new()
		_segno_inizio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_segno_inizio.material_override = m
		add_child(_segno_inizio)
		_etichetta = Label3D.new()
		_etichetta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_etichetta.fixed_size = true
		_etichetta.pixel_size = 0.0012
		_etichetta.font_size = 28
		_etichetta.outline_size = 10
		_etichetta.no_depth_test = true
		_etichetta.render_priority = 3
		_etichetta.font = load(Hud.INTER % "Medium")
		add_child(_etichetta)
	var colore := Hud.BIANCO if valido else Hud.PERICOLO
	(_anteprima.material_override as StandardMaterial3D).albedo_color = Color(colore, 0.6)
	_etichetta.modulate = Color.WHITE if valido else Hud.PERICOLO
	_etichetta.outline_modulate = Color(Hud.NERO, 0.85)
	# Punto d'inizio: un quadratino agganciato al punto della mappa.
	_segno_inizio.mesh = _mesh_nastro([[a - Vector2(3, 0), a + Vector2(3, 0)]], 6.0, 0.7)
	_segno_inizio.visible = true
	if a.distance_to(b) > 1.0:
		var punti: Array[Vector2] = []
		var passi := maxi(1, ceili(a.distance_to(b) / PASSO_SENTIERO))
		for k in passi + 1:
			punti.append(a.lerp(b, float(k) / passi))
		_anteprima.mesh = _mesh_nastro([punti], LARGHEZZA_SENTIERO + 1.5, 0.6)
		_anteprima.visible = true
	else:
		_anteprima.visible = false
	_etichetta.text = testo
	_etichetta.position = Vector3(b.x, terreno.quota_mondo(b.x, b.y) + 8.0, b.y)
	_etichetta.visible = testo != ""


func nascondi_anteprima() -> void:
	for nodo in [_anteprima, _etichetta, _segno_inizio]:
		if nodo:
			nodo.visible = false


## Mentre lo strumento Sentiero è attivo la rete si schiarisce, per vedere a cosa agganciarsi.
func evidenzia_sentieri(si: bool) -> void:
	if si == _evidenzia:
		return
	_evidenzia = si
	if _nastri:
		(_nastri.material_override as ShaderMaterial).set_shader_parameter("evidenzia", 1.0 if si else 0.0)
	if _nastri_strada:
		(_nastri_strada.material_override as ShaderMaterial).set_shader_parameter("evidenzia", 1.0 if si else 0.0)


## Il modello di una casa (lo stesso calcolo di _sincronizza_case), per la scheda della famiglia.
static func modello_casa(l: Vector2i) -> String:
	var r := _caso(l, 1) * 100.0
	for voce in CASE:
		r -= voce[1]
		if r < 0.0:
			return voce[0]
	return CASE[0][0]


var _case_impalcato := {}  # lotto -> true se disegnata su impalcato
var _case_eminenti := {}  # lotto -> true se disegnata come casa di una famiglia eminente
var _case_livello := {}  # lotto -> livello con cui è disegnata


## Il modello della casa per il suo livello (revisione R.1, 16/12/2026): nel villaggio dalla capanna
## piccola alla casa lunga grande, nell'abitato dalla casa su impalcato piccola alla grande.
static func modello_livello(l: Vector2i, livello: int, impalcato: bool) -> String:
	if impalcato:
		return ["casa_impalcato_piccola", "casa_impalcato_piccola", "casa_impalcato_media", "casa_impalcato_grande", "casa_impalcato_grande"][clampi(livello, 0, 4)]
	match livello:
		2:
			return "capanna_tonda" if _caso(l, 1) < 0.4 else "casa_lunga_piccola"
		3:
			return "casa_lunga_media"
		4:
			return "casa_lunga_grande"
	return "capanna_tonda_piccola"
var _casa_capo := Vector2i(-99999, -99999)  # il lotto disegnato come casa del capo (voce J.9)


## Rotazione (radianti) che porta la testata di una casa su impalcato (+x del modello) verso il punto
## di sentiero o strada più vicino entro 60 m; altrimenti verso il centro del villaggio.
func _verso_la_via(l: Vector2i) -> float:
	var w := sim.centro_lotto(l)
	var meta := sim.mondo_di_px(sim.centro)
	var meglio := 60.0
	for i in sim.sentieri:
		var q := sim.mondo_di_px(sim.px_di(i))
		var d := q.distance_to(w)
		if d < meglio:
			meglio = d
			meta = q
	var v := meta - w
	if v.length() < 0.5:
		return 0.0
	# Ruotare di θ attorno a y porta +x in (cos θ, −sin θ): si vuole (v.x, v.y).
	return snappedf(atan2(-v.y, v.x), PI / 2.0)


func _sincronizza_case() -> void:
	var ora := {}
	for l in sim.case:
		ora[l] = true
	# La casa del capo (voce J.9): quando cambia, si rifanno la vecchia e la nuova.
	var capo := sim.lotto_casa_del_capo()
	if capo != _casa_capo:
		for l_c in [_casa_capo, capo]:
			if _case.has(l_c):
				(_case[l_c] as Node3D).queue_free()
				_case.erase(l_c)
				fumo.togli("capo")
		_casa_capo = capo
	for l in sim.case:
		# Epoca 2 (27/11/2026): le case nate o rifatte dopo l'evento del metallo sono su impalcato,
		# con la testata e la porta (+x del modello) verso la via più vicina, o verso il centro.
		var impalcato := sim.casa_su_impalcato(l)
		var eminente := sim.eminente(l)
		var livello := sim.livello_casa(l)
		if _case.has(l):
			if impalcato == _case_impalcato.has(l) and eminente == _case_eminenti.has(l) and livello == int(_case_livello.get(l, 1)):
				continue
			(_case[l] as Node3D).queue_free()
			_case.erase(l)
		# Il modello segue il livello della casa (revisione R.1, 16/12/2026; D Fede).
		var nome := modello_livello(l, livello, impalcato)
		var gradi := roundf(_caso(l, 2) * 24.0) * 15.0
		_case_livello[l] = livello
		if impalcato:
			# Reticolo fisso ma non omogeneo (Fede, 01/12/2026: "ruotano di un quarto", attivo da
			# subito): le case restano in squadra con la via, ma ognuna è girata a caso di un quarto
			# di giro (stesso lotto, stessa rotazione).
			gradi = rad_to_deg(_verso_la_via(l)) + float(int(_caso(l, 4) * 4.0) % 4) * 90.0
			_case_impalcato[l] = true
		else:
			_case_impalcato.erase(l)
		# Varianti (todo voce 9, 26/11/2026; proposta di Claude): metà delle case ha attorno ciò
		# che la famiglia tiene fuori (cataste, orto, tettoia, recintino, telaio per le pelli).
		# Dal livello 3 le case hanno sempre gli annessi; al livello 1 mai.
		var variante := livello >= 3 or (livello == 2 and _caso(l, 3) < QUOTA_VARIANTI)
		# Le famiglie eminenti (epoca 2, 27/11/2026) hanno la casa più grande, con gli annessi: sono
		# le case al livello 4 (revisione R.1).
		if eminente:
			nome = "casa_impalcato_grande" if impalcato else "casa_lunga_grande"
			variante = true
			_case_eminenti[l] = true
		else:
			_case_eminenti.erase(l)
		if l == _casa_capo:
			nome = "casa_del_capo"
			variante = false
		var nodo := _istanza(nome + ("_b" if variante else ""))
		var w := sim.centro_lotto(l)
		_posa(nodo, w, gradi)
		_case[l] = nodo
		if l == _casa_capo:
			fumo.aggiungi_edificio("capo", "casa_del_capo", nodo)
		uso.costruisci(uso.celle_nel_cerchio(w.x, w.y, RAGGIO_CORTILE), "casa_lunga" if nome.begins_with("casa") else "capanna")
	for l in _case.keys():
		if not ora.has(l):
			(_case[l] as Node3D).queue_free()
			_case.erase(l)
			_case_impalcato.erase(l)
			_case_eminenti.erase(l)
			_case_livello.erase(l)
			if l == _casa_capo:
				fumo.togli("capo")
			var w := sim.centro_lotto(l)
			uso.libera(uso.celle_nel_cerchio(w.x, w.y, RAGGIO_CORTILE))


## Edifici costruiti dal giocatore: granaio, legnaie (tettoia con le cataste, il ceppo e l'ascia),
## capanni da pesca (sulla riva, rastrelliera e piroga verso l'acqua) e poste di caccia (schiena al
## bosco); decisioni di Fede del 25/11/2026. Il lato +y del modello in Blender (-z in Godot) guarda
## verso l'acqua o il bosco: rotazione atan2(-v.x, -v.y). Attorno si tolgono gli alberi, in un
## cerchio largo per il capanno (i pioppi della riva lo nascondevano).
## Cantieri (decisione di Fede del 25/11/2026 sera): finché un edificio si costruisce si vede il suo
## scheletro, con sopra una barra discreta che avanza anno dopo anno; poi il modello finito.
## Edifici delle risorse alla misura delle case (Fede, 26/11/2026: vanno ingranditi): fattore di
## grandezza del modello e del suo cantiere (proposta di Claude approvata).
const SCALA_EDIFICI := {"legnaia": 1.8, "capanno_pesca": 1.8, "posta_caccia": 1.8, "granaio_su_pali": 1.4}
const CANTIERI := {"granaio_su_pali": "cantiere_granaio", "legnaia": "cantiere_legnaia",
	"capanno_pesca": "cantiere_capanno_pesca", "posta_caccia": "cantiere_posta_caccia", "luogo_sacro": "cantiere_luogo_sacro",
	"torre_avvistamento": "cantiere_torre_avvistamento", "officina_fabbro": "cantiere_officina_fabbro",
	"pozzo": "cantiere_pozzo", "granaio_comune": "cantiere_granaio_comune", "santuario": "cantiere_santuario",
	"ponte": "cantiere_ponte", "approdo": "cantiere_approdo", "scambio": "cantiere_scambio", "recinto_bestiame": "cantiere_recinto_bestiame"}
const ALTEZZA_BARRA := 6.5
var _edifici := {}  # punto -> {nodo, modello, raggio, barra}
## Cantieri aperti per le barre: punto -> [anni fatti, anni totali].
var _cantieri := {}
var _frazione_anno := 0.0


func _sincronizza_edifici() -> void:
	# punto -> [modello, gradi, raggio senza alberi, costruzione per l'uso del suolo, anni che mancano, anni totali]
	var ora := {}
	if sim.granaio.x >= 0:
		# Due lotti per due dal 01/12/2026 (Fede): il cortile si gira solo di quarti di giro.
		ora[sim.granaio] = ["granaio_su_pali", _quarto(sim.granaio), 16.0, "granaio", sim.cantiere_granaio, SimVillaggio.ANNI_CANTIERE_GRANAIO]
	if sim.luogo_sacro.x >= 0:
		# Il santuario (voce J.4) si alza sul luogo sacro, al suo posto.
		if sim.santuario:
			ora[sim.luogo_sacro] = ["santuario", _quarto(sim.luogo_sacro), 20.0, "luogo_sacro", sim.cantiere_santuario, SimVillaggio.ANNI_CANTIERE_SANTUARIO]
		else:
			ora[sim.luogo_sacro] = ["luogo_sacro", _quarto(sim.luogo_sacro), 16.0, "luogo_sacro", sim.cantiere_luogo_sacro, SimVillaggio.ANNI_CANTIERE_LUOGO_SACRO]
	# Pozzi e granaio comune (voce J.4): due lotti per due, girati di quarti di giro.
	for e in sim.pozzi:
		var p_p: Vector2 = e["punto"]
		ora[p_p] = ["pozzo", _quarto(p_p), 18.0, "pozzo", int(e["cantiere"]), SimVillaggio.ANNI_CANTIERE_POZZO]
	if sim.granaio_comune.x >= 0:
		ora[sim.granaio_comune] = ["granaio_comune", _quarto(sim.granaio_comune), 20.0, "granaio_comune", sim.cantiere_granaio_comune, SimVillaggio.ANNI_CANTIERE_GRANAIO_COMUNE]
	if sim.torre.x >= 0:
		# La scala e la pira guardano verso il centro del villaggio.
		var v := sim.mondo_di_px(sim.centro) - sim.torre
		ora[sim.torre] = ["torre_avvistamento", roundf(rad_to_deg(atan2(-v.x, -v.y)) / 90.0) * 90.0, 16.0, "torre_avvistamento", sim.cantiere_torre, SimVillaggio.ANNI_CANTIERE_TORRE]
	for l in sim.legnaie:
		var p: Vector2 = l["punto"]
		# Due lotti per due (28/11/2026): il cortile quadrato si gira solo di quarti di giro.
		ora[p] = ["legnaia", float((int(p.x * 7.0 + p.y * 13.0) / 20) % 4) * 90.0, 18.0, "legnaia", int(l["cantiere"]), SimVillaggio.ANNI_CANTIERE_LEGNAIA]
	# Officina del fabbro (epoca 2): il davanti, con l'incudine e la bocca della fornace, guarda il
	# centro del villaggio (nell'abitato guarderà la via).
	# Dal 01/12/2026 due lotti per due: si gira di quarti di giro, il quarto più vicino al centro.
	for e in sim.officine:
		var p_o: Vector2 = e["punto"]
		var v_o := sim.mondo_di_px(sim.centro) - p_o
		var a_o := roundf(rad_to_deg(atan2(v_o.x, v_o.y)) / 90.0) * 90.0
		ora[p_o] = ["officina_fabbro", a_o, 20.0, "officina", int(e["cantiere"]), SimVillaggio.ANNI_CANTIERE_OFFICINA]
	# Capanno e posta (01/12/2026): il modello ha il cortile di due lotti per due dietro di sé; gli
	# alberi si tolgono attorno al cortile (ottavo valore: il centro dell'area).
	for e in sim.capanni:
		var v: Vector2 = e["verso"]
		ora[e["punto"]] = ["capanno_pesca", rad_to_deg(atan2(-v.x, -v.y)), 13.0, "capanno_pesca", int(e["cantiere"]), SimVillaggio.ANNI_CANTIERE_RISORSE, sim.centro_cortile(e)]
	# Approdo (voce J.5): il pontile parte dalla riva del capanno verso l'acqua (+x del modello).
	for e in sim.capanni:
		if e.has("approdo"):
			var v_a: Vector2 = e["verso"]
			var p_a: Vector2 = (e["punto"] as Vector2) + v_a * 1.5
			ora[p_a] = ["approdo", rad_to_deg(atan2(-v_a.y, v_a.x)), 6.0, "capanno_pesca", int(e["approdo"]), SimVillaggio.ANNI_CANTIERE_APPRODO, p_a]
	# Ponti (voce J.5): sul guado, lungo il sentiero, alla quota delle sponde, lunghi quanto l'acqua.
	for e in sim.ponti:
		var dp := _dove_ponte(e)
		ora[dp[0]] = ["ponte", dp[1], 4.0, "capanna", int(e["cantiere"]), SimVillaggio.ANNI_CANTIERE_PONTE, dp[0], dp[2], dp[3]]
	# Recinto del bestiame (voce J.7): due lotti per due.
	if sim.recinto_bestiame.x >= 0:
		ora[sim.recinto_bestiame] = ["recinto_bestiame", _quarto(sim.recinto_bestiame), 20.0, "stabbio", sim.cantiere_recinto_bestiame, SimVillaggio.ANNI_CANTIERE_RECINTO_BESTIAME]
	# Tumuli dei capi di guerra (voce J.6): si alzano in un anno, senza cantiere.
	for t: Vector2 in sim.tumuli:
		ora[t] = ["tumulo", _quarto(t), 8.0, "tumulo", 0, 1]
	# Scambio al guado (voce J.5): due lotti per due.
	if sim.scambio.x >= 0:
		ora[sim.scambio] = ["scambio", _quarto(sim.scambio), 20.0, "granaio_comune", sim.cantiere_scambio, SimVillaggio.ANNI_CANTIERE_SCAMBIO]
	for e in sim.poste:
		var v: Vector2 = e["verso"]
		ora[e["punto"]] = ["posta_caccia", rad_to_deg(atan2(-v.x, -v.y)), 13.0, "posta_caccia", int(e["cantiere"]), SimVillaggio.ANNI_CANTIERE_RISORSE, sim.centro_cortile(e)]
	for p in _edifici.keys():
		if not ora.has(p):
			var e: Dictionary = _edifici[p]
			(e["nodo"] as Node3D).queue_free()
			if e["barra"] != null:
				(e["barra"] as Node3D).queue_free()
			var pa: Vector2 = e.get("area", p)
			uso.libera(uso.celle_nel_cerchio(pa.x, pa.y, float(e["raggio"])))
			_edifici.erase(p)
			fumo.togli(p)
	_cantieri = {}
	for p in ora:
		var v: Array = ora[p]
		var in_cantiere := int(v[4]) > 0
		var modello: String = CANTIERI[v[0]] if in_cantiere else v[0]
		if not _edifici.has(p):
			var r_e := float(v[2]) * float(SCALA_EDIFICI.get(v[0], 1.0))
			var area: Vector2 = v[6] if v.size() > 6 else p
			_edifici[p] = {"nodo": null, "modello": "", "raggio": r_e, "barra": null, "area": area}
			uso.costruisci(uso.celle_nel_cerchio(area.x, area.y, r_e), v[3])
		var e: Dictionary = _edifici[p]
		if e["modello"] != modello:
			if e["nodo"] != null:
				(e["nodo"] as Node3D).queue_free()
			var nodo := _istanza(modello)
			_posa(nodo, p, v[1])
			nodo.scale = Vector3.ONE * float(SCALA_EDIFICI.get(v[0], 1.0))
			# Il ponte: lungo quanto l'acqua (nono valore) e alla quota delle sponde (decimo).
			if v.size() > 8:
				nodo.scale.x = float(v[7])
				nodo.position.y = float(v[8])
			e["nodo"] = nodo
			e["modello"] = modello
			if in_cantiere or not fumo.aggiungi_edificio(p, modello, nodo):
				fumo.togli(p)
		if in_cantiere:
			if e["barra"] == null:
				e["barra"] = _nuova_barra(p)
			_cantieri[p] = [float(int(v[5]) - int(v[4])), float(v[5])]
		elif e["barra"] != null:
			(e["barra"] as Node3D).queue_free()
			e["barra"] = null
	aggiorna_barre(_frazione_anno)


## Dove sta il ponte sul guado (voce J.5): la linea del sentiero fra i due punti vicini della rete,
## il tratto bagnato più lungo, la direzione e la quota delle sponde. [centro, gradi, scala x, quota].
func _dove_ponte(e: Dictionary) -> Array:
	var i := int(e["px"])
	var c: Vector2 = e["punto"]
	var vicini: Array = sim.rete().get(i, [])
	var a := c
	var b := c
	if vicini.size() >= 2:
		a = sim.mondo_di_px(sim.px_di(int(vicini[0])))
		b = sim.mondo_di_px(sim.px_di(int(vicini[vicini.size() - 1])))
		# I due vicini più lontani fra loro: la linea che passa il guado.
		var meglio := -1.0
		for x in vicini:
			for y in vicini:
				var d := sim.mondo_di_px(sim.px_di(int(x))).distance_to(sim.mondo_di_px(sim.px_di(int(y))))
				if d > meglio:
					meglio = d
					a = sim.mondo_di_px(sim.px_di(int(x)))
					b = sim.mondo_di_px(sim.px_di(int(y)))
	elif vicini.size() == 1:
		a = sim.mondo_di_px(sim.px_di(int(vicini[0])))
		b = c + (c - a)
	var dir := (b - a).normalized() if a != b else Vector2.RIGHT
	# Il tratto bagnato più lungo lungo a → c → b, a passi di 1 m.
	var punti: Array[Vector2] = []
	for k in range(0, int(a.distance_to(c))):
		punti.append(a + (c - a).normalized() * k)
	for k in range(0, int(c.distance_to(b)) + 1):
		punti.append(c + (b - c).normalized() * k)
	var da := -1
	var miglior_da := -1
	var miglior_a := -1
	for k in punti.size():
		var bagnato := uso.alberi.distanza_acqua(punti[k].x, punti[k].y) <= 1.0
		if bagnato and da < 0:
			da = k
		if (not bagnato or k == punti.size() - 1) and da >= 0:
			if k - da > miglior_a - miglior_da:
				miglior_da = da
				miglior_a = k
			da = -1
	var centro_p := c
	var lungo := 10.0
	var quota := terreno.quota_mondo(c.x, c.y)
	if miglior_da >= 0:
		var p0: Vector2 = punti[maxi(miglior_da - 1, 0)]
		var p1: Vector2 = punti[mini(miglior_a, punti.size() - 1)]
		centro_p = (p0 + p1) * 0.5
		dir = (p1 - p0).normalized() if p0 != p1 else dir
		lungo = p0.distance_to(p1) + 6.0
		quota = maxf(terreno.quota_mondo(p0.x, p0.y), terreno.quota_mondo(p1.x, p1.y)) - 0.3
	return [centro_p, rad_to_deg(atan2(-dir.y, dir.x)), maxf(lungo / 16.0, 0.8), quota]


func _nuova_barra(p: Vector2) -> MeshInstance3D:
	var barra := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	barra.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/barra_cantiere.gdshader")
	m.render_priority = 4
	barra.material_override = m
	barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# I vertici si spostano nello shader: il riquadro di prova non deve tagliarla fuori.
	barra.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	barra.position = Vector3(p.x, terreno.quota_mondo(p.x, p.y) + ALTEZZA_BARRA, p.y)
	add_child(barra)
	return barra


## Avanzamento delle barre: anni fatti più la parte dell'anno in corso (la partita la passa a ogni
## fotogramma, così la barra scorre invece di andare a scatti).
func aggiorna_barre(frazione: float) -> void:
	_frazione_anno = clampf(frazione, 0.0, 1.0)
	for p in _cantieri:
		var e: Dictionary = _edifici[p]
		if e["barra"] == null:
			continue
		var c: Array = _cantieri[p]
		var progresso := clampf((float(c[0]) + _frazione_anno) / maxf(float(c[1]), 1.0), 0.0, 1.0)
		((e["barra"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("progresso", progresso)


## Quanti cantieri hanno la barra (per le verifiche).
func barre_aperte() -> int:
	var n := 0
	for p in _edifici:
		if _edifici[p]["barra"] != null:
			n += 1
	return n


## Rovine: qualche sasso dove c'erano il centro e le case (il fallimento come strato).
func _sincronizza_rovine() -> void:
	while _rovine < sim.rovine.size():
		var p: Vector2 = sim.rovine[_rovine]
		var sasso := _istanza("roccia_3")
		sasso.scale = Vector3.ONE * 0.7
		_posa(sasso, p, _rovine * 37.0)
		_rovine += 1
