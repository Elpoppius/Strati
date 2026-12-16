extends SceneTree
## Verifiche sulla simulazione del villaggio (SimVillaggio), senza grafica: una partita di
## 500 anni per ogni sito di fondazione, giocata da un giocatore automatico semplice.
## Uso: godot --headless --path gioco -s res://test/verifica_villaggio.gd

var _errori := 0


func controlla(cond: bool, testo: String) -> void:
	print(("OK  " if cond else "ERRORE  ") + testo)
	if not cond:
		_errori += 1


## Giocatore automatico: tiene i campi un po' sopra le braccia disponibili (i più fertili a
## portata), risponde alle decisioni con la prima opzione, costruisce il granaio quando può.
var _caso_giocatore := RandomNumberGenerator.new()


## Capanno da pesca e Posta di caccia (decisioni di Fede del 25/11/2026): senza edificio un terzo,
## con l'edificio pieno; il capanno solo sulla riva, la posta al margine del bosco; pesce e
## selvaggina locali, divisi tra edifici vicini, che calano se se ne prende troppo e si riprendono.
func _verifica_capanno_e_posta(d: MappaDati) -> void:
	# Sbocco del fiume: fiume e bosco vicini.
	var s := SimVillaggio.new(d, 7)
	var c := Vector2i(d.siti[1]["px"])
	s.fonda(c)
	var cm := s.mondo_di_px(c)
	# Il punto di riva e il punto di margine più vicini al centro (griglia di 40 m).
	var riva := {}
	var margine := {}
	for r in range(0, 1000, 40):
		for k in 24:
			var q := cm + Vector2.from_angle(TAU * k / 24.0) * r
			if riva.is_empty():
				var a := s.posa_capanno(q)
				if a["motivo"] == "":
					riva = a
			if margine.is_empty():
				var b := s.posa_posta(q)
				if b["motivo"] == "":
					margine = b
	controlla(not riva.is_empty(), "allo sbocco del fiume c'è una riva per il capanno")
	controlla(not margine.is_empty(), "allo sbocco del fiume c'è un margine del bosco per la posta")
	if riva.is_empty() or margine.is_empty():
		return
	var pr: Vector2 = riva["punto"]
	controlla(absf(d.distanza_riva(pr.x, pr.y) - 2.0) <= 1.5 and d.palude_in(pr.x, pr.y) <= 0.4, "il capanno si aggancia alla riva, a circa 2 m dall'acqua e fuori dalla palude (%.1f m, %s)" % [d.distanza_riva(pr.x, pr.y), riva["acqua"]])
	var verso: Vector2 = riva["verso"]
	controlla(d.distanza_riva(pr.x + verso.x * 6.0, pr.y + verso.y * 6.0) < d.distanza_riva(pr.x, pr.y), "il capanno guarda l'acqua")
	var lontano := pr + verso * -200.0
	controlla(s.posa_capanno(lontano)["motivo"] != "", "lontano dalla riva il capanno non si posa: «%s»" % s.posa_capanno(lontano)["motivo"])
	var pm: Vector2 = margine["punto"]
	var vb: Vector2 = margine["verso"]
	controlla(d.bosco_in(pm.x + vb.x * 20.0, pm.y + vb.y * 20.0) > d.bosco_in(pm.x, pm.y), "la posta ha il bosco alle spalle")
	# Senza edifici: un terzo. Si confronta con l'offerta piena di tutti i riquadri attorno.
	var piena_caccia := 0.0
	for cb in s.celle_bosco:
		var w := 1.0 - s.centro_riquadro(cb).distance_to(cm) / s.raggio_famiglie()
		if w > 0.0:
			piena_caccia += w * float(s.celle_bosco[cb]) * SimVillaggio.RESA_BOSCO
	s.decisioni.clear()
	s.passo()
	controlla(absf(s.offerta_caccia - piena_caccia * SimVillaggio.RESA_SENZA_EDIFICIO) < piena_caccia * 0.05, "senza posta la caccia offre un terzo (%.1f di %.1f)" % [s.offerta_caccia, piena_caccia])
	var caccia_senza := s.offerta_caccia
	var pesca_senza := s.offerta_pesca
	# Con gli edifici: in costruzione non rendono, finiti sì.
	controlla(s.costruisci_capanno(pr) == "" and s.costruisci_posta(pm) == "", "capanno e posta si costruiscono")
	controlla(s.costruisci_capanno(pr) != "", "due capanni non vanno nello stesso punto")
	controlla(float(s.capanni[0]["offerta"]) == 0.0 and s.stato_edificio(s.capanni[0]).begins_with("in costruzione"), "il capanno in costruzione non pesca")
	for k in SimVillaggio.ANNI_CANTIERE_RISORSE + 1:
		s.decisioni.clear()
		s.passo()
	controlla(s.offerta_pesca > pesca_senza * 1.3 and float(s.capanni[0]["offerta"]) > 0.0, "con il capanno si pesca di più (%.1f → %.1f)" % [pesca_senza, s.offerta_pesca])
	controlla(s.offerta_caccia > caccia_senza * 1.3 and float(s.poste[0]["offerta"]) > 0.0, "con la posta si caccia di più (%.1f → %.1f)" % [caccia_senza, s.offerta_caccia])
	# Pesce locale: un capanno solo lo fa calare poco, sei ammassati nello stesso tratto di più; poi
	# lasciato stare si riprende.
	var prova_pesce := func(quanti: int) -> float:
		var u := SimVillaggio.new(d, 7)
		u.fonda(c)
		for k in quanti:
			u.capanni.append({"punto": pr + Vector2(k * 3.0, 0), "verso": verso, "acqua": riva["acqua"], "cantiere": 0, "preso": 0.0, "offerta": 0.0})
		u._conta_riquadri()
		# Ogni anno: ripresa, poi i capanni pescano fino alla loro capacità.
		for k in 30:
			u._riprendi_scorte(u.scorta_pesce, SimVillaggio.RIPRESA_PESCE)
			u._caccia_o_pesca(false, SimVillaggio.CAPACITA_CAPANNO * quanti)
		return u.scorta_attorno(u.capanni[0])
	var uno: float = prova_pesce.call(1)
	var sei: float = prova_pesce.call(6)
	controlla(sei < uno - 0.1, "troppi capanni nello stesso tratto fanno calare il pesce (uno: %d%%, sei: %d%%)" % [roundi(uno * 100.0), roundi(sei * 100.0)])
	var v := SimVillaggio.new(d, 7)
	v.fonda(c)
	v.capanni.append({"punto": pr, "verso": verso, "acqua": riva["acqua"], "cantiere": 0, "preso": 0.0, "offerta": 0.0})
	v._conta_riquadri()
	for cq in v.celle_acqua:
		v.scorta_pesce[cq] = 0.2
	var prima: float = v.scorta_attorno(v.capanni[0])
	for k in 10:
		v._riprendi_scorte(v.scorta_pesce, SimVillaggio.RIPRESA_PESCE)
	controlla(v.scorta_attorno(v.capanni[0]) > prima + 0.4, "lasciato stare, il pesce si riprende in qualche anno (%d%% → %d%%)" % [roundi(prima * 100.0), roundi(v.scorta_attorno(v.capanni[0]) * 100.0)])
	# Due poste vicine si dividono la selvaggina: ognuna rende meno di una posta sola.
	var a1 := s.stima_edificio({"punto": pm + Vector2(30, 0), "cantiere": 0})
	controlla(int(a1["vicini"]) == 1 and float(a1["resa"]) <= float(s.poste[0]["offerta"]) + 0.01, "una posta accanto a un'altra si divide la selvaggina (%.1f)" % a1["resa"])
	# Demolire toglie gli edifici.
	var esito := s.demolisci(pr, 10.0)
	controlla(esito.get("capanni", 0) == 1 and s.capanni.is_empty(), "il capanno si demolisce")


## Luogo sacro, sacerdote e bosco sacro (decisioni di Fede del 24–25/11/2026).
func _verifica_sacro(d: MappaDati) -> void:
	var s := SimVillaggio.new(d, 11)
	var c := Vector2i(d.siti[0]["px"])
	s.fonda(c)
	var cm := s.mondo_di_px(c)
	controlla(s.motivo_luogo_sacro(cm + Vector2(80, 0)).contains("si apre"), "il luogo sacro si apre con la tappa dei 100 abitanti")
	s.pop = 110.0
	s._aggiorna_tappa()
	s.legna = 50.0
	# Il sacerdote ha voce dalla tappa ed è contrariato finché non c'è il luogo sacro (Fede, 25/11/2026 sera).
	controlla(s.sacerdote_attivo and s.obiettivo_sacerdote() < 40.0 and s.cause_di("Consenso").any(func(x: String) -> bool: return x.contains("finché non si erige")), "dalla tappa dei 100 il sacerdote ha voce ed è contrariato senza luogo sacro (%.0f)" % s.obiettivo_sacerdote())
	controlla(s.motivo_luogo_sacro(cm + Vector2(900, 0)) != "", "il luogo sacro va vicino al villaggio")
	# A 300 m dal centro, per vedere le case che gli crescono attorno.
	var fatto := false
	for k in 16:
		if not fatto and s.costruisci_luogo_sacro(cm + Vector2.from_angle(TAU * k / 16.0) * 300.0) == "":
			fatto = true
	controlla(fatto and s.cantiere_luogo_sacro == SimVillaggio.ANNI_CANTIERE_LUOGO_SACRO and is_equal_approx(s.legna, 40.0), "il luogo sacro costa 10 di legna e tre anni di cantiere")
	controlla(not s.luogo_sacro_pronto() and s.obiettivo_sacerdote() < 40.0 and s.motivo_luogo_sacro(cm + Vector2(-80, 0)) != "", "uno solo, e il sacerdote resta contrariato finché si costruisce")
	for k in SimVillaggio.ANNI_CANTIERE_LUOGO_SACRO:
		s.decisioni.clear()
		s.passo()
	controlla(s.luogo_sacro_pronto() and s.obiettivo_sacerdote() >= 60.0, "finito il luogo sacro, il sacerdote è soddisfatto (%.0f)" % s.obiettivo_sacerdote())
	# Le case nuove crescono attorno al luogo sacro.
	var senza := SimVillaggio.new(d, 11)
	senza.fonda(c)
	senza.pop = 200.0
	senza.legna = 1000.0
	senza.disponi_case(true)
	s.pop = 200.0
	s.legna = 1000.0
	s.disponi_case(true)
	var media := func(t: SimVillaggio) -> float:
		var somma := 0.0
		for l in t.case:
			somma += t.centro_lotto(l).distance_to(s.luogo_sacro)
		return somma / maxf(1.0, t.case.size())
	controlla(media.call(s) < media.call(senza), "il luogo sacro attira le case (distanza media %.0f m, senza %.0f m)" % [media.call(s), media.call(senza)])
	# Presagi: chiari con il sacerdote contento, ambigui e più spesso falsi se è scontento.
	s.consenso["sacerdote"] = 70.0
	var chiaro := s._testo_sorgenti()
	var falsi_contento := s.quota_presagi_falsi()
	s.consenso["sacerdote"] = 30.0
	controlla(falsi_contento < SimVillaggio.PRESAGI_FALSI and s.quota_presagi_falsi() > SimVillaggio.PRESAGI_FALSI and chiaro.contains("conferma") and s._testo_sorgenti().contains("non dice"), "sacerdote contento: presagi chiari (%d%% falsi); scontento: ambigui (%d%% falsi)" % [roundi(falsi_contento * 100.0), roundi(s.quota_presagi_falsi() * 100.0)])
	s.consenso["sacerdote"] = 60.0
	# Il presagio delle sorgenti come gli stranieri (Fede, 27/11/2026 sera): la prima volta si sceglie
	# e la scelta diventa l'usanza; le volte dopo niente pausa.
	var ps := SimVillaggio.new(d, 5)
	ps.fonda(c)
	ps.decisioni.clear()
	controlla(not ps.sbloccato("sorgenti"), "la politica delle sorgenti non c'è prima del primo presagio")
	ps.presagio_sorgenti()
	controlla(ps.in_attesa() and ps.decisioni[0]["tipo"] == "sorgenti", "il primo presagio delle sorgenti ferma il gioco con la scelta")
	ps.scegli(ps.decisioni[0]["id"], "razionare")
	controlla(ps.sbloccato("sorgenti") and ps.politica("sorgenti") == "razionare" and ps.razionamento > 0, "la prima scelta diventa l'usanza e si apre la sua politica")
	ps.presagio_vero = {}
	ps.razionamento = 0
	ps.presagio_sorgenti()
	controlla(not ps.in_attesa() and ps.razionamento > 0 and ps.avvisi.any(func(x: Dictionary) -> bool: return String(x["testo"]).contains("usanza")), "il presagio dopo decide l'usanza da sola, con una notifica grigia")
	ps.imposta_politica("sorgenti", "caso")
	ps.presagio_vero = {}
	ps.presagio_sorgenti()
	controlla(ps.in_attesa(), "con l'usanza caso per caso il presagio ferma di nuovo il gioco")
	# Bosco sacro.
	var bosco := Vector2i(-1, -1)
	for r in range(1, 25):
		for k in 32:
			var q := c + Vector2i(roundi(cos(TAU * k / 32.0) * r), roundi(sin(TAU * k / 32.0) * r))
			if bosco.x < 0 and s.bosco_in_piedi(s.px(q)) and not s.campi.has(s.px(q)):
				bosco = q
	controlla(bosco.x >= 0 and s.motivo_bosco_sacro(bosco).contains("si apre"), "il bosco sacro si apre con la tappa dei 150 abitanti")
	var obiettivo_prima := s.obiettivo_sacerdote()
	s.pop = 160.0
	s._aggiorna_tappa()
	var cg := RandomNumberGenerator.new()
	cg.seed = 4
	var ha := AiutiGiocatori.stendi_bosco_sacro(s, cg, 1.0, 10.0)
	controlla(ha >= 5.0 and s.obiettivo_sacerdote() > obiettivo_prima - 7.0 + 7.0 * 0.5, "si stende il bosco sacro (%.1f ha) e il sacerdote lo apprezza (%.0f → %.0f)" % [ha, obiettivo_prima, s.obiettivo_sacerdote()])
	var sacro: int = s.bosco_sacro.keys()[0]
	controlla(not s.legno_in_piedi(sacro) and s.motivo_campo(s.px_di(sacro)) != "", "le legnaie non tagliano il bosco sacro e nessuno lo dissoda")
	var prima: float = s.bonus["sacerdote"]
	var esito := s.demolisci(s.mondo_di_px(s.px_di(sacro)), 60.0)
	controlla(int(esito.get("bosco_sacro", 0)) > 0 and s.bonus["sacerdote"] < prima and s.cronaca[0]["testo"].contains("bosco sacro") or s.cronaca.any(func(e: Dictionary) -> bool: return String(e["testo"]).contains("bosco sacro")), "tagliare il bosco sacro offende il sacerdote")


