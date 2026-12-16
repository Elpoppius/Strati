extends Node3D
## Scena principale della base: terreno della mappa pedecollinare, camera isometrica,
## mappe tematiche, griglia dei lotti e lettura del lotto sotto il puntatore.

const PERCORSO_MAPPA := "res://mappe/pedecollinare/mappa.res"
const ESAGERAZIONE := 1.5
const LATO_LOTTO := 20.0
const NOMI_MODI := ["Terreno", "Acqua", "Fertilità", "Rischio piena", "Energia dell'acqua", "Caccia e pesca", "Abitato e contado", "Memoria del suolo", "Resa dei campi", "Livello delle case"]
const SITO_INIZIALE := 1

## Sole: altezza sull'orizzonte e angolo rispetto alla direzione in cui guarda la camera (gradi).
## 270 = sole da sinistra, ombre verso destra sullo schermo (scelta di Fede); l'altezza bassa le tiene lunghe.
const ALTEZZA_SOLE := 42.0
const AZIMUT_SOLE := 270.0

var dati: MappaDati
var terreno: Terreno
var cam: CameraIsometrica
var sole: DirectionalLight3D
var alberi: Alberi
var vista_alberi: VistaAlberi
var uso: UsoSuolo
## La partita della prima epoca (il villaggio): simulazione, disegno e comandi.
var partita: Partita
var modo := 0
var griglia_attiva := true
## Isoipse spente di serie (scelta di Fede): il rilievo si legge da luce e ombre; tasto I.
var isoipse_attive := false
var lotto_corrente := Vector2i(-1, -1)
var punto_corrente: Variant = null

var hud: Hud
## Raggio dello strumento di prova dell'uso del suolo, in metri.
var raggio_pennello := 40.0
var _tempo_prestazioni := 0.0
var _trascinando := false
## Dove è stato premuto il tasto destro: se al rilascio si è mosso meno della soglia (pixel) è un
## clic secco e annulla come Esc; altrimenti era un trascinamento della vista.
var _destro_da := Vector2.ZERO
const SOGLIA_CLIC_DESTRO := 5.0
## Strumenti a pennello (Fede: la zona agricola si disegna tenendo premuto e trascinando).
const STRUMENTI_PENNELLO := ["zona", "bosco_sacro", "pascolo", "abitato"]
var _pennellando := false
var _ultimo_pennello := Vector3.INF
## Etichette dei siti adatti alle dighe: visibili solo nella mappa dell'energia dell'acqua.
var _segni_dighe: Array[Label3D] = []
## Stato degli alberi mostrato nel pannello: da dove vengono e quanto ci hanno messo.
var _stato_alberi := ""
var _inizio_calcolo_alberi := -1
var _salvataggio_alberi := -1
## Registro tecnico (voce B del todo): solo nel gioco vero, non nelle verifiche e nelle foto.
var registro: Registro


func _ready() -> void:
	# Impostazioni (todo voce 10): dal file solo nel gioco vero; verifiche e foto usano i valori
	# predefiniti (qualità alta).
	if Registro.per_questo_avvio():
		Impostazioni.carica()
	Impostazioni.applica_qualita()
	Impostazioni.applica_finestra(get_tree())
	if Registro.per_questo_avvio() and Impostazioni.valore("registro"):
		registro = Registro.new()
		registro.name = "Registro"
		add_child(registro)
		registro.avvia(self)
	var t_mappa := Time.get_ticks_msec()
	dati = load(PERCORSO_MAPPA) as MappaDati
	if dati == null:
		push_error("Mappa non trovata: " + PERCORSO_MAPPA)
		return
	_registra("caricamento", "mappa %s in %d ms" % [dati.nome, Time.get_ticks_msec() - t_mappa])
	var t_scena := Time.get_ticks_msec()
	_crea_ambiente()
	terreno = Terreno.new()
	terreno.name = "Terreno"
	add_child(terreno)
	terreno.costruisci(dati, ESAGERAZIONE)
	terreno.materiale.set_shader_parameter("lato_lotto", LATO_LOTTO)
	_crea_segni_siti()
	_crea_segni_dighe()
	cam = CameraIsometrica.new()
	cam.name = "Camera"
	add_child(cam)
	cam.limiti = Rect2(0.0, 0.0, dati.lato_metri(), dati.lato_metri())
	cam.funzione_quota = terreno.quota_mondo
	torna_al_sito()
	# Alberi veri sulla mappa (dati in Alberi, disegno in VistaAlberi).
	alberi = Alberi.new(dati)
	vista_alberi = VistaAlberi.new()
	vista_alberi.name = "Alberi"
	add_child(vista_alberi)
	vista_alberi.prepara(alberi, terreno, cam)
	# Uso del suolo: alberi tagliati, in ricrescita, campi, costruzioni (regole di Fede in UsoSuolo).
	uso = UsoSuolo.new(alberi)
	vista_alberi.uso = uso
	terreno.materiale.set_shader_parameter("uso_suolo", uso.texture)
	terreno.materiale.set_shader_parameter("uso_attivo", 1.0)
	terreno.materiale.set_shader_parameter("tecniche_campi", uso.texture_tecniche)
	terreno.materiale.set_shader_parameter("memoria_suolo", uso.texture_memoria)
	# Dal secondo avvio gli alberi si caricano dalla cache; la prima volta si calcolano in
	# sottofondo su tutti i processori e poi si salvano (vedi Alberi).
	var t0 := Time.get_ticks_msec()
	if alberi.carica_cache():
		_stato_alberi = "alberi dalla cache in %d ms" % (Time.get_ticks_msec() - t0)
		_registra("caricamento", _stato_alberi)
	else:
		_inizio_calcolo_alberi = t0
		_stato_alberi = "calcolo degli alberi in corso"
		alberi.calcola_in_sottofondo(cam.bersaglio.x, cam.bersaglio.z)
	_crea_interfaccia()
	hud.imposta_scala(float(Impostazioni.valore("scala")))
	partita = Partita.new()
	partita.name = "Partita"
	add_child(partita)
	partita.avvia(self)
	imposta_modo(0)
	_registra("caricamento", "scena pronta in %d ms" % (Time.get_ticks_msec() - t_scena))
	_registra("partita", "mappa %s · seme %d" % [dati.nome, partita.seme])


