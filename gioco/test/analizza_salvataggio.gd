extends SceneTree
## Rigioca un salvataggio anno per anno e scrive i conti di ogni anno (strumento di analisi dei
## registri di Fede, 30/11/2026). Uso:
## godot --headless --path gioco -s res://test/analizza_salvataggio.gd -- salvataggio.strati anni [riapri]
## Con "riapri" una partita finita si riapre (fine spostata in avanti) per vedere come prosegue.

var _s: Node
var _f := 0


func _initialize() -> void:
	_s = load("res://scene/principale.tscn").instantiate()
	root.add_child(_s)


func _process(_d: float) -> bool:
	_f += 1
	if _f < 3:
		return false
	var args := OS.get_cmdline_user_args()
	var p: Partita = _s.partita
	var m := Salvataggio.carica(p, args[0])
	if m != "":
		print("non carica: ", m)
		return true
	var sim := p.sim
	var anni := int(args[1]) if args.size() > 1 else 100
	if args.size() > 2 and args[2] == "riapri":
		sim.finito = false
		# La fine dell'epoca 2 è fissa (ANNO_FINE_EPOCA2): si torna indietro di mille anni nel calendario.
		sim.anno -= 1000
		sim.decisioni.clear()
	print("anno pop cibo raccolto pot caccia pesca animali capi macell legna +legna -legna scontare case servono freno_terra freno_tetto cap_terra rapporto")
	for k in anni:
		while sim.in_attesa():
			sim.scegli(sim.decisioni[0]["id"], sim.decisioni[0]["opzioni"][0]["id"])
		var righe_prima := sim.cronaca.size()
		var prima_riga: Variant = sim.cronaca[0] if not sim.cronaca.is_empty() else null
		sim.passo()
		p._abbatti_tagli()
		_s.uso.avanza_anni(1)
		print("%d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %.2f %.2f %d %.2f" % [sim.anno, roundi(sim.pop), roundi(sim.cibo), roundi(sim.ultimo_raccolto), roundi(sim.raccolto_potenziale), roundi(sim.ultima_caccia), roundi(sim.ultima_pesca), roundi(sim.cibo_animali), roundi(sim.capi), sim.ultimi_macellati, roundi(sim.legna), roundi(sim.ultima_legna), roundi(sim.consumo_legna), roundi(sim.legna_da_scontare), sim.case.size(), sim.freno_terra, sim.freno_tetto, roundi(sim.capacita_terra), sim.rapporto_resa])
		for r in sim.cronaca:
			if typeof(prima_riga) != TYPE_NIL and r == prima_riga:
				break
			print("   · %s" % r["testo"])
		if sim.finito:
			print("fine")
			break
	return true