## Pascolo e animali (decisioni di Fede del 25/11/2026).
func _verifica_pascolo(d: MappaDati) -> void:
	var s := SimVillaggio.new(d, 13)
	var c := Vector2i(d.siti[0]["px"])
	s.fonda(c)
	var vicini: Array[Vector2i] = []
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			vicini.append(c + Vector2i(dx, dy))
	controlla(s.motivo_pascolo(c + Vector2i(3, 0)).contains("si apre") and s.aggiungi_pascolo(vicini) == 0, "il pascolo si apre con la tappa dei 100 abitanti")
	s.pop = 110.0
	s._aggiorna_tappa()
	s._pascola({})
	controlla(s.capi >= SimVillaggio.CAPI_INIZIALI and s.capi <= SimVillaggio.CAPI_ATTORNO_CASE and is_equal_approx(s.portata_capi, SimVillaggio.CAPI_ATTORNO_CASE), "alla tappa una decina di capi attorno alle case (%d, portata %d)" % [roundi(s.capi), roundi(s.portata_capi)])
	var messi := s.aggiungi_pascolo(vicini)
	var prima_capi := s.capi
	s._pascola({})
	var portata := s.portata_capi
	controlla(messi > 50 and portata > SimVillaggio.CAPI_ATTORNO_CASE + 10.0, "il pascolo a pennello nutre più capi (%d pixel, portata %d)" % [messi, roundi(portata)])
	controlla(is_equal_approx(s.capi, prima_capi * 1.1), "la mandria cresce del 10%% l'anno (%.1f → %.1f)" % [prima_capi, s.capi])
	for k in 40:
		s._pascola({})
	controlla(s.capi <= s.portata_capi + 0.01 and s.capi > s.portata_capi * 0.95, "finita l'erba la mandria smette di crescere (%d su %d)" % [roundi(s.capi), roundi(s.portata_capi)])
	var f := SimVillaggio.new(d, 13)
	f.fonda(c)
	f.pop = 110.0
	f._aggiorna_tappa()
	f.politiche["raccolto"] = "famiglie"
	f.aggiungi_pascolo(vicini)
	f._pascola({})
	f._pascola({})
	controlla(f.capi > SimVillaggio.CAPI_INIZIALI * 1.1 * 1.1 + 0.1, "con il raccolto alle famiglie la mandria cresce di più (%.1f in due anni)" % f.capi)
	for k in 30:
		f._pascola({})
	controlla(f.disuguaglianza > 0.0 and s.disuguaglianza == 0.0, "gli animali delle famiglie fanno crescere la disuguaglianza (%.3f)" % f.disuguaglianza)
	# Il pascolo dà cibo e concima i campi (28/11/2026, Fede): cibo ogni anno da ogni capo, letame
	# che fa rendere i campi fino al 20% in più.
	var campo := -1
	for i in s.pascolo:
		if campo < 0 and s.edificabile(i) and not s.campi.has(i):
			campo = i
	s.campi.append(campo)
	s.concime = 0.0
	var resa_prima := s._resa(campo)
	s._pascola({campo: true})
	controlla(is_equal_approx(s.cibo_animali, s.capi * SimVillaggio.CIBO_ANNO_CAPO) and s.cibo_animali > 0.0, "ogni capo dà cibo ogni anno (%.0f da %.0f capi)" % [s.cibo_animali, s.capi])
	controlla(s.concime > 0.0 and s.concime <= SimVillaggio.CONCIME_MASSIMO + 0.0001 and s._resa(campo) > resa_prima * 1.01, "il letame fa rendere di più i campi (+%d%%)" % roundi(s.concime * 100.0))
	controlla(s.maggese.is_empty() and s.stanchezza.is_empty() and s.fattore_stanchezza(campo) == 1.0, "niente più maggese né campi stanchi")
	# Togli: via il pascolo, i campi restano.
	s.togli_pascolo([s.px_di(campo)])
	controlla(not s.pascolo.has(campo) and s.campi.has(campo), "l'opzione Togli toglie il pascolo e lascia il campo")
	# Il pascolo tiene aperte le radure.
	var radura := -1
	for i in s.pascolo:
		if radura < 0 and s.bosco_in_piedi(i):
			radura = i
	if radura >= 0:
		s.tagliati[radura] = s.anno - SimVillaggio.ANNI_RICRESCITA - 5
		controlla(not s.bosco_in_piedi(radura), "dove si pascola il bosco tagliato non ricresce")
	# Stranieri e scorta viva.
	var capi_prima := s.capi
	s._accogli(4)
	controlla(is_equal_approx(s.capi, capi_prima + 4 * SimVillaggio.CAPI_PER_STRANIERO), "gli stranieri accolti portano i loro animali")
	s.capi = 40.0
	s.cibo = -1000.0
	s.campi = []
	s.fonti = {"agricoltura": false, "caccia": false, "pesca": false}
	s.decisioni.clear()
	s.passo()
	controlla(s.ultimi_macellati > 0 and s.capi >= s.ultimi_macellati - 0.5 and s.cronaca.any(func(e: Dictionary) -> bool: return String(e["testo"]).contains("macellano")), "nell'annata cattiva si macellano gli animali (%d), fino a metà della mandria" % s.ultimi_macellati)
	# Troppi animali sui pendii: erosione.
	var e := SimVillaggio.new(d, 13)
	var sito_pendii := Vector2i(d.siti[2]["px"])
	e.fonda(sito_pendii)
	e.pop = 300.0
	e._aggiorna_tappa()
	var tutto: Array[Vector2i] = []
	for dy in range(-12, 13):
		for dx in range(-12, 13):
			tutto.append(sito_pendii + Vector2i(dx, dy))
	e.aggiungi_pascolo(tutto)
	e.capi = 5000.0
	e._pascola({})
	var pendii := 0
	for i in e.pascolo:
		if e._pendio(i):
			pendii += 1
	controlla(pendii == 0 or e.pascolo_eccessivo > 0.0, "la mandria piena sui pendii dà erosione (%d pixel in pendio, %.2f)" % [pendii, e.pascolo_eccessivo])


## Scorrerie e torre di avvistamento (decisioni di Fede del 26/11/2026).
func _verifica_scorrerie(d: MappaDati) -> void:
	var s := SimVillaggio.new(d, 17)
	var c := Vector2i(d.siti[0]["px"])
	s.fonda(c)
	var cm := s.mondo_di_px(c)
	s.capi = 60.0
	s.cibo = 400.0
	controlla(not s.scorrerie_aperte() and s.calcola_rischio_scorrerie()["p"] > 0.0, "prima della tappa dei 100 abitanti niente scorrerie")
	s.pop = 110.0
	s._aggiorna_tappa()
	s.decisioni.clear()
	controlla(s.scorrerie_aperte() and not s.sbloccato("pericolo") and not s.sbloccato("torre"), "dalla tappa del pascolo le scorrerie sono possibili; politica e torre aspettano i primi segni")
	# Rischio: più ricchezza ed esposizione, più rischio; più difesa, meno.
	var base := float(s.calcola_rischio_scorrerie()["p"])
	s.capi = 5.0
	s.cibo = 10.0
	var povero := float(s.calcola_rischio_scorrerie()["p"])
	controlla(povero < base * 0.6, "un villaggio povero attira meno scorrerie (%.4f contro %.4f)" % [povero, base])
	s.capi = 60.0
	s.cibo = 400.0
	s.casali = [s.lotto_da_mondo(cm.x + 600.0, cm.y), s.lotto_da_mondo(cm.x - 600.0, cm.y), s.lotto_da_mondo(cm.x, cm.y + 600.0)]
	# Dal 16/12/2026 contano solo i casali abitati (niente casali fantasma): una casa per casale.
	var case_casale_prima: Dictionary = s.case_casale.duplicate()
	for k in 3:
		s.case_casale[s.casali[k] + Vector2i(1, 0)] = k
	var sparso := float(s.calcola_rischio_scorrerie()["p"])
	s.case_casale = case_casale_prima
	controlla(sparso > base * 1.2, "i casali espongono di più (%.4f contro %.4f)" % [sparso, base])
	s.casali = []
	var dopo := s.anno
	# Dal 30/11/2026 notte la partita comincia al 4000 a.C.: le scorrerie sono già doppie da subito.
	s.anno = SimVillaggio.ANNO_SCORRERIE_FREQUENTI - 1
	var rare := float(s.calcola_rischio_scorrerie()["p"])
	s.anno = SimVillaggio.ANNO_SCORRERIE_FREQUENTI
	controlla(is_equal_approx(float(s.calcola_rischio_scorrerie()["p"]), rare * 2.0), "dal 3500 a.C. le scorrerie sono il doppio")
	s.anno = dopo
	controlla(base > 0.0005 and base < SimVillaggio.PROB_SCORRERIA, "rischio di un villaggio medio, ricco: %.4f l'anno (una ogni %d anni)" % [base, roundi(1.0 / base)])
	# Primi segni: ferma il gioco una volta (tutorial e scelta) e apre politica e torre.
	s._segni()
	var tipi: Array = s.decisioni.map(func(x: Dictionary) -> String: return x["tipo"])
	controlla(s.gia_segni and s.in_allerta() and "pericolo" in tipi and s.sbloccato("pericolo") and s.sbloccato("torre"), "i primi segni fermano il gioco e aprono politica e torre (%s)" % ", ".join(tipi))
	controlla(s.segni_punto.x >= 0 and s.segni_da != "" and s.avvisi.any(func(a: Dictionary) -> bool: return String(a["testo"]).contains(s.segni_da)), "i segni dicono da dove arriveranno, con un punto sulla mappa")
	for dec in s.decisioni.duplicate():
		s.scegli(dec["id"], "raccogliere" if dec["tipo"] == "pericolo" else "continua")
	controlla(s.politica("pericolo") == "raccogliere", "la scelta dei primi segni diventa la regola")
	# La scorreria arriva dopo 1–2 anni.
	var capi0 := s.capi
	var cibo0 := s.cibo
	var anni := 0
	while s.in_allerta() and anni < 5:
		s.decisioni.clear()
		s._scorrerie()
		anni += 1
	controlla(not s.in_allerta() and anni >= 1 and anni <= 2 and s.stat["scorrerie"] == 1, "la scorreria arriva 1–2 anni dopo i segni (%d)" % anni)
	controlla(s.capi < capi0 and s.cibo < cibo0, "si perdono animali e scorte (%d → %d capi, %d → %d cibo)" % [roundi(capi0), roundi(s.capi), roundi(cibo0), roundi(s.cibo)])
	controlla(s.memoria_scorrerie >= 99.0 and s.cause_di("Animali").any(func(x: String) -> bool: return x.contains("Scorreria del")), "la scorreria resta nella memoria e nei pannelli")
	# Le perdite: raccogliere dimezza, vegliare riduce, la torre riduce ancora.
	var perdite := {}
	for pol in ["avanti", "raccogliere", "vegliare"]:
		var somma := 0.0
		for k in 40:
			var t := SimVillaggio.new(d, 200 + k)
			t.fonda(c)
			t.pop = 110.0
			t._aggiorna_tappa()
			t.decisioni.clear()
			t.capi = 60.0
			t.cibo = 400.0
			t.gia_segni = true
			t.politiche["pericolo"] = pol
			t.segni_punto = cm + Vector2(300, 0)
			t.segni_da = "est"
			t._scorreria()
			somma += 400.0 - t.cibo
		perdite[pol] = somma / 40.0
	controlla(perdite["raccogliere"] < perdite["avanti"] * 0.65 and perdite["vegliare"] < perdite["avanti"] * 0.75, "raccogliere e vegliare riducono le perdite (cibo perso: %d, %d, %d)" % [roundi(perdite["avanti"]), roundi(perdite["raccogliere"]), roundi(perdite["vegliare"])])
	# Torre: ovunque entro 1200 m (Fede, 27/11/2026 sera), una sola; segni prima.
	var u := SimVillaggio.new(d, 19)
	u.fonda(c)
	u.legna = 40.0
	controlla(u.motivo_torre(cm + Vector2(200, 0)).contains("primi segni"), "la torre si apre con i primi segni di pericolo")
	u.gia_segni = true
	var alto := Vector2(-1, -1)
	for r in [200.0, 400.0, 600.0, 800.0, 1000.0]:
		for k in 24:
			var w: Vector2 = cm + Vector2.from_angle(TAU * k / 24.0) * r
			var q := u.px_da_mondo(w.x, w.y)
			var m := u.motivo_torre(w)
			if alto.x < 0 and m == "":
				alto = w
	controlla(alto.x >= 0, "attorno al sito 1 c'è un posto per la torre")
	var piano := Vector2(-1, -1)
	for r in [200.0, 400.0, 600.0, 800.0, 1000.0]:
		for k in 24:
			var w: Vector2 = cm + Vector2.from_angle(TAU * k / 24.0) * r
			if piano.x < 0 and u.motivo_torre(w) == "" and u.rilievo(u.px_da_mondo(w.x, w.y)) < SimVillaggio.RILIEVO_TORRE:
				piano = w
	controlla(piano.x >= 0, "la torre si fa anche in piano")
	controlla(u.motivo_torre(cm + Vector2(1500, 0)) != "", "la torre va vicino al villaggio")
	controlla(u.costruisci_torre(alto) == "" and u.cantiere_torre == SimVillaggio.ANNI_CANTIERE_TORRE and is_equal_approx(u.legna, 32.0), "la torre costa 8 di legna e due anni di cantiere")
	controlla(u.motivo_torre(alto + Vector2(40, 0)).contains("c'è già"), "una torre sola")
	u.cantiere_torre = 0
	u.pop = 110.0
	u._aggiorna_tappa()
	var anni_torre := []
	for k in 20:
		u.decisioni.clear()
		u.segni_tra = -1
		u._segni()
		anni_torre.append(u.segni_tra)
	controlla(anni_torre.min() >= 2 and anni_torre.max() <= 3, "con la torre i segni arrivano 2–3 anni prima")
	controlla(u.demolisci(alto, 20.0)["torre"] and u.torre.x < 0, "la torre si demolisce")
	# Memoria della paura: dopo una scorreria le case nuove nascono più vicine al centro.
	var media := func(sim: SimVillaggio) -> float:
		var tot := 0.0
		for l in sim.case:
			tot += sim.centro_lotto(l).distance_to(sim.mondo_di_px(sim.centro))
		return tot / maxf(sim.case.size(), 1.0)
	var calmo := SimVillaggio.new(d, 23)
	calmo.fonda(c)
	calmo.pop = 200.0
	calmo.legna = 500.0
	calmo.disponi_case(true)
	var impaurito := SimVillaggio.new(d, 23)
	impaurito.fonda(c)
	impaurito.memoria_scorrerie = 100.0
	impaurito.pop = 200.0
	impaurito.legna = 500.0
	impaurito.disponi_case(true)
	controlla(media.call(impaurito) < media.call(calmo), "dopo una scorreria l'abitato si stringe (%d m contro %d m dal centro)" % [roundi(media.call(impaurito)), roundi(media.call(calmo))])


## Sentieri che diventano strade (voce 5, decisioni di Fede del 26/11/2026).
func _verifica_strade(d: MappaDati) -> void:
	var s := SimVillaggio.new(d, 29)
	var c := Vector2i(d.siti[0]["px"])
	s.fonda(c)
	s.decisioni.clear()
	var cm := s.mondo_di_px(c)
	# Un sentiero di 800 m verso est e una legnaia in fondo (o i campi in fondo).
	var fine := c
	for k in range(20, 0, -1):
		var q := c + Vector2i(k, 0)
		if s.motivo_sentiero(c, q) == "":
			fine = q
			break
	controlla(fine != c and s.traccia_sentiero_da(c, fine) == "", "un sentiero dal centro verso est (%d m)" % roundi(s.mondo_di_px(fine).distance_to(cm)))
	var lontani: Array[Vector2i] = []
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			lontani.append(fine + Vector2i(dx, dy))
	# Campi lontani messi a mano (oltre il contado di un villaggio appena fondato).
	for q in lontani:
		s.campi.append(s.px(q))
	s.pop = 200.0
	s._aggiorna_traffico()
	var t: Array = s.tratti_sentiero[0]
	var tr: Array = s.traffico_tratto(t)
	controlla(float(tr[0]) > 0.0, "chi lavora lontano passa sul sentiero (%d persone l'anno)" % roundi(float(tr[0])))
	controlla(s.strade.is_empty(), "prima della tappa dei 250 abitanti nessuna strada")
	s.tappa = SimVillaggio.tappa_di("strade")
	s.decisioni.clear()
	s.anni_battuto.clear()
	var anni := 0
	while s.strade.is_empty() and anni < 40:
		s.pop = 300.0
		s._aggiorna_traffico()
		anni += 1
	controlla(not s.strade.is_empty() and anni == SimVillaggio.ANNI_STRADA, "un tratto battuto per %d anni diventa strada (%d)" % [SimVillaggio.ANNI_STRADA, anni])
	controlla(s.avvisi.any(func(a: Dictionary) -> bool: return String(a["testo"]).contains("strada")), "una notifica dice che un sentiero è diventato strada")
	controlla(not s.pixel_strada.is_empty(), "la strada ha i suoi punti sulla mappa")
	# Resta, anche se il traffico cala.
	s.pop = 5.0
	s.campi.clear()
	for k in 5:
		s._aggiorna_traffico()
	controlla(not s.strade.is_empty(), "la strada resta anche se il traffico cala")
	for q in lontani:
		s.campi.append(s.px(q))
	# Accesso: i campi vicini alla strada rendono di più.
	var vicino: int = s.campi[0]
	s._firma_serviti = -1
	s._aggiorna_campi_serviti()
	controlla(s._campi_strada.has(vicino), "i campi vicini alla strada sono serviti dalla strada")
	# Le case crescono anche lungo la strada.
	var u := SimVillaggio.new(d, 29)
	u.fonda(c)
	u.traccia_sentiero_da(c, fine)
	u.strade[SimVillaggio.chiave_tratto(u.tratti_sentiero[0])] = u.anno
	u.tappa = SimVillaggio.tappa_di("strade")
	u._aggiorna_strade()
	u.pop = 300.0
	u.legna = 2000.0
	u.disponi_case(true)
	var lontane := u.case.filter(func(l: Vector2i) -> bool: return u.centro_lotto(l).distance_to(cm) > 250.0)
	controlla(not lontane.is_empty(), "le case crescono anche lungo la strada (%d oltre 250 m)" % lontane.size())
	# Le figure seguono la rete.
	var giro := u.percorso_rete(cm + Vector2(0, 20), u.mondo_di_px(fine) + Vector2(0, 30))
	controlla(giro.size() >= 2, "chi va lontano cammina lungo il sentiero (%d tappe)" % giro.size())
	controlla(u.percorso_rete(cm, cm + Vector2(60, 0)).is_empty(), "chi va vicino va dritto")
	# Una strada si toglie solo demolendola.
	var m := u.mondo_di_px(fine)
	u.demolisci(m, 60.0)
	controlla(not u.pixel_strada.has(u.px(fine)) and not u.pixel_strada.is_empty(), "demolendo si toglie il pezzo di strada")