func _registra(tipo: String, testo: String) -> void:
	if registro:
		registro.evento(tipo, testo)


func _crea_ambiente() -> void:
	sole = DirectionalLight3D.new()
	sole.name = "Sole"
	sole.rotation_degrees = Vector3(-ALTEZZA_SOLE, 45.0 + AZIMUT_SOLE, 0.0)
	sole.light_energy = 0.95
	sole.light_color = Color(1.0, 0.95, 0.86)  # sole caldo
	sole.shadow_enabled = true
	# Una sola mappa d'ombra sulla fetta visibile (vedi CameraIsometrica.aggiorna).
	sole.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sole.directional_shadow_max_distance = 12000.0
	sole.directional_shadow_fade_start = 1.0
	add_child(sole)
	var amb := Environment.new()
	amb.background_mode = Environment.BG_COLOR
	amb.background_color = Color8(231, 234, 226)
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Luce del cielo un po' fredda: le ombre restano leggibili ma non nere, e contrastano col sole caldo.
	amb.ambient_light_color = Color(0.82, 0.88, 1.0)
	amb.ambient_light_energy = 0.45
	var mondo := WorldEnvironment.new()
	mondo.environment = amb
	add_child(mondo)


func _crea_segni_siti() -> void:
	for s in dati.siti:
		var p: Vector2 = dati.mondo_da_pixel(s["px"])
		var etichetta := Label3D.new()
		etichetta.text = "%d · %s" % [s["n"], s["nome"]]
		etichetta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		etichetta.fixed_size = true
		etichetta.pixel_size = 0.0012
		etichetta.font_size = 22
		etichetta.outline_size = 8
		etichetta.modulate = Color8(30, 41, 39)
		etichetta.outline_modulate = Color8(243, 244, 239)
		etichetta.no_depth_test = true
		etichetta.position = Vector3(p.x, dati.quota(p.x, p.y) * ESAGERAZIONE + 30.0, p.y)
		add_child(etichetta)


## Siti per le dighe (dai dati della mappa): per ogni luogo l'altezza con l'invaso più grande.
func _crea_segni_dighe() -> void:
	var migliori := {}
	for s in dati.siti_diga:
		var k: Vector2 = s["px"]
		if not migliori.has(k) or float(s["volume_milioni_m3"]) > float(migliori[k]["volume_milioni_m3"]):
			migliori[k] = s
	for s in migliori.values():
		var p: Vector2 = dati.mondo_da_pixel(s["px"])
		var etichetta := Label3D.new()
		etichetta.text = "Diga %d m · lunga %d m\ninvaso %s milioni di m³ · %s ha\n%s kW medi" % [
			int(s["altezza_m"]), int(s["lunghezza_m"]), String.num(s["volume_milioni_m3"], 2).replace(".", ","),
			String.num(s["area_ha"], 1).replace(".", ","), String.num(s["potenza_media_kw"], 0)]
		etichetta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		etichetta.fixed_size = true
		etichetta.pixel_size = 0.001
		etichetta.font_size = 20
		etichetta.outline_size = 8
		etichetta.modulate = Color8(18, 52, 86)
		etichetta.outline_modulate = Color8(243, 244, 239)
		etichetta.no_depth_test = true
		etichetta.visible = false
		etichetta.position = Vector3(p.x, dati.quota(p.x, p.y) * ESAGERAZIONE + 25.0, p.y)
		add_child(etichetta)
		_segni_dighe.append(etichetta)


