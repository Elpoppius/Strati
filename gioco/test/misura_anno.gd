## Misura quanto costa, nel gioco vero (con la grafica), un anno che passa e il movimento del
## puntatore con ogni strumento (voce del todo del 30/11/2026: i fotogrammi lenti del registro di Fede).
## Gioca 300 anni con una legnaia e qualche sentiero, poi misura 100 anni pezzo per pezzo.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path gioco --rendering-driver opengl3 --resolution 1600x900 -s res://test/misura_anno.gd
extends SceneTree
var _s: Node
var _f := 0
func _initialize() -> void:
	_s = load("res://scene/principale.tscn").instantiate()
	root.add_child(_s)

func _t(c: Callable) -> float:
	var t0 := Time.get_ticks_usec()
	c.call()
	return (Time.get_ticks_usec() - t0) / 1000.0

func _process(_d: float) -> bool:
	_f += 1
	if _f != 3:
		return false
	var p: Partita = _s.partita
	var h: Hud = _s.hud
	var sim := p.sim
	h.chiudi_scelta()
	sim.decisioni = []
	var sito: Vector2i = _s.dati.siti[0]["px"]
	var w0: Vector2 = _s.dati.mondo_da_pixel(sito)
	sim.fonda(sim.px_da_mondo(w0.x, w0.y))
	var cg := RandomNumberGenerator.new()
	cg.seed = 3
	var zl: Array[Vector2i] = []
	var rc := sim.raggio_campi()
	for dy in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var q := sim.centro + Vector2i(dx, dy)
			if Vector2(dx, dy).length() <= rc * 0.6 and q.x >= 0 and q.y >= 0 and q.x < sim.n and q.y < sim.n and sim.edificabile(sim.px(q)):
				zl.append(q)
	sim.aggiungi_zona(zl)
	for k in 300:
		sim.decisioni.clear()
		if k == 5:
			AiutiGiocatori.costruisci_legnaia(sim, cg, 0.8)
		if k % 40 == 0:
			AiutiGiocatori.traccia_sentieri_lavoro(sim, cg, 0.9)
		sim.passo()
		p._abbatti_tagli()
		_s.uso.avanza_anni(1)
	p._svuota_coda_tagli(100000)
	p.vista.sincronizza()
	print("anno ", sim.anno, " pop ", roundi(sim.pop), " case ", sim.case.size(), " campi ", sim.campi.size(), " sentieri ", sim.sentieri.size(), " legnaie ", sim.legnaie.size())
	var c := sim.mondo_di_px(sim.centro)
	var tt := {"passo": 0.0, "tagli": 0.0, "uso": 0.0, "vista": 0.0, "hud": 0.0}
	var peggiore := 0.0
	for k in 100:
		sim.decisioni.clear()
		var a := _t(func(): sim.passo())
		var b := _t(func(): p._abbatti_tagli())
		var u := _t(func(): _s.uso.avanza_anni(1))
		var v := _t(func(): p.vista.sincronizza())
		var hh := _t(func(): p.aggiorna_hud())
		tt["passo"] += a; tt["tagli"] += b; tt["uso"] += u; tt["vista"] += v; tt["hud"] += hh
		peggiore = maxf(peggiore, a + b + u + v + hh)
		p._svuota_coda_tagli(100000)
	var o := "anno medio:"
	for kk in tt:
		o += "  %s %.2f" % [kk, tt[kk] / 100.0]
	print(o, " ms; peggiore %.1f ms" % peggiore)
	for cmd in ["", "sentiero", "pascolo", "legnaia", "zona", "recinto"]:
		h.seleziona_comando(cmd)
		var tempi := {"puntatore": 0.0, "lettura": 0.0, "sito": 0.0, "pennello": 0.0}
		for k in 20:
			var q := c + Vector2(cg.randf_range(-400, 400), cg.randf_range(-400, 400))
			var v := Vector3(q.x, float(_s.dati.quota(q.x, q.y)), q.y)
			_s.punto_corrente = v
			tempi["puntatore"] += _t(func(): _s._aggiorna_puntatore(Vector2(800, 450), v))
			tempi["lettura"] += _t(func(): _s.testo_lettura(v.x, v.z))
			tempi["sito"] += _t(func(): p.leggi_sito(v))
			tempi["pennello"] += _t(func(): _s._aggiorna_pennello())
		var out := "%-9s" % (cmd if cmd != "" else "nessuno")
		for kk in tempi:
			out += "  %s %.2f ms" % [kk, tempi[kk] / 20.0]
		print(out)
		if cmd == "pascolo":
			var t := 0.0
			for k in 10:
				var q := c + Vector2(cg.randf_range(-300, 300), cg.randf_range(-300, 300))
				_s.punto_corrente = Vector3(q.x, 0, q.y)
				t += _t(func(): _s.applica_strumento())
			print("pascolo applica %.2f ms" % (t / 10.0))
	quit()
	return true