## Passo elastico ed evento soglia 1 (voce 6, regole approvate da Fede il 26/11/2026).
func _verifica_soglia(d: MappaDati) -> void:
	var s := SimVillaggio.new(d, 41)
	var c := Vector2i(d.siti[0]["px"])
	s.fonda(c)
	s.decisioni.clear()
	controlla(s.anni_per_passo() == 1, "nei primi secoli un anno per passo")
	s.anno = SimVillaggio.ANNO_DECENNI - 1
	s.tappa = SimVillaggio.tappa_di("casali")
	s.passo()
	while s.in_attesa():
		s.scegli(s.decisioni[0]["id"], s.decisioni[0]["opzioni"][0]["id"])
	controlla(s.anni_per_passo() == 1 and s.decenni, "dal %s, con il territorio, il villaggio è radicato e il tempo resta un anno per passo" % SimVillaggio.anno_testo(SimVillaggio.ANNO_DECENNI))
	var t := SimVillaggio.new(d, 41)
	t.fonda(c)
	t.decisioni.clear()
	t.anno = SimVillaggio.ANNO_DECENNI
	t._aggiorna_decenni()
	controlla(not t.decenni, "un villaggio senza la tappa Territorio resta ad anni")
	t.anno = SimVillaggio.ANNO_DECENNI_COMUNQUE
	t._aggiorna_decenni()
	controlla(t.decenni, "dal %s comunque a decenni" % SimVillaggio.anno_testo(SimVillaggio.ANNO_DECENNI_COMUNQUE))
	# Presagi del metallo e scelta.
	s.anno = SimVillaggio.ANNO_PRESAGI_SOGLIA
	s.pop = 700.0
	var anni := 0
	while not s.decisioni.any(func(x: Dictionary) -> bool: return x["tipo"] == "soglia") and anni < 1000:
		s.pop = 700.0
		s.cibo = 5000.0
		s.passo()
		while s.in_attesa() and s.decisioni[0]["tipo"] != "soglia":
			s.scegli(s.decisioni[0]["id"], s.decisioni[0]["opzioni"][0]["id"])
		anni += 1
	controlla(s.presagi_soglia >= 2, "prima dell'evento arrivano i presagi del metallo (%d)" % s.presagi_soglia)
	var dec: Array = s.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "soglia")
	controlla(not dec.is_empty() and s.anno >= SimVillaggio.ANNO_SOGLIA, "con il territorio pieno, dal 3000 a.C. arriva l'evento soglia (%s)" % SimVillaggio.anno_testo(s.anno))
	if not dec.is_empty():
		s.identita["terra"] = 0.8
		s.identita["decide"] = -0.4
		s.disuguaglianza = 0.6
		s.scegli(dec[0]["id"], "aprirsi")
	controlla(s.epoca == 2 and not s.finito and s.soglia_scelta == "aprirsi" and s.primo_governo == "Casa dominante", "raccolto alle famiglie e disuguaglianza alta: Casa dominante (%s), e comincia l'epoca 2" % s.primo_governo)
	controlla(s.tecnica_corrente >= 1 and float(s.identita["apertura"]) > 0.3, "arriva l'aratro e la città nasce aperta")
	var fine: Array = s.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "epoca")
	controlla(not fine.is_empty() and String(fine[0]["testo"]).contains("Casa dominante") and String(fine[0]["testo"]).contains("abitanti"), "il riepilogo del villaggio dice il primo governo")
	_verifica_fabbro(s, d)
	_verifica_recinto(d, c)
	_verifica_eminenti(d, c)
	_verifica_tappe_epoca2(d, c)
	_verifica_governo(d, c)
	_verifica_attrazione(d, c)
	_verifica_opere_abitato(d, c)
	_verifica_vie_bronzo(d, c)
	_verifica_capo_guerra(d, c)
	_verifica_terramare(d, c)
	_verifica_condizioni_campi(d, c)
	_verifica_ferro(d, c)
	_verifica_soglia2(d, c)
	s.identita["terra"] = -0.6
	s.disuguaglianza = 0.1
	s.consenso["anziani"] = 70.0
	controlla(s.governo_da_identita() == "Comunità", "raccolto in comune, poca disuguaglianza, anziani contenti: Comunità")
	s.consenso["anziani"] = 30.0
	controlla(s.governo_da_identita() == "Consiglio dei clan", "raccolto in comune ma anziani scontenti: Consiglio dei clan")
	s.identita["terra"] = 0.5
	s.disuguaglianza = 0.05
	controlla(s.governo_da_identita() == "Consiglio dei clan", "raccolto alle famiglie con poca disuguaglianza: Consiglio dei clan")
	# Ritmo dei presagi (Fede, 26/11/2026): a decenni più radi, con il sacerdote scontento più fitti.
	var r1 := SimVillaggio.new(d, 41)
	r1.fonda(c)
	var anni_prima: Array = r1.ritmo_presagi()
	r1.decenni = true
	var anni_dopo: Array = r1.ritmo_presagi()
	controlla(int(anni_dopo[0]) >= 4 * int(anni_prima[0]) and float(anni_dopo[1]) < float(anni_prima[1]), "a decenni i presagi si allentano (almeno %d anni fra uno e l'altro)" % int(anni_dopo[0]))
	r1.sacerdote_attivo = true
	r1.consenso["sacerdote"] = 30.0
	var scontento: Array = r1.ritmo_presagi()
	controlla(int(scontento[0]) < int(anni_dopo[0]) and float(scontento[1]) > float(anni_dopo[1]), "con il sacerdote scontento i presagi tornano più fitti (%d anni)" % int(scontento[0]))
	# Al 1800 a.C. l'evento arriva comunque.
	var u := SimVillaggio.new(d, 41)
	u.fonda(c)
	u.decisioni.clear()
	u.presagi_soglia = 3
	u.anno = SimVillaggio.ANNO_SOGLIA_COMUNQUE
	u.pop = 80.0
	u._soglia()
	controlla(u.decisioni.any(func(x: Dictionary) -> bool: return x["tipo"] == "soglia"), "al 1800 a.C. l'evento arriva anche a un villaggio piccolo")
	var v := SimVillaggio.new(d, 41)
	v.fonda(c)
	v.decisioni.clear()
	var msg := v.prova_soglia()
	controlla(v.decisioni.any(func(x: Dictionary) -> bool: return x["tipo"] == "soglia") and v.anno == SimVillaggio.ANNO_SOGLIA and v.decenni, "Prova: Metallo porta subito all'evento (%s)" % msg)


## Epoca 2, l'officina del fabbro (decisioni di Fede del 27/11/2026; scheda in epoca2-proposte § 2b).
func _verifica_fabbro(s: SimVillaggio, d: MappaDati) -> void:
	while s.in_attesa():
		s.scegli(s.decisioni[0]["id"], s.decisioni[0]["opzioni"][0]["id"])
	controlla(s.sbloccato("officina") and s._tutorial_visti.has("fabbro"), "con l'epoca 2 si sblocca l'officina del fabbro, con la sua scheda di tutorial")
	var c := s.mondo_di_px(s.centro)
	s.legna = 0.0
	var punto := Vector2.ZERO
	for k in 40:
		var a := k * 0.7
		var w := c + Vector2(cos(a), sin(a)) * (60.0 + k * 6.0)
		s.legna = 100.0
		if s.motivo_officina(w) == "":
			punto = w
			break
	controlla(punto != Vector2.ZERO, "c'è un posto per l'officina vicino al villaggio")
	s.legna = 5.0
	s.ultima_legna = 3.0
	controlla(s.motivo_officina(punto).contains("legna"), "senza legna l'officina non si costruisce")
	s.ultima_legna = 40.0
	s.legna = 0.0
	controlla(s.motivo_officina(punto) == "", "con la scorta vuota l'officina si paga con il taglio dell'anno")
	s.legna = 200.0
	controlla(s.costruisci_officina(punto) == "" and int(s.officine[0]["cantiere"]) == SimVillaggio.ANNI_CANTIERE_OFFICINA, "l'officina si costruisce in %d anni" % SimVillaggio.ANNI_CANTIERE_OFFICINA)
	controlla(s.motivo_officina(c + Vector2(30, 0)).contains("c'è già"), "ne basta una")
	s.case = s.case.filter(func(l: Vector2i) -> bool: return s.centro_lotto(l).distance_to(s.officine[0]["punto"]) >= SimVillaggio.DISTANZA_FUOCO)
	# Il carbone viene dagli scarti delle legnaie: ne serve una al lavoro.
	var caso_l := RandomNumberGenerator.new()
	caso_l.seed = 5
	s.legnaie = []
	AiutiGiocatori.costruisci_legnaia(s, caso_l, 1.0)
	controlla(not s.legnaie.is_empty(), "c'è una legnaia per gli scarti del carbone")
	var prima_att := s.attrezzi
	var g := 0
	while g < 40 and not s.finito:
		s.legna = 200.0
		s.cibo = 5000.0
		s.pop = 600.0
		s.passo()
		while s.in_attesa():
			s.scegli(s.decisioni[0]["id"], s.decisioni[0]["opzioni"][0]["id"])
		g += 1
	controlla(s.officina_pronta(s.officine[0]) and s.attrezzi > prima_att + 0.3 and s.armi < 0.01, "il fabbro forgia attrezzi: salgono (%d%%), le armi no" % roundi(s.attrezzi * 100.0))
	controlla(s.carbone_anno > 0.0 and s.lavoro_fabbro > 0.5, "la fornace brucia gli scarti del taglio (%.1f l'anno), il fabbro lavora (%d%%)" % [s.carbone_anno, roundi(s.lavoro_fabbro * 100.0)])
	var cause := " ".join(s.cause_di("Cibo"))
	controlla(cause.contains("attrezzi"), "il pannello del Cibo dice degli attrezzi del fabbro")
	s.scegli_lavoro_officina(0, "armi")
	var att := s.attrezzi
	g = 0
	while g < 40 and not s.finito:
		s.legna = 200.0
		s.cibo = 5000.0
		s.pop = 600.0
		s.passo()
		while s.in_attesa():
			s.scegli(s.decisioni[0]["id"], s.decisioni[0]["opzioni"][0]["id"])
		g += 1
	controlla(s.armi > 0.3 and s.attrezzi < att, "con le armi salgono le armi (%d%%) e gli attrezzi si consumano (%d%%)" % [roundi(s.armi * 100.0), roundi(s.attrezzi * 100.0)])
	# Isolati: poco metallo, il fabbro lavora a metà.
	var iso := SimVillaggio.new(d, 41)
	iso.epoca = 2
	iso.soglia_scelta = "isolarsi"
	iso.fondato = true
	iso.officine = [{"punto": c, "cantiere": 0, "lavoro": "attrezzi"}]
	iso.legna = 200.0
	iso.ultima_legna = 100.0
	iso.metallo = 0.0
	for k in 30:
		iso._lavora_officine()
	controlla(iso.lavoro_fabbro < 0.5, "isolati, il metallo è poco e il fabbro lavora a metà (%d%%)" % roundi(iso.lavoro_fabbro * 100.0))
	# Il forno vicino alle case.
	controlla(iso.case_vicine_al_forno(c).size() == iso.case.filter(func(l: Vector2i) -> bool: return iso.centro_lotto(l).distance_to(c) < SimVillaggio.DISTANZA_FUOCO).size(), "le case a meno di %d m dal forno sono a rischio" % roundi(SimVillaggio.DISTANZA_FUOCO))
	# Fine del prototipo dell'epoca 2.
	s.anno = SimVillaggio.ANNO_FINE_EPOCA2
	s.decisioni.clear()
	s.passo()
	var d2: Array = s.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "soglia2")
	controlla(d2.size() == 1 and d2[0]["opzioni"].size() == 3 and not s.finito, "al 700 a.C. arriva comunque la domanda della cittadinanza")
	if d2.size() == 1:
		s.scegli(d2[0]["id"], "tutti")
	controlla(s.finito and s.governo_citta == "Assemblea dei cittadini" and s.decisioni.any(func(x: Dictionary) -> bool: return x["tipo"] == "fine"), "cittadinanza a tutti: assemblea dei cittadini, poi il riepilogo e la fine")


## Epoca 2, il recinto e le zone dell'abitato (decisioni di Fede del 27/11/2026).
## Epoca 2, famiglie eminenti e comuni (decisioni di Fede del 27/11/2026, era-origini.md § 6).
## Il governo conta e cambia (voce J.2, Fede 01/12/2026).
## L'evento soglia 2 (voce J.10).
func _verifica_soglia2(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 56)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.tappa_epoca2 = 3
	g.pop = 1000.0
	g.posti_zona = 800.0
	g.disponi_case(true)
	g.anno = -950
	controlla(not g.soglia2_pronta(), "prima del 900 a.C. la città non si dà le leggi")
	g.anno = -880
	controlla(g.quota_sinecismo() >= SimVillaggio.QUOTA_SOGLIA2 and g.soglia2_pronta(), "dal 900 a.C., con i casali entrati e la città grande, è il momento (quota %d%%)" % roundi(g.quota_sinecismo() * 100.0))
	g._prova_soglia2()
	var d2: Array = g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "soglia2")
	controlla(d2.size() == 1, "la domanda della cittadinanza ferma il gioco")
	g.primo_governo = "Casa dominante"
	g.consenso["sacerdote"] = 70.0
	controlla(g.forma_citta("grandi") == "Capo sacro della città" and g.forma_citta("antichi") == "Consiglio delle grandi famiglie", "con la Casa dominante e il sacerdote contento, alle grandi famiglie nasce il capo sacro")
	g.primo_governo = "Comunità"
	controlla(g.forma_citta("antichi") == "Assemblea dei cittadini" and g.forma_citta("grandi") == "Consiglio delle grandi famiglie", "con la Comunità l'antica residenza pende verso l'assemblea")
	var umore_c := float(g.bonus["famiglie"])
	g.scegli(d2[0]["id"], "grandi")
	controlla(g.finito and g.cittadinanza == "grandi" and float(g.bonus["famiglie"]) < umore_c, "alle grandi famiglie: le comuni escluse si scontentano, e il prototipo finisce")
	var fine: Array = g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "fine")
	controlla(fine.size() == 1 and String(fine[0]["testo"]).contains("Antichità"), "il riepilogo dice cosa la città porta nell'Antichità")