func _crea_interfaccia() -> void:
	hud = Hud.new()
	add_child(hud)
	hud.costruisci(dati.nome, NOMI_MODI)
	hud.minimappa.collega(dati, cam)
	hud.imposta_sovrapposizioni(griglia_attiva, isoipse_attive)
	hud.modo_scelto.connect(imposta_modo)
	hud.griglia_cambiata.connect(func(v: bool) -> void: griglia_attiva = v)
	hud.isoipse_cambiate.connect(func(v: bool) -> void: isoipse_attive = v)
	# Strumento di prova: far passare il tempo, per vedere la ricrescita del bosco anche senza
	# villaggio. Tagliare si fa con Demolisci (nella partita). L'invasività delle costruzioni non
	# è uno strumento: è una qualità nascosta dei loro materiali (chiarimento di Fede, vedi UsoSuolo).
	hud.aggiungi_menu("prova", "Prova", "Solo per le prove.", [
		{"id": "anni", "icona": "anni", "testo": "Avanti di 10 anni (solo per prova: fa ricrescere il bosco anche senza villaggio)", "breve": "+10 anni", "tasto": "Y", "strumento": false},
		# Scorreria di prova (Fede, 26/11/2026: le scorrerie non si erano potute provare).
		{"id": "prova_scorreria", "icona": "torre", "testo": "Segni di scorreria (solo per prova)", "breve": "Scorreria", "tasto": "", "strumento": false},
		# Evento soglia di prova (voce 6, 26/11/2026): per vederlo senza giocare tremila anni.
		{"id": "prova_soglia", "icona": "anni", "testo": "Salta all'evento del metallo (solo per prova)", "breve": "Metallo", "tasto": "", "strumento": false},
		# Tappe dell'epoca 2 di prova (voce J.1, 01/12/2026).
		{"id": "prova_tappa", "icona": "anni", "testo": "Salta alla prossima tappa dell'abitato (solo per prova)", "breve": "Tappa", "tasto": "", "strumento": false},
	], "strumenti")
	hud.comando_scelto.connect(func(_id: String) -> void:
		_aggiorna_pennello()
		aggiorna_zone_taglio())
	hud.azione.connect(_azione)
	# Un clic su una notifica porta la camera sul luogo.
	hud.notifica_scelta.connect(func(punto: Vector2) -> void: cam.vai_a(punto.x, punto.y))
	hud.imposta_messaggio("Scegli uno strumento e clicca sulla mappa. Raggio %d m ( [ e ] per cambiarlo)." % roundi(raggio_pennello))


func imposta_modo(i: int) -> void:
	modo = i
	terreno.materiale.set_shader_parameter("modo", i)
	if partita:
		partita.aggiorna_mappe_tematiche()
	aggiorna_zone_taglio()
	_aggiorna_pennello()
	for e in _segni_dighe:
		e.visible = (i == 4)
	if hud:
		hud.seleziona_modo(i)


func torna_al_sito() -> void:
	for s in dati.siti:
		if s["n"] == SITO_INIZIALE:
			var p: Vector2 = dati.mondo_da_pixel(s["px"])
			cam.vai_a(p.x, p.y, 1500.0)


func _process(delta: float) -> void:
	if terreno == null:
		return
	if _inizio_calcolo_alberi >= 0 and alberi.tutto_pronto():
		alberi.aspetta()
		_stato_alberi = "alberi calcolati in %.1f s" % ((Time.get_ticks_msec() - _inizio_calcolo_alberi) / 1000.0)
		_inizio_calcolo_alberi = -1
		_salvataggio_alberi = WorkerThreadPool.add_task(alberi.salva_cache, false, "Cache degli alberi")
		_registra("caricamento", _stato_alberi)
	_tempo_prestazioni += delta
	if hud and _tempo_prestazioni > 0.5:
		_tempo_prestazioni = 0.0
		var liv: String = VistaAlberi.NOMI_LIVELLI[vista_alberi.livello] if vista_alberi else ""
		hud.imposta_prestazioni("%d fps · %d alberi (%s) · %s" % [Engine.get_frames_per_second(), vista_alberi.alberi_visibili if vista_alberi else 0, liv, _stato_alberi])
	# La griglia compare quando la vista è abbastanza vicina da distinguere i lotti.
	var alfa := 0.0
	if griglia_attiva:
		alfa = clampf(remap(cam.dimensione, 900.0, 400.0, 0.0, 0.45), 0.0, 0.45)
	terreno.materiale.set_shader_parameter("alfa_griglia", alfa)
	terreno.materiale.set_shader_parameter("alfa_isoipse", 0.35 if isoipse_attive else 0.0)
	if sole and cam.camera:
		sole.directional_shadow_max_distance = cam.camera.far
		# Il sole gira con la camera: illumina gli oggetti di lato e da dietro, così le ombre
		# cadono verso chi guarda e si vedono a ogni rotazione (con il sole alle spalle
		# della camera restavano nascoste dietro gli oggetti e tutto sembrava piatto).
		sole.rotation_degrees = Vector3(-ALTEZZA_SOLE, cam.yaw + AZIMUT_SOLE, 0.0)
		# Direzione verso il sole, per l'ombreggiatura del rilievo nello shader del terreno.
		terreno.materiale.set_shader_parameter("verso_sole", sole.global_transform.basis.z)