## L'età del Ferro (voce J.9).
func _verifica_ferro(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 55)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.tappa_epoca2 = 2
	g.anno = -1000
	g.pop = 500.0
	g.disponi_case(true)
	controlla(not g.ferro() and g.fattore_armi_ferro() == 1.0, "prima dell'età del ferro niente ferro")
	g.tappa_epoca2 = 3
	controlla(g.ferro() and g.fattore_armi_ferro() > 1.0 and g.fattore_attrezzi_ferro() > 1.0, "con il ferro armi e attrezzi rendono di più")
	# La casa del capo: famiglie eminenti e un capo al comando.
	g.famiglie_divise = true
	var lotti: Array = g.case.slice(0, 3)
	for k in lotti.size():
		g.eminenti[lotti[k]] = -1500 + k * 10
	controlla(g.lotto_casa_del_capo().x == -99999, "senza capo né Casa dominante, niente casa del capo")
	var umore_e := g.obiettivo_eminenti()
	g.difesa_scelta = "capo"
	g.capo_dal = g.anno
	controlla(g.lotto_casa_del_capo() == lotti[0], "con un capo al comando la famiglia eminente più antica abita la casa del capo")
	controlla(g.obiettivo_eminenti() > umore_e, "la casa del capo dà prestigio alle eminenti")
	g.difesa_scelta = ""
	g.capo_dal = 0
	# Le necropoli.
	for t in SimVillaggio.ANNI_NECROPOLI * 2 + 2:
		g.anno += 1
		g._lavora_ferro()
	controlla(g.tumuli.size() >= 1, "con il ferro muoiono i capi delle famiglie eminenti e nascono i tumuli (%d)" % g.tumuli.size())
	# Gli abitati vicini.
	g.anno = SimVillaggio.ANNO_UNIONI
	for l in range(-12, 13):
		for m in range(-12, 13):
			g.zona_abitato[g.lotto_da_mondo(g.mondo_di_px(g.centro).x, g.mondo_di_px(g.centro).y) + Vector2i(l, m)] = true
	g.decisioni.clear()
	for t in 40:
		g.anno += 1
		g._lavora_ferro()
		if g.decisioni.any(func(x: Dictionary) -> bool: return x["tipo"] == "unione"):
			break
	var dec: Array = g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "unione")
	controlla(dec.size() == 1, "dall'850 a.C. gli abitati vicini chiedono di unirsi")
	if dec.size() == 1:
		var pop_prima := g.pop
		g.scegli(dec[0]["id"], "accogliere")
		controlla(g.unioni == 1 and g.pop > pop_prima and g.posti_attratti >= SimVillaggio.ABITANTI_UNIONE, "accoglierli porta famiglie nelle zone dell'abitato")


## Il ciclo della terra e il crollo (voce J.8).
func _verifica_condizioni_campi(d: MappaDati, sito: Vector2i) -> void:
	# Revisione R.1 (Fede, 16/12/2026): il campo non si stanca e rende secondo le condizioni.
	controlla(not SimVillaggio.POLITICHE.has("maggese") and not SimVillaggio.POLITICHE.has("mandria"), "niente più maggese né mandrie contenute tra le politiche")
	var g := SimVillaggio.new(d, 54)
	g.fonda(sito)
	g.decisioni.clear()
	g.tappa = SimVillaggio.TAPPE.size() - 1
	var vicino := -1
	var lontano := -1
	for r in range(3, 30):
		for k in 8:
			var q := g.centro + Vector2i(roundi(r * cos(k * PI / 4.0)), roundi(r * sin(k * PI / 4.0)))
			var i := g.px(q)
			if not g.edificabile(i) or g.campi.has(i):
				continue
			if vicino < 0 and r <= 4:
				vicino = i
			elif lontano < 0 and r >= 16:
				lontano = i
	controlla(vicino >= 0 and lontano >= 0, "due campi di prova, uno vicino e uno lontano")
	if vicino < 0 or lontano < 0:
		return
	g.campi.append(vicino)
	g.campi.append(lontano)
	var lv := g.livello_campo(vicino)
	controlla(lv >= 1 and lv <= 4 and g.condizioni_campo(vicino).size() >= 5, "ogni campo ha un livello da 1 a 4 (%d) e le sue condizioni" % lv)
	# Il granaio a portata.
	var prima := g.resa_normale(vicino)
	g.granaio = g.mondo_di_px(g.centro)
	var dopo := g.resa_normale(vicino)
	controlla(g.fattore_granaio(vicino) > 1.0 and g.fattore_granaio(lontano) == 1.0 and dopo > prima, "il granaio a portata fa rendere i campi vicini, non quelli lontani")
	# Il letame del pascolo vicino.
	g.pascolo[g.px(g.px_di(vicino) + Vector2i(1, 0))] = true
	g.capi = 20.0
	g.portata_capi = 40.0
	g._pascola({})
	controlla(g.concime > 0.0 and g.fattore_letame(vicino) > 1.0 and g.fattore_letame(lontano) == 1.0, "il letame concima solo i campi vicini al pascolo (+%d%%)" % roundi(g.concime * 100.0))
	controlla(g.livello_campo(vicino) >= lv, "con granaio e letame il livello del campo non scende (%d → %d)" % [lv, g.livello_campo(vicino)])
	# Il campo non si stanca: cento anni di raccolti, stessa resa normale.
	var r0 := g.resa_normale(vicino)
	for t in 100:
		g.anno += 1
	controlla(is_equal_approx(g.resa_normale(vicino), r0), "un campo non si stanca con gli anni")
	# Le case con i livelli (revisione R.1, Fede 16/12/2026).
	g.pop = 200.0
	g.disponi_case(true)
	var casa := Vector2i(-99999, -99999)
	for l in g.case:
		if g.livello_possibile(l) >= 2:
			casa = l
			break
	controlla(casa.x > -99999, "una casa con acqua e via vicine (%d case)" % g.case.size())
	if casa.x == -99999:
		return
	g.legittimita = 60.0
	g.legna = 1000.0
	g.livello_case = {}
	g._anni_verso = {}
	for t in SimVillaggio.ANNI_SALITA:
		g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 2, "con acqua e via la casa sale al livello 2 in %d anni" % SimVillaggio.ANNI_SALITA)
	g.livello_case = {}
	g._anni_verso = {}
	g.legittimita = 20.0
	for t in SimVillaggio.ANNI_SALITA + 2:
		g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 1, "con il consenso basso le case non salgono")
	g.legittimita = 60.0
	g.luogo_sacro = Vector2(-1, -1)
	g.livello_case = {casa: 4}
	for t in SimVillaggio.ANNI_DISCESA:
		g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 3, "senza le condizioni la casa scende di un livello in %d anni" % SimVillaggio.ANNI_DISCESA)
	controlla(not g.condizioni_casa(casa).is_empty() and g.nome_livello_casa(casa) == "agiata", "la casa dice il suo livello e le sue condizioni")
	g.epoca = 2
	g.eminenti[casa] = g.anno
	g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 4 and g.nome_livello_casa(casa) == "eminente", "nell'abitato le famiglie eminenti sono le case al livello 4")
	g.eminenti.erase(casa)
	g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 3, "chi perde il rango torna al livello 3")
	# Revisione R.2 (Fede, 16/12/2026): senza legna le case non salgono, ma non scendono.
	g.epoca = 1
	g.livello_case = {}
	g._anni_verso = {}
	g.legna = 0.0
	for t in SimVillaggio.ANNI_SALITA + 2:
		g._aggiorna_livelli_case()
	controlla(g.livello_casa(casa) == 1, "con la catasta vuota le case non salgono")
	g.legna = 1000.0
	g.siccita = 2
	controlla(g._causa_fame(0.0).contains("siccità") and g._rimedio_fame(g._causa_fame(0.0)) != "", "la fame dice la sua causa e il rimedio")
	g.siccita = 0


## Terramare: recinto del bestiame, campi a strisce, suolo che sale (voce J.7).
func _verifica_terramare(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 53)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g.legna = 1000.0
	var c := g.mondo_di_px(g.centro)
	var dove := Vector2(-1, -1)
	for r in [200.0, 300.0, 400.0]:
		for k in 12:
			if dove.x < 0 and g.motivo_recinto_bestiame(c + Vector2.from_angle(k * TAU / 12.0) * r) == "Il recinto del bestiame arriva con le terramare.":
				dove = c + Vector2.from_angle(k * TAU / 12.0) * r
	controlla(dove.x >= 0, "il recinto del bestiame aspetta le terramare")
	var resa_prima := g.resa_tecnica(1)
	g.tappa_epoca2 = 2
	controlla(g.resa_tecnica(1) > resa_prima and g.resa_tecnica(0) == SimVillaggio.RESA_TECNICA[0], "dalle terramare i campi arati a strisce rendono di più (la zappa no)")
	var messo := false
	for r in [200.0, 300.0, 400.0, 500.0]:
		for k in 12:
			if not messo:
				messo = g.costruisci_recinto_bestiame(c + Vector2.from_angle(k * TAU / 12.0) * r) == ""
	controlla(messo, "il recinto del bestiame si costruisce su quattro lotti")
	var umore_e := g.obiettivo_eminenti()
	for t in SimVillaggio.ANNI_CANTIERE_RECINTO_BESTIAME:
		g._lavora_terramare()
	g.capi = 10.0
	g._pascola({})
	var portata := g.portata_capi
	g.recinto_bestiame = Vector2(-1, -1)
	g._pascola({})
	controlla(g.recinto_bestiame.x < 0 and portata >= g.portata_capi + SimVillaggio.CAPI_RECINTO_BESTIAME - 0.1, "il recinto del bestiame fa posto a 30 capi in più")
	g.recinto_bestiame = c + Vector2(400, 400)
	controlla(g.obiettivo_eminenti() > umore_e, "le eminenti ne traggono prestigio")
	# Il suolo che sale: serve il recinto finito con le case dentro.
	var anello: Array = []
	for k in 12:
		anello.append(c + Vector2(260, 0).rotated(TAU * k / 12.0))
	g.scorrerie_epoca2 = 1
	g.traccia_recinto(anello)
	g.recinto_fatti = g.recinto_tratti
	g.pop = 400.0
	g.disponi_case(true)
	g.legna = 1000.0
	for t in SimVillaggio.ANNI_STRATO * 6 + 1:
		g.anno += 1
		g._lavora_terramare()
	controlla(g.strati_abitato >= 5 and g.legna < 1000.0, "il suolo dell'abitato sale di uno strato ogni %d anni (%d strati)" % [SimVillaggio.ANNI_STRATO, g.strati_abitato])
	controlla(g.malus_strati() > 0.0, "troppi strati senza pozzi: le case si ammalano di più")


## Capo di guerra (voce J.6).
func _verifica_capo_guerra(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 51)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g.cibo = 1000.0
	g.capi = 40
	g.pop = 300.0
	g.disponi_case(true)
	g.segni_punto = g.mondo_di_px(g.centro) + Vector2(500, 0)
	g._scorreria()
	controlla(g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "capo_guerra").is_empty(), "una scorreria sola non basta per chiedere un capo")
	g.anno += 10
	g.segni_punto = g.mondo_di_px(g.centro) + Vector2(500, 0)
	var cibo_prima := g.cibo
	g._scorreria()
	var perso_senza := cibo_prima - g.cibo
	var dec: Array = g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "capo_guerra")
	controlla(dec.size() == 1 and dec[0]["opzioni"].size() == 3, "alla seconda scorreria dell'abitato le famiglie chiedono un capo (tre risposte)")
	var umore_e := g.obiettivo_eminenti()
	var umore_c := g.obiettivo_comuni()
	g.scegli(dec[0]["id"], "capo")
	controlla(g.capo_al_comando() and g.fattore_difesa() < 1.0, "affidato il comando: le scorrerie fanno meno danno")
	controlla(g.obiettivo_eminenti() > umore_e and g.obiettivo_comuni() < umore_c, "con il capo le eminenti sono più contente, le comuni meno")
	g.anno += 5
	g.segni_punto = g.mondo_di_px(g.centro) + Vector2(500, 0)
	cibo_prima = g.cibo
	g.rng_scorrerie.seed = 3
	g._scorreria()
	controlla(g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "capo_guerra").is_empty(), "con il capo al comando non si chiede di nuovo")
	g._aggiorna_identita()
	var decide_presto := float(g.identita_verso["decide"])
	# Comando lungo: le scorrerie continuano, il capo muore e lascia il tumulo, il potere scivola.
	for t in SimVillaggio.ANNI_CAPO_POCHI + 5:
		g.anno += 1
		if t % 30 == 0:
			g.ultima_scorreria = {"anno": g.anno}
		g._lavora_capo()
	g._aggiorna_identita()
	controlla(g.capo_al_comando() and g.capi_morti >= 2 and not g.tumuli.is_empty(), "un comando lungo: i capi muoiono e lasciano i tumuli (%d)" % g.tumuli.size())
	controlla(not g.dentro_recinto(g.tumuli[0]) if not g.tumuli.is_empty() else false, "il tumulo sta fuori dal recinto")
	controlla(float(g.identita_verso["decide"]) < decide_presto, "dopo tanti anni di comando il potere va ai pochi")
	# La pace: il capo depone il comando.
	g.ultima_scorreria = {"anno": g.anno}
	for t in SimVillaggio.ANNI_PACE_CAPO + 1:
		g.anno += 1
		g._lavora_capo()
	controlla(not g.capo_al_comando(), "dopo una lunga pace il capo depone il comando")
	# Difendersi insieme e pagare i predoni.
	var h := SimVillaggio.new(d, 52)
	h.fonda(sito)
	h.epoca = 2
	h.cibo = 1000.0
	h._applica_capo("insieme")
	controlla(h.fattore_difesa() < 1.0 and not h.capo_al_comando(), "difendersi insieme: meno danni, nessun capo")
	h.ultima_scorreria = {"anno": h.anno}
	h.anno += SimVillaggio.ANNI_PACE_CAPO
	h._lavora_capo()
	controlla(h.difesa_scelta == "", "dopo una lunga pace finiscono anche i turni di guardia")
	var p_prima := float(h.calcola_rischio_scorrerie()["p"])
	h._applica_capo("tributo")
	controlla(h.cibo < 1000.0 and float(h.calcola_rischio_scorrerie()["p"]) < p_prima * 0.5, "pagare i predoni: scorte in meno, scorrerie quasi ferme")
	h.anno += SimVillaggio.ANNI_TRIBUTO
	h._lavora_capo()
	controlla(h.difesa_scelta == "", "il tributo finisce")


## Ponte, approdo, scambio al guado e mercanti (voce J.5).
func _verifica_vie_bronzo(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 49)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.soglia_scelta = "aprirsi"
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g.legna = 1000.0
	# Un sentiero dal centro che passa un torrente: il primo dritto che ne trova uno.
	var guado := -1
	var fine := Vector2i(-1, -1)
	for r in [6, 8, 10, 12, 14]:
		for k in 16:
			var f := g.centro + Vector2i(roundi(cos(k * TAU / 16.0) * r), roundi(sin(k * TAU / 16.0) * r))
			if g.motivo_sentiero(g.centro, f) != "":
				continue
			for q in g.punti_tratto(g.centro, f):
				if g.e_torrente(g.px(q)) and SimVillaggio.cheb(q, g.centro) > 1 and q != f:
					guado = g.px(q)
					break
			if guado >= 0:
				fine = f
				break
		if guado >= 0:
			break
	if guado < 0:
		print("(nessun torrente vicino al centro su questo sito: prova del ponte saltata)")
	else:
		g.traccia_sentiero_da(g.centro, fine)
		controlla(g.guadi().has(guado) and g.oltre_guado().has(g.px(fine)), "il sentiero passa un guado: il tratto oltre è oltre il guado")
		var punto := g.mondo_di_px(g.px_di(guado))
		controlla(g.motivo_ponte(punto) != "", "il ponte aspetta l'età del bronzo")
		g.tappa_epoca2 = 1
		controlla(g.motivo_ponte(punto + Vector2(400, 400)) != "", "il ponte va solo sul guado di un sentiero")
		controlla(g.costruisci_ponte(punto) == "" and g.legna == 1000.0 - SimVillaggio.COSTO_PONTE, "il ponte si costruisce sul guado")
		controlla(g.oltre_guado().has(g.px(fine)), "il ponte in cantiere non serve ancora")
		for t in SimVillaggio.ANNI_CANTIERE_PONTE:
			g._lavora_vie_bronzo()
		controlla(not g.guadi().has(guado) and not g.oltre_guado().has(g.px(fine)), "finito il ponte, le terre oltre il torrente sono vicine")
	g.tappa_epoca2 = 1
	# Approdo: solo da un capanno sul fiume.
	var sul_fiume := {}
	var sul_torrente := {}
	var c0 := g.mondo_di_px(g.centro)
	for r in [200.0, 400.0, 600.0, 800.0, 1000.0]:
		for k in 24:
			var w: Vector2 = c0 + Vector2.from_angle(k * TAU / 24.0) * r
			var posa := g.posa_capanno(w)
			if String(posa.get("motivo", "x")) != "":
				continue
			if posa["acqua"] == "fiume" and sul_fiume.is_empty():
				sul_fiume = posa
			elif posa["acqua"] == "torrente" and sul_torrente.is_empty():
				sul_torrente = posa
	if sul_fiume.is_empty():
		# Nessun capanno possibile sul fiume vicino al centro: un capanno finto sulla riva del fiume.
		for y in range(0, g.n, 2):
			for x in range(1, g.n - 1):
				if sul_fiume.is_empty() and g.dati.tipo[g.px(Vector2i(x, y))] == MappaDati.FIUME and g.dati.tipo[g.px(Vector2i(x - 1, y))] == MappaDati.TERRA:
					sul_fiume = {"punto": g.mondo_di_px(Vector2i(x - 1, y)), "verso": Vector2.RIGHT, "acqua": "fiume"}
	if sul_fiume.is_empty():
		print("(nessun fiume sulla mappa: prova dell'approdo saltata)")
	else:
		g.capanni.append({"punto": sul_fiume["punto"], "verso": sul_fiume["verso"], "acqua": "fiume", "cantiere": 0})
		if not sul_torrente.is_empty():
			g.capanni.append({"punto": sul_torrente["punto"], "verso": sul_torrente["verso"], "acqua": "torrente", "cantiere": 0})
			controlla(g.motivo_approdo(sul_torrente["punto"]) != "", "niente approdo sui torrenti")
		var metallo_prima := g.fattore_metallo_vie()
		controlla(g.costruisci_approdo(sul_fiume["punto"]) == "", "l'approdo si fa al capanno sul fiume")
		for t in SimVillaggio.ANNI_CANTIERE_APPRODO:
			g._lavora_vie_bronzo()
		controlla(g.approdi_pronti() == 1 and g.fattore_metallo_vie() > metallo_prima, "l'approdo finito porta più metallo")
	# Scambio: vicino a un ponte o a un approdo, solo per chi si è aperto.
	var porte_s := g.porte_dello_scambio()
	if porte_s.is_empty():
		print("(né ponte né approdo: prova dello scambio saltata)")
	else:
		var q: Vector2 = porte_s[0]
		var messo := false
		var rischio := float(g.calcola_rischio_scorrerie()["p"])
		var att := g.attrattiva()
		for r in [60.0, 100.0, 140.0, 180.0]:
			for k in 12:
				if not messo and g.motivo_scambio(q + Vector2.from_angle(k * TAU / 12.0) * r) == "":
					g.soglia_scelta = "isolarsi"
					controlla(g.motivo_scambio(q + Vector2.from_angle(k * TAU / 12.0) * r) != "", "chi è rimasto isolato non fa lo scambio")
					g.soglia_scelta = "aprirsi"
					messo = g.costruisci_scambio(q + Vector2.from_angle(k * TAU / 12.0) * r) == ""
		controlla(messo, "lo scambio si costruisce vicino al ponte o all'approdo")
		if messo:
			var f_prima := g.fattore_metallo_vie()
			for t in SimVillaggio.ANNI_CANTIERE_SCAMBIO:
				g._lavora_vie_bronzo()
			controlla(g.scambio_pronto() and g.fattore_metallo_vie() >= f_prima * SimVillaggio.METALLO_SCAMBIO - 0.01, "lo scambio porta tre volte il metallo")
			controlla(float(g.calcola_rischio_scorrerie()["p"]) > rischio and g.attrattiva() > att, "e più scorrerie, ma attira i casali")
	# Mercanti di passaggio per chi è rimasto isolato.
	var m := SimVillaggio.new(d, 50)
	m.fonda(sito)
	m.decisioni.clear()
	m.epoca = 2
	m.soglia_scelta = "isolarsi"
	m.tappa_epoca2 = 1
	m.cibo = 1000.0
	m.metallo = 0.0
	for t in 60:
		m.anno += 1
		m._lavora_vie_bronzo()
		if m.in_attesa():
			break
	var dec: Dictionary = m.decisioni[0] if not m.decisioni.is_empty() else {}
	controlla(not dec.is_empty() and dec["tipo"] == "mercanti", "chi è isolato riceve i mercanti di passaggio entro 60 anni")
	if not dec.is_empty():
		m.scegli(dec["id"], "scambiare")
		controlla(m.metallo > 0.0 and m.cibo < 1000.0, "scambiare: cibo per metallo")


## Pozzo, granaio comune e santuario (voce J.4).
func _verifica_opere_abitato(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 48)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g.legna = 1000.0
	var c := g.mondo_di_px(g.centro)
	controlla(not g.sbloccato("pozzo") and g.motivo_pozzo(c + Vector2(80, 0)) != "", "il pozzo arriva con le zone dell'abitato")
	# Un recinto finito attorno al centro.
	var anello: Array = []
	for k in 12:
		anello.append(c + Vector2(260, 0).rotated(TAU * k / 12.0))
	g.scorrerie_epoca2 = 1
	var m_r := g.traccia_recinto(anello)
	g.recinto_fatti = g.recinto_tratti
	controlla(m_r == "" and g.recinto_pronto() and g.sbloccato("pozzo") and g.sbloccato("granaio_comune"), "con il recinto finito si aprono pozzo e granaio comune %s" % m_r)
	g.pop = 400.0
	g.disponi_case(true)
	var dentro := g.case_dentro()
	g.legna = 1000.0
	# Pozzo.
	var m := ""
	var messo := false
	for prova in [Vector2(60, 60), Vector2(-60, 60), Vector2(60, -60), Vector2(-60, -60), Vector2(100, 0), Vector2(-100, 0)]:
		m = g.costruisci_pozzo(c + prova)
		if m == "":
			messo = true
			break
	controlla(messo and g.pozzi.size() == 1 and g.legna == 1000.0 - SimVillaggio.COSTO_POZZO, "il pozzo si costruisce su quattro lotti (%d case dentro) %s" % [dentro, m])
	var vicino: Vector2 = g.pozzi[0]["punto"] + Vector2(40, 0)
	controlla(g.motivo_pozzo(vicino) != "", "due pozzi non stanno troppo vicini")
	var sopra: Vector2 = g.pozzi[0]["punto"] + Vector2(20, 20)
	controlla(g.motivo_granaio_comune(sopra) != "" and g.motivo_luogo_sacro(sopra) != "" and g.motivo_legnaia(sopra) != "", "due edifici non si sovrappongono")
	controlla(g.copertura_pozzi() == 0.0, "il pozzo in cantiere non serve ancora")
	for t in SimVillaggio.ANNI_CANTIERE_POZZO:
		g._lavora_opere_abitato()
	g.disponi_case(true)
	var cop := g.copertura_pozzi()
	controlla(int(g.pozzi[0]["cantiere"]) <= 0 and cop > 0.0, "finito, il pozzo serve le case fitte attorno (%d%%)" % roundi(cop * 100.0))
	# Granaio comune: dentro il recinto.
	controlla(g.motivo_granaio_comune(c + Vector2(600, 0)) != "", "il granaio comune non va fuori dal recinto")
	messo = false
	for prova in [Vector2(-100, -100), Vector2(100, 100), Vector2(-100, 100), Vector2(100, -100), Vector2(0, 140), Vector2(0, -140)]:
		if g.costruisci_granaio_comune(c + prova) == "":
			messo = true
			break
	controlla(messo and g.granaio_comune.x >= 0 and not g.granaio_comune_pronto(), "il granaio comune si costruisce dentro il recinto")
	var att := g.attrattiva()
	var umore_c := g.obiettivo_comuni()
	var umore_e := g.obiettivo_eminenti()
	for t in SimVillaggio.ANNI_CANTIERE_GRANAIO_COMUNE:
		g._lavora_opere_abitato()
	controlla(g.granaio_comune_pronto() and g.attrattiva() > att, "finito, il granaio comune attira i casali")
	controlla(g.obiettivo_comuni() > umore_c and g.obiettivo_eminenti() < umore_e, "chiavi alle comuni: comuni contente, eminenti meno")
	g.scegli_chiavi_granaio("eminenti")
	controlla(g.obiettivo_comuni() < umore_c and g.obiettivo_eminenti() > umore_e, "chiavi alle eminenti: il contrario")
	g._aggiorna_identita()
	var verso_pochi := float(g.identita_verso["decide"])
	g.scegli_chiavi_granaio("comuni")
	g._aggiorna_identita()
	controlla(float(g.identita_verso["decide"]) > verso_pochi, "chi tiene le chiavi spinge l'identità (decide)")
	# Santuario: sul luogo sacro, dall'età del bronzo.
	g.luogo_sacro = c + Vector2(-200, 0)
	g.cantiere_luogo_sacro = 0
	controlla(not g.sbloccato("santuario") and g.motivo_santuario(g.luogo_sacro) != "", "il santuario aspetta l'età del bronzo")
	g.tappa_epoca2 = 1
	controlla(g.motivo_santuario(g.luogo_sacro + Vector2(200, 0)) != "", "il santuario si alza solo sul luogo sacro")
	var sac := g.obiettivo_sacerdote()
	att = g.attrattiva()
	controlla(g.costruisci_santuario(g.luogo_sacro) == "" and g.santuario and not g.santuario_pronto(), "il santuario si comincia sul luogo sacro")
	for t in SimVillaggio.ANNI_CANTIERE_SANTUARIO:
		g._lavora_opere_abitato()
	controlla(g.santuario_pronto() and g.obiettivo_sacerdote() > sac and g.attrattiva() > att, "finito, il santuario fa contento il sacerdote e attira")
	var esito := g.demolisci(g.luogo_sacro, 10.0)
	controlla(esito.get("luogo_sacro", false) and not g.santuario, "demolito il luogo sacro, se ne va anche il santuario")


## Il villaggio che attira (voce J.3): i casali chiedono di entrare e, se c'è posto, entrano.
func _verifica_attrazione(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 47)
	g.fonda(sito)
	g.epoca = 2
	g.tappa = SimVillaggio.TAPPE.size() - 1
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g.pop = 420.0
	g.legna = 100000.0
	g.disponi_case(true)
	controlla(g.sbloccato("casali") and g.casali_vivi().size() >= 2, "ci sono casali nel contado (%d)" % g.casali_vivi().size())
	var k0: int = g.casali_vivi()[0]
	var bassa := g.spinta_casale(k0)
	g.ultima_scorreria = {"anno": g.anno}
	g.primo_governo = "Consiglio dei clan"
	g.granaio = g.mondo_di_px(g.centro) + Vector2(60, 0)
	g.cantiere_granaio = 0
	var alta := g.spinta_casale(k0)
	controlla(bassa < SimVillaggio.SOGLIA_ATTRAZIONE and alta >= SimVillaggio.SOGLIA_ATTRAZIONE, "la paura delle scorrerie, il granaio e il consiglio alzano la spinta a entrare (%d → %d)" % [roundi(bassa), roundi(alta)])
	# Senza zone dell'abitato nessuno entra.
	g._attira_casali()
	controlla(g.casali_entrati.is_empty(), "senza zone dell'abitato i casali restano fuori")
	# Una zona piccola: il casale chiede e aspetta, le comuni si spazientiscono.
	var l0 := g.lotto_da_mondo(g.mondo_di_px(g.centro).x, g.mondo_di_px(g.centro).y)
	g.zona_abitato[l0 + Vector2i(3, 3)] = true
	var umore := g.obiettivo_comuni()
	g._attira_casali()
	controlla(g.casali_entrati.is_empty() and g.casale_in_attesa >= 0 and g.obiettivo_comuni() < umore, "se non c'è posto il casale aspetta e le comuni si spazientiscono")
	controlla(not g.avvisi.is_empty() and String(g.avvisi[-1]["testo"]).contains("chiede di entrare"), "arriva l'avviso della richiesta")
	controlla(g.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] != "tutorial").is_empty(), "la richiesta non ferma il gioco")
	# Una zona grande: il casale entra, le sue case restano vuote quando i posti si aprono.
	for y in range(-10, 11):
		for x in range(-10, 11):
			g.zona_abitato[l0 + Vector2i(x, y)] = true
	var fuori_prima := g.abitanti_casali()
	g._attira_casali()
	controlla(g.casali_entrati.size() >= 1 and g.posti_attratti > 0.0 and g.casale_in_attesa < 0, "con posto nelle zone il casale entra (%d posti)" % roundi(g.posti_attratti))
	var entrato: int = g.casali_entrati.keys()[0]
	for t in 10:
		g.anno += 1
		g._lavora_recinto()
		g.disponi_case(true)
	controlla(g.case_del_casale(entrato) == 0 and g.abitanti_casali() < fuori_prima, "le famiglie entrano: il casale si svuota (%d abitanti fuori, prima %d)" % [roundi(g.abitanti_casali()), roundi(fuori_prima)])
	controlla(not g.casali_vivi().has(entrato), "il casale entrato non si riempie di nuovo")
	controlla(g.quota_sinecismo() > 0.0, "la quota delle famiglie entrate cresce (%d%%)" % roundi(g.quota_sinecismo() * 100.0))


func _verifica_governo(d: MappaDati, sito: Vector2i) -> void:
	var g := SimVillaggio.new(d, 46)
	g.fonda(sito)
	g.decisioni.clear()
	g.epoca = 2
	g.primo_governo = "Comunità"
	g.anno = SimVillaggio.ANNO_INIZIO + 999
	controlla(g.umore_comuni_governo() > 0.0 and g.fattore_armi_governo() < 1.0 and g.opere_rapide("comune") and not g.opere_rapide("capi"), "Comunità: comuni più contente, armi più deboli, opere comuni più rapide")
	g.primo_governo = "Casa dominante"
	controlla(g.umore_comuni_governo() < 0.0 and g.fattore_armi_governo() == 1.0 and g.opere_rapide("capi"), "Casa dominante: comuni scontente, officina più rapida")
	# Deriva: con la terra alle famiglie e tanta disuguaglianza la Comunità scivola verso la Casa dominante.
	g.primo_governo = "Comunità"
	g.identita["terra"] = 1.0
	g.disuguaglianza = 1.0
	var verso := g.governo_da_identita()
	g.anno = SimVillaggio.ANNO_INIZIO + 1000
	g._deriva_governo()
	controlla(verso != "Comunità" and g.governo_verso == verso and g.primo_governo == "Comunità", "la spinta delle regole si vede: si scivola verso %s" % verso)
	g.anno += 50
	g._deriva_governo()
	controlla(g.primo_governo == "Comunità" and g.anni_al_cambio_governo() == 50, "dopo 50 anni non è ancora cambiato (mancano %d anni)" % g.anni_al_cambio_governo())
	g.anno += 50
	g._deriva_governo()
	controlla(g.primo_governo == verso and g.cambi_governo == 1 and String(g.cronaca[0]["testo"]).begins_with("Il governo cambia"), "se la spinta dura un secolo il governo cambia (%s), senza pause" % g.primo_governo)
	controlla(g.decisioni.is_empty(), "il cambio di governo non ferma il gioco")