func _unhandled_input(ev: InputEvent) -> void:
	if terreno == null:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam.zoom(1.0 / 1.18)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam.zoom(1.18)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			# Tasto destro (Fede): trascinato sposta la vista, un clic secco annulla come Esc.
			_trascinando = mb.pressed
			if mb.pressed:
				_destro_da = mb.position
			elif _destro_da.distance_to(mb.position) < SOGLIA_CLIC_DESTRO:
				annulla(true)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_trascinando = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click and hud.comando() == "recinto" and partita and partita.recinto_bozza.size() >= 3:
			# Doppio clic: chiude l'anello del recinto senza dover centrare il primo punto.
			partita.chiudi_recinto()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and hud.comando() != "":
			aggiorna_lettura(mb.position)
			if hud.comando() in STRUMENTI_PENNELLO and partita:
				_pennellando = true
				partita.inizia_pennellata()
				_ultimo_pennello = punto_corrente if punto_corrente != null else Vector3.INF
			applica_strumento()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and partita:
			# Senza strumenti: un clic su una persona o su una casa apre la scheda della famiglia.
			aggiorna_lettura(mb.position)
			partita.clic_sulla_mappa(mb.position, lotto_corrente)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_pennellando = false
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _trascinando:
			cam.trascina(mm.relative, get_viewport().get_visible_rect().size.y)
		aggiorna_lettura(mm.position)
		# Pennello: tenendo premuto si continua a stendere, a passi di mezzo raggio.
		if _pennellando and punto_corrente != null and hud.comando() in STRUMENTI_PENNELLO:
			var q: Vector3 = punto_corrente
			if _ultimo_pennello == Vector3.INF or Vector2(q.x - _ultimo_pennello.x, q.z - _ultimo_pennello.z).length() >= raggio_pennello * 0.5:
				_ultimo_pennello = q
				applica_strumento()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match (ev as InputEventKey).keycode:
			KEY_Q:
				cam.ruota(-1)
			KEY_E:
				cam.ruota(1)
			KEY_G:
				griglia_attiva = not griglia_attiva
				hud.imposta_sovrapposizioni(griglia_attiva, isoipse_attive)
			KEY_I:
				isoipse_attive = not isoipse_attive
				hud.imposta_sovrapposizioni(griglia_attiva, isoipse_attive)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				imposta_modo((ev as InputEventKey).keycode - KEY_1)
			KEY_0:
				imposta_modo(9)
			KEY_HOME:
				torna_al_sito()
			KEY_X, KEY_F, KEY_C, KEY_Z, KEY_V, KEY_H, KEY_L, KEY_K, KEY_T, KEY_O, KEY_U, KEY_M, KEY_J, KEY_B, KEY_N, KEY_W, KEY_A, KEY_S, KEY_D:
				var id: String = {KEY_X: "demolisci", KEY_F: "fonda", KEY_C: "campi", KEY_Z: "zona", KEY_V: "sentiero", KEY_H: "granaio", KEY_L: "legnaia", KEY_K: "capanno", KEY_T: "posta", KEY_O: "luogo_sacro", KEY_U: "torre", KEY_M: "officina", KEY_J: "recinto", KEY_B: "bosco_sacro", KEY_N: "pascolo", KEY_W: "pozzo", KEY_A: "granaio_comune", KEY_S: "santuario", KEY_D: "ponte"}[(ev as InputEventKey).keycode]
				hud.seleziona_comando("" if hud.comando() == id else id)
				_aggiorna_pennello()
			KEY_P:
				hud.apri_politiche(not hud.politiche_aperte())
			KEY_R:
				# Specchietto dei rapporti di forza (decisione di Fede del 26/11/2026).
				if partita:
					partita.apri_rapporti()
			KEY_ESCAPE:
				annulla()
			KEY_Y:
				_azione("anni")
			KEY_F3:
				# Finestra Debug del registro tecnico (decisione di Fede del 26/11/2026).
				if registro:
					registro.apri_finestra(not registro.finestra_aperta())
			KEY_F5:
				# Salvataggio (todo voce 9): F5 salva, F8 apre l'elenco delle partite salvate.
				if partita:
					partita.salva_partita()
			KEY_F8:
				if partita:
					partita.mostra_caricamento()
			KEY_F10:
				apri_impostazioni()
			KEY_F9:
				# Segnalibro: "qui c'è qualcosa", con ora, camera e foto dello schermo.
				if registro:
					registro.segnalibro()
			KEY_SPACE:
				partita.pausa_o_riprendi()
			KEY_EQUAL, KEY_KP_ADD:
				partita.imposta_velocita(mini(partita.velocita + 1, 3))
			KEY_MINUS, KEY_KP_SUBTRACT:
				partita.imposta_velocita(maxi(partita.velocita - 1, 0))
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				var f := 1.25 if (ev as InputEventKey).keycode == KEY_BRACKETRIGHT else 0.8
				raggio_pennello = clampf(raggio_pennello * f, 10.0, 400.0)
				hud.imposta_messaggio("Raggio dello strumento: %d m." % roundi(raggio_pennello))
				_aggiorna_pennello()


## Esc o clic destro: chiude le politiche, poi la catena del sentiero, poi deseleziona lo strumento.
## Esc, o un clic secco del tasto destro (`da_destro`). Nel recinto il destro toglie solo l'ultimo
## punto (30/11/2026: nel registro di Fede del 28/11 il recinto ricominciava da capo più volte,
## probabilmente per i clic destri usati per spostare la vista); Esc lo annulla tutto.
func annulla(da_destro := false) -> void:
	_pennellando = false
	if hud.impostazioni_aperte():
		hud.chiudi_impostazioni()
	elif hud.focus_aperto() != "":
		hud.chiudi_focus()
	elif hud.politiche_aperte():
		hud.apri_politiche(false)
	elif partita and not partita.recinto_bozza.is_empty():
		if da_destro and partita.recinto_bozza.size() > 1:
			partita.togli_punto_recinto()
		else:
			partita.annulla_recinto()
			hud.imposta_messaggio("Recinto annullato. Un clic dove comincia.")
		_aggiorna_pennello()
	elif partita and partita.inizio_sentiero.x >= 0:
		partita.annulla_sentiero()
		hud.imposta_messaggio("Sentiero chiuso. Un clic dove comincia il prossimo.")
		_aggiorna_pennello()
	else:
		hud.seleziona_comando("")
		_aggiorna_pennello()


## Applica lo strumento di prova scelto nell'HUD al cerchio attorno al punto sotto il puntatore.
func applica_strumento() -> void:
	if punto_corrente == null or uso == null:
		return
	var p: Vector3 = punto_corrente
	if hud.comando() in Partita.STRUMENTI:
		partita.applica(hud.comando(), p, raggio_pennello)
		hud.imposta_lettura(testo_lettura(p.x, p.z))
		return


## Finestra delle impostazioni (F10, Strumenti › Partita › Impostazioni): il tempo si ferma finché
## è aperta; ogni scelta si salva e si applica subito.
func apri_impostazioni() -> void:
	if hud.impostazioni_aperte():
		hud.chiudi_impostazioni()
		return
	var prima := partita.velocita if partita else 0
	if partita:
		partita.imposta_velocita(0)
	var valori := {}
	for v in Impostazioni.VOCI:
		valori[v["chiave"]] = Impostazioni.valore(v["chiave"])
	hud.mostra_impostazioni(Impostazioni.VOCI, valori, Impostazioni.COMANDI, ProjectSettings.globalize_path(Impostazioni.percorso()),
		func(chiave: String, x: Variant) -> void:
			Impostazioni.imposta(chiave, x)
			_applica_impostazione(chiave),
		func() -> void:
			if partita and prima > 0:
				partita.imposta_velocita(prima))


func _applica_impostazione(chiave: String) -> void:
	match chiave:
		"qualita":
			Impostazioni.applica_qualita()
			Impostazioni.applica_finestra(get_tree())
			if partita:
				partita.vista.sincronizza()
		"fps", "schermo_intero":
			Impostazioni.applica_finestra(get_tree())
		"scala":
			hud.imposta_scala(float(Impostazioni.valore("scala")))
		"tutorial":
			# Vale anche per la partita in corso: acceso, le novità che verranno diventano passi della
			# guida; spento, la guida finisce e le novità arrivano in una scheda breve.
			if partita:
				if bool(Impostazioni.valore("tutorial")):
					partita.sim.tutorial_attivi = true
				else:
					partita.sim.salta_tutorial()


func _azione(id: String) -> void:
	if id == "prova_tappa" and partita:
		hud.imposta_messaggio(partita.sim.prova_tappa_epoca2())
		partita.aggiorna_hud()
		return
	if id == "prova_soglia" and partita:
		hud.imposta_messaggio(partita.sim.prova_soglia())
		partita.aggiorna_hud()
		return
	if id == "prova_scorreria" and partita:
		hud.imposta_messaggio(partita.sim.prova_scorreria())
		partita.aggiorna_hud()
		return
	if id == "anni" and uso:
		uso.avanza_anni(10)
		hud.imposta_messaggio("Sono passati 10 anni.")
		if punto_corrente != null:
			var p: Vector3 = punto_corrente
			hud.imposta_lettura(testo_lettura(p.x, p.z))