## Tappe dell'epoca 2 (voce J.1, Fede 01/12/2026: il ritmo dalle tappe storiche).
func _verifica_tappe_epoca2(d: MappaDati, sito: Vector2i) -> void:
	var r := SimVillaggio.new(d, 43)
	r.fonda(sito)
	r.decisioni.clear()
	r.anno = -2999
	r._aggiorna_tappa()
	controlla(r.tappa_epoca2 == -1 and r.nome_tappa() == String(SimVillaggio.TAPPE[r.tappa]["nome"]), "nel villaggio niente tappe dell'epoca 2")
	r.epoca = 2
	r._aggiorna_tappa()
	controlla(r.tappa_epoca2 == 0 and r.nome_tappa() == "Abitato", "con il metallo la prima tappa dell'abitato (%s)" % r.nome_tappa())
	r.anno = -2300
	r._aggiorna_tappa()
	var cronaca_ok := String(r.cronaca[0]["testo"]).begins_with("Nuova tappa: età del bronzo")
	var avviso_bronzo: Array = r.decisioni.filter(func(x: Dictionary) -> bool: return x["tipo"] == "nuove_tecnologie")
	controlla(r.tappa_epoca2 == 1 and cronaca_ok and avviso_bronzo.size() == 1 and r.sbloccato("santuario"), "al 2300 a.C. l'età del bronzo, in cronaca, con l'avviso del santuario")
	r.decisioni.clear()
	r.anno = -1650
	r._aggiorna_tappa()
	controlla(r.tappa_epoca2 == 1 and r.prossima_tappa_epoca2().find("recinto") >= 0, "le terramare aspettano il recinto finito (%s)" % r.prossima_tappa_epoca2())
	r.anno = -1350
	r._aggiorna_tappa()
	controlla(r.tappa_epoca2 == 2, "senza recinto arrivano comunque 300 anni dopo")
	r.anno = -950
	r._aggiorna_tappa()
	controlla(r.tappa_epoca2 == 3 and r.prossima_tappa_epoca2() == "", "al 950 a.C. l'età del ferro, l'ultima")
	# Avviso delle tecnologie di una tappa (Fede, 01/12/2026): ferma il gioco e chiede il tutorial.
	var w := SimVillaggio.new(d, 45)
	w.fonda(sito)
	w.decisioni.clear()
	w.epoca = 2
	w.annuncia_tecnologie(["fabbro", "aratro"], "Età del bronzo", "Prova.")
	var dec: Dictionary = w.decisioni[0] if not w.decisioni.is_empty() else {}
	controlla(not dec.is_empty() and dec["tipo"] == "nuove_tecnologie" and String(dec["testo"]).find("Vuoi seguire il tutorial?") >= 0 and w.tutorial_in_attesa(), "una tappa che apre strumenti ferma il gioco con l'avviso e la domanda del tutorial")
	w.scegli(dec["id"], "no")
	controlla(w.decisioni.is_empty() and not w.tutorial_attivi and w._tutorial_visti.has("fabbro"), "con «scopro da solo» nessuna seconda scheda")
	w._tutorial_visti.clear()
	w.annuncia_tecnologie(["fabbro"], "Età del bronzo")
	w.scegli(w.decisioni[0]["id"], "si")
	controlla(w.tutorial_attivi and w.guida.has("fabbro"), "con «guidami» parte il tutorial guidato")
	var q := SimVillaggio.new(d, 44)
	q.fonda(sito)
	q.decisioni.clear()
	q.epoca = 2
	q.anno = -2999
	q._aggiorna_tappa()
	var m := q.prova_tappa_epoca2()
	controlla(q.tappa_epoca2 == 1 and q.anno == -2300, "Prova › Tappa salta alla prossima tappa dell'abitato (%s)" % m)


func _verifica_eminenti(d: MappaDati, sito: Vector2i) -> void:
	var r := SimVillaggio.new(d, 41)
	r.fonda(sito)
	r.decisioni.clear()
	var c := r.mondo_di_px(r.centro)
	var cl := r.lotto_da_mondo(c.x, c.y)
	r.case = []
	for i in 6:
		for j in 4:
			r.case.append(cl + Vector2i(i - 3, j - 2))
	for l in r.case:
		r.prestigio_case[l] = 1.0
	# Nel villaggio, anche con il prestigio concentrato, nessuna divisione.
	r.prestigio_case[r.case[0]] = 100.0
	r._aggiorna_eminenti()
	controlla(not r.famiglie_divise and r.eminenti.is_empty(), "nel villaggio le famiglie non si dividono")
	r._aggiorna_prestigio()
	controlla(r.prestigio_case.size() == r.case.size() and r.prestigio_case.values().max() == 0.0, "nel villaggio il prestigio resta a zero: conta dall'epoca 2")
	r.epoca = 2
	r.primo_governo = "Consiglio dei clan"
	# Revisione R.1 (16/12/2026): eminenti sono le case al livello 4, con tutte le condizioni. Qui le
	# hanno tutte: pozzo, luogo sacro, granaio, una strada e lo scambio al centro.
	r.pozzi = [{"punto": c, "cantiere": 0}]
	r.luogo_sacro = c
	r.granaio = c
	r.scambio = c
	r.pixel_strada[r.px(r.centro)] = true
	controlla(r.case.all(func(x: Vector2i) -> bool: return r.livello_possibile(x) == 4), "le case attorno al centro hanno tutto quello che serve al livello 4")
	r._aggiorna_prestigio()
	controlla(r.prestigio_case.values().max() > r.prestigio_case.values().min(), "dall'epoca 2 il prestigio cresce, più vicino al focolare")
	for l in r.case:
		r.prestigio_case[l] = 1.0
	r._aggiorna_eminenti()
	controlla(not r.famiglie_divise and absf(r.quota_prestigio - 4.0 / 24.0) < 0.01, "nell'epoca 2, con il prestigio diviso alla pari, nessuna divisione (quota %d%%)" % roundi(r.quota_prestigio * 100.0))
	# Prestigio concentrato ma appena nato (i primi anni dell'epoca 2): ancora nessuna divisione.
	for l in r.case:
		r.prestigio_case[l] = 0.05
	for k in 4:
		r.prestigio_case[r.case[k]] = 0.5
	r._aggiorna_eminenti()
	controlla(not r.famiglie_divise and r.quota_prestigio > SimVillaggio.SOGLIA_DIVISIONE, "con il prestigio concentrato ma di pochi anni le famiglie non si dividono ancora (quota %d%%)" % roundi(r.quota_prestigio * 100.0))
	for l in r.case:
		r.prestigio_case[l] = 1.0
	for k in 4:
		r.prestigio_case[r.case[k]] = 6.0
	r._aggiorna_eminenti()
	var tetto := r.tetto_eminenti()
	controlla(r.famiglie_divise and r.eminenti.size() >= 2 and r.eminenti.size() <= tetto and r._tutorial_visti.has("eminenti"), "il sesto più alto tiene più del 35%%: le famiglie si dividono (%d eminenti su %d case, tetto %d) con la sua scheda" % [r.eminenti.size(), r.case.size(), tetto])
	controlla(r.eminente(r.case[0]) and not r.eminente(r.case[10]), "diventano eminenti le case con più prestigio")
	var pesi := r.pesi_consenso()
	var quota_case := float(r.eminenti.size()) / r.case.size()
	controlla(absf(float(pesi["anziani"]) + float(pesi["famiglie"]) + float(pesi["sacerdote"]) - 1.0) < 0.001 and float(pesi["anziani"]) / (1.0 - float(pesi["sacerdote"])) > 2.5 * quota_case, "le eminenti pesano tre volte: %d%% del consenso con il %d%% delle case" % [roundi(float(pesi["anziani"]) * 100.0), roundi(quota_case * 100.0)])
	r.primo_governo = "Casa dominante"
	var pesi_casa := float(r.pesi_consenso()["anziani"])
	r.primo_governo = "Comunità"
	controlla(pesi_casa > float(r.pesi_consenso()["anziani"]), "con la Casa dominante le eminenti pesano di più che con la Comunità")
	r.primo_governo = "Consiglio dei clan"
	# Gli umori delle case: la media di ogni gruppo è il suo consenso.
	r.consenso["anziani"] = 62.0
	r.consenso["famiglie"] = 44.0
	var umori := r.umore_famiglie()
	var somme := [0.0, 0.0]
	var quante := [0, 0]
	for l in umori:
		var g := 0 if r.eminente(l) else 1
		somme[g] += float(umori[l][0])
		quante[g] += 1
	controlla(absf(somme[0] / quante[0] - 62.0) < 1.0 and absf(somme[1] / quante[1] - 44.0) < 1.0, "l'umore medio delle eminenti è il loro consenso, quello delle comuni il loro")
	# Cosa vogliono: il raccolto alle famiglie piace alle eminenti e pesa alle comuni.
	r.politiche["raccolto"] = "comune"
	var em_comune := r.obiettivo_eminenti()
	var co_comune := r.obiettivo_comuni()
	r.politiche["raccolto"] = "famiglie"
	controlla(r.obiettivo_eminenti() > em_comune and r.obiettivo_comuni() < co_comune, "il raccolto alle famiglie piace alle eminenti, non alle comuni")
	r.armi = 0.0
	var em_senza := r.obiettivo_eminenti()
	r.armi = 1.0
	r.attrezzi = 0.0
	var co_senza := r.obiettivo_comuni()
	r.attrezzi = 1.0
	controlla(r.obiettivo_eminenti() > em_senza and r.obiettivo_comuni() > co_senza, "le armi piacciono alle eminenti, gli attrezzi alle comuni")
	# Nuove eminenti col tempo, fino al tetto; chi perde la casa perde il rango.
	var prima := r.eminenti.size()
	r.anno += SimVillaggio.ANNI_NUOVA_EMINENTE
	r._aggiorna_eminenti()
	controlla(r.eminenti.size() == mini(prima + 1, tetto), "dopo %d anni, se il prestigio resta concentrato, sale un'altra famiglia (%d)" % [SimVillaggio.ANNI_NUOVA_EMINENTE, r.eminenti.size()])
	var persa: Vector2i = r.case[0]
	r.case.erase(persa)
	r.prestigio_case.erase(persa)
	r._aggiorna_eminenti()
	controlla(not r.eminente(persa), "chi perde la casa non è più eminente")
	# Comuni scontente: al recinto vanno un anno sì e uno no.
	r.consenso["famiglie"] = 30.0
	controlla(r.comuni_svogliate(), "sotto 40 le comuni sono svogliate")
	var t := SimVillaggio.new(d, 41)
	t.fonda(sito)
	t.decisioni.clear()
	t.epoca = 2
	t.anno_epoca2 = t.anno
	t.pop = 400.0
	t.anno += SimVillaggio.ANNI_SBLOCCO_RECINTO
	var ct := t.mondo_di_px(t.centro)
	t.traccia_recinto([ct + Vector2(-200, -200), ct + Vector2(200, -200), ct + Vector2(200, 200), ct + Vector2(-200, 200)])
	t.famiglie_divise = true
	t.consenso["famiglie"] = 30.0
	t.legna = 1000.0
	t.ultima_legna = 0.0
	var fatti := 0
	for k in 4:
		t._lavora_recinto()
		t.anno += 1
	fatti = t.recinto_fatti
	controlla(fatti == 2 * SimVillaggio.TRATTI_ANNO, "con le comuni scontente il recinto va a metà (%d tratti in 4 anni)" % fatti)


func _verifica_recinto(d: MappaDati, sito: Vector2i) -> void:
	var r := SimVillaggio.new(d, 41)
	r.fonda(sito)
	r.decisioni.clear()
	r.epoca = 2
	r.anno_epoca2 = r.anno
	r.pop = 400.0
	controlla(not r.sbloccato("recinto"), "all'inizio dell'epoca 2 il recinto non c'è ancora")
	r.anno += SimVillaggio.ANNI_SBLOCCO_RECINTO
	controlla(r.sbloccato("recinto") and not r.sbloccato("abitato"), "cento anni dopo il fabbro il recinto si sblocca (le zone ancora no)")
	var c := r.mondo_di_px(r.centro)
	var quadrato: Array = [c + Vector2(-200, -200), c + Vector2(200, -200), c + Vector2(200, 200), c + Vector2(-200, 200)]
	controlla(r.motivo_recinto([c + Vector2(-200, -200), c + Vector2(200, 200), c + Vector2(200, -200), c + Vector2(-200, 200)], true).contains("incrociarsi"), "il recinto non può incrociarsi")
	controlla(r.motivo_recinto([c, c + Vector2(40, 0), c + Vector2(0, 40)], true).contains("ettaro"), "dentro ci vuole almeno un ettaro")
	var m := r.motivo_recinto(quadrato, true)
	if m != "":
		print("   (recinto di prova: %s)" % m)
	controlla(r.traccia_recinto(quadrato) == "" and r.recinto_tratti == 160 and r.sbloccato("abitato"), "un recinto di 1600 m: 160 tratti, e si aprono le zone")
	controlla(r.porte.size() >= 1, "almeno una porta (%d)" % r.porte.size())
	r.legna = 1000.0
	r.ultima_legna = 0.0
	r._lavora_recinto()
	controlla(r.recinto_fatti == SimVillaggio.TRATTI_ANNO and is_equal_approx(r.legna, 1000.0 - SimVillaggio.TRATTI_ANNO * SimVillaggio.COSTO_TRATTO), "10 tratti l'anno, 3 di legna l'uno")
	controlla(not r.dentro_recinto(c), "finché non è finito il recinto non protegge")
	r.primo_governo = "Comunità"
	r._lavora_recinto()
	controlla(r.recinto_fatti == SimVillaggio.TRATTI_ANNO + SimVillaggio.TRATTI_ANNO_COMUNITA, "con la Comunità 15 tratti l'anno")
	r.legna = 0.0
	r.ultima_legna = 0.0
	var prima := r.recinto_fatti
	r._lavora_recinto()
	controlla(r.recinto_fatti == prima, "senza legna il cantiere si ferma")
	r.recinto_fatti = r.recinto_tratti
	controlla(r.recinto_pronto() and r.dentro_recinto(c) and not r.dentro_recinto(c + Vector2(400, 0)), "finito, il centro è dentro e fuori resta fuori")
	# Le case dentro non bruciano: case solo dentro il recinto, oltre i margini dell'abitato.
	r.case = []
	for k in 8:
		r.case.append(r.lotto_da_mondo(c.x + 170.0, c.y - 160.0 + k * 40.0))
	r.segni_punto = c + Vector2(170, 0)
	var bruciate := int(r.stat["case_bruciate"])
	for k in 40:
		r.cibo = 500.0
		r._scorreria()
	controlla(int(r.stat["case_bruciate"]) == bruciate, "le scorrerie non bruciano le case dentro il recinto")
	controlla(r.scorrerie_epoca2 >= 40, "le scorrerie dell'epoca 2 si contano (sbloccano il recinto)")
	# Il granaio dentro: le scorte rubate scendono.
	r.granaio = c + Vector2(60, 0)
	r.cantiere_granaio = 0
	var rubato_dentro := 0.0
	for k in 40:
		r.cibo = 1000.0
		r._scorreria()
		rubato_dentro += 1000.0 - r.cibo
	r.recinto_fatti = 0
	var rubato_fuori := 0.0
	for k in 40:
		r.cibo = 1000.0
		r._scorreria()
		rubato_fuori += 1000.0 - r.cibo
	controlla(rubato_dentro < rubato_fuori * 0.5, "con il granaio dentro il recinto le razzie rubano meno scorte (%d contro %d)" % [roundi(rubato_dentro), roundi(rubato_fuori)])
	r.recinto_fatti = r.recinto_tratti
	# Zone dell'abitato: le case nuove nascono nella zona, prima dentro; lungo le vie.
	r.case = []
	r.case_casale = {}
	r.tappa = 0
	var lotti: Array = []
	for y in range(-12, 13):
		for x in range(-12, 13):
			lotti.append(r.lotto_da_mondo(c.x, c.y) + Vector2i(x, y))
	for y in range(-4, 5):
		for x in range(14, 23):
			lotti.append(r.lotto_da_mondo(c.x, c.y) + Vector2i(x, y))
	var messi := r.aggiungi_zona_abitato(lotti)
	controlla(messi > 200, "la zona dell'abitato si dipinge a lotti (%d)" % messi)
	r.pop = 300.0
	r.legna = 10000.0
	r.disponi_case(true)
	var dentro := r.case.filter(func(l: Vector2i) -> bool: return r.dentro_recinto(r.centro_lotto(l))).size()
	var in_zona := r.case.filter(func(l: Vector2i) -> bool: return r.zona_abitato.has(l)).size()
	controlla(in_zona == r.case.size() and dentro == r.case.size(), "le case nuove nascono nella zona, dentro il recinto (%d su %d)" % [dentro, r.case.size()])
	var nuova: Vector2i = r.case[0]
	controlla(r.casa_su_impalcato(nuova), "le case nuove dell'epoca 2 sono su impalcato")
	r.sentieri.append(r.px(r.px_da_mondo(c.x + 120.0, c.y + 120.0)))
	controlla(r.lotti_lungo_le_vie().size() > 0, "i lotti lungo le vie si riconoscono")
	controlla(r.togli_zona_abitato(lotti) == messi and r.zona_abitato.is_empty(), "la zona si toglie con Togli")
	# Demolire il recinto.
	var esito := r.demolisci(c + Vector2(200, 0), 10.0)
	controlla(esito.get("recinto", false) and not r.recinto_tracciato(), "Demolisci toglie il recinto")