## Cerchio dello strumento sul terreno: bianco, rosso se l'azione è irreversibile.
func _aggiorna_pennello() -> void:
	if terreno == null or hud == null:
		return
	if partita and partita.sim:
		partita.aggiorna_modalita()
	# La zona agricola si vede solo mentre si destina la terra (Zona agricola o Campo). Va decisa
	# prima dell'uscita qui sotto: senza strumento o col puntatore fuori dal terreno restava accesa.
	terreno.materiale.set_shader_parameter("mostra_zona", 1.0 if hud.comando() in ["campi", "zona"] else 0.0)
	terreno.materiale.set_shader_parameter("mostra_pascolo", 1.0 if hud.comando() in ["pascolo", "zona", "campi"] else 0.0)
	terreno.materiale.set_shader_parameter("mostra_bosco_sacro", 1.0 if hud.comando() in ["bosco_sacro", "demolisci", "legnaia"] or modo in [5, 7] else 0.0)
	if hud.comando() == "" or punto_corrente == null:
		terreno.materiale.set_shader_parameter("pennello", Vector3(0, 0, -1))
		terreno.materiale.set_shader_parameter("griglia_magnetica", Vector3.ZERO)
		if not hud.comando() in ["campi", "zona", "sentiero"]:
			terreno.materiale.set_shader_parameter("contado", Vector3(0, 0, -1))
		if partita:
			if hud.comando() in ["sentiero", "recinto"]:
				partita.vista.nascondi_anteprima()
			else:
				partita.annulla_sentiero()
				if not partita.recinto_bozza.is_empty():
					partita.annulla_recinto()
		return
	var p: Vector3 = punto_corrente
	var r := raggio_pennello
	if partita and hud.comando() in Partita.STRUMENTI:
		r = partita.raggio_strumento(hud.comando(), raggio_pennello)
		if hud.comando() == "fonda" and partita.sim.fondato:
			r = -1.0
	# Griglia magnetica (idea di Fede, come in Cities: Skylines): lo strumento si aggancia ai
	# quadrati su cui ragiona la simulazione, che compaiono attorno al puntatore.
	var griglia := Vector3.ZERO
	var centro := Vector2(p.x, p.z)
	match hud.comando():
		"campi", "zona":
			# Celle da 40 m centrate sui punti della mappa: si prendono quelle col centro nel cerchio.
			griglia = Vector3(dati.metri_per_px, dati.metri_per_px * 0.5, r * 1.15)
		"abitato":
			# Lotti da 20 m: la zona dell'abitato si dipinge a lotti.
			griglia = Vector3(LATO_LOTTO, 0.0, r * 1.15)
		"santuario":
			# Il santuario si alza sul luogo sacro: lo strumento si aggancia lì.
			if partita and partita.sim and partita.sim.luogo_sacro.x >= 0:
				centro = partita.sim.luogo_sacro
			griglia = Vector3(LATO_LOTTO, 0.0, 70.0)
		"granaio", "officina", "luogo_sacro", "torre", "pozzo", "granaio_comune", "scambio", "recinto_bestiame":
			# Due lotti per due (01/12/2026, come la legnaia): l'edificio si aggancia all'incrocio
			# di quattro lotti.
			if partita and partita.sim:
				centro = partita.sim.angolo_legnaia(Vector2(p.x, p.z))
			griglia = Vector3(LATO_LOTTO, 0.0, 70.0)
		"recinto":
			# Lotti da 20 m: l'edificio si aggancia al centro del lotto sotto il puntatore.
			centro = (Vector2(floorf(p.x / LATO_LOTTO), floorf(p.z / LATO_LOTTO)) + Vector2(0.5, 0.5)) * LATO_LOTTO
			griglia = Vector3(LATO_LOTTO, 0.0, 70.0)
		"fonda":
			# Il villaggio nasce al centro di un punto della mappa: il cerchio vi si aggancia.
			centro = Vector2(roundf(p.x / dati.metri_per_px), roundf(p.z / dati.metri_per_px)) * dati.metri_per_px
	# Capanno e posta si agganciano alla riva o al margine del bosco (decisione di Fede del
	# 25/11/2026): il cerchio va dove andrebbe l'edificio, rosso con il motivo se non si può.
	var vietato := false
	if partita and partita.sim and partita.sim.fondato and hud.comando() in ["capanno", "posta"]:
		var posa := partita.posa_edificio(hud.comando(), Vector2(p.x, p.z))
		# Sopra un edificio che c'è già il cerchio resta bianco: con un clic se ne legge lo stato.
		vietato = posa["motivo"] != "" and not String(posa["motivo"]).begins_with("C'è già")
		if posa.has("punto"):
			centro = posa["punto"]
		partita.vista.mostra_anteprima(centro, centro, not vietato, posa["motivo"] if vietato else "")
	terreno.materiale.set_shader_parameter("pennello", Vector3(centro.x, centro.y, r))
	terreno.materiale.set_shader_parameter("griglia_magnetica", griglia)
	# Confine del contado con gli strumenti Campi e Orto, e con il Sentiero (30/11/2026 notte, Fede:
	# "basta capire come gestire il limite del villaggio": fuori dal contado un sentiero arriva
	# solo a un edificio del villaggio).
	var contado := Vector3(0, 0, -1)
	if partita and partita.sim and partita.sim.fondato and hud.comando() in ["campi", "zona", "sentiero"]:
		var cc := partita.sim.mondo_di_px(partita.sim.centro)
		# Con il Sentiero dall'epoca 2 la linea è più larga: i sentieri escono dal contado (01/12/2026).
		var r_linea: float = partita.sim.raggio_sentieri() if hud.comando() == "sentiero" else partita.sim.raggio_contado()
		contado = Vector3(cc.x, cc.y, r_linea)
	# Servizi (revisione R.1, 16/12/2026): il cerchio fin dove fanno salire case e campi.
	if partita and partita.sim and partita.sim.fondato and partita.raggio_servizio(hud.comando()) > 0.0:
		contado = Vector3(centro.x, centro.y, partita.raggio_servizio(hud.comando()))
	terreno.materiale.set_shader_parameter("contado", contado)
	# Sentieri: anteprima come in Cities. Il recinto: il lato che si sta tracciando.
	if partita:
		if hud.comando() == "sentiero":
			partita.anteprima_sentiero(p)
		elif hud.comando() == "recinto":
			partita.anteprima_recinto(p)
		elif not hud.comando() in ["capanno", "posta"]:
			partita.annulla_sentiero()
		if hud.comando() != "recinto" and not partita.recinto_bozza.is_empty():
			partita.annulla_recinto()
		partita.vista.mostra_zona_abitato(hud.comando() in ["abitato", "recinto"])
		partita.vista.evidenzia_sentieri(hud.comando() == "sentiero")
	terreno.materiale.set_shader_parameter("colore_pennello", Hud.PERICOLO if hud.comando() == "demolisci" or vietato else Hud.BIANCO)