func _gioca(sim: SimVillaggio, sito: Vector2i, scelta_presagi := "") -> Dictionary:
	_caso_giocatore.seed = 12345
	sim.fonda(sito)
	var minimo_pop := sim.pop
	var massimo_case := 0
	var case_sbagliate := 0
	while not sim.finito and sim.anno < SimVillaggio.ANNO_PROVE:
		while sim.in_attesa():
			var d: Dictionary = sim.decisioni[0]
			var o: String = d["opzioni"][0]["id"]
			if scelta_presagi != "" and d["tipo"] in ["sorgenti", "cometa"]:
				o = scelta_presagi
			sim.scegli(d["id"], o)
		if not sim.fondato:
			sim.fonda(sito)
		if sim.anno % 5 == 0:
			# Giocatore automatico: la zona agricola copre tutto il contado (che cresce con gli
			# abitanti); i campi li dissodano le famiglie.
			if sim.anno % 25 == 0 or sim.zona.is_empty():
				var tutta: Array[Vector2i] = []
				var r := sim.raggio_campi()
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						tutta.append(sim.centro + Vector2i(dx, dy))
				sim.aggiungi_zona(tutta)
			if sim.legnaie.is_empty() or (AiutiGiocatori.legna_scarsa(sim) and sim.legnaie.size() < 3):
				AiutiGiocatori.costruisci_legnaia(sim, _caso_giocatore, 0.8)
			if sim.granaio.x < 0 and sim.sbloccato("granaio") and sim.legna >= SimVillaggio.COSTO_GRANAIO:
				var c := sim.mondo_di_px(sim.centro)
				for prova in [Vector2(60, 0), Vector2(-60, 0), Vector2(0, 60), Vector2(0, -60), Vector2(100, 100)]:
					if sim.costruisci_granaio(c + prova) == "":
						break
		sim.passo()
		if sim.fondato:
			minimo_pop = minf(minimo_pop, sim.pop)
			massimo_case = maxi(massimo_case, sim.case.size())
			for l in sim.case:
				var w := sim.centro_lotto(l)
				if not sim.edificabile(sim.px(sim.px_da_mondo(w.x, w.y))):
					case_sbagliate += 1
	return {"pop": sim.pop, "minimo": minimo_pop, "case": massimo_case, "sbagliate": case_sbagliate, "abbandoni": sim.stat["abbandoni"], "carestie": sim.stat["carestie"] + int(sim.stat.get("flessioni", 0)), "piene": sim.stat["piene"], "scorrerie": sim.stat["scorrerie"]}