## Legge il terreno sotto un punto dello schermo e aggiorna l'evidenziazione del lotto.
func aggiorna_lettura(pos_schermo: Vector2) -> void:
	var origine := cam.camera.project_ray_origin(pos_schermo)
	var direzione := cam.camera.project_ray_normal(pos_schermo)
	punto_corrente = terreno.interseca_raggio(origine, direzione)
	if punto_corrente == null:
		lotto_corrente = Vector2i(-1, -1)
		terreno.materiale.set_shader_parameter("lotto_evidenziato", Vector2(-1, -1))
		hud.imposta_lettura("Fuori dalla mappa.")
		Cursori.imposta(Cursori.FRECCIA if hud.comando() == "" else Cursori.STRUMENTO)
		return
	var p: Vector3 = punto_corrente
	lotto_corrente = Vector2i(floori(p.x / LATO_LOTTO), floori(p.z / LATO_LOTTO))
	terreno.materiale.set_shader_parameter("lotto_evidenziato", Vector2(lotto_corrente))
	_aggiorna_puntatore(pos_schermo, p)
	hud.imposta_lettura(testo_lettura(p.x, p.z))
	if partita and partita.sim:
		partita.leggi_sito(p)
	_aggiorna_pennello()


## Puntatore (Fede, 26/11/2026): con uno strumento il lotto è bianco tenue, rosso solo dove lo
## strumento non può costruire; senza strumenti, una cornice sulla casa o sull'edificio che si può
## scegliere e il cursore a mano.
func _aggiorna_puntatore(pos_schermo: Vector2, p: Vector3) -> void:
	var cmd := hud.comando()
	var sel := Vector2(-99999, -99999)
	var lati_sel := 1.0
	var scegli := false
	# La legnaia occupa due lotti per due (28/11/2026): lo strumento mostra i quattro lotti.
	var lati := 1.0
	if cmd in ["legnaia", "granaio", "officina", "luogo_sacro", "torre", "pozzo", "granaio_comune", "santuario", "scambio", "recinto_bestiame"] and partita and partita.sim:
		var a := partita.sim.angolo_legnaia(Vector2(p.x, p.z))
		if cmd == "santuario" and partita.sim.luogo_sacro.x >= 0:
			a = partita.sim.luogo_sacro
		terreno.materiale.set_shader_parameter("lotto_evidenziato", Vector2(partita.sim.lotto_legnaia(a)))
		lati = 2.0
	terreno.materiale.set_shader_parameter("lati_evidenziato", lati)
	if cmd == "":
		terreno.materiale.set_shader_parameter("colore_lotto", Vector4(1, 1, 1, 0))
		if partita and partita.sim and partita.sim.fondato:
			var cosa := partita.selezionabile(pos_schermo, Vector2(p.x, p.z), lotto_corrente)
			if not cosa.is_empty():
				scegli = true
				sel = Vector2(cosa["lotto"])
				lati_sel = float(cosa.get("lati", 1))
	else:
		var motivo := partita.motivo_strumento(cmd, Vector2(p.x, p.z)) if partita else ""
		var rosso := cmd == "demolisci" or motivo != ""
		terreno.materiale.set_shader_parameter("colore_lotto", Vector4(0.71, 0.26, 0.18, 0.55) if rosso else Vector4(1, 1, 1, 0.18))
	terreno.materiale.set_shader_parameter("lotto_selezione", sel)
	terreno.materiale.set_shader_parameter("lati_selezione", lati_sel)
	Cursori.imposta(Cursori.SCEGLI if scegli else (Cursori.FRECCIA if cmd == "" else Cursori.STRUMENTO))


func testo_lettura(x: float, z: float) -> String:
	var c := dati.campione(x, z)
	var lotto := Vector2i(floori(x / LATO_LOTTO), floori(z / LATO_LOTTO))
	var parti := ["Lotto %d·%d" % [lotto.x, lotto.y]]
	if c["edificabile"]:
		parti.append(c["zona"] if c["tipo"] != MappaDati.GESSI else "Gessi")
	else:
		parti.append(c["nome_tipo"])
	parti.append("quota %d m" % roundi(c["quota"]))
	if c["edificabile"]:
		parti.append("fertilità %s" % String.num(c["fertilita"], 2).replace(".", ","))
		var r: float = c["piena"]
		parti.append("rischio piena %s" % ("alto" if r > 0.5 else "medio" if r > 0.25 else "basso" if r > 0.0 else "nullo"))
		var a: float = c["acqua"]
		var s: float = c["acqua_stagionale"]
		parti.append("acqua affidabile vicina" if a > 0.6 else "acqua affidabile a distanza" if a > 0.2 else "solo acqua stagionale" if s > 0.6 else "acqua lontana")
		if c["bosco"]:
			parti.append("bosco")
	var v: float = c["velocita"]
	if v > 0.0 and (not c["edificabile"] or modo == 4):
		parti.append("corrente %s m/s" % String.num(v, 1).replace(".", ","))
		parti.append("%s kW ogni 100 m" % String.num(c["potenza_kw"], 0 if c["potenza_kw"] >= 10.0 else 1).replace(".", ","))
		var k: int = c["tipo"] - MappaDati.FIUME
		if not c["edificabile"] and k >= 0 and k < dati.corsi_acqua.size():
			parti.append(dati.corsi_acqua[k]["regime"])
	if uso:
		var s_uso := uso.stato(x, z)
		if s_uso != UsoSuolo.NATURALE:
			parti.append(UsoSuolo.NOMI_STATO[s_uso] + (" da %d anni" % uso.anni_libero(x, z) if s_uso == UsoSuolo.LIBERO else ""))
		if uso.memoria_bosco(x, z):
			parti.append("ex area boschiva")
	return " · ".join(parti)


func _exit_tree() -> void:
	if vista_alberi:
		vista_alberi.aspetta()
	if alberi:
		alberi.interrompi()
	if _salvataggio_alberi >= 0:
		WorkerThreadPool.wait_for_task_completion(_salvataggio_alberi)


## Zone di taglio delle legnaie (decisione di Fede del 25/11/2026): cerchi trasparenti che crescono
## con il taglio; tenui sempre, più marcati con gli strumenti Legnaia e Demolisci; più chiari se
## la legnaia è a riposo.
func aggiorna_zone_taglio() -> void:
	var zone: Array[Vector4] = []
	if partita and partita.sim and partita.sim.fondato:
		for l in partita.sim.legnaie:
			if zone.size() >= 8:
				break
			var r := float(l["raggio"])
			if r <= 0.0:
				continue
			var p: Vector2 = l["punto"]
			zone.append(Vector4(p.x, p.y, r + 20.0, 1.0 if partita.sim.legnaia_attiva(l) else 0.0))
	while zone.size() < 8:
		zone.append(Vector4(0, 0, -1, 0))
	terreno.materiale.set_shader_parameter("zone_taglio", zone)
	# Il cerchio della zona di taglio si vede solo quando serve (Fede, 26/11/2026): con Legnaia e
	# Demolisci, nella mappa della caccia e pesca e con la scheda di una legnaia aperta.
	var scheda := partita != null and partita.legnaia_aperta >= 0 and hud.focus_aperto() == partita._titolo_legnaia
	terreno.materiale.set_shader_parameter("forza_zone", 1.0 if hud.comando() in ["legnaia", "demolisci"] or modo == 5 or scheda else 0.0)