func _initialize() -> void:
	var d: MappaDati = load("res://mappe/pedecollinare/mappa.res")
	var sim := SimVillaggio.new(d, 7)
	# Valutazione dei siti.
	for s in d.siti:
		var v := sim.valuta_sito(Vector2i(s["px"]))
		print("   sito %d %s: acqua %s, fertilità %s, piena %s, difesa %s, aria %s" % [s["n"], s["nome"], v["acqua"][0], v["fertilita"][0], v["piena"][0], v["difesa"][0], v["aria"][0]])
	controlla(sim.valuta_sito(Vector2i(d.siti[0]["px"]))["sito"] != null, "la valutazione riconosce i siti della mappa")
	controlla(not sim.puo_fondare(Vector2i(45, 100)) or sim.edificabile(sim.px(Vector2i(45, 100))), "non si fonda sull'acqua")
	# Azioni.
	var t := SimVillaggio.new(d, 3)
	var c := Vector2i(d.siti[0]["px"])
	t.fonda(c)
	controlla(t.fondato and t.pop == 30.0 and t.case.size() == 6, "fondazione: 30 abitanti, 6 case (una ogni 5 abitanti) (%d)" % t.case.size())
	controlla(t.motivo_campo(c + Vector2i(60, 0)) != "", "un campo troppo lontano non si può fare")
	var lista: Array[Vector2i] = [c + Vector2i(3, 0), c + Vector2i(4, 0)]
	controlla(t.aggiungi_campi(lista) == 2 and t.campi.size() == 2, "due campi vicini al villaggio")
	# Limiti del villaggio (30/11/2026, Fede): niente sentieri che finiscono fuori dal contado, se non
	# a un edificio del villaggio (una legnaia lontana).
	controlla(t.traccia_sentiero(c + Vector2i(0, -30)) != "" and t.sentieri.is_empty(), "un sentiero di 1,2 km che finisce nel nulla non si traccia")
	t.legnaie.append({"punto": t.mondo_di_px(c + Vector2i(0, -30))})
	controlla(t.motivo_sentiero(c + Vector2i(0, -9), c + Vector2i(0, -30)) == "", "un sentiero dal contado a una legnaia lontana si traccia")
	controlla(t.motivo_sentiero(c + Vector2i(20, -20), c + Vector2i(0, -30)) != "", "ma deve partire dal contado, dalla rete o da un edificio")
	t.legnaie.pop_back()
	# Epoca 2 (Fede, 01/12/2026): sentieri oltre il contado, fino a OLTRE_CONTADO_SENTIERI, e il doppio dei km.
	t.epoca = 2
	controlla(t.motivo_sentiero(c + Vector2i(0, -9), c + Vector2i(0, -30)) == "" and t.max_sentiero() == 2 * SimVillaggio.MAX_SENTIERO, "dall'epoca 2 un sentiero esce dal contado verso la valle (%.0f m), con il doppio dei km" % t.raggio_sentieri())
	controlla(t.motivo_sentiero(c + Vector2i(0, -9), c + Vector2i(0, -50)) != "", "ma non oltre la linea tratteggiata")
	t.epoca = 1
	var sentiero := t.traccia_sentiero(c + Vector2i(0, -9))
	controlla(sentiero == "" and t.sentieri.size() == 9, "un sentiero di 360 m verso nord (%s)" % sentiero)
	# Contado (decisione di Fede): 400 m alla fondazione, cresce con gli abitanti fino a 800 m; i
	# sentieri non lo allargano ma rendono di più i campi che servono.
	controlla(is_equal_approx(t.raggio_contado(), 400.0) and t.motivo_campo(c + Vector2i(0, -10)) == "" and t.motivo_campo(c + Vector2i(0, -11)) != "", "contado di 400 m alla fondazione")
	controlla(t.motivo_campo(c + Vector2i(5, -28)) != "", "il sentiero non allarga il contado")
	var pop0 := t.pop
	t.pop = 130.0
	controlla(is_equal_approx(t.raggio_contado(), 800.0) and t.motivo_campo(c + Vector2i(0, -19)) == "", "con 130 abitanti il contado arriva a 800 m")
	t.pop = 1000.0
	controlla(is_equal_approx(t.raggio_contado(), 800.0), "il contado non supera 800 m (limite di cammino)")
	t.pop = pop0
	var lungo := c + Vector2i(1, -9)
	var lontano_dal_sentiero := c + Vector2i(9, -2)
	t.aggiungi_campi([lungo, lontano_dal_sentiero])
	controlla(t.servito(t.px(lungo)) and not t.servito(t.px(lontano_dal_sentiero)), "i campi lungo un sentiero collegato sono serviti, gli altri no")
	# Economia mista: caccia e pesca danno cibo; cacciando, la selvaggina cala.
	var r0 := t.risorse_attorno(c)
	controlla(r0["bosco"] > 0.0 and r0["acqua"] > 0.0, "attorno al sito ci sono boschi e acque (%d, %d)" % [roundi(r0["bosco"]), roundi(r0["acqua"])])
	var v := t.valuta_sito(c)
	controlla(v.has("bosco") and v.has("pesca"), "la valutazione del sito dice boschi e pesca: %s, %s" % [v["bosco"][0], v["pesca"][0]])
	# Indicatori di caccia e pesca (richiesta di Fede): offerta dell'anno e caccia eccessiva.
	t.decisioni.clear()
	t.avvisi.clear()
	# Selvaggina locale (decisione di Fede del 25/11/2026): si svuotano le scorte dei boschi attorno.
	for cb in t.celle_bosco:
		t.scorta_selvaggina[cb] = 0.2
	t.passo()
	var avvisato := t.avvisi.any(func(x: Dictionary) -> bool: return String(x["testo"]).begins_with("Si caccia troppo"))
	controlla(t.offerta_caccia > 0.0 and avvisato and not t.in_attesa(), "con poca selvaggina arriva la notifica \"si caccia troppo\", senza fermare il gioco")
	t.avvisi.clear()
	# Gli interruttori delle fonti sono tolti (revisione R.2, Fede 16/12/2026): restano tutte accese.
	controlla(not t.imposta_fonte("caccia", false) and t.fonti["caccia"], "le fonti di cibo non si spengono più")
	controlla(SimVillaggio.nome_luogo(0.8, true) == "ricca" and SimVillaggio.nome_luogo(0.1, false) == "scarso", "caccia e pesca si leggono a livelli: ricca, scarso")
	t.avvisi.clear()
	# Tappe (decisione di Fede del 25/11/2026): il granaio e la divisione del raccolto si aprono a 60
	# abitanti, e restano aperti anche se gli abitanti calano.
	controlla(t.tappa == 0 and not t.sbloccato("granaio") and t.motivo_granaio(t.mondo_di_px(c) + Vector2(60, 0)) != "" and not t.imposta_politica("raccolto", "famiglie"), "alla fondazione granaio e divisione del raccolto sono ancora chiusi")
	var pop_t := t.pop
	t.pop = 160.0
	t._aggiorna_tappa()
	t.pop = pop_t
	t._aggiorna_tappa()
	controlla(t.tappa == 3 and t.sbloccato("granaio") and t.sbloccato("stranieri") and not t.sbloccato("casali"), "le tappe raggiunte restano anche se gli abitanti calano")
	# Il granaio costa legna e si costruisce in qualche anno (decisione di Fede del 25/11/2026).
	t.legna = 0.0
	controlla(t.motivo_granaio(t.mondo_di_px(c) + Vector2(60, 0)) != "", "senza legna il granaio non si costruisce")
	t.legna = 45.0
	controlla(t.motivo_granaio(t.mondo_di_px(c) + Vector2(60, 0)) == "" and t.motivo_granaio(t.mondo_di_px(c) + Vector2(900, 0)) != "", "il granaio va vicino al centro (con %d di legna si può)" % roundi(t.legna))
	# Legnaia (decisione di Fede del 25/11/2026; legna rifatta il 26/11/2026 sera): senza legnaia non si
	# raccoglie legna; la legna da ardere si raccoglie senza abbattere; i tronchi vengono dagli alberi
	# abbattuti uno alla volta, dal più vicino, e il fronte del taglio avanza piano.
	controlla(is_equal_approx(SimVillaggio.valore_albero(0, 1.15), 72.0) and SimVillaggio.valore_albero(7, 1.15) < 8.0 and SimVillaggio.valore_albero(9, 1.15) == 0.0, "ogni albero ha il suo valore: quercia media 72 m³, arbusto poco, canne niente")
	var tl := SimVillaggio.new(d, 3)
	tl.fonda(Vector2i(d.siti[2]["px"]))
	tl.decisioni.clear()
	tl.passo()
	controlla(tl.legnaie.is_empty() and tl.ultima_legna == 0.0, "appena fondato, con la legna portata da casa, nessuno va ancora a far legna")
	var cg := RandomNumberGenerator.new()
	cg.seed = 5
	var legna_prima := tl.legna
	tl.legna = 0.0
	controlla(AiutiGiocatori.costruisci_legnaia(tl, cg, 1.0) and tl.legnaie.size() == 1, "si costruisce una legnaia vicino al bosco, anche senza legna (solo braccia)")
	tl.legna = legna_prima
	var l0: Dictionary = tl.legnaie[0]
	controlla((l0["celle"] as Array).size() > 100 and float(l0["celle"][0][0]) <= float(l0["celle"][-1][0]), "la legnaia conosce gli alberi attorno, dal più vicino (%d celle)" % (l0["celle"] as Array).size())
	controlla(tl.capacita_legnaia(l0) == 0.0, "la legnaia in costruzione non raccoglie")
	for k in 3:
		tl.decisioni.clear()
		tl.passo()
	# Legna alla maniera dei giochi di strategia (Fede, 27/11/2026 sera): niente legna da ardere nel
	# conto; qui senza risemina, per vedere il fronte del taglio.
	tl.imposta_risemina(0, false)
	var cap0 := tl.capacita_legnaia(l0)
	controlla(cap0 > 0.0 and tl.raccolta_legna == 0.0 and tl.consumo_focolari == 0.0, "finita la legnaia si tagliano tronchi (fino a %.1f l'anno); il fuoco dei focolari non pesa sulla legna" % cap0)
	controlla(absf(tl.consumo_legna - tl.case.size() * SimVillaggio.COSTO_CASA / float(SimVillaggio.ANNI_VITA_CASA)) <= SimVillaggio.COSTO_CASA / float(SimVillaggio.ANNI_VITA_CASA) + 0.01, "la legna si consuma solo per rifare le case (%.1f l'anno per %d case)" % [tl.consumo_legna, tl.case.size()])
	var tagli_max := 0
	var primo_taglio := -1.0
	for k in 40:
		tl.decisioni.clear()
		tl.legna = 0.0
		# Il villaggio di prova non ha campi: senza poste e capanni (un terzo di caccia e pesca)
		# morirebbe di fame, e qui si prova solo la legnaia.
		tl.cibo = maxf(tl.cibo, tl.pop)
		tl.passo()
		tagli_max = maxi(tagli_max, tl.tagli_anno.size())
		if primo_taglio < 0.0 and not tl.celle_tagliate.is_empty():
			primo_taglio = float(l0["raggio"])
		tl.tagli_anno.clear()
	# Con la catasta sempre vuota le famiglie sono quattro (28/11/2026): il limite raddoppia.
	var fam := float(tl.famiglie_legnaia()) / SimVillaggio.FAMIGLIE_LEGNAIA
	controlla(tl.tronchi_legna <= cap0 * fam + SimVillaggio.valore_albero(0, 2.3) and tagli_max <= 12, "il taglio è progressivo: al massimo %d celle di alberi finite l'anno (tronchi %.1f)" % [tagli_max, tl.tronchi_legna])
	# Il limite della legnaia si conta in alberi (Fede, 27/11/2026): la capacità è ALBERI_TAGLIO alberi
	# del valore medio del bosco attorno.
	var vm := tl.valore_medio_legnaia(l0)
	controlla(vm > 0.5 and cap0 > 0.0 and cap0 <= SimVillaggio.ALBERI_TAGLIO * vm * 1.1 + 0.01, "una legnaia abbatte fino a %d alberi l'anno da %.1f m³ in media (%.0f m³)" % [roundi(SimVillaggio.ALBERI_TAGLIO), vm, cap0])
	controlla(tl.fatica_legna > 0.0 and tl.fatica_legna <= SimVillaggio.BOSCAIOLI_LEGNAIA * fam + 0.01, "i boscaioli sono tolti ai campi solo quando tagliano (%.1f su %d)" % [tl.fatica_legna, roundi(SimVillaggio.BOSCAIOLI_LEGNAIA)])
	controlla(SimVillaggio.valore_albero(0, 1.15) == 72.0 and SimVillaggio.valore_albero(0, 2.3) == 288.0, "una quercia media vale 72 m³, una grande il quadruplo")
	controlla(primo_taglio >= 0.0 and primo_taglio < 60.0, "si comincia dagli alberi attorno alla legnaia (primo taglio a %d m)" % roundi(primo_taglio))
	controlla(not tl.celle_tagliate.is_empty() and tl.capacita_legnaia(l0) / fam < cap0 and float(l0["raggio"]) < 400.0, "il fronte avanza piano e i tronchi calano (%.1f → %.1f l'anno a famiglie uguali, fronte a %d m)" % [cap0, tl.capacita_legnaia(l0) / fam, roundi(float(l0["raggio"]))])
	var vicine_in_piedi := 0
	for voce in l0["celle"]:
		if float(voce[0]) < float(l0["raggio"]) * 0.5 and tl.cella_in_piedi(voce[1]):
			vicine_in_piedi += 1
	controlla(vicine_in_piedi == 0, "dietro il fronte non restano alberi da tagliare (gli abbattuti non ricrescono)")
	var una: Vector2i = (l0["fatte"] as Dictionary).keys()[0]
	# Senza risemina il bosco resta tagliato (30/11/2026, Fede).
	controlla(tl.celle_spoglie.has(una), "senza risemina la cella tagliata resta spoglia (%s)" % tl.stato_legnaia(l0))
	var anno_prova := tl.anno
	tl.anno += 500
	controlla(not tl.cella_in_piedi(una), "senza risemina il bosco non ricresce nemmeno in 500 anni")
	tl.anno = anno_prova
	# Un albero alla volta (30/11/2026, Fede): ogni anno si tagliano pochi alberi, uno per uno.
	controlla(tl.ALBERI_TAGLIO <= 8.0 and (l0["celle"][0] as Array).size() > 4, "gli alberi si tagliano uno per uno (la legnaia conosce ogni albero)")
	controlla(not tl.risemina_possibile() and not tl.risemina_legnaia(l0), "in epoca 1 la risemina non c'è ancora")
	tl.imposta_risemina(0, true)
	controlla(not tl.risemina_legnaia(l0), "in epoca 1 la risemina non si può accendere")
	# A riposo i boscaioli tornano ai campi.
	tl.metti_a_riposo(0, true)
	controlla(not tl.legnaia_attiva(l0) and tl.capacita_legnaia(l0) == 0.0, "a riposo la legnaia non taglia")
	tl.decisioni.clear()
	tl.passo()
	controlla(tl.tronchi_legna == 0.0 and tl.fatica_legna == 0.0, "a riposo nessun boscaiolo lascia i campi")
	tl.metti_a_riposo(0, false)
	controlla(tl.legnaia_attiva(l0), "la legnaia torna al lavoro")
	# Risemina (dall'epoca 2): un po' meno tronchi, e il bosco ricresce in ANNI_RICRESCITA anni.
	var epoca_prova := tl.epoca
	tl.epoca = 2
	var senza := tl.capacita_legnaia(l0)
	tl.imposta_risemina(0, true)
	controlla(tl.risemina_legnaia(l0) and absf(tl.capacita_legnaia(l0) - senza * SimVillaggio.RESA_RISEMINA) < 0.01, "con la risemina i boscaioli portano un quinto di tronchi in meno (%.0f → %.0f)" % [senza, tl.capacita_legnaia(l0)])
	# Con pochi alberi l'anno una cella può chiedere più anni: si gioca finché una è finita.
	var riseminata := Vector2i(-99999, -99999)
	for anno_risemina in 12:
		tl.legna = 0.0
		tl.decisioni.clear()
		tl.cibo = maxf(tl.cibo, tl.pop)
		tl.passo()
		for cf in l0["fatte"]:
			if not tl.celle_spoglie.has(cf):
				riseminata = cf
				break
		if riseminata.x != -99999:
			break
	controlla(riseminata.x != -99999, "con la risemina le celle tagliate non restano spoglie")
	tl.anno += SimVillaggio.ANNI_RICRESCITA
	controlla(riseminata.x != -99999 and tl.cella_in_piedi(riseminata), "il bosco riseminato ricresce in %d anni e si può tagliare di nuovo" % SimVillaggio.ANNI_RICRESCITA)
	# Risemina delle radure vecchie (30/11/2026 notte, Fede: "sì, risemina è risemina").
	controlla(not tl.celle_spoglie.has(una) and tl.cella_in_piedi(una), "con la risemina si ripiantano anche le radure lasciate prima, e ricrescono")
	tl.imposta_risemina(0, false)
	tl.epoca = epoca_prova
	# La catasta piena ferma i boscaioli.
	tl.legna = tl.massimo_legna()
	tl.decisioni.clear()
	tl.cibo = maxf(tl.cibo, tl.pop)
	tl.passo()
	controlla(tl.tronchi_legna <= tl.consumo_legna + 5.0 and tl.fatica_legna < 1.0, "con la catasta piena i boscaioli tagliano solo quel che si consuma (%.1f) e tornano ai campi" % tl.tronchi_legna)
	controlla(absf(tl.massimo_legna() - (SimVillaggio.RISERVA_LEGNAME + 2.0 * SimVillaggio.COSTO_CASA + tl.consumo_legna + SimVillaggio.MAGAZZINO_LEGNAIA)) < 0.01, "la catasta tiene il legname da parte, due case, un anno di consumo e quanto accatasta ogni legnaia (%d)" % roundi(tl.massimo_legna()))
	# Legnaia che si allarga (28/11/2026, opzione 2 di Fede): con la catasta quasi vuota quattro famiglie.
	tl.boscaioli_rinforzo = false
	var cap_due := tl.capacita_legnaia(tl.legnaie[0])
	tl.legna = 0.0
	tl.decisioni.clear()
	tl.passo()
	controlla(tl.boscaioli_rinforzo and tl.famiglie_legnaia() == SimVillaggio.FAMIGLIE_LEGNAIA_RINFORZO, "con la catasta quasi vuota vanno quattro famiglie di boscaioli")
	var rinforzo_ora := tl.boscaioli_rinforzo
	tl.boscaioli_rinforzo = false
	var due_ora := tl.capacita_legnaia(tl.legnaie[0])
	tl.boscaioli_rinforzo = true
	controlla(due_ora <= 0.0 or is_equal_approx(tl.capacita_legnaia(tl.legnaie[0]), due_ora * 2.0), "quattro famiglie tagliano il doppio (%d → %d)" % [roundi(due_ora), roundi(tl.capacita_legnaia(tl.legnaie[0]))])
	tl.boscaioli_rinforzo = rinforzo_ora
	# Epoca 2 (28/11/2026 sera, Fede): con l'aratro più legna dalle legnaie e più cibo dagli animali.
	var epoca_ora := tl.epoca
	var cap_e1 := tl.capacita_legnaia(tl.legnaie[0])
	var capo_e1 := tl.cibo_per_capo()
	tl.epoca = 2
	controlla((cap_e1 <= 0.0 or is_equal_approx(tl.capacita_legnaia(tl.legnaie[0]), cap_e1 * SimVillaggio.BONUS_LEGNA_EPOCA2)) and is_equal_approx(tl.cibo_per_capo(), capo_e1 * SimVillaggio.BONUS_ANIMALI_EPOCA2), "in epoca 2 migliorano anche legna e animali (+%d%%, +%d%%)" % [roundi((SimVillaggio.BONUS_LEGNA_EPOCA2 - 1.0) * 100.0), roundi((SimVillaggio.BONUS_ANIMALI_EPOCA2 - 1.0) * 100.0)])
	tl.epoca = epoca_ora
	controlla(tl.fatica_legna <= 4.0 * SimVillaggio.ABITANTI_PER_CASA + 0.01, "le famiglie in più lasciano i campi (%.1f persone)" % tl.fatica_legna)
	tl.legna = tl.massimo_legna()
	tl.decisioni.clear()
	tl.passo()
	controlla(not tl.boscaioli_rinforzo, "con la catasta risalita tornano due famiglie")
	# Senza legnaie la legna non arriva (Fede, 27/11/2026 sera: niente famiglie che fanno legna da sole).
	var sf := SimVillaggio.new(d, 3)
	sf.fonda(Vector2i(d.siti[2]["px"]))
	sf.decisioni.clear()
	sf.legna = 0.0
	sf.passo()
	controlla(sf.legnaie.is_empty() and sf.legna_famiglie == 0.0 and sf.fatica_legna == 0.0 and sf.ultima_legna == 0.0, "senza legnaie la legna non arriva")

	# Politiche: cambiarle costa consenso, gli stranieri seguono la regola in vigore.
	controlla(t.politica("raccolto") == "comune" and t.politica("stranieri") == "aperta", "politiche iniziali: raccolto in comune, stranieri accolti")
	var b0: float = t.bonus["anziani"]
	controlla(t.imposta_politica("raccolto", "famiglie") and t.bonus["anziani"] < b0, "cambiare una politica costa un po' di consenso agli anziani")
	controlla(not t.imposta_politica("raccolto", "famiglie") and not t.imposta_politica("stranieri", "boh"), "valori uguali o sconosciuti non cambiano nulla")
	# Il primo arrivo di stranieri ferma il gioco una volta e la scelta diventa la regola.
	var p0 := t.pop
	t.imposta_politica("stranieri", "aperta")
	t._arrivo_stranieri()
	controlla(t.in_attesa() and t.decisioni[0]["tipo"] == "stranieri", "il primo arrivo di stranieri ferma il gioco")
	t.scegli(t.decisioni[0]["id"], "respingere")
	controlla(t.pop == p0 and t.politica("stranieri") == "chiusa" and not t.in_attesa(), "la prima scelta diventa la regola")
	t.imposta_politica("stranieri", "aperta")
	t._arrivo_stranieri()
	controlla(t.pop > p0 and t.anni_sapere > 0 and not t.in_attesa(), "accoglienza aperta: gli stranieri restano senza fermare il tempo")
	p0 = t.pop
	t.imposta_politica("stranieri", "chiusa")
	t._arrivo_stranieri()
	controlla(t.pop == p0 and not t.in_attesa(), "accoglienza chiusa: vengono mandati via")
	t.imposta_politica("stranieri", "caso")
	t._arrivo_stranieri()
	controlla(t.in_attesa() and t.decisioni[0]["tipo"] == "stranieri", "caso per caso: il tempo si ferma e si decide")
	t.scegli(t.decisioni[0]["id"], "accogliere")
	controlla(t.pop > p0 and not t.in_attesa(), "accolti dopo la decisione")
	# Tecniche dei campi e ammodernamento (decisione di Fede): i campi vecchi restano, quelli nuovi
	# nascono con la tecnica dell'epoca e rendono di più; l'ammodernamento sovrascrive il tipo.
	controlla(t.campi_da_ammodernare() == 0, "nel villaggio non c'è niente da ammodernare")
	var vecchio: int = t.campi[0]
	var resa_zappa := t._resa(vecchio)
	t.tecnica_corrente = 1
	controlla(t.campi_da_ammodernare() == t.campi.size() and t.tecnica_campo(vecchio) == 0, "al cambio di tecnica i campi vecchi restano com'erano")
	var nuovo_px := c + Vector2i(0, 4)
	t.aggiungi_campi([nuovo_px])
	controlla(t.tecnica_campo(t.px(nuovo_px)) == 1, "un campo nuovo nasce con la tecnica dell'epoca")
	t.cibo = 1000.0
	var n_campi := t.campi.size()
	t.imposta_ammodernamento("agricolo", true)
	t._ammoderna()
	controlla(t.campi.size() == n_campi and t.campi_da_ammodernare() < n_campi - 1 and t.cibo == 1000.0 and t.braccia_ammodernamento > 0.0, "l'ammodernamento rifà i campi vecchi pagando in braccia, non in cibo, senza aggiungerne (%.0f campi di lavoro)" % t.braccia_ammodernamento)
	controlla(SimVillaggio.BRACCIA_TECNICA[1] < SimVillaggio.BRACCIA_TECNICA[0] and SimVillaggio.RESA_TECNICA[1] > SimVillaggio.RESA_TECNICA[0], "con l'aratro un campo rende di più e chiede meno braccia")
	# Una famiglia nuova ha bisogno di un campo e di un tetto (30/11/2026, Fede): i freni della crescita.
	var att0 := t._attesa_campi
	var lib0 := t._zona_libera
	var aff0 := t.affollamento
	var zona0 := t.zona.duplicate()
	if t.zona.is_empty():
		t.zona[t.campi[0]] = true
	t._zona_libera = 0
	t.affollamento = 0.0
	t._attesa_campi = t.pop * 3.0
	t._aggiorna_freni_crescita()
	var pieno := t.freno_terra
	t._attesa_campi = maxf(t.pop * 1.0 - t.ultima_caccia - t.ultima_pesca - t.cibo_animali, 0.0)
	t._aggiorna_freni_crescita()
	var fermo := t.freno_terra
	t.affollamento = SimVillaggio.SENZA_CASA_FERMO
	t._aggiorna_freni_crescita()
	controlla(pieno == 1.0 and fermo == 0.0 and t.freno_tetto == 0.0, "le famiglie nuove si fermano quando la terra non dà più cibo (%.2f → %.2f) o mancano le case (%.2f)" % [pieno, fermo, t.freno_tetto])
	t._attesa_campi = att0
	t._zona_libera = lib0
	t.affollamento = aff0
	t.zona = zona0
	t._aggiorna_freni_crescita()
	controlla(t.tecnica_campo(vecchio) == 0 or t._resa(vecchio) > resa_zappa, "un campo ammodernato rende di più")
	for k in 50:
		t._ammoderna()
	controlla(t.campi_da_ammodernare() == 0 and t._resa(vecchio) > resa_zappa, "alla fine tutti i campi sono rifatti e rendono di più")
	t.tecnica_corrente = 0
	t.imposta_ammodernamento("agricolo", false)
	# Piene (decisione di Fede): non fermano mai il gioco; quelle di stagione non toccano le case.
	var case_prima := t.case.size()
	for k in 30:
		t._piena(false)
	controlla(t.case.size() == case_prima and not t.in_attesa(), "le piene di stagione non distruggono case e non fermano il gioco")
	# Il limo: i campi allagati da una piena di stagione rendono di più per qualche anno.
	controlla(t.limo.is_empty() or t._resa(t.limo.keys()[0]) > 0.0, "i campi con il limo tornano a rendere")
	# La prima piena disastrosa che tocca il villaggio ferma il gioco una volta (decisione di Fede
	# del 25/11/2026); le altre no.
	for k in 20:
		t._piena(true)
	var fermate := 0
	while t.in_attesa():
		fermate += 1
		t.scegli(t.decisioni[0]["id"], t.decisioni[0]["opzioni"][0]["id"])
	controlla(fermate <= 1, "solo la prima piena disastrosa ferma il gioco (%d)" % fermate)
	t.avvisi.clear()
	_verifica_capanno_e_posta(d)
	_verifica_sacro(d)
	_verifica_pascolo(d)
	_verifica_scorrerie(d)
	_verifica_strade(d)
	_verifica_soglia(d)
	# Partite intere.
	var sopravvissuti := 0
	for s in d.siti:
		var sim2 := SimVillaggio.new(d, 100 + int(s["n"]))
		var r := _gioca(sim2, Vector2i(s["px"]))
		print("   sito %d %s: %d abitanti dopo 500 anni (minimo %d), fino a %d case, carestie %d, piene %d, scorrerie %d, abbandoni %d" % [s["n"], s["nome"], roundi(r["pop"]), roundi(r["minimo"]), r["case"], r["carestie"], r["piene"], r["scorrerie"], r["abbandoni"]])
		if r["abbandoni"] == 0:
			sopravvissuti += 1
		controlla(r["sbagliate"] == 0, "sito %d: nessuna casa sull'acqua o nella palude" % s["n"])
	controlla(sopravvissuti >= 4, "quasi tutti i siti si possono abitare per cinque secoli (%d su 6)" % sopravvissuti)
	# Stessa partita con lo stesso seme: stesso risultato.
	var a1 := _gioca(SimVillaggio.new(d, 42), c)
	var a2 := _gioca(SimVillaggio.new(d, 42), c)
	controlla(a1["pop"] == a2["pop"] and a1["carestie"] == a2["carestie"], "la simulazione è deterministica con lo stesso seme")
	print("Verifica completata: " + ("nessun errore" if _errori == 0 else "%d errori" % _errori))
	quit(1 if _errori > 0 else 0)
