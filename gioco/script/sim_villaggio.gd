class_name SimVillaggio
extends RefCounted
## Simulazione della prima epoca (il villaggio), separata dalla grafica: si verifica senza
## schermo (test/verifica_villaggio.gd). È il Prototipo 0 (prototipi/prototipo0/index.html)
## portato sulla mappa vera (proposta di Claude accolta da Fede il 24/11/2026).
##
## Scale: le regole del prototipo ragionavano a celle da 160 m. Qui i campi stanno sulla
## griglia della mappa (pixel da 40 m: 16 pixel = una cella del prototipo, quindi un pixel rende
## 1/16 di una cella) e le case sui lotti da 20 m. Distanze e raggi sono convertiti di
## conseguenza; i numeri dell'economia (cibo, braccia, consumo) restano quelli del prototipo.
##
## Decisioni di Fede che valgono qui: niente recinto per ora, l'abitato cresce spontaneo;
## il tempo scorre continuo e si ferma da solo nei momenti decisivi; presagi veri e falsi.
## La grafica legge lo stato (case, campi, sentieri, granaio) e lo disegna (VistaVillaggio).

## Inizio della partita: 4000 a.C. dal 30/11/2026 notte (Fede: "e se riducessimo il tempo dal 6000 a
## un tempo più ravvicinato?", poi "4000 da solo"). Con il 6000 il villaggio si riempiva in 500–900
## anni e aspettava il metallo per altri 2000–2500; ora l'attesa è di circa 500 anni per chi gioca bene
## e 130 per il casual (proiezioni). Le date dei primi secoli qui sotto si contano dall'inizio.
const ANNO_INIZIO := -4000
## La partita non finisce più a cinque secoli (Fede, 26/11/2026: "aumenta il periodo della demo"):
## arriva fino all'evento soglia 1, nella finestra 3000–1800 a.C. ANNO_FINE resta come riparo.
const ANNO_FINE := -1700
## Le prove automatiche giocano i primi cinque secoli, come prima (si confrontano con le misure
## vecchie); le partite lunghe si chiedono a parte.
const ANNO_PROVE := ANNO_INIZIO + 500
## Passo elastico (todo voce 6; proposta di Claude approvata da Fede il 26/11/2026): un anno per
## passo nei primi quattro secoli (le pedine), poi un decennio. Le regole restano per anno: la partita
## calcola i dieci anni uno per uno (`anni_per_passo`). Il decennio comincia 400 anni dopo l'inizio se il
## villaggio è arrivato alla tappa Territorio, altrimenti quando ci arriva, e comunque dopo 800 anni.
const ANNO_DECENNI := ANNO_INIZIO + 400
const ANNO_DECENNI_COMUNQUE := ANNO_INIZIO + 800
const ANNI_DECENNIO := 10
## Evento soglia 1, "il metallo e lo scambio" (era-origini.md § 5; regole proposte da Claude e
## approvate da Fede il 26/11/2026): presagi dal 3300 a.C., evento dal 3000 quando il territorio è
## pieno (e ci sono stati almeno due presagi), al 1800 comunque.
const ANNO_PRESAGI_SOGLIA := -3300
const ANNO_SOGLIA := -3000
const ANNO_SOGLIA_COMUNQUE := -1800
const QUOTA_TERRITORIO_PIENO := 0.7
const ABITANTI_TERRITORIO_PIENO := 600.0
const PRESAGI_SOGLIA := [
	"Stranieri di passaggio mostrano un oggetto mai visto: una lama di rame, lucida come l'acqua al sole.",
	"Mercanti risalgono la valle con sale, conchiglie e piccole asce di metallo da scambiare.",
	"Si racconta che nei villaggi oltre il fiume abbiano armi nuove, che non si spezzano.",
]
var decenni := false
var presagi_soglia := 0
var _prossimo_presagio_soglia := ANNO_PRESAGI_SOGLIA
var soglia_scelta := ""  # "aprirsi" o "isolarsi" dopo l'evento
var primo_governo := ""
var rng_soglia := RandomNumberGenerator.new()
var _terra_contado := -1
var _firma_terra_contado := -1
## Pixel della mappa per cella del prototipo (lato): 160 m / 40 m.
const PX_CELLA := 4
const AREA_CELLA := 16
const LOTTO := 20.0
## Ettari di un pixel della mappa (40 × 40 m).
const AREA_PIXEL_HA := 0.16
const MAX_SENTIERO := 160  # pixel (6,4 km, come i 40 tratti da 160 m del prototipo)
## Sentieri dell'epoca 2 (Fede, 01/12/2026: "dall'epoca successiva aumentiamo il limite"; ci si
## avvicina all'epoca delle strade consolari): il doppio dei chilometri, e i tratti possono uscire dal
## contado fino a OLTRE_CONTADO_SENTIERI metri, verso la valle e i luoghi lontani (numeri di Claude).
const MAX_SENTIERO_EPOCA2 := 320  # pixel (12,8 km)
const OLTRE_CONTADO_SENTIERI := 1200.0

var dati: MappaDati
var n := 0
var rng := RandomNumberGenerator.new()
## Vero se nel pixel c'è bosco in piedi (lo fornisce chi usa la simulazione, che conosce i tagli).
var bosco_presente: Callable

# ---------- stato ----------
var anno := ANNO_INIZIO
var fondato := false
var finito := false
var centro := Vector2i(-1, -1)  # pixel
var pop := 0.0
var cibo := 0.0
var salute := 70.0
var legittimita := 60.0
## Spinte al consenso dei gruppi, che si smorzano negli anni (eventi e scelte).
var bonus := {"anziani": 0.0, "famiglie": 0.0, "sacerdote": 0.0}
## Politiche del villaggio (non costruzioni: regole che valgono finché non si cambiano; decisione
## di Fede del 24/11/2026). Cambiarne una costa un po' di consenso: le abitudini pesano.
## raccolto: "comune" (più consenso) o "famiglie" (più raccolto).
## stranieri (proposta di Claude): "aperta" (si accolgono sempre), "chiusa" (si respingono sempre),
## "caso" (ogni arrivo ferma il tempo e si decide). Dal 25/11/2026 (Fede: ritmo meditativo) si parte
## con "aperta": il primo arrivo ferma il gioco una volta e la scelta diventa la regola.
## pericolo (scorrerie, decisione di Fede del 26/11/2026): cosa si fa ai segni di pericolo; si apre con
## i primi segni, che fermano il gioco una volta: la scelta di allora diventa la regola.
var politiche := {"raccolto": "comune", "stranieri": "aperta", "affollati": "allargare", "pericolo": "avanti", "sorgenti": "caso"}
const POLITICHE := {
	"raccolto": ["comune", "famiglie"],
	"stranieri": ["aperta", "caso", "chiusa"],
	"affollati": ["allargare", "emigrare"],
	"pericolo": ["avanti", "raccogliere", "vegliare"],
	# Il presagio delle sorgenti come gli stranieri (Fede, 27/11/2026 sera, ripasso del ritmo): la
	# prima volta si sceglie e la scelta diventa l'usanza; "caso" ferma il gioco ogni volta.
	"sorgenti": ["razionare", "ignorare", "caso"],
}
## Ammodernamento tecnologico (decisione di Fede del 24/11/2026), nel blocco Gestione allo stesso
## livello delle politiche, diviso per settore: agricolo ora; viario, abitativo… più avanti. Attivo,
## ogni anno una parte di ciò che è fatto con una tecnica vecchia passa alla tecnica dell'epoca,
## pagando in braccia: chi rifà i campi non li lavora (dal 30/11/2026, Fede: "l'ammodernamento non ha
## senso venga pagato in cibo"; prima si pagava cibo); non si costruisce niente da zero, si
## sovrascrive il tipo vecchio.
var ammodernamenti := {"agricolo": false}

# ---------- tecniche dei campi ----------
## Il campo cambia con l'epoca (decisione di Fede del 24/11/2026): ogni campo ricorda la tecnica
## con cui è stato fatto; i campi nuovi nascono con la tecnica dell'epoca e rendono di più (progresso
## tecnico); i vecchi restano finché non si ammodernano. Rese: proposta di Claude, da tarare.
const TECNICHE := ["zappa", "aratro in croce", "centuriazione", "strisce medievali", "meccanica"]
const RESA_TECNICA := [1.0, 1.3, 1.55, 1.8, 3.0]
## Braccia che chiede un campo per tecnica, rispetto alla zappa (30/11/2026, Fede: "i campi
## dovrebbero avere più resa e meno costo", cioè meno braccia per campo; numeri di Claude): con
## l'aratro una famiglia lavora un quarto di campi in più.
const BRACCIA_TECNICA := [1.0, 0.8, 0.7, 0.6, 0.3]
## Braccia per rifare un campo con la tecnica nuova, in campi lavorati che si perdono quell'anno
## (proposta di Claude), e quota dei campi lavorabili che si possono ammodernare in un anno.
const COSTO_AMMODERNAMENTO := 1.0
const QUOTA_AMMODERNAMENTO := 0.1
## Campi (in braccia) tolti al raccolto quest'anno da chi ammoderna.
var braccia_ammodernamento := 0.0
var tecnica_corrente := 0

# ---------- contado ed economia mista ----------
## Contado (decisione di Fede del 24/11/2026): la terra che il villaggio coltiva. Il raggio cresce
## con gli abitanti, da 400 m alla fondazione fino a 800 m, il limite di cammino (verosimile: oltre
## circa 1 km la cura dei campi cala molto). I sentieri non lo allargano.
const CONTADO_MIN := 400.0
const CONTADO_MAX := 800.0
const CONTADO_PER_ABITANTE := 4.0
var _contado_annunciato := 0.0
## Sentieri (decisione di Fede): velocizzano l'accumulo di cibo. I campi serviti da un sentiero
## collegato al villaggio (entro 120 m) o vicini al centro (entro 200 m) rendono di più.
const BONUS_SENTIERO := 0.1
## Economia mista (decisione di Fede): caccia, raccolta e pesca accanto ai campi. Boschi e acque
## vicini danno cibo; ma l'acqua porta le piene e il bosco la selvaggina che rovina i campi al suo
## margine (proposta di Claude). Numeri da tarare; caccia e pesca pesano di più dal 24/11/2026
## (Fede).
const RAGGIO_RISORSE := 40  # pixel (1,6 km)
const QUOTA_CACCIA := 0.6  # cibo per abitante che caccia e raccolta possono dare al massimo
const QUOTA_PESCA := 0.35
const RESA_BOSCO := 0.12
const RESA_ACQUA := 0.4
var selvaggina := 1.0
var ultima_caccia := 0.0
var ultima_pesca := 0.0
## Offerta dell'anno (quanto caccia e pesca potrebbero dare) e andamento della selvaggina, per gli
## indicatori (richiesta di Fede: si vede se si caccia troppo e quanto offrono bosco e acque).
var offerta_caccia := 0.0
var offerta_pesca := 0.0
var andamento_selvaggina := 0.0  # variazione negli ultimi 5 anni
var _storia_selvaggina: Array[float] = []
var _caccia_eccessiva := false
## Fonti di cibo (politica approvata da Fede il 24/11/2026): agricoltura, caccia e pesca si
## accendono e si spengono; almeno una resta accesa. Spegnerne una non cancella niente: si smette
## di lavorarla e le braccia passano alle altre (caccia spenta: +20% di campi lavorati; pesca
## spenta: +10%; agricoltura spenta: caccia e pesca possono dare il 50% in più). Cambiare costa un
## poco di consenso (−2).
var fonti := {"agricoltura": true, "caccia": true, "pesca": true}
const FONTI := ["agricoltura", "caccia", "pesca"]
## Raccolto che darebbero tutti i campi se fossero lavorati: l'offerta dell'agricoltura.
var raccolto_potenziale := 0.0
## Sotto questa soglia di selvaggina si caccia troppo (indicatore rosso e notifica).
const SOGLIA_SELVAGGINA := 0.4
var _risorse := {"bosco": 0.0, "acqua": 0.0}
var _anni_risorse := 0
var _campi_serviti := {}
var _campi_strada := {}
var _fascia_strade := {}
var _fascia_sentieri := {}
var _firma_fascia_sentieri := 0
var _firma_fascia := 0
var _campi_al_bosco := {}
var _firma_serviti := 0
var _tecnica_campi := {}  # indice del pixel -> tecnica (assente = 0)
## Gli stranieri arrivano con un generatore a parte, così le altre vicende della partita restano
## quelle di prima a parità di seme.
var rng_stranieri := RandomNumberGenerator.new()
## Anni in cui le tecniche portate dagli stranieri accolti rendono di più i campi.
var anni_sapere := 0
var stranieri_accolti := 0
var _gruppo_stranieri := 0
var granaio := Vector2(-1, -1)  # punto nel mondo (metri)
var campi: Array[int] = []  # indici dei pixel
var sentieri: Array[int] = []
## Tratti di sentiero come segmenti dritti tra due pixel (per disegnarli lungo la linea vera,
## non a scalini): [Vector2i da, Vector2i a]. Un pixel di sentiero demolito toglie il pezzo.
var tratti_sentiero: Array = []
## Sentieri che diventano strade (voce 5 del todo; principi decisi in era-origini.md, numeri proposti
## da Claude e approvati da Fede il 26/11/2026): ogni anno chi lavora va dal centro al suo posto di
## lavoro lungo la rete dei sentieri; un tratto battuto da almeno SOGLIA_STRADA persone per ANNI_STRADA
## anni di fila diventa strada (dalla tappa dei 250 abitanti) e resta, anche se il traffico cala.
## Le strade sono il primo "campo di accesso": campi più vicini rendono di più, le case crescono anche
## lungo le strade (il primo borgo lungo la via), casali e legnaie collegati ne guadagnano.
const SOGLIA_STRADA := 40.0  # persone l'anno su un tratto
const ANNI_STRADA := 20
const BONUS_STRADA := 0.15  # campi entro DISTANZA_CAMPI_STRADA da una strada
const DISTANZA_CAMPI_STRADA := 4  # pixel (160 m)
const STRADA_ATTRAE_CASE := 500.0  # metri dal centro: fin dove le case nascono lungo le strade
var traffico := {}  # pixel di sentiero -> persone l'anno
var strade := {}  # tratto (Vector4i: a.x, a.y, b.x, b.y) -> anno in cui è diventato strada
var anni_battuto := {}  # tratto -> anni di fila sopra la soglia
var pixel_strada := {}  # pixel delle strade
var gia_strada := false
var _rete := {}  # pixel -> pixel vicini della rete
var _firma_rete := -1
var _padri := {}  # albero dei cammini dal centro: pixel -> pixel prima
## Punti della rete collegati al centro, nell'ordine dei cammini, con la posizione e in secchi da
## SECCHIO_RETE metri, per trovare in fretta il più vicino (01/12/2026, voce I.9: era il pezzo più
## lento dell'anno nei villaggi grandi; stessi risultati di prima).
const SECCHIO_RETE := 250.0
var _ordine_rete := PackedInt32Array()
var _pos_rete := PackedVector2Array()
var _secchi_rete := {}  # Vector2i -> PackedInt32Array di indici in _ordine_rete
var case: Array[Vector2i] = []  # lotti da 20 m
var rovine: Array[Vector2] = []  # punti nel mondo
## Lotti delle case demolite: per qualche anno non vi rinasce una casa (lotto -> anni rimasti).
var macerie := {}
const ANNI_MACERIE := 20
## Zona agricola (decisione di Fede del 24/11/2026): i pixel dove la comunità può coltivare. Dentro
## la zona le famiglie dissodano da sole i campi quando servono, come fanno con le case; il
## giocatore può anche porre i campi a mano (strumento Campo).
var zona := {}
## Quota massima di nuovi campi all'anno per abitante (dissodare richiede tempo e braccia).
const DISSODAMENTO_PER_ABITANTE := 0.05
## Quanto in più del bisogno le famiglie cercano di raccogliere (proposta di Claude, da tarare).
## 1,35 dal 30/11/2026 sera (Fede: "meno eccedenza, ma trova l'equilibrio"; prima 1,4). Con le
## proiezioni (strumenti/proiezioni/modello.py) il margine regola solo il ritmo della crescita, non la
## sicurezza in equilibrio (quella la danno riserva e granaio): con 1,25 i primi 60 abitanti
## arrivavano in 150–170 anni (prova del 30/11), con 1,35 in circa 95, come deciso il 28/11 (90–155).
const MARGINE_RACCOLTO := 1.35
## Resa di un pixel di campo (0,16 ha) su terra di fertilità 1, prima di clima e tecnica: circa
## una persona e mezza sfamata all'anno su terra media (Fede: i campi erano troppi per la gente;
## prima 12, poi 24, ora 36).
## 43 dal 28/11/2026 (Fede: "potenzierei anche la resa dei campi"; +20%, numero di Claude).
const RESA_CAMPO := 43.0
## Abitanti per casa (prima 8, poi 6: case troppo poche rispetto ai campi).
const ABITANTI_PER_CASA := 5.0
var memoria := 40.0
var razionamento := 0
var siccita := 0
var siccita_tra := -1
var sorgenti_basse := false
var presagio_vero := {}
var cometa := {}
var affollamento := 0.0
var raggio_extra := 0
var gia_primo_cattivo := false
var gia_affollato := false
var anni_legittimita_bassa := 0
var clima := 1.0
var ultimo_raccolto := 0.0
var ultimi_lavorati := 0
var allagati := {}
## L'ultima piena che ha toccato il villaggio: {"anno", "disastrosa"} (la vista fa salire l'acqua).
var ultima_piena := {}

# ---------- dinamiche della prima epoca (decisioni di Fede del 25/11/2026, docs/era-origini.md) ----------
## Abbondanza: un solo indicatore con tre parti (cibo che avanza, salute, spazio). Le nascite la
## seguono: con scorte, salute e case il villaggio cresce già nei primi decenni; vicino al limite
## della terra le scorte calano e le nascite rallentano da sole, senza passare per le carestie.
## Pesi e soglia: proposta di Claude, da tarare con le partite automatiche.
const PESI_ABBONDANZA := {"cibo": 0.45, "salute": 0.3, "spazio": 0.25}
## Mesi di scorte che valgono "cibo che avanza" pieno.
const MESI_PIENI := 12.0  # 18 fino al 27/11/2026 sera (calibrazione dei ritmi: si cresce da subito)
## Sotto questa abbondanza (0–1) la popolazione non cresce; sopra cresce fino a CRESCITA_MASSIMA.
const SOGLIA_CRESCITA := 0.6
const CRESCITA_MASSIMA := 0.012  # 0,014 fino al 27/11/2026 sera (calibrazione: niente esplosione finale)
var abbondanza := 0.0
## Le nascite reagiscono in ritardo (decisione di Fede del 25/11/2026, carestie B + C): seguono
## l'abbondanza degli ultimi ANNI_NASCITE anni circa. Negli anni buoni il villaggio cresce oltre ciò
## che la terra regge, e un'annata cattiva può portare la fame.
const ANNI_NASCITE := 15.0
var abbondanza_lenta := 0.0
## Una famiglia nuova ha bisogno di un campo e di un tetto (30/11/2026, Fede: "come possiamo gestire
## la crescita demografica così veloce senza andare continuamente a debito?"; regola proposta da
## Claude, "perfetto vai"). Con il ritardo delle nascite il villaggio sfondava il limite della terra
## e andava a debito a ogni giro. Ora le famiglie nuove si fermano quando la terra non ha più cibo da
## dare (campi possibili nella zona agricola, contati in cibo: l'aratro fa posto a più famiglie) e
## quando le case restano indietro. Numeri di Claude: si cresce pieni con la terra che può dare il
## 40% in più del bisogno, ci si ferma al 5% in più (un margine per le annate cattive; 15% nella prima
## prova del 30/11, troppo tranquillo: Fede, "prova"); ci si ferma con il 15% delle famiglie senza casa.
## Dal 30/11/2026 sera (Fede: "trova l'equilibrio ... tutto però senza frustrazione"; numeri dalle
## proiezioni di strumenti/proiezioni/cibo.py): la riserva dipende dal granaio, così le scorte in
## equilibrio sono di circa 8 mesi per tutti (sotto i tre mesi meno di un anno su dieci, meno di una
## flessione ogni mille anni). Senza granaio le scorte si perdono più in fretta e le famiglie restano
## più prudenti (villaggio più piccolo, ugualmente sicuro); il granaio fa crescere il villaggio.
const RISERVA_TERRA := 0.075
const RISERVA_TERRA_SENZA_GRANAIO := 0.28
const MARGINE_TERRA := 0.25
## Quanto rendono davvero i campi rispetto alla stima (vie, usanze, limo, attrezzi, clima): media
## lenta, perché le famiglie conoscono la loro terra. Senza, la stima stava un quinto sotto il vero e
## la riserva vera era di quattro volte quella scritta (scorte di due anni e mezzo).
const ANNI_RAPPORTO_RESA := 20.0
var rapporto_resa := 1.0
const SENZA_CASA_FERMO := 0.15
## Cibo che la terra può dare (campi, zona ancora da dissodare, caccia, pesca, animali) e i due freni
## della crescita (0–1), ricalcolati ogni anno.
var capacita_terra := 0.0
var freno_terra := 1.0
var freno_tetto := 1.0
var _attesa_campi := 0.0
var _zona_libera := 0
## Anni di fila in cui il cibo dell'anno non basta: lo dice il pannello di focus.
var anni_deficit := 0
var parti_abbondanza := {"cibo": 0.0, "salute": 0.0, "spazio": 0.0}
## Tappe (decisione di Fede del 25/11/2026): soglie di abitanti che aprono gli strumenti; una volta
## raggiunte restano anche se gli abitanti calano. Soglie di partenza, da tarare.
const TAPPE := [
	{"nome": "Fondazione", "abitanti": 0, "apre": ["zona", "campi", "sentiero", "legnaia"]},
	{"nome": "Gruppo di famiglie", "abitanti": 60, "apre": ["granaio", "raccolto"]},
	{"nome": "Villaggio", "abitanti": 100, "apre": ["luogo_sacro", "pascolo"]},
	{"nome": "Grande villaggio", "abitanti": 150, "apre": ["stranieri", "affollati", "bosco_sacro"]},
	{"nome": "Territorio", "abitanti": 250, "apre": ["casali", "strade"]},
]
var tappa := 0
## Tappe dell'epoca 2 (Fede, 01/12/2026: "ritmo dalle tappe" storiche; voce J.1 del todo; date,
## nomi e testi proposti da Claude, `epoca2-proposte.md` § 5). Come le tappe di abitanti del
## villaggio: una tappa arriva quando viene il suo anno e la città soddisfa la condizione (o
## comunque `anni_comunque` anni dopo, perché l'epoca non si fermi), e resta. Aprono gli strumenti
## dell'epoca a mano a mano che si costruiscono; finché una tappa non apre niente, racconta soltanto
## (cronaca e notifica, nessuna pausa). La prima è l'evento del metallo.
const TAPPE_EPOCA2 := [
	{"nome": "Abitato", "anno": -3000, "condizione": "", "anni_comunque": 0, "apre": [],
		"testo": ""},
	{"nome": "Età del bronzo", "anno": -2300, "condizione": "", "anni_comunque": 0, "apre": ["santuario", "ponte", "approdo", "scambio"],
		"testo": "Dalla valle arrivano bronzi migliori e mercanti più spesso; i villaggi vicini crescono e si cercano."},
	{"nome": "Terramare", "anno": -1650, "condizione": "recinto", "anni_comunque": 300, "apre": ["recinto_bestiame"],
		"testo": "Gli abitati della pianura si chiudono dentro terrapieni e fossati, con le case fitte sugli impalcati e i campi tutto attorno."},
	{"nome": "Età del ferro", "anno": -950, "condizione": "", "anni_comunque": 0, "apre": ["ferro"],
		"testo": "Arriva il ferro, più duro e più facile da trovare del bronzo: armi nuove, e capi che si fanno seppellire con le loro."},
]
var tappa_epoca2 := -1
## Legna, rifatta alla maniera dei giochi di strategia classici il 27/11/2026 sera (Fede: "io
## semplificherei la legna; la legnaia come la segheria di Age of Empires"; "l'unico vero baco rimane la
## legna ed è tutto troppo angosciante e poco meditativo"). Unità: metri cubi.
## - La legna serve solo a costruire: case nuove, il loro rifacimento (durano ANNI_VITA_CASA), edifici,
##   recinto. Il fuoco dei focolari non passa dalla scorta: rami e legna morta li raccolgono le
##   famiglie da sole, senza contarli (Fede).
## - La legnaia è un punto di raccolta con BOSCAIOLI_LEGNAIA persone fisse, tolte ai campi quando
##   lavorano (Fede: boscaioli fissi). Tagliano gli alberi uno alla volta, dal più vicino alla legnaia
##   (celle di 10 m con i loro alberi, ognuno col suo valore); più gli alberi sono lontani, meno ne
##   portano (la metà a DISTANZA_META_LEGNAIA, niente oltre RAGGIO_LEGNAIA). Quando la catasta è piena
##   si fermano e tornano ai campi: il bosco non si taglia per niente.
## - Risemina (Fede: "per fare ricrescere gli alberi aggiungiamo risemina"), opzione della legnaia: i
##   boscaioli ripiantano dietro di sé; tagliano un po' meno (RESA_RISEMINA) e il bosco ricresce in
##   ANNI_RICRESCITA anni, poi si ritaglia. Senza risemina il bosco torna da solo, più lento
##   (ANNI_BOSCO_SPONTANEO, dal 28/11/2026 sera; prima restava radura).
## - Senza legnaia la legna non arriva (Fede: niente più famiglie che vanno a far legna da sole), salvo
##   quella dei boschi dissodati per i campi.
var legna := 0.0
const LEGNA_INIZIALE := 60.0
const CONSUMO_PERSONA := 0.0  # il fuoco dei focolari non passa più dalla scorta (Fede, 27/11/2026 sera)
const RESA_RACCOLTA := 0.0  # la legna da ardere non si raccoglie più nel conto (27/11/2026 sera)
const ANNI_VITA_CASA := 30  # una casa si rifà dopo tanti anni: COSTO_CASA / ANNI_VITA_CASA l'anno
const BRACCIA_LEGNA := 1.5  # m³ l'anno che un abitante può raccogliere e tagliare al massimo
const RISERVA_LEGNAME := 40.0  # legname da tenere da parte per costruire
const COSTO_CASA := 20.0
const LEGNA_DISSODAMENTO := 10.0  # da un pixel di bosco dissodato (il resto si brucia sul posto)
const COSTO_GRANAIO := 15.0
const COSTO_EDIFICIO_RISORSE := 5.0  # capanno da pesca, posta di caccia (la legnaia è gratis: solo braccia)
## Valore di un albero (m³) per specie, per un albero di grandezza media (scala 1,15); cresce con il
## quadrato della scala. Quercia, carpino, pioppo, arbusto, canna (le canne non si tagliano).
## Raddoppiati il 27/11/2026 (Fede: "diamo più valore al singolo albero tagliato"; numeri di Claude):
## il tronco e i rami grossi di un albero maturo (prima 2; 1; 1,5; 0,2).
## Quadruplicati il 28/11/2026 (Fede: "dare molto più valore al singolo albero e rallentare
## drasticamente la progressione dell'area di taglio"; numeri di Claude): un albero maturo vale
## mezza casa, e la stessa legna viene da un quarto delle celle.
## Ancora +50% il 28/11/2026 sera (Fede: "ogni albero ha un valore alto"; per bilanciare legna e
## cibo, che con i campi più ricchi e il pascolo era cresciuto più della legna).
## Triplicati il 30/11/2026 (Fede: "un albero alla volta, che assume valori molto alti"): una quercia
## media vale 72 m³, più di tre case; se ne tagliano pochi l'anno (ALBERI_TAGLIO).
const VALORE_SPECIE := [72.0, 36.0, 54.0, 5.4, 0.0]
const LATO_CELLA_TAGLIO := 10.0  # come la griglia dell'uso del suolo
## Legno di palude per cella da 10 m (salici, ontani, fascine): m³ e quanto conta in "alberi" per il
## limite della legnaia (leggero da portare).
const VALORE_CELLA_PALUDE := 4.5
const ALBERI_CELLA_PALUDE := 0.1
## Legnaie (27/11/2026 sera, numeri di Claude): i boscaioli abbattono fino a ALBERI_TAGLIO alberi
## l'anno con il bosco a ridosso, la metà a DISTANZA_META_LEGNAIA metri, sempre meno più lontano;
## oltre RAGGIO_LEGNAIA non vanno. Il limite si conta in alberi (Fede, 27/11/2026): un bosco di alberi
## che valgono di più (querce grandi) dà più legna con la stessa fatica.
## 40 fino al 27/11/2026; 12 dal 28/11 (Fede), con gli alberi che valgono quattro volte tanto: la
## stessa legna, un quarto delle celle tagliate.
## 4 dal 30/11/2026 (Fede: "il bosco viene tagliato lentamente, un albero alla volta"), con gli alberi
## che valgono tre volte tanto: la stessa legna, un terzo degli alberi.
## 3 dal 30/11/2026 mezzogiorno (Fede, dopo le partite lunghe fino al 700 a.C.: "legnaie anche più
## lontane, raccolta legna più lenta"): il bosco raggiungibile finiva durante l'epoca 1.
const ALBERI_TAGLIO := 3.0
const DISTANZA_META_LEGNAIA := 150.0
const BOSCAIOLI_LEGNAIA := 2.0 * ABITANTI_PER_CASA  # due famiglie
## Serve legna: le case aspettano o la catasta non arriva a un anno di consumo e due case.
func legna_serve() -> bool:
	return legna < consumo_legna + 2.0 * COSTO_CASA or affollamento > 0.0


## Legnaia che si allarga da sola (28/11/2026, opzione scelta da Fede: "l'opzione 2 intanto è
## buona"): quando la catasta è quasi vuota (sotto un quarto) a ogni legnaia vanno quattro
## famiglie di boscaioli invece di due, e tagliano il doppio; tornano due quando la catasta è
## risalita oltre il 60%. Le famiglie in più lasciano i campi. Soglie: proposta di Claude.
const FAMIGLIE_LEGNAIA := 2
const FAMIGLIE_LEGNAIA_RINFORZO := 4
const SOGLIA_RINFORZO := 0.25
const SOGLIA_FINE_RINFORZO := 0.6
var boscaioli_rinforzo := false
const RESA_RISEMINA := 0.8
## Capacità di riferimento (m³ l'anno) di una legnaia a ridosso di un bosco medio, per le letture.
const CAPACITA_TAGLIO := 100.0
## Le famiglie non vanno più a far legna da sole (Fede, 27/11/2026 sera): restano le variabili, a zero.
const RESA_FAMIGLIE := 3.0
const QUOTA_FAMIGLIE_LEGNA := 0.3
var legna_famiglie := 0.0
## Persone tolte ai campi per la legna: i boscaioli delle legnaie al lavoro (contano l'anno dopo).
var fatica_legna := 0.0
const RAGGIO_LEGNAIA := 600.0  # metri: oltre, i boscaioli non vanno
## Il bosco riseminato ricresce in questi anni (come UsoSuolo.ANNI_CEDUO); quello tagliato senza
## risemina resta radura (`celle_spoglie`). 60 dal 28/11/2026 (Fede: "la ricrescita è troppo
## rapida"; prima 25): come il bosco che torna da solo (UsoSuolo.ANNI_MATURO).
const ANNI_RICRESCITA := 60
## Senza risemina il bosco tagliato resta tagliato (30/11/2026, Fede; dal 28/11 sera al 30/11 tornava
## da solo in 120 anni). La risemina si sblocca con l'epoca 2 (`risemina_possibile`).
const ANNI_MAI := 1 << 30


## Anni perché una cella tagliata torni bosco da tagliare: con la risemina ANNI_RICRESCITA, senza mai.
func anni_ricrescita_cella(c: Vector2i) -> int:
	return ANNI_MAI if celle_spoglie.has(c) else ANNI_RICRESCITA


func _anni_ricrescita_px(i: int) -> int:
	return ANNI_MAI if pixel_spogli.has(i) else ANNI_RICRESCITA
const ANNI_SENZA_TAGLIO := 10  # non più usato dalla legnaia (27/11/2026 sera)
const ANNI_CANTIERE_LEGNAIA := 2
## Dal centro del villaggio: 1000 m fino al 30/11/2026, 2000 dal 30/11 mezzogiorno (Fede: "legnaie
## anche più lontane"), così quando il bosco vicino è finito se ne raggiunge un altro.
const DISTANZA_MASSIMA_LEGNAIA := 2000.0
## Legnaie: {punto, cantiere, bosco (pixel di bosco attorno, dal più vicino: per la raccolta),
## celle ([distanza, cella da 10 m, valore], dalla più vicina: per il taglio), debito (m³ da tagliare),
## raggio (fino a dove ha tagliato), ultimo (anno dell'ultimo taglio), riposo, risemina, pixel (pixel
## abbattuti per metà o più), fatte (celle tagliate e non ancora ricresciute), attiva}.
var legnaie: Array = []
## Gli alberi della mappa (li dà la partita; nelle prove senza grafica la simulazione li calcola da sé).
var alberi: Alberi
## Se gli alberi in un punto ci sono ancora per l'uso del suolo (demolizioni del giocatore): x, z -> bool.
var albero_presente: Callable = func(_x: float, _z: float) -> bool: return true
## Celle da 10 m tagliate dalle legnaie: cella -> anno del taglio.
var celle_tagliate := {}
## Celle tagliate senza risemina: lì il bosco non ricresce (radura). È lo stesso dizionario di
## `celle_spoglie`: il nome resta per la partita, che blocca la ricrescita sulla mappa.
var celle_zona_attiva := {}
var celle_spoglie := {}
var pixel_spogli := {}
## Pixel di bosco abbattuti per metà o più: indice -> anno (per caccia, raccolta, mappe).
var tagliati := {}
var _celle_px := {}  # pixel -> celle con alberi
var _tagli_px := {}  # pixel -> celle tagliate
## Celle tagliate nell'ultimo anno: la partita le toglie dalla mappa, una alla volta.
var tagli_anno: Array[Vector2i] = []
## Alberi tagliati quest'anno, uno per uno (30/11/2026): [x, z, ripiantato]. La partita li toglie dalla
## mappa uno alla volta; `tagli_anno` dice le celle finite.
var alberi_anno: Array = []
## Celle delle radure vecchie ripiantate quest'anno dalle legnaie con la risemina (la partita le fa
## ricrescere sulla mappa).
var ripiantate_anno: Array[Vector2i] = []
## Risemina delle radure vecchie (30/11/2026 notte, Fede: "sì, risemina è risemina"): con la
## risemina accesa i boscaioli ripiantano anche le radure lasciate prima, dalla più vicina alla
## legnaia, tante celle da 10 m l'anno (numero di Claude: le radure entro 150 m tornano in circa 70
## anni, più i 60 della ricrescita).
const RADURE_RIPIANTATE_ANNO := 10
var _pixel_caduto := false
## Pixel abbattuti senza risemina: lì il bosco non ricresce (è `pixel_spogli`).
var zona_attiva := {}
var raccolta_legna := 0.0  # m³ raccolti l'ultimo anno senza abbattere
var tronchi_legna := 0.0  # m³ di tronchi abbattuti l'ultimo anno
var offerta_raccolta := 0.0
var capacita_taglio := 0.0
const ANNI_CANTIERE_GRANAIO := 3
var ultima_legna := 0.0
var offerta_legna := 0.0
var consumo_legna := 0.0
var consumo_focolari := 0.0
## Anni che mancano perché il granaio sia finito (0: pronto).
var cantiere_granaio := 0
## Bosco attorno al centro alla fondazione: il disboscamento si misura rispetto a questo.
var bosco_iniziale := 0.0
## Quota di bosco perso attorno al villaggio (0–1): erosione, piene più rapide, meno selvaggina.
var disboscamento := 0.0
## Capanno da pesca e Posta di caccia (decisioni di Fede del 25/11/2026): stessa dinamica della
## legnaia. Senza questi edifici caccia e pesca non spariscono, ma rendono circa un terzo: le
## famiglie cacciano e pescano attorno al villaggio. Il capanno va solo sulla riva di un fiume o di
## un torrente (si aggancia al punto di riva più vicino, girato verso l'acqua, fuori dalla palude);
## la posta al margine del bosco, con la schiena al bosco. Nessuna distanza minima tra edifici: chi
## li ammassa esaurisce il pesce o la selvaggina di quel tratto, ed è una scelta sua.
## Pesce e selvaggina sono locali (Fede, 25/11/2026): ogni riquadro di BLOCCO_RISORSE pixel ha la sua
## scorta; gli edifici vicini se la dividono, troppi la fanno calare, e lasciata stare si riprende in
## qualche anno. Il capanno rende di più sul fiume che sui torrenti, poco sulle paludi.
## Numeri: proposta di Claude, da tarare con le partite automatiche.
const RESA_SENZA_EDIFICIO := 0.33
const BLOCCO_RISORSE := 5  # pixel (200 m)
const RAGGIO_POSTA := 1000.0  # metri: fin dove vanno i cacciatori di una posta
const RAGGIO_CAPANNO := 600.0  # metri di fiume e di riva attorno al capanno
const CAPACITA_POSTA := 35.0  # cibo l'anno al massimo, con il bosco ricco attorno
const CAPACITA_CAPANNO := 35.0
const ANNI_CANTIERE_RISORSE := 2
const DISTANZA_MASSIMA_RISORSE := 1000.0  # dal centro del villaggio
## Aggancio (metri dal puntatore): il capanno alla riva più vicina, la posta al margine più vicino.
const AGGANCIO_RIVA := 30.0
const AGGANCIO_MARGINE := 60.0
## Quanto si riprendono ogni anno le scorte lasciate stare (quota di ciò che manca).
const RIPRESA_SELVAGGINA := 0.15
const RIPRESA_PESCE := 0.2
## Edifici: {punto (metri), verso (Vector2 verso l'acqua o il bosco), cantiere (anni), preso (cibo
## dell'ultimo anno), offerta (cibo che potrebbe dare)}; il capanno anche acqua ("fiume", "torrente").
var poste: Array = []
var capanni: Array = []
## Riquadri attorno al villaggio e agli edifici: bosco in piedi (pixel, la palude conta 0,3) e acqua
## (pixel pesati per tipo), ricontati con le risorse.
var celle_bosco := {}
var celle_acqua := {}
## Scorte per riquadro (0–1; assente = piena).
var scorta_selvaggina := {}
var scorta_pesce := {}
## Consenso per gruppo (decisione di Fede del 24–25/11/2026): anziani, famiglie, sacerdote; un solo
## indicatore (legittimita) con il dettaglio al passaggio. Il sacerdote diventa un gruppo con il
## luogo sacro; fino ad allora i presagi li leggono gli anziani.
var consenso := {"anziani": 60.0, "famiglie": 60.0, "sacerdote": 60.0}
var sacerdote_attivo := false
## Consenso di ogni gruppo negli ultimi anni (per la freccia dello specchietto dei rapporti di forza).
var storia_consenso := {"anziani": [], "famiglie": [], "sacerdote": []}
## Identità della città (decisione di Fede del 26/11/2026, `docs/epoche-future.md` § 2): quattro
## assi nascosti, da −1 a 1, mossi piano dalle politiche. Nel villaggio non cambiano nessuna regola:
## li legge lo specchietto dei rapporti di forza ("Si muove verso") e, all'evento soglia 1, servono a
## dare il nome al primo governo. terra: in comune (−1) o alle famiglie (+1); apertura: chiusa (−1) o
## aperta (+1); decide: pochi (−1) o molti (+1); governo: lascia fare (−1) o regola insieme (+1).
## identita_verso: dove le politiche di oggi spingono ciascun asse. Numeri: proposta di Claude.
var identita := {"terra": 0.0, "apertura": 0.0, "decide": 0.0, "governo": 0.0}
var identita_verso := {"terra": 0.0, "apertura": 0.0, "decide": 0.0, "governo": 0.0}
## Quanto in fretta l'identità segue le politiche: plastica all'inizio (circa 70 anni per fare metà
## della strada); nelle epoche dopo diventerà più lenta.
const PLASTICITA_IDENTITA := 0.01
## Luogo sacro (decisioni di Fede del 24–25/11/2026): cerchio di pali attorno a una pietra; si apre
## a 100 abitanti, costa legna e braccia con un cantiere, attira le case (germe della piazza). Il
## sacerdote diventa il terzo gruppo di consenso con la tappa dei 100 abitanti ed è contrariato finché
## il luogo sacro non è eretto (decisione di Fede del 25/11/2026 sera: così si è spinti a farlo);
## contento, presagi più chiari; scontento, presagi ambigui e più voci false. Numeri: proposta di Claude approvata da Fede il 25/11/2026 sera.
const COSTO_LUOGO_SACRO := 10.0
const ANNI_CANTIERE_LUOGO_SACRO := 3
const DISTANZA_LUOGO_SACRO := 400.0
var luogo_sacro := Vector2(-1, -1)
var cantiere_luogo_sacro := 0
## Scorrerie (voce 4 del todo; principi in era-origini.md, numeri: proposta di Claude approvata da Fede
## il 26/11/2026). Il primo "campo di sicurezza": le attira la ricchezza che si vede (animali, scorte),
## i casali, i pascoli lontani e i margini del contado poco usati; le frenano un sito alto e un abitato
## raccolto. Prima arrivano i segni (1–2 anni prima, 2–3 con la torre di avvistamento). Si aprono con
## la tappa dei 100 abitanti (quella del pascolo): furti di bestiame e bande di passaggio, più rari prima
## del 3500 a.C. e il doppio dopo (Fede, 01/12/2026: con l'inizio al 4000 a.C. le scorrerie partono
## semplici e raddoppiano più avanti; prima il raddoppio era al 4300 a.C., Neolitico recente). Le perdite dipendono dalla politica "pericolo" e
## dalla torre; dopo una scorreria le case nuove nascono più strette (memoria della paura).
const PROB_SCORRERIA := 0.016  # all'anno con ricchezza ed esposizione piene, senza difesa
const ANNO_SCORRERIE_FREQUENTI := -3500
## Scorrerie a decenni (Fede, 27/11/2026: "diradale a decenni", come i presagi; numeri proposti da
## Claude): almeno 250 anni dall'ultima scorreria e probabilità al 40%. Prima erano 2–20 in 3000 anni
## (una ogni 20 secondi a velocità 1 nei villaggi ricchi).
const ANNI_TRA_SCORRERIE_DECENNI := 250
const FATTORE_SCORRERIE_DECENNI := 0.4
const CAPI_RICCHEZZA := 80.0  # tanti capi fanno una ricchezza "piena"
const MESI_RICCHEZZA := 18.0
const PASCOLO_LONTANO := 300.0  # metri dal centro: oltre, gli animali sono esposti
const MARGINE_ABITATO := 150.0  # case del nucleo più lontane di così dal centro: ai margini
const ANNI_MEMORIA_RAZZIA := 15
## Torre di avvistamento (catalogo degli edifici, epoca 1; Fede: "perfetto tutto" del 26/11/2026).
const COSTO_TORRE := 8.0
const ANNI_CANTIERE_TORRE := 2
const DISTANZA_TORRE := 1200.0
const RILIEVO_TORRE := 2.0  # metri sopra la media dei dintorni: un dosso o un colle (la torre ora va ovunque)
const PERDITE_TORRE := 0.7
var torre := Vector2(-1, -1)
var cantiere_torre := 0
var gia_segni := false
var gia_sorgenti := false  # il primo presagio delle sorgenti apre la sua politica
var segni_tra := -1  # anni alla scorreria annunciata dai segni (-1: nessuna)
var segni_punto := Vector2(-1, -1)  # dove colpirà (nel mondo)
var segni_da := ""  # da dove: "nord", "sud-est"…
var memoria_scorrerie := 0.0
var case_razziate := {}  # lotto -> anno della scorreria vicina
var ultima_scorreria := {}  # {anno, capi, cibo, case, da}
var rischio_scorrerie := {}  # ultimo calcolo: {p, ricchezza, esposizione, difesa, …}
var rng_scorrerie := RandomNumberGenerator.new()
var _difesa_sito := 0.0
var _pericolo_prima := false
## Bosco sacro (tappa dei 150): la riserva, stesa a pennello sul bosco entro 1 km dal centro. Le
## legnaie non lo tagliano e le famiglie non vi dissodano; tagliarlo (Demolisci) offende il sacerdote,
## che lo vuole grande (pieno da circa 10 ettari).
const ETTARI_BOSCO_SACRO := 10.0
const DISTANZA_BOSCO_SACRO := 1000.0
var bosco_sacro := {}  # indice del pixel -> true
## Quota di presagi falsi: 25% di solito; con il sacerdote contento (60 o più) 15%, scontento
## (sotto 40) 40%.
const PRESAGI_FALSI := 0.25
## Piene che fertilizzano (decisione di Fede del 25/11/2026): i campi allagati da una piena di
## stagione ricevono limo e rendono di più per qualche anno.
const BONUS_LIMO := 1.25
const ANNI_LIMO := 3
var limo := {}  # indice del pixel -> anni rimasti
## Campi che si stancano e maggese: TOLTI il 28/11/2026 (Fede: "rimuoverei la dinamica del maggese,
## complica troppo la simulazione"). I campi rendono sempre uguale; restano le variabili vuote e
## fattore_stanchezza() = 1 per le partite salvate e per le viste. Prima: dal 25/11 un campo
## coltivato di fila rendeva meno dopo 40 anni, e dal 28/11 mattina si lasciava a maggese.
const ANNI_PRIMA_STANCHEZZA := 40.0
const ANNI_STANCHEZZA := 60.0
const PERDITA_STANCHEZZA := 0.35
const RIPOSO_PER_ANNO := 4.0
var stanchezza := {}  # indice del pixel -> anni di coltura di fila
var a_riposo := {}  # vuoto dal 28/11/2026 (maggese tolto)
## Pascolo e animali (decisioni di Fede del 25/11/2026): dalla tappa dei 100 abitanti. Zona di
## pascolo a pennello (come la zona agricola, le famiglie portano gli animali da sole) su prati,
## radure e margini del bosco, che lì non ricresce. Le due zone si parlano senza entrare in
## conflitto: su un campo coltivato gli animali pascolano solo le stoppie dopo il raccolto (poca
## erba, un po' di concime per l'anno dopo); un campo stanco o incolto diventa maggese (molta erba,
## riposo più rapido) e torna coltivato quando è buono. Un solo numero di capi: una decina alla
## tappa, +10% l'anno finché c'è erba (portata della zona), di più se il raccolto va alle famiglie
## (e cresce la disuguaglianza); oltre la portata smette di crescere e sui pendii dà erosione. Gli
## stranieri portano i loro animali; nelle annate cattive se ne macella quanto serve (scorta viva).
## Numeri: proposta di Claude approvata da Fede il 25/11/2026 sera.
const CAPI_INIZIALI := 10.0
const CAPI_ATTORNO_CASE := 12.0  # portata senza zona di pascolo: gli animali attorno alle case
const CRESCITA_CAPI := 0.10
const CRESCITA_CAPI_FAMIGLIE := 0.13
const CAPI_HA_PRATO := 2.0
const CAPI_HA_BOSCO := 0.7
const CAPI_HA_MAGGESE := 3.0  # non più usato (maggese tolto il 28/11/2026)
const CAPI_HA_STOPPIE := 0.5
const BONUS_STOPPIE := 1.05
const CIBO_PER_CAPO := 4.0  # cibo da un capo macellato
## Il pascolo dà cibo e concima i campi (28/11/2026, Fede: "i pascoli danno cibo e potenziano la
## resa dei campi"; numeri di Claude): ogni capo dà ogni anno latte, formaggio e qualche bestia
## (CIBO_ANNO_CAPO); il letame rende i campi fino al 20% in più, a pieno con un capo ogni quattro
## campi (CAPI_PER_CAMPO). Sostituisce le stoppie concimate (+5% sui soli campi nel pascolo).
const CIBO_ANNO_CAPO := 1.5
## Epoca 2: con l'aratro migliorano anche le altre risorse (28/11/2026 sera, Fede: "epoca 2 assieme al
## miglioramento dei campi anche quello delle altre risorse"; numeri di Claude): asce migliori e
## carri per la legna, bestie più robuste per il cibo degli animali.
const BONUS_LEGNA_EPOCA2 := 1.25
const BONUS_ANIMALI_EPOCA2 := 1.25


func cibo_per_capo() -> float:
	return CIBO_ANNO_CAPO * (BONUS_ANIMALI_EPOCA2 if epoca >= 2 else 1.0)
const CONCIME_MASSIMO := 0.2
const CAPI_PER_CAMPO := 0.25
var cibo_animali := 0.0  # cibo dagli animali quest'anno
var concime := 0.0  # resa in più dei campi per il letame (0–CONCIME_MASSIMO)
const CAPI_PER_STRANIERO := 0.5
const PENDIO := 0.08  # pendenza oltre cui il troppo pascolo erode (8%)
var pascolo := {}  # indice del pixel -> true
var capi := 0.0
var portata_capi := 0.0
var erba := 0.0  # quanto della portata è libera (0–1)
var maggese := {}  # campi a maggese quest'anno
var concimati := {}  # stoppie pascolate l'anno scorso: rendono un po' di più
var ultimi_macellati := 0
var pascolo_eccessivo := 0.0  # 0–1: troppi capi sui pendii (erosione, piene)
var disuguaglianza := 0.0  # 0–1: la mandria delle famiglie (prepara le famiglie eminenti)
var _pendii := {}  # cache: pixel -> vero se in pendio
var _anno_macellazione := -999999  # per non ripetere la riga di cronaca anno dopo anno
## Piena disastrosa annunciata: anni che mancano (-1: nessuna in arrivo).
var piena_tra := -1
## Siccità dopo un presagio ignorato: dura di più e i campi rendono meno (carestie B).
var siccita_grave := false
## Casali (decisione di Fede del 25/11/2026): dalla tappa "Territorio" il nucleo tiene fino a
## NUCLEO_MASSIMO abitanti; la crescita in più va in casali di 2–6 case nel contado (fino a 4 e a
## 800 m fino al 28/11/2026).
const NUCLEO_MASSIMO := 280.0
const CASE_PER_CASALE := 6  # 4 fino al 28/11/2026 (Fede: più posto nei casali)
const CASALE_DISTANZA_MIN := 300.0
## Quanto pesa il bosco contro un sito di casale (30/11/2026): più della paura delle piene, così
## i casali stanno nelle radure e lungo i campi; nel bosco solo se non c'è altro.
const BOSCO_CASALE := 20.0
const CASALE_DISTANZA_MAX := 1200.0  # 800 fino al 28/11/2026 (Fede: più posto nei casali)
const CASALE_SPAZIO := 200.0
var casali: Array[Vector2i] = []  # lotto al centro di ogni casale
var case_casale := {}  # lotto di una casa -> indice del casale
## Scheda della famiglia (decisione di Fede del 26/11/2026: una casa è una famiglia). Solo memoria,
## non cambia le dinamiche: l'anno in cui è nata ogni casa e, per le case delle famiglie accolte da
## fuori, l'anno del loro arrivo.
var nascita_case := {}  # lotto -> anno
var case_straniere := {}  # lotto -> anno dell'arrivo
var _case_stranieri_da_fare := 0
var _anno_stranieri := 0
## Umore di ogni famiglia (decisione di Fede del 26/11/2026): nel villaggio è solo lettura, e la media
## delle famiglie resta il consenso del gruppo. Dall'epoca 2 le famiglie si divideranno in eminenti e
## comuni secondo la posizione di prestigio che hanno ottenuto, e il loro umore comporrà il consenso
## (più peso alle eminenti). Il prestigio si registra già qui, nascosto: cresce ogni anno con la
## vicinanza al focolare e al luogo sacro e, con il raccolto alle famiglie, con gli animali (proposta
## di Claude accolta da Fede). Le case ricostruite dopo una piena disastrosa la ricordano.
var prestigio_case := {}  # lotto -> prestigio accumulato
## Famiglie eminenti e comuni (epoca 2; decisioni di Fede del 27/11/2026, `era-origini.md` § 6). Le
## eminenti vanno verso la nobiltà, le comuni sono le umili. La divisione nasce dalla partita: si apre
## quando il sesto più alto delle case tiene più di SOGLIA_DIVISIONE del prestigio; diventano eminenti
## le case con più prestigio, al più una su sei, e lo restano finché hanno la casa. Da lì i gruppi di
## consenso sono eminenti, comuni e sacerdote (nelle chiavi di `consenso`: "anziani" per le eminenti,
## "famiglie" per le comuni), e il consenso è la media degli umori delle case con le eminenti che
## pesano di più. I clan (gruppi di famiglie, la casata futura) per ora sono solo racconto.
const QUOTA_EMINENTI := 1.0 / 6.0
const SOGLIA_DIVISIONE := 0.35
const PESO_EMINENTI := {"Comunità": 2.0, "Consiglio dei clan": 3.0, "Casa dominante": 4.0}
const ANNI_NUOVA_EMINENTE := 10  # al più una famiglia nuova tra le eminenti ogni tanti anni
const CASE_DIVISIONE := 12  # sotto queste case la divisione non si apre
## Prestigio dall'epoca 2 (Fede, 01/12/2026): la divisione chiede anche che la casa più alta abbia
## accumulato almeno questo prestigio (circa un secolo accanto al focolare; meno anni con il fabbro,
## il recinto e il raccolto alle famiglie). Senza, scattava al primo anno dell'epoca 2 per la sola
## distanza dal focolare. Numero di Claude, da confermare.
const PRESTIGIO_DIVISIONE := 2.0
var famiglie_divise := false
var anno_divisione := 0
var eminenti := {}  # lotto -> anno in cui la famiglia è diventata eminente
var quota_prestigio := 0.0  # parte del prestigio in mano al sesto più alto delle case
var _anno_eminente := 0
var case_dopo_piena := {}  # lotto -> anno della piena che ha distrutto la casa di prima
var _case_piena_da_fare := 0
var _anno_piena := 0
var gia_piena_disastrosa := false
## Presagi: al massimo uno ogni secolo circa (proposta approvata da Fede il 25/11/2026).
const ANNI_TRA_PRESAGI := 100
## Ritmo dei presagi (Fede, 26/11/2026: "allenta i presagi, aumentali col sacerdote scontento";
## numeri proposti da Claude): a decenni almeno 400 anni fra l'uno e l'altro e meno probabili (uno
## ogni 6–7 secoli in media, prima erano uno ogni 2); con il sacerdote scontento (sotto 40) l'attesa
## si dimezza e la probabilità raddoppia, anche nei primi secoli.
const ANNI_TRA_PRESAGI_DECENNI := 400
const PROB_PRESAGIO_DECENNI := 0.004
const SACERDOTE_SCONTENTO := 40.0
var _ultimo_presagio := -99999
var gia_stranieri := false
var _stranieri_prima := false
var gia_carestia := false
## La zona agricola è piena (niente avviso: lo dice la mappa; decisione di Fede del 25/11/2026).
var zona_piena := false
var stat := {"carestie": 0, "flessioni": 0, "piene": 0, "siccita": 0, "fondazioni": 0, "presagi_letti": 0, "presagi_totali": 0, "abbandoni": 0, "febbri": 0, "segni": 0, "scorrerie": 0, "case_bruciate": 0}
var storia := {"pop": [], "cibo": [], "salute": [], "legittimita": [], "abbondanza": [], "legna": [], "capi": []}
## Cronaca: [{anno, testo, tipo ("", "buono", "allarme")}], la più recente in testa.
## Scala delle parole (Fede, 27/11/2026 sera: "una crisi è qualcosa di impattante, non una flessione,
## seppur grave"; "anche le piene vanno gestite"): "allarme" e gli avvisi rossi solo per ciò che pesa
## davvero (carestia, piena grande che distrugge case, scorreria che brucia case, il villaggio che si
## divide o è abbandonato, il luogo sacro abbattuto). Tutto il resto è cronaca normale: annate magre,
## flessioni, piene di stagione, febbri, siccità, segni, pascolo troppo fitto, un incendio dal forno.
var cronaca: Array = []
## Tutorial alle tappe (decisione di Fede del 26/11/2026, vedi Tutorial): spenti nelle prove senza
## partita; la partita li accende. Ogni scheda si mostra al massimo una volta per partita.
var tutorial_attivi := false
var _tutorial_visti := {}
## Decisioni che aspettano il giocatore: il tempo si ferma finché non sono risolte.
## Ognuna: {id, tipo, titolo, testo, opzioni: [{id, testo, nota}]}.
var decisioni: Array = []
## Notifiche discrete (decisione di Fede del 24/11/2026: ritmo meditativo; piene e carestie non
## fermano il gioco): {testo, pericolo (bool), punto (Vector2 nel mondo, x < 0 se nessuno)}.
var avvisi: Array = []
## Probabilità all'anno (decisione di Fede: le piene di stagione sono frequenti e toccano solo i
## campi più bassi; le piene disastrose sono rare; contano solo se toccano il villaggio).
const PROB_PIENA_STAGIONALE := 0.3
const PROB_PIENA_DISASTROSA := 0.0012  # dimezzata il 27/11/2026 sera (Fede: piene grandi più rare)
## Quanto il bosco tagliato attorno al villaggio fa crescere le piene grandi: 3 fino al 30/11/2026
## (probabilità ×4: una piena grande ogni 230 anni nel villaggio di Fede); 1 dal 30/11 notte (Fede:
## "abbassa il moltiplicatore"; il valore è di Claude): al più ×2, una ogni 400 anni circa.
const PESO_DISBOSCAMENTO_PIENE := 1.0
## Presagi, stranieri, carestie (decisioni di Fede del 25/11/2026; numeri da tarare).
const PROB_PRESAGIO := 0.012  # all'anno, quando un presagio può arrivare
const PROB_STRANIERI := 0.016  # all'anno con abbondanza piena
## Sotto questa quota di cibo mancante è un'annata magra: le scorte finiscono, ma non è carestia.
## Dal 27/11/2026 sera il 15% (prima il 5%; Fede: carestie più rare, ritmo meditativo): le famiglie
## stringono la cinghia e passano l'inverno.
const SOGLIA_CARESTIA := 0.15
## Fino a questa quota di cibo mancante è una flessione (cronaca); oltre è carestia (avviso rosso).
const SOGLIA_CARESTIA_VERA := 0.4
## Revisione R.2 (16/12/2026): la causa della fame si scrive (cronaca, avviso, filiera del cibo).
var causa_fame := ""
var ultimo_guasto := 0.0         # cibo andato a male quest'anno (filiera del cibo)
var ultimo_consumo := 0.0        # cibo mangiato quest'anno
var anno_flessione := -100000      # l'ultimo anno in cui è mancato cibo (le case non salgono)
var produzione_media := 0.0        # cibo prodotto in un anno, media lenta
var avviso_fame_dato := false
var anno_avviso_fame := -100000
## Al più un avviso delle scorte che calano ogni tanti anni (ritmo meditativo): una città al limite
## dei suoi campi non deve ricevere lo stesso avviso ogni pochi anni.
const ANNI_AVVISO_FAME := 100


## Perché manca il cibo, in parole: la prima causa che si vede quest'anno.
func _causa_fame(prodotto: float) -> String:
	if siccita > 0:
		return "la siccità ha seccato i campi lontani dall'acqua"
	if not campi.is_empty() and allagati.size() > campi.size() * 0.15:
		return "la piena ha preso i campi bassi"
	if not ultima_scorreria.is_empty() and int(ultima_scorreria["anno"]) >= anno - 1 and float(ultima_scorreria.get("cibo", 0.0)) > 0.0:
		return "la scorreria ha portato via le scorte"
	if produzione_media > 0.0 and prodotto < produzione_media * 0.8:
		return "un'annata cattiva ha dato meno del solito"
	if not granaio_pronto() and not granaio_comune_pronto():
		return "senza granaio un terzo delle scorte va a male"
	return "le bocche sono cresciute più dei campi"


## Il rimedio, in parole, per la causa della fame.
func _rimedio_fame(causa: String) -> String:
	if causa.contains("siccità"):
		return "I campi vicino al fiume e alle sorgenti reggono."
	if causa.contains("piena"):
		return "Campi più in alto, lontano dal fiume."
	if causa.contains("scorreria"):
		return "Una torre e le case raccolte difendono le scorte."
	if causa.contains("granaio"):
		return "Un granaio conserva le scorte."
	if causa.contains("annata"):
		return "Passerà; granaio e letame aiutano a reggere."
	return "Servono campi nuovi: allarga la zona agricola."


## Distanza in celle del prototipo dalla palude più vicina, per pixel.
var _d_palude := PackedFloat32Array()
var _prossimo_id := 1


func _init(d: MappaDati, seme: int = 1) -> void:
	dati = d
	n = d.lato
	rng.seed = seme
	rng_stranieri.seed = seme + 7919
	# Anche le scorrerie hanno il loro generatore: le altre vicende restano quelle di prima.
	rng_scorrerie.seed = seme + 104729
	# Presagi dell'evento soglia: generatore a parte, come per scorrerie e stranieri.
	rng_soglia.seed = seme + 15485863
	bosco_presente = func(i: int) -> bool: return dati.copertura[i] > 127
	_calcola_distanza_palude()


# ---------- dati della mappa ----------

func edificabile(i: int) -> bool:
	var t := dati.tipo[i]
	return t == MappaDati.TERRA or t == MappaDati.GESSI


func fert(i: int) -> float:
	return dati.fertilita[i] / 255.0 * 1.2


func piena(i: int) -> float:
	return dati.piena[i] / 255.0


func acqua_affidabile(i: int) -> float:
	return dati.acqua[i] / 255.0


func acqua_qualsiasi(i: int) -> float:
	return dati.acqua_stagionale[i] / 255.0


func px(p: Vector2i) -> int:
	return p.y * n + p.x


func px_di(i: int) -> Vector2i:
	return Vector2i(i % n, i / n)


func px_da_mondo(x: float, z: float) -> Vector2i:
	return dati.pixel_da_mondo(x, z)


func mondo_di_px(p: Vector2i) -> Vector2:
	return Vector2(p) * dati.metri_per_px


func lotto_da_mondo(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / LOTTO), floori(z / LOTTO))


func centro_lotto(l: Vector2i) -> Vector2:
	return (Vector2(l) + Vector2(0.5, 0.5)) * LOTTO


## Distanza a scacchiera in pixel.
static func cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _calcola_distanza_palude() -> void:
	_d_palude.resize(n * n)
	var coda: Array[int] = []
	for i in n * n:
		if dati.tipo[i] == MappaDati.PALUDE:
			_d_palude[i] = 0.0
			coda.append(i)
		else:
			_d_palude[i] = 1e9
	var testa := 0
	while testa < coda.size():
		var c := coda[testa]
		testa += 1
		var p := px_di(c)
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var q := p + Vector2i(dx, dy)
				if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
					continue
				var j := px(q)
				if _d_palude[j] > _d_palude[c] + 1.0:
					_d_palude[j] = _d_palude[c] + 1.0
					coda.append(j)
	for i in n * n:
		_d_palude[i] /= PX_CELLA


# ---------- cronaca e decisioni ----------

func _scrivi(testo: String, tipo := "") -> void:
	cronaca.push_front({"anno": anno, "testo": testo, "tipo": tipo})
	if cronaca.size() > 80:
		cronaca.pop_back()


## Avvisi rossi (Fede, 27/11/2026 sera: ritmo meditativo, "niente avvisi rossi ripetuti"): ogni
## tipo di avviso rosso (la parte prima dei due punti) al più una volta ogni ANNI_TRA_ROSSI anni; le
## altre volte resta solo la riga di cronaca.
const ANNI_TRA_ROSSI := 50
var _ultimi_rossi := {}


## Righe di cronaca che si ripetono (ripasso del ritmo, 27/11/2026 sera): a decenni la cronaca
## arrivava a una riga ogni due secondi, quasi tutte uguali (macellazioni, stranieri respinti, pendii,
## flessioni, eminenti). Una riga dello stesso tipo al più ogni `anni` anni nei primi secoli e ogni
## ANNI_RIGHE_DECENNI anni a decenni.
const ANNI_RIGHE_DECENNI := 100
var _ultime_righe := {}


func _scrivi_raro(chiave: String, testo: String, anni := 5, tipo := "") -> void:
	var attesa := ANNI_RIGHE_DECENNI if decenni else anni
	if _ultime_righe.has(chiave) and anno - int(_ultime_righe[chiave]) < attesa:
		return
	_ultime_righe[chiave] = anno
	_scrivi(testo, tipo)


func _notifica(testo: String, pericolo := false, punto := Vector2(-1, -1)) -> void:
	if pericolo:
		var tipo := testo.get_slice(":", 0).get_slice(".", 0).strip_edges()
		if _ultimi_rossi.has(tipo) and anno - int(_ultimi_rossi[tipo]) < ANNI_TRA_ROSSI:
			return
		_ultimi_rossi[tipo] = anno
	avvisi.append({"testo": testo, "pericolo": pericolo, "punto": punto})


func _decidi(tipo: String, titolo: String, testo: String, opzioni: Array) -> void:
	decisioni.append({"id": _prossimo_id, "tipo": tipo, "titolo": titolo, "testo": testo, "opzioni": opzioni})
	_prossimo_id += 1


## Le novità della partita (30/11/2026, Fede). Con il tutorial guidato (`tutorial_attivi`) ogni novità
## diventa un passo della guida (`guida`): un compito alla volta, con il tempo fermo finché non lo si
## fa. Senza, una scheda breve: "Hai accesso a una nuova tecnologia", con l'elenco sintetico di cosa si
## è scoperto (le schede dettagliate restano nel tutorial). `tappa` è il nome in testa alla scheda.
func tutorial(chiavi: Array, tappa: String) -> void:
	var nuove: Array = []
	for c in chiavi:
		if Tutorial.ha(c) and not _tutorial_visti.has(c):
			_tutorial_visti[c] = true
			nuove.append(c)
	if nuove.is_empty():
		return
	if tutorial_attivi:
		for c in nuove:
			guida.append(c)
		return
	# Senza tutorial: la fondazione si spiega da sola (schermata iniziale e lettura del sito); il
	# resto in una scheda breve.
	var elenco: Array = []
	for c in nuove:
		var sc := Tutorial.scheda(c)
		if bool(sc.get("solo_guida", false)):
			continue
		elenco.append(sc["avviso"])
	if elenco.is_empty():
		return
	# Senza la partita (prove della simulazione) le novità restano notifiche grigie.
	if not schede_novita:
		for a in elenco:
			_notifica(a, false, mondo_di_px(centro) if fondato else Vector2(-1, -1))
		return
	var titolo := "Hai accesso a una nuova tecnologia" if elenco.size() == 1 else "Hai accesso a nuove tecnologie"
	_decidi("novita", titolo, "Cosa hai scoperto:\n· " + "\n· ".join(elenco), [{"id": "continua", "testo": "Continua", "nota": ""}])
	decisioni[-1]["tappa"] = tappa
	decisioni[-1]["chiavi"] = nuove


## Le schede brevi delle novità: le accende la partita (e i giocatori "umani" delle prove).
var schede_novita := false


## Tutorial guidato (30/11/2026, Fede): i passi ancora da fare, nell'ordine, e quelli fatti.
var guida: Array = []
var _guida_pronta := {}  # passi informativi letti ("Continua")


## Il passo della guida in corso ("" se nessuno).
func guida_corrente() -> String:
	while not guida.is_empty() and passo_fatto(guida[0]):
		guida.pop_front()
	return "" if guida.is_empty() else String(guida[0])


## Con un passo da fare il tempo si ferma; nei passi di attesa ("lascia scorrere il tempo") no.
func guida_ferma() -> bool:
	var c := guida_corrente()
	return c != "" and String(Tutorial.scheda(c).get("tipo", "info")) != "attesa"


## "Continua" su un passo informativo, o "Più tardi" su un compito.
func guida_continua() -> void:
	var c := guida_corrente()
	if c != "":
		_guida_pronta[c] = true


## "Salta il tutorial": la guida finisce; le novità arriveranno come schede brevi.
func salta_tutorial() -> void:
	tutorial_attivi = false
	guida = []
	var resto: Array = []
	for d in decisioni:
		if d["tipo"] != "tutorial":
			resto.append(d)
	decisioni = resto


## Un passo della guida è fatto: per i compiti, quando nella partita c'è ciò che si chiedeva; per le
## spiegazioni, quando il giocatore le ha lette.
func passo_fatto(c: String) -> bool:
	# "Più tardi" (o Continua) lascia andare avanti anche un compito non fatto: non si resta bloccati
	# se manca, per esempio, la legna per costruire.
	if _guida_pronta.has(c):
		return true
	match c:
		"fondare":
			return fondato
		"zona":
			return not zona.is_empty()
		"campi":
			return campi.size() >= 4
		"legnaia":
			return not legnaie.is_empty()
		"sentiero":
			return not sentieri.is_empty()
		"granaio":
			return granaio.x >= 0.0
		"luogo_sacro":
			return luogo_sacro.x >= 0.0
		"pascolo":
			return not pascolo.is_empty()
		"fabbro":
			return not officine.is_empty()
		"abitato":
			return not zona_abitato.is_empty()
		"recinto":
			return recinto_tracciato()
		"risemina":
			return legnaie.any(func(l: Dictionary) -> bool: return risemina_legnaia(l))
		"aratro":
			return ammodernamenti["agricolo"] or campi_da_ammodernare() == 0
		# Epoca 2, voci J.4–J.8.
		"pozzo":
			return not pozzi.is_empty()
		"granaio_comune":
			return granaio_comune.x >= 0.0
		"santuario":
			return santuario
		"ponte":
			return not ponti.is_empty()
		"approdo":
			return capanni.any(func(e: Dictionary) -> bool: return e.has("approdo"))
		"scambio":
			return scambio.x >= 0.0
		"recinto_bestiame":
			return recinto_bestiame.x >= 0.0
	return _guida_pronta.has(c)


## Quante decisioni in attesa sono tutorial (le prove le contano a parte dalle pause vere).
func tutorial_in_attesa() -> bool:
	return not decisioni.is_empty() and decisioni[0]["tipo"] in ["tutorial", "novita", "nuove_tecnologie"]


func in_attesa() -> bool:
	return not decisioni.is_empty()


static func anno_testo(a: int) -> String:
	return "%d a.C." % -a if a < 0 else "%d d.C." % a


# ---------- valutazione del sito ----------

## Come il prototipo: acqua, fertilità attorno, rischio di piena, difesa, aria.
## Ogni voce: [testo, sfavorevole (bool)].
func valuta_sito(p: Vector2i) -> Dictionary:
	var i := px(p)
	var out := {}
	var a := acqua_affidabile(i)
	var s := acqua_qualsiasi(i)
	out["acqua"] = ["abbondante e affidabile", false] if a >= 0.77 else (["affidabile ma a distanza", false] if a >= 0.44 else (["solo stagionale (torrente)", true] if s >= 0.77 else ["scarsa", true]))
	var fs := 0.0
	var fc := 0
	var fl := piena(i)
	var es := 0.0
	var ec := 0
	var palude_vicina := 0
	for dy in range(-20, 21, 2):
		for dx in range(-20, 21, 2):
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			var j := px(q)
			if edificabile(j):
				fs += fert(j)
				fc += 1
			var d := maxi(absi(dx), absi(dy))
			if d <= 8:
				var t := dati.tipo[j]
				fl = maxf(fl, piena(j) if edificabile(j) else (0.6 if t == MappaDati.FIUME else (0.3 if t == MappaDati.PALUDE else 0.35)))
			if d <= 16:
				es += dati.altezze[j]
				ec += 1
				if dati.tipo[j] == MappaDati.PALUDE:
					palude_vicina += 1
	var fm := fs / maxf(fc, 1)
	out["fertilita"] = ["alta", false] if fm > 0.85 else (["buona", false] if fm > 0.65 else (["media", false] if fm > 0.45 else ["scarsa", true]))
	out["piena"] = ["alto", true] if fl > 0.5 else (["medio", true] if fl > 0.25 else (["basso", false] if fl > 0.0 else ["nullo", false]))
	# Campioni ogni 2 pixel: ognuno vale 4 pixel, cioè 1/4 di cella del prototipo.
	var relativa := dati.altezze[i] - es / maxf(ec, 1)
	var difesa := relativa / 12.0 + palude_vicina / 4.0 / 25.0
	out["difesa"] = ["buona", false] if difesa > 0.8 else (["discreta", false] if difesa > 0.3 else ["scarsa", true])
	var dm := _d_palude[i]
	out["aria"] = ["malsana, paludi vicine", true] if dm <= 3.0 else (["paludi non lontane", true] if dm <= 6.0 else ["salubre", false])
	var r := risorse_attorno(p)
	out["bosco"] = ["ricchi, molta selvaggina", false] if r["bosco"] > 550.0 else (["presenti", false] if r["bosco"] > 300.0 else ["pochi", true])
	out["pesca"] = ["buona, fiume vicino", false] if r["acqua"] > 150.0 else (["torrenti o fiume a distanza", false] if r["acqua"] > 40.0 else ["scarsa", true])
	# Quanto, da 0 a 1, per le barre della lettura del sito (per la piena: quanto è alto il rischio).
	out["valori"] = {
		"acqua": clampf(maxf(a, s * 0.6), 0.0, 1.0),
		"fertilita": clampf(fm / 1.2, 0.0, 1.0),
		"bosco": clampf(r["bosco"] / 900.0, 0.0, 1.0),
		"pesca": clampf(r["acqua"] / 300.0, 0.0, 1.0),
		"piena": clampf(fl, 0.0, 1.0),
		"difesa": clampf(difesa / 1.2, 0.0, 1.0),
		"aria": clampf(dm / 8.0, 0.0, 1.0),
	}
	out["sito"] = null
	for sito in dati.siti:
		if cheb(Vector2i(sito["px"]), p) <= 8:
			out["sito"] = sito
	return out


# ---------- azioni del giocatore ----------

func puo_fondare(p: Vector2i) -> bool:
	return not fondato and not finito and p.x >= 0 and edificabile(px(p))


## Valori degli alberi nelle celle delle legnaie: 1 fino al 27/11/2026, 2 con gli alberi che valgono
## quattro volte tanto (28/11). Le partite fondate prima restano a 1 e si aggiornano al caricamento.
var versione_legna := 1  # 3 dal 30/11/2026: alberi uno per uno nelle celle, valori triplicati


func fonda(p: Vector2i) -> void:
	if not puo_fondare(p):
		return
	fondato = true
	versione_legna = 3
	centro = p
	pop = 30.0
	cibo = 45.0
	salute = 70.0
	legittimita = 60.0
	selvaggina = 1.0
	_storia_selvaggina = []
	fonti = {"agricoltura": true, "caccia": true, "pesca": true}
	_caccia_eccessiva = false
	_anni_risorse = 0
	legna = LEGNA_INIZIALE
	legnaie = []
	celle_tagliate = {}
	celle_spoglie = {}
	pixel_spogli = {}
	celle_zona_attiva = celle_spoglie
	_tagli_px = {}
	poste = []
	capanni = []
	tagli_anno = []
	alberi_anno = []
	zona_attiva = pixel_spogli
	cibo_animali = 0.0
	concime = 0.0
	stanchezza = {}
	pascolo = {}
	capi = 0.0
	portata_capi = 0.0
	maggese = {}
	concimati = {}
	pascolo_eccessivo = 0.0
	consenso = {"anziani": 60.0, "famiglie": 60.0, "sacerdote": 60.0}
	# Le tappe raggiunte restano anche dopo una rifondazione: il sacerdote che ha già voce la tiene.
	sacerdote_attivo = sbloccato("luogo_sacro")
	luogo_sacro = Vector2(-1, -1)
	cantiere_luogo_sacro = 0
	bosco_sacro = {}
	cantiere_granaio = 0
	_azzera_scorrerie()
	_difesa_sito = float(valuta_sito(p)["valori"]["difesa"])
	limo = {}
	piena_tra = -1
	zona_piena = false
	_conta_riquadri()
	_risorse = _risorse_dai_riquadri()
	_anni_risorse = 5
	bosco_iniziale = _risorse["bosco"]
	disboscamento = 0.0
	_aggiorna_abbondanza()
	abbondanza_lenta = abbondanza
	casali = []
	case_casale = {}
	casali_entrati = {}
	posti_attratti = 0.0
	casale_in_attesa = -1
	anni_deficit = 0
	traffico = {}
	strade = {}
	anni_battuto = {}
	pixel_strada = {}
	gia_strada = false
	_contado_annunciato = CONTADO_MIN
	stat["fondazioni"] += 1
	var v := valuta_sito(p)
	var nome := (" presso il " + String(v["sito"]["nome"]).to_lower()) if v["sito"] != null else ""
	_scrivi("Fondazione%s. Acqua %s, rischio di piena %s." % [nome, v["acqua"][0], v["piena"][0]], "buono")
	# Le prime case sono gratis (si costruiscono con il bosco del sito).
	case_in_piedi = 9999
	disponi_case()
	# Tutorial della fondazione (Fede, 26/11/2026): gli strumenti del villaggio appena nato.
	tutorial(Tutorial.DOPO_FONDAZIONE, "Fondazione")


## Raggio del contado in metri: cresce con gli abitanti (decisione di Fede).
func raggio_contado() -> float:
	return clampf(CONTADO_MIN + (pop - 30.0) * CONTADO_PER_ABITANTE, CONTADO_MIN, CONTADO_MAX)


## Lo stesso raggio in pixel della mappa (arrotondato per eccesso), per scorrere i dintorni.
func raggio_campi() -> int:
	return ceili(raggio_contado() / dati.metri_per_px)


func a_portata(p: Vector2i) -> bool:
	if not fondato:
		return false
	return mondo_di_px(p).distance_to(mondo_di_px(centro)) <= raggio_contado() + 0.5


## Sentieri collegati al centro del villaggio (punti contigui, anche in diagonale). I sentieri
## sono liberi come in Cities: Skylines (decisione di Fede del 24/11/2026): un tratto isolato si
## può costruire, ma porta i campi più lontano solo quando è collegato.
var _collegati := {}
var _firma_collegati := 0

func sentieri_collegati() -> Dictionary:
	var firma := hash([sentieri.hash(), centro])
	if firma == _firma_collegati:
		return _collegati
	_firma_collegati = firma
	_collegati = {}
	if not fondato:
		return _collegati
	var presenti := {}
	for s in sentieri:
		presenti[s] = true
	var coda: Array[Vector2i] = []
	for s in sentieri:
		if cheb(px_di(s), centro) <= 1:
			_collegati[s] = true
			coda.append(px_di(s))
	while not coda.is_empty():
		var q: Vector2i = coda.pop_back()
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				var v := q + Vector2i(ox, oy)
				if v.x < 0 or v.y < 0 or v.x >= n or v.y >= n:
					continue
				var i := px(v)
				if presenti.has(i) and not _collegati.has(i):
					_collegati[i] = true
					coda.append(v)
	return _collegati


func collegato(p: Vector2i) -> bool:
	return fondato and (cheb(p, centro) <= 1 or sentieri_collegati().has(px(p)))


func _lotti_del_px(p: Vector2i) -> Rect2i:
	var a := lotto_da_mondo(p.x * dati.metri_per_px - dati.metri_per_px * 0.5, p.y * dati.metri_per_px - dati.metri_per_px * 0.5)
	return Rect2i(a, Vector2i(2, 2))


## Mentre si scorrono molti punti senza cambiare le case (dissodamento): i punti con una casa,
## calcolati una volta (prima si guardavano tutte le case per ogni punto della zona agricola).
var _px_case := {}
var _px_case_fermi := false

func _segna_px_case() -> void:
	_px_case = {}
	for c in case:
		var w := centro_lotto(c)
		var q := px_da_mondo(w.x, w.y)
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				var p := q + Vector2i(ox, oy)
				if _lotti_del_px(p).has_point(c):
					_px_case[p] = true
	_px_case_fermi = true


func _occupato_da_case(p: Vector2i) -> bool:
	if _px_case_fermi:
		return _px_case.has(p)
	var r := _lotti_del_px(p)
	for c in case:
		if r.has_point(c):
			return true
	return false


## Perché un campo non va: "" se va bene.
func motivo_campo(p: Vector2i) -> String:
	var i := px(p)
	if not edificabile(i):
		return "I campi vanno su terra asciutta, non su acqua o palude."
	if _occupato_da_case(p) or (granaio.x >= 0 and px_da_mondo(granaio.x, granaio.y) == p):
		return "Il terreno è occupato da case o dal granaio."
	if not a_portata(p):
		return "Fuori dal contado: oggi la gente va a lavorare fino a %d m dal villaggio. Il contado cresce con gli abitanti." % roundi(raggio_contado())
	if bosco_sacro.has(i):
		return "È bosco sacro: nessuno lo dissoda."
	return ""


## Dissoda i pixel indicati (che vanno bene) e restituisce quanti sono stati aggiunti.
func aggiungi_campi(lista: Array[Vector2i]) -> int:
	var aggiunti := 0
	for p in lista:
		var i := px(p)
		if not campi.has(i) and motivo_campo(p) == "":
			_legna_dal_dissodamento(i)
			campi.append(i)
			_tecnica_campi[i] = tecnica_corrente
			aggiunti += 1
	return aggiunti


## Aggiunge pixel alla zona agricola (solo terra asciutta dentro il contado). Restituisce quanti.
func aggiungi_zona(lista: Array[Vector2i]) -> int:
	var aggiunti := 0
	for p in lista:
		if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n:
			continue
		var i := px(p)
		if not zona.has(i) and edificabile(i) and a_portata(p):
			zona[i] = true
			aggiunti += 1
	return aggiunti


func togli_zona(lista: Array[Vector2i]) -> int:
	var tolti := 0
	for p in lista:
		if zona.erase(px(p)):
			tolti += 1
	return tolti


## Raggio dell'abitato in metri (dove nascono le case): i campi della zona agricola lo lasciano libero.
func raggio_abitato() -> float:
	var servono := ceili(abitanti_nucleo() / ABITANTI_PER_CASA)
	return (3 + ceili(1.4 * sqrt(servono)) + raggio_extra * 3) * LOTTO


## Resa attesa di un campo in un anno normale (per decidere quanti campi dissodare).
func _resa_attesa(i: int) -> float:
	# Le famiglie sanno quanto rende un campo al margine del bosco (la selvaggina lo rovina).
	_aggiorna_campi_serviti()
	var danni := 1.0 - 0.25 * selvaggina if _campi_al_bosco.has(i) else 1.0
	return RESA_CAMPO * fert(i) * 0.95 * (0.85 + 0.15 * acqua_qualsiasi(i)) * resa_tecnica(tecnica_corrente) * danni * fattore_letame(i) * fattore_granaio(i) / AREA_CELLA


## Le famiglie dissodano nella zona agricola i campi che mancano per sfamarsi: tanti quanti ne
## servono (più un piccolo margine), un po' ogni anno, dalla terra migliore e più vicina, lasciando
## libero l'abitato. Restituisce quanti campi sono stati dissodati.
func _dissoda_zona() -> int:
	if zona.is_empty() or not fonti["agricoltura"]:
		return 0
	# Le famiglie coltivano per mettere da parte, non solo per mangiare: è il margine che riempie le
	# scorte e fa crescere l'abbondanza (25/11/2026; prima +15%).
	var fabbisogno := pop * MARGINE_RACCOLTO - ultima_caccia - ultima_pesca - cibo_animali
	var attesa := 0.0
	var _t_attese := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_campi_serviti()
	# Come _resa_attesa(i) campo per campo, con i fattori dell'anno calcolati una volta sola
	# (01/12/2026, voce I.9: stesse moltiplicazioni nello stesso ordine, stessi risultati).
	var fe := dati.fertilita
	var aq := dati.acqua_stagionale
	var tec_a: float = resa_tecnica(tecnica_corrente)
	var danno_bosco := 1.0 - 0.25 * selvaggina
	var conc := 1.0 + concime
	var gran := 1.0 + BONUS_GRANAIO
	for i in campi:
		var danni := danno_bosco if _campi_al_bosco.has(i) else 1.0
		attesa += RESA_CAMPO * (fe[i] / 255.0 * 1.2) * 0.95 * (0.85 + 0.15 * (aq[i] / 255.0)) * tec_a * danni * (conc if _campi_letame.has(i) else 1.0) * (gran if _campi_granaio.has(i) else 1.0) / AREA_CELLA
	if misura_tempi:
		_segna_tempo("dissoda: rese attese", _t_attese)
	var _t_cand := Time.get_ticks_usec() if misura_tempi else 0
	var mancante := fabbisogno - attesa
	_attesa_campi = attesa
	# Quanta terra resta da dissodare (per il freno della crescita): si conta ogni anno se servono
	# campi, altrimenti ogni 5 anni (costa).
	var conta_libera := mancante > 0.0 or (anno - ANNO_INIZIO) % 5 == 0
	if mancante <= 0.0 and not conta_libera:
		zona_piena = false
		return 0
	var braccia := int(pop * 0.55 / 3.0 * AREA_CELLA)
	var massimo := mini(maxi(2, int(pop * DISSODAMENTO_PER_ABITANTE)), braccia - campi.size())
	if massimo <= 0:
		return 0
	var c := mondo_di_px(centro)
	var libero := raggio_abitato() + 20.0
	var candidati: Array[int] = []
	var gia := {}
	for i in campi:
		gia[i] = true
	_segna_px_case()
	# Come motivo_campo(p) != "", senza chiamate per ogni punto (01/12/2026, voce I.9).
	var tipi := dati.tipo
	var mpp := dati.metri_per_px
	var portata := raggio_contado() + 0.5
	var px_granaio := px_da_mondo(granaio.x, granaio.y) if granaio.x >= 0 else Vector2i(-99999, -99999)
	for i in zona:
		if gia.has(i):
			continue
		var p := Vector2i(i % n, i / n)
		var dc := (Vector2(p) * mpp).distance_to(c)
		if dc < libero:
			continue
		var t := tipi[i]
		if not (t == MappaDati.TERRA or t == MappaDati.GESSI) or _px_case.has(p) or p == px_granaio or dc > portata or bosco_sacro.has(i):
			continue
		candidati.append(i)
	_px_case_fermi = false
	if misura_tempi:
		_segna_tempo("dissoda: terra libera", _t_cand)
	_zona_libera = candidati.size()
	if mancante <= 0.0:
		zona_piena = false
		return 0
	# Zona piena: niente avviso (decisione di Fede del 25/11/2026), lo dice la mappa.
	zona_piena = candidati.is_empty()
	if candidati.is_empty():
		return 0
	var pregio := {}
	for i in candidati:
		pregio[i] = fert(i) - mondo_di_px(px_di(i)).distance_to(c) / 1500.0
	candidati.sort_custom(func(a: int, b: int) -> bool: return pregio[a] > pregio[b])
	var nuovi := 0
	for i in candidati:
		if mancante <= 0.0 or nuovi >= massimo:
			break
		_legna_dal_dissodamento(i)
		campi.append(i)
		_tecnica_campi[i] = tecnica_corrente
		mancante -= _resa_attesa(i)
		nuovi += 1
	return nuovi


## Dissodare un pixel di bosco dà legna (si abbatte il bosco).
func _legna_dal_dissodamento(i: int) -> void:
	if fondato and bosco_presente.call(i):
		legna += LEGNA_DISSODAMENTO


func togli_campi(lista: Array[Vector2i]) -> int:
	var tolti := 0
	for p in lista:
		var k := campi.find(px(p))
		if k >= 0:
			campi.remove_at(k)
			_tecnica_campi.erase(px(p))
			tolti += 1
	return tolti


## Il punto della rete (centro o sentieri) più vicino a `p`: da qui parte un sentiero quando è
## acceso "Collega alla rete".
func punto_rete_vicino(p: Vector2i) -> Vector2i:
	var migliore := centro
	var d := cheb(p, centro)
	for s in sentieri:
		var q := px_di(s)
		if cheb(p, q) < d:
			d = cheb(p, q)
			migliore = q
	return migliore


## Punti della mappa toccati da un tratto dritto da `a` a `b` (compresi gli estremi).
func punti_tratto(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var passi := maxi(cheb(a, b), 1)
	var out: Array[Vector2i] = []
	for k in range(0, passi + 1):
		var q := Vector2i(roundi(lerpf(a.x, b.x, float(k) / passi)), roundi(lerpf(a.y, b.y, float(k) / passi)))
		if out.is_empty() or out[-1] != q:
			out.append(q)
	return out


## Perché un sentiero da `a` a `b` non si può tracciare: "" se va bene.
func motivo_sentiero(a: Vector2i, b: Vector2i) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if a == b:
		return "Scegli dove finisce il sentiero."
	var nuovi := 0
	for q in punti_tratto(a, b):
		if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
			return "Fuori dalla mappa."
		var t := dati.tipo[px(q)]
		if t == MappaDati.FIUME or t == MappaDati.PALUDE:
			return "Non attraversa il fiume né la palude."
		if q != centro and not sentieri.has(px(q)):
			nuovi += 1
	if nuovi == 0:
		return "Il sentiero passa già da qui."
	if not puo_cominciare_sentiero(a):
		return FUORI_TERRITORIO_INIZIO
	if not nel_territorio(b):
		if epoca >= 2:
			return "Fuori dal territorio: un sentiero arriva fino alla linea tratteggiata (oggi %d m dal villaggio, oltre il contado verso la valle) o a un edificio del villaggio." % roundi(raggio_sentieri())
		return "Fuori dal territorio: un sentiero arriva nel contado (la linea tratteggiata, oggi %d m dal villaggio) o a un edificio del villaggio, come una legnaia lontana." % roundi(raggio_contado())
	if sentieri.size() + nuovi > max_sentiero():
		return "Sentieri lunghi al massimo %d km in tutto." % roundi(max_sentiero() * dati.metri_per_px / 1000.0)
	return ""


## Limiti del villaggio per i sentieri (30/11/2026, Fede: "bisogna gestire i limiti cittadini,
## posso tracciare sentieri per tutta la mappa"; regola proposta da Claude): un tratto deve finire
## nel contado o presso un edificio del villaggio fuori dal contado (legnaie, capanni, poste, torre,
## casali), e cominciare in uno di questi posti o sulla rete. Così si raggiungono le legnaie lontane,
## ma non si attraversa la mappa.
const VICINO_EDIFICIO_SENTIERO := 150.0


const FUORI_TERRITORIO_INIZIO := "Fuori dal territorio: un sentiero comincia nel contado (la linea tratteggiata), sulla rete o a un edificio del villaggio."


## Quanti pixel di sentiero si possono tracciare in tutto: il doppio dall'epoca 2.
func max_sentiero() -> int:
	return MAX_SENTIERO_EPOCA2 if epoca >= 2 else MAX_SENTIERO


## Fin dove arrivano i sentieri dal centro: il contado, e dall'epoca 2 anche oltre, verso la valle.
func raggio_sentieri() -> float:
	return raggio_contado() + (OLTRE_CONTADO_SENTIERI if epoca >= 2 else 0.0)


func puo_cominciare_sentiero(p: Vector2i) -> bool:
	return p == centro or nel_territorio(p) or sentieri.has(px(p))


func nel_territorio(p: Vector2i) -> bool:
	if not fondato:
		return false
	var w := mondo_di_px(p)
	if w.distance_to(mondo_di_px(centro)) <= raggio_sentieri() + dati.metri_per_px * 0.5:
		return true
	var punti: Array = []
	for e in legnaie + capanni + poste + officine:
		punti.append(e["punto"])
	for c in casali:
		punti.append(centro_lotto(c))
	if torre.x >= 0:
		punti.append(torre)
	for q in punti:
		if (q as Vector2).distance_to(w) <= VICINO_EDIFICIO_SENTIERO:
			return true
	return false


## Traccia un sentiero dritto da `a` a `b` (come in Cities: Skylines, l'inizio è libero).
## Restituisce "" se fatto, altrimenti il motivo.
func traccia_sentiero_da(a: Vector2i, b: Vector2i) -> String:
	var m := motivo_sentiero(a, b)
	if m != "":
		return m
	var tratto: Array[int] = []
	for q in punti_tratto(a, b):
		if q != centro and not sentieri.has(px(q)) and not tratto.has(px(q)):
			tratto.append(px(q))
	sentieri.append_array(tratto)
	tratti_sentiero.append([a, b])
	# Dove il sentiero attraversa il recinto nasce una porta.
	if recinto_tracciato():
		calcola_porte()
	# Le case sul nuovo sentiero si spostano.
	var prima := case.size()
	case = case.filter(func(c: Vector2i) -> bool: return not tratto.has(px(px_da_mondo(centro_lotto(c).x, centro_lotto(c).y))))
	if case.size() != prima:
		disponi_case()
	return ""


## Strada tracciata dal giocatore (revisione R.1, 16/12/2026; Fede: sì, dall'epoca 2): nasce già
## strada, anche sopra un sentiero che c'è, e costa legna (COSTO_STRADA_PUNTO per punto da 40 m).
## Prima dell'abitato le strade nascono solo dai sentieri più battuti.
const COSTO_STRADA_PUNTO := 1.0


func costo_strada(a: Vector2i, b: Vector2i) -> float:
	return COSTO_STRADA_PUNTO * punti_tratto(a, b).size()


func motivo_strada(a: Vector2i, b: Vector2i) -> String:
	if epoca < 2:
		return "Le strade si tracciano dall'abitato; prima nascono dai sentieri più battuti."
	var m := motivo_sentiero(a, b)
	if m != "" and m != "Il sentiero passa già da qui.":
		return m
	if strade.has(chiave_tratto([a, b])):
		return "La strada c'è già."
	var costo := costo_strada(a, b)
	if legna < costo:
		return "Una strada di %d m costa %d di legna (ne hai %d)." % [roundi(punti_tratto(a, b).size() * dati.metri_per_px), roundi(costo), floori(legna)]
	return ""


func traccia_strada_da(a: Vector2i, b: Vector2i) -> String:
	var m := motivo_strada(a, b)
	if m != "":
		return m
	var costo := costo_strada(a, b)
	if motivo_sentiero(a, b) == "":
		traccia_sentiero_da(a, b)
	elif not tratti_sentiero.any(func(t: Array) -> bool: return chiave_tratto(t) == chiave_tratto([a, b])):
		tratti_sentiero.append([a, b])
	var k := chiave_tratto([a, b])
	strade[k] = anno
	anni_battuto[k] = ANNI_STRADA
	for q in punti_tratto(a, b):
		if sentieri.has(px(q)):
			pixel_strada[px(q)] = true
	legna -= costo
	gia_strada = true
	_scrivi("Si traccia una strada nuova: %d m, %d di legna." % [roundi(punti_tratto(a, b).size() * dati.metri_per_px), roundi(costo)])
	return ""


## Prolunga la rete dal suo punto più vicino fino a `p` (come "Collega alla rete").
func traccia_sentiero(p: Vector2i) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	return traccia_sentiero_da(punto_rete_vicino(p), p)


func motivo_granaio(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if granaio.x >= 0:
		return "Il granaio c'è già."
	if not sbloccato("granaio"):
		return "Il granaio si apre con la tappa \"%s\" (%d abitanti)." % [TAPPE[tappa_di("granaio")]["nome"], TAPPE[tappa_di("granaio")]["abitanti"]]
	if legna < COSTO_GRANAIO:
		return "Servono %d di legna per costruire il granaio (ora %d)." % [roundi(COSTO_GRANAIO), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var i := px(p)
	if not edificabile(i) or campi.has(i) or sentieri.has(i) or cheb(p, centro) > 2 * PX_CELLA or p == centro:
		return "Il granaio va costruito su terra libera, vicino al centro del villaggio (entro 320 m)."
	if not _quattro_lotti_liberi(punto):
		return "Il granaio occupa quattro lotti, tutti su terra asciutta e libera."
	return ""


func costruisci_granaio(punto: Vector2) -> String:
	var m := motivo_granaio(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	granaio = angolo
	legna -= COSTO_GRANAIO
	cantiere_granaio = ANNI_CANTIERE_GRANAIO
	_scrivi("Si comincia a costruire il granaio: servono %d anni di lavoro." % ANNI_CANTIERE_GRANAIO)
	disponi_case()
	return ""


# ---------- pascolo e animali ----------

## Perché qui non si può stendere il pascolo ("" se si può): terra asciutta o bosco, dentro il contado.
func motivo_pascolo(p: Vector2i) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("pascolo"):
		return "Il pascolo si apre con la tappa \"%s\" (%d abitanti)." % [TAPPE[tappa_di("pascolo")]["nome"], TAPPE[tappa_di("pascolo")]["abitanti"]]
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n:
		return "Fuori dalla mappa."
	var i := px(p)
	if not edificabile(i):
		return "Il pascolo va su prati, radure e boschi, non sull'acqua o nella palude."
	if not a_portata(p):
		return "Fuori dal contado: oggi le famiglie portano gli animali fino a %d m dal villaggio." % roundi(raggio_contado())
	if bosco_sacro.has(i):
		return "È bosco sacro: lì non si pascola."
	return ""


func aggiungi_pascolo(lista: Array[Vector2i]) -> int:
	var aggiunti := 0
	for p in lista:
		if motivo_pascolo(p) == "" and not pascolo.has(px(p)):
			pascolo[px(p)] = true
			aggiunti += 1
	return aggiunti


## Opzione "Togli" (decisione di Fede del 25/11/2026 sera): toglie il pascolo e lascia campi e animali.
func togli_pascolo(lista: Array[Vector2i]) -> int:
	var tolti := 0
	for p in lista:
		if p.x >= 0 and p.y >= 0 and p.x < n and p.y < n and pascolo.erase(px(p)):
			tolti += 1
	return tolti


func _pendio(i: int) -> bool:
	if not _pendii.has(i):
		var p := px_di(i)
		var w := mondo_di_px(p)
		var d := dati.metri_per_px
		var pend := (absf(dati.quota(w.x + d, w.y) - dati.quota(w.x - d, w.y)) + absf(dati.quota(w.x, w.y + d) - dati.quota(w.x, w.y - d))) / (2.0 * d)
		_pendii[i] = pend > PENDIO
	return _pendii[i]


## Ettari di pascolo per tipo di terra: prato, bosco, maggese, stoppie (dopo l'ultimo anno).
func ettari_pascolo() -> Dictionary:
	var e := {"prato": 0.0, "bosco": 0.0, "maggese": 0.0, "stoppie": 0.0}
	for i in pascolo:
		var k := "prato"
		if campi.has(i):
			k = "stoppie"
		elif bosco_in_piedi(i):
			k = "bosco"
		e[k] += AREA_PIXEL_HA
	return e


## Un anno di pascolo, dopo il raccolto: portata della zona, maggese e stoppie, crescita della
## mandria, erosione sui pendii, disuguaglianza se gli animali sono delle famiglie.
func _pascola(lavorati: Dictionary) -> void:
	maggese = {}
	if not sbloccato("pascolo"):
		return
	if capi <= 0.0 and portata_capi <= 0.0:
		capi = CAPI_INIZIALI
		_scrivi("Le famiglie tengono una decina di animali attorno alle case.")
	portata_capi = CAPI_ATTORNO_CASE + (CAPI_RECINTO_BESTIAME if recinto_bestiame_pronto() else 0.0)
	var in_pendio := 0
	for i in pascolo:
		if campi.has(i):
			# Stoppie: dopo il raccolto (o il campo incolto), un po' d'erba.
			portata_capi += CAPI_HA_STOPPIE * AREA_PIXEL_HA
		elif bosco_in_piedi(i):
			portata_capi += CAPI_HA_BOSCO * AREA_PIXEL_HA
		else:
			portata_capi += CAPI_HA_PRATO * AREA_PIXEL_HA
		if _pendio(i):
			in_pendio += 1
	concimati = {}
	var famiglie := politica("raccolto") == "famiglie"
	# Ai segni di pericolo, con animali raccolti vicino alle case, la mandria non cresce.
	var raccolti := in_allerta() and politica("pericolo") == "raccogliere"
	if capi < portata_capi and not raccolti:
		capi = minf(portata_capi, capi * (1.0 + (CRESCITA_CAPI_FAMIGLIE if famiglie else CRESCITA_CAPI)))
	else:
		# Più capi che erba (la zona si è ristretta): una parte si vende o si macella.
		capi -= (capi - portata_capi) * 0.3
	erba = clampf(1.0 - capi / maxf(portata_capi, 1.0), 0.0, 1.0)
	cibo_animali = capi * cibo_per_capo()
	# Il letame va ai campi vicini ai pascoli (revisione R.1): più capi per campo concimato, più resa.
	_aggiorna_campi_serviti()
	concime = CONCIME_MASSIMO * clampf(capi / maxf(1.0, _campi_letame.size() * CAPI_PER_CAMPO), 0.0, 1.0)
	# Erosione: la mandria piena sui pendii della zona di pascolo.
	var quota_pendii := float(in_pendio) / maxf(1.0, pascolo.size())
	var prima := pascolo_eccessivo
	pascolo_eccessivo = clampf((capi / maxf(portata_capi, 1.0) - 0.9) / 0.1, 0.0, 1.0) * quota_pendii
	if pascolo_eccessivo > 0.3 and prima <= 0.3:
		_scrivi_raro("pendii", "Troppi animali sui pendii: l'erba non ricresce e la terra comincia a scendere.", 30)
	# Gli animali delle famiglie arricchiscono chi ne ha di più (decisione di Fede del 25/11/2026).
	var meta := clampf(capi / 300.0, 0.0, 1.0) if famiglie else 0.0
	disuguaglianza += (meta - disuguaglianza) * 0.05


# ---------- luogo sacro, sacerdote, bosco sacro ----------

func motivo_luogo_sacro(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if luogo_sacro.x >= 0:
		return "Il luogo sacro c'è già."
	if not sbloccato("luogo_sacro"):
		return "Il luogo sacro si apre con la tappa \"%s\" (%d abitanti)." % [TAPPE[tappa_di("luogo_sacro")]["nome"], TAPPE[tappa_di("luogo_sacro")]["abitanti"]]
	if legna < COSTO_LUOGO_SACRO:
		return "Servono %d di legna per il luogo sacro (ora %d)." % [roundi(COSTO_LUOGO_SACRO), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var i := px(p)
	if not edificabile(i) or campi.has(i) or sentieri.has(i) or p == centro:
		return "Il luogo sacro va su terra asciutta e libera, non su campi o sentieri."
	if not _quattro_lotti_liberi(punto):
		return "Il luogo sacro occupa quattro lotti, tutti su terra asciutta e libera."
	if punto.distance_to(mondo_di_px(centro)) > DISTANZA_LUOGO_SACRO:
		return "Il luogo sacro va vicino al villaggio, entro %d m dal centro." % roundi(DISTANZA_LUOGO_SACRO)
	return ""


func costruisci_luogo_sacro(punto: Vector2) -> String:
	var m := motivo_luogo_sacro(punto)
	if m != "":
		return m
	# Due lotti per due dal 01/12/2026 (regola di Fede: gli edifici che non sono case sono più grandi).
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	luogo_sacro = angolo
	legna -= COSTO_LUOGO_SACRO
	cantiere_luogo_sacro = ANNI_CANTIERE_LUOGO_SACRO
	_scrivi("Si comincia a erigere il luogo sacro: servono %d anni di lavoro." % ANNI_CANTIERE_LUOGO_SACRO)
	disponi_case()
	return ""


func luogo_sacro_pronto() -> bool:
	return luogo_sacro.x >= 0 and cantiere_luogo_sacro <= 0


# ---------- pozzo, granaio comune, santuario (voce J.4, 01/12/2026) ----------
# Ok di Fede del 01/12/2026 (15:46) al riepilogo di Claude; i numeri sono proposte di Claude (P).
# Tutti e tre occupano due lotti per due (regola di Fede) e si fanno prima con la Comunità.
## Pozzo: con le zone dell'abitato. Toglie metà del danno delle case fitte alle case dentro il recinto
## che ha a portata (RAGGIO_POZZO); al più POZZI_MASSIMI.
const COSTO_POZZO := 30.0
const ANNI_CANTIERE_POZZO := 3
const POZZI_MASSIMI := 3
const RAGGIO_POZZO := 150.0
## Granaio comune: con il recinto finito, dentro il recinto. Conserva meglio (si guasta un ventesimo
## l'anno invece di un decimo), le razzie non lo toccano, e attira i casali. Chi ne tiene le chiavi
## (`chiavi_granaio`) decide a chi serve: alle comuni (nelle carestie distribuisce: metà dei morti e
## delle febbri della fame) o alle eminenti (prestigio e potere ai pochi).
const COSTO_GRANAIO_COMUNE := 60.0
const ANNI_CANTIERE_GRANAIO_COMUNE := 6
## Santuario: si alza sul luogo sacro dalla tappa dell'Età del bronzo. Il sacerdote è più contento
## (presagi più chiari), le eminenti ne traggono prestigio, il centro attira di più.
const COSTO_SANTUARIO := 50.0
const ANNI_CANTIERE_SANTUARIO := 6
var pozzi: Array = []  # {"punto": Vector2 (incrocio di quattro lotti), "cantiere": int}
var granaio_comune := Vector2(-1, -1)
var cantiere_granaio_comune := 0
var chiavi_granaio := "comuni"
var santuario := false
var cantiere_santuario := 0


func pozzi_pronti() -> Array:
	return pozzi.filter(func(e: Dictionary) -> bool: return int(e["cantiere"]) <= 0)


## Indice del pozzo vicino al punto (-1 se non ce n'è).
func pozzo_vicino(punto: Vector2, raggio := 24.0) -> int:
	for k in pozzi.size():
		if (pozzi[k]["punto"] as Vector2).distance_to(punto) <= raggio:
			return k
	return -1


func motivo_pozzo(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("pozzo"):
		return "Il pozzo arriva con le zone dell'abitato."
	if pozzi.size() >= POZZI_MASSIMI:
		return "Ci sono già %d pozzi: bastano per tutto l'abitato." % POZZI_MASSIMI
	if legna < COSTO_POZZO:
		return "Servono %d di legna per il pozzo (ora %d)." % [roundi(COSTO_POZZO), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)) or sentieri.has(px(p)) or p == centro:
		return "Il pozzo va su terra asciutta e libera, non su un sentiero."
	if not a_portata(p):
		return "Il pozzo va dentro il contado, vicino alle case."
	if not _quattro_lotti_liberi(punto, true):
		return "Il pozzo occupa quattro lotti, tutti su terra asciutta e senza altri edifici."
	for e in pozzi:
		if (e["punto"] as Vector2).distance_to(punto) < RAGGIO_POZZO:
			return "C'è già un pozzo qui vicino (a meno di %d m)." % roundi(RAGGIO_POZZO)
	return ""


func costruisci_pozzo(punto: Vector2) -> String:
	var m := motivo_pozzo(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	_togli_campi_sotto(angolo)
	pozzi.append({"punto": angolo, "cantiere": ANNI_CANTIERE_POZZO})
	legna -= COSTO_POZZO
	_scrivi("Si comincia a scavare un pozzo: servono %d anni di lavoro." % ANNI_CANTIERE_POZZO)
	disponi_case()
	return ""


## Parte delle case dentro il recinto che hanno un pozzo finito a portata (0–1).
func copertura_pozzi() -> float:
	var pronti := pozzi_pronti()
	if pronti.is_empty() or not recinto_pronto():
		return 0.0
	var poli := _poligono(recinto_punti)
	var dentro := 0
	var servite := 0
	for l in case:
		var w := centro_lotto(l)
		if not Geometry2D.is_point_in_polygon(w, poli):
			continue
		dentro += 1
		for e in pronti:
			if (e["punto"] as Vector2).distance_to(w) <= RAGGIO_POZZO:
				servite += 1
				break
	return float(servite) / float(dentro) if dentro > 0 else 0.0


func granaio_comune_pronto() -> bool:
	return granaio_comune.x >= 0 and cantiere_granaio_comune <= 0


func motivo_granaio_comune(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if granaio_comune.x >= 0:
		return "Il granaio comune c'è già."
	if not sbloccato("granaio_comune"):
		return "Il granaio comune arriva con il recinto finito."
	if legna < COSTO_GRANAIO_COMUNE:
		return "Servono %d di legna per il granaio comune (ora %d)." % [roundi(COSTO_GRANAIO_COMUNE), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)) or sentieri.has(px(p)) or p == centro:
		return "Il granaio comune va su terra asciutta e libera, non su un sentiero."
	if not dentro_recinto(punto) or distanza_recinto(punto) < 30.0:
		return "Il granaio comune va dentro il recinto, lontano dal terrapieno."
	if not _quattro_lotti_liberi(punto, true):
		return "Il granaio comune occupa quattro lotti, tutti su terra asciutta e senza altri edifici."
	return ""


func costruisci_granaio_comune(punto: Vector2) -> String:
	var m := motivo_granaio_comune(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	_togli_campi_sotto(angolo)
	granaio_comune = angolo
	legna -= COSTO_GRANAIO_COMUNE
	cantiere_granaio_comune = ANNI_CANTIERE_GRANAIO_COMUNE
	_scrivi("Si comincia a costruire il granaio comune: servono %d anni di lavoro." % ANNI_CANTIERE_GRANAIO_COMUNE)
	disponi_case()
	return ""


## Chi tiene le chiavi del granaio comune: "comuni" o "eminenti".
func scegli_chiavi_granaio(chi: String) -> void:
	if chi == chiavi_granaio or not chi in ["comuni", "eminenti"]:
		return
	chiavi_granaio = chi
	_scrivi("Le chiavi del granaio comune passano %s." % ("alle famiglie comuni: nelle annate cattive si distribuisce" if chi == "comuni" else "alle famiglie eminenti: le scorte sono loro da dare"))


func santuario_pronto() -> bool:
	return santuario and luogo_sacro_pronto() and cantiere_santuario <= 0


func motivo_santuario(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if santuario:
		return "Il santuario c'è già."
	if not sbloccato("santuario"):
		return "Il santuario arriva con l'Età del bronzo."
	if not luogo_sacro_pronto():
		return "Il santuario si alza sul luogo sacro: prima serve il luogo sacro finito."
	if luogo_sacro.distance_to(punto) > 40.0:
		return "Il santuario si alza sul luogo sacro: fai clic lì."
	if legna < COSTO_SANTUARIO:
		return "Servono %d di legna per il santuario (ora %d)." % [roundi(COSTO_SANTUARIO), floori(legna)]
	return ""


func costruisci_santuario(punto: Vector2) -> String:
	var m := motivo_santuario(punto)
	if m != "":
		return m
	santuario = true
	cantiere_santuario = ANNI_CANTIERE_SANTUARIO
	legna -= COSTO_SANTUARIO
	_scrivi("Sul luogo sacro si comincia ad alzare un santuario: servono %d anni di lavoro." % ANNI_CANTIERE_SANTUARIO)
	return ""


# ---------- evento soglia 2: la città si dà le leggi (voce J.10, 03/12/2026) ----------
# Ok di Fede del 03/12/2026 (10:20) al riepilogo di Claude; decisione di Fede del 01/12/2026: può
# arrivare prima del 700 a.C., quando i casali sono entrati nel centro. Numeri di Claude (P).
## Dal ANNO_SOGLIA2, con QUOTA_SOGLIA2 delle famiglie dei casali entrate e almeno ABITANTI_SOGLIA2
## abitanti, o comunque al 700 a.C.: il dilemma "a chi
## dare la cittadinanza?" (scelta che ferma il gioco). Dalla risposta e dal governo di oggi nasce la
## forma della città-stato (era-antichita.md § 4, decisa il 26/11): Assemblea dei cittadini,
## Consiglio delle grandi famiglie o Capo sacro della città. Poi il riepilogo e la fine del prototipo.
const ANNO_SOGLIA2 := -900
const QUOTA_SOGLIA2 := 0.85
const ABITANTI_SOGLIA2 := 800.0
var presagi_soglia2 := 0
var soglia2_chiesta := false
var cittadinanza := ""         # "tutti", "antichi", "grandi"
var governo_citta := ""


func soglia2_pronta() -> bool:
	return epoca == 2 and anno >= ANNO_SOGLIA2 and quota_sinecismo() >= QUOTA_SOGLIA2 and pop >= ABITANTI_SOGLIA2


func _prova_soglia2() -> void:
	if epoca != 2 or finito or soglia2_chiesta:
		return
	# I presagi, senza pause: quando la città si avvicina alle leggi.
	if anno >= ANNO_SOGLIA2 - 100 and presagi_soglia2 < 2:
		var vicino := quota_sinecismo() >= (0.6 if presagi_soglia2 == 0 else 0.75) and pop >= ABITANTI_SOGLIA2 * 0.75
		if vicino:
			presagi_soglia2 += 1
			var t := "Le famiglie chiedono che le regole siano le stesse per tutti, scritte e dette in piazza." if presagi_soglia2 == 1 else "In piazza si discute ogni giorno: chi deve decidere, chi è della città e chi no."
			_scrivi(t, "allarme")
			_notifica("Presagio della città: %s" % t.to_lower().trim_suffix("."))
	if soglia2_pronta() or anno >= ANNO_FINE_EPOCA2:
		_chiedi_soglia2()


func _chiedi_soglia2() -> void:
	soglia2_chiesta = true
	tutorial(["soglia2"], "La città si dà le leggi")
	_decidi("soglia2", "%s: la città si dà le leggi" % anno_testo(anno),
		"L'abitato è diventato una città: le famiglie dei casali sono entrate, gli abitati vicini guardano qui. Ora le regole si scrivono, e la prima domanda è la più dura: chi è cittadino? Chi è cittadino decide, e può avere la terra; chi non lo è lavora e paga, ma non decide.",
		[{"id": "tutti", "testo": "A tutti i capifamiglia", "nota": "Decidono in molti: nasce un'assemblea dei cittadini. Le grandi famiglie non lo perdonano facilmente."},
		 {"id": "antichi", "testo": "Alle famiglie di antica residenza", "nota": "Chi è venuto dai casali da poco, o dagli abitati vicini, resta fuori. Una via di mezzo, che pende come pende il governo di oggi."},
		 {"id": "grandi", "testo": "Alle grandi famiglie", "nota": "Decidono in pochi: decisioni rapide, ricchezza a chi già l'ha. I molti esclusi pesano in silenzio."}])


## La forma della città-stato dalla cittadinanza e dal governo di oggi.
func forma_citta(scelta: String) -> String:
	match scelta:
		"tutti":
			return "Assemblea dei cittadini"
		"antichi":
			return "Assemblea dei cittadini" if primo_governo == "Comunità" else "Consiglio delle grandi famiglie"
		"grandi":
			if primo_governo == "Casa dominante" and float(consenso["sacerdote"]) >= 55.0:
				return "Capo sacro della città"
			return "Consiglio delle grandi famiglie"
	return "Consiglio delle grandi famiglie"


func _applica_soglia2(o: String) -> void:
	cittadinanza = o
	governo_citta = forma_citta(o)
	match o:
		"tutti":
			_cambia_consenso("anziani", -15.0)
			_cambia_consenso("famiglie", 10.0)
			identita["decide"] = clampf(identita["decide"] + 0.3, -1.0, 1.0)
		"antichi":
			_cambia_consenso("famiglie", -5.0)
		"grandi":
			_cambia_consenso("famiglie", -15.0)
			_cambia_consenso("anziani", 10.0)
			identita["decide"] = clampf(identita["decide"] - 0.3, -1.0, 1.0)
	_scrivi("La città si dà le leggi: la cittadinanza va %s. Governa: %s." % [{"tutti": "a tutti i capifamiglia", "antichi": "alle famiglie di antica residenza", "grandi": "alle grandi famiglie"}.get(o, ""), governo_citta.to_lower()], "buono")
	_fine_epoca2()


# ---------- età del Ferro (voce J.9, 03/12/2026) ----------
# Ok di Fede del 03/12/2026 (08:56) al riepilogo di Claude; numeri di Claude (P). Dalla tappa
# dell'età del ferro (950 a.C.):
## Il ferro si trova anche in zona: METALLO_FERRO in più all'anno per tutti, armi che contano
## ARMI_FERRO volte, attrezzi ATTREZZI_FERRO volte.
const METALLO_FERRO := 0.6
const ARMI_FERRO := 1.5
const ATTREZZI_FERRO := 1.2
## La casa del capo: la casa della famiglia eminente più antica, quando c'è un capo di guerra al
## comando o il governo è la Casa dominante. Prestigio alle eminenti.
## Le necropoli: ogni ANNI_NECROPOLI anni muore il capo di una famiglia eminente e gli alzano un
## tumulo (fino a TUMULI_FERRO in tutto).
const ANNI_NECROPOLI := 60
const TUMULI_FERRO := 9
## I presagi della città: dall'ANNO_UNIONI gli abitati vicini (fuori dalla mappa) chiedono di unirsi,
## al più UNIONI_MASSIME volte, ogni 40–70 anni. Accoglierli porta FAMIGLIE_UNIONE abitanti nelle
## zone dell'abitato, se c'è posto.
const ANNO_UNIONI := -850
const UNIONI_MASSIME := 3
const ABITANTI_UNIONE := 60.0
var anno_necropoli := 0
var anno_unione := 0
var unioni := 0
var unioni_chieste := 0


func ferro() -> bool:
	return epoca >= 2 and tappa_epoca2 >= 3


func fattore_armi_ferro() -> float:
	return ARMI_FERRO if ferro() else 1.0


func fattore_attrezzi_ferro() -> float:
	return ATTREZZI_FERRO if ferro() else 1.0


## Il lotto della casa del capo (Vector2i(-99999, -99999) se non c'è).
func lotto_casa_del_capo() -> Vector2i:
	if not ferro() or eminenti.is_empty() or not (capo_al_comando() or primo_governo == "Casa dominante"):
		return Vector2i(-99999, -99999)
	var meglio := Vector2i(-99999, -99999)
	var da := 1 << 30
	for l in eminenti:
		if not case.has(l):
			continue
		if int(eminenti[l]) < da or (int(eminenti[l]) == da and (l.x < meglio.x or (l.x == meglio.x and l.y < meglio.y))):
			da = int(eminenti[l])
			meglio = l
	return meglio


func _lavora_ferro() -> void:
	if not ferro():
		return
	# Le necropoli.
	if famiglie_divise and not eminenti.is_empty():
		if anno_necropoli == 0:
			anno_necropoli = anno + ANNI_NECROPOLI
		elif anno >= anno_necropoli:
			anno_necropoli = anno + ANNI_NECROPOLI
			if tumuli.size() < TUMULI_FERRO:
				var dove := _posto_tumulo(TUMULI_FERRO)
				if dove.x >= 0:
					tumuli.append(dove)
					_scrivi("È morto il capo di una famiglia eminente: lo seppelliscono sotto un tumulo, lungo la via, con le armi e i gioielli.")
	# I presagi della città: gli abitati vicini chiedono di unirsi.
	if anno >= ANNO_UNIONI and unioni_chieste < UNIONI_MASSIME and not zona_abitato.is_empty():
		if anno_unione == 0:
			anno_unione = anno + rng.randi() % 30
		elif anno >= anno_unione:
			anno_unione = anno + 40 + rng.randi() % 31
			unioni_chieste += 1
			var posto := zona_abitato.size() * ABITANTI_PER_CASA - posti_attratti
			_decidi("unione", "Gli abitati vicini",
				"Dagli abitati sulle colline vicine arrivano gli anziani: le loro famiglie chiedono di venire a vivere qui, dentro il recinto. Insieme si è più forti; ma ci vogliono case.",
				[{"id": "accogliere", "testo": "Accoglierli", "nota": ("Circa %d abitanti in più nelle zone dell'abitato: più braccia, più forza, un passo verso la città." % roundi(ABITANTI_UNIONE)) if posto >= ABITANTI_UNIONE else "Nelle zone dell'abitato non c'è posto: verranno solo se si allargano le zone, altrimenti andranno altrove."},
				 {"id": "restare", "testo": "Restare soli", "nota": "Niente cambia: gli abitati vicini cercheranno un altro centro."}])
			tutorial(["unione"], "Gli abitati vicini")


func _applica_unione(o: String) -> void:
	if o != "accogliere":
		_scrivi("Gli abitati vicini cercheranno un altro centro.")
		return
	var posto := zona_abitato.size() * ABITANTI_PER_CASA - posti_attratti
	if posto < ABITANTI_UNIONE:
		_scrivi("Le famiglie degli abitati vicini vorrebbero venire, ma nelle zone non c'è posto: vanno altrove.", "allarme")
		return
	unioni += 1
	pop += ABITANTI_UNIONE
	posti_attratti += ABITANTI_UNIONE
	_scrivi("Le famiglie degli abitati vicini arrivano con le loro cose e i loro dèi: l'abitato si unisce, e comincia a sembrare una città.", "buono")


# ---------- le condizioni dei campi (revisione R.1, 16/12/2026) ----------
# Decisione di Fede del 16/12/2026: "il campo esiste, non si stanca, e rende in base alle condizioni
# (come il miglioramento delle case)". Tolti la terra che si stanca, il maggese, le mandrie
# contenute e il crollo della voce J.8. La selvaggina resta come condizione negativa (Fede, 11:01).
# Dettaglio in docs/revisione-sistemi.md § 7.2; numeri di Claude (P).
## Il letame è di chi sta vicino: concima i campi entro circa RAGGIO_LETAME_PX punti (200 m) da un
## pascolo o dal recinto del bestiame (prima era un bonus uguale per tutti i campi).
const RAGGIO_LETAME_PX := 5
## Il granaio a portata: i campi entro RAGGIO_GRANAIO_CAMPI dal granaio (del villaggio o comune)
## rendono un poco di più (meno strada con i covoni).
const RAGGIO_GRANAIO_CAMPI := 400.0
const BONUS_GRANAIO := 0.05
## Livelli di resa, dalle condizioni che il campo ha (si leggono nella sua scheda): una per la terra
## buona, l'acqua, la via, il granaio e il letame; il limo ne aggiunge una, la selvaggina al margine
## del bosco ne toglie una. Fino a una magro, due discreto, tre buono, quattro o più ottimo. La resa
## vera segue le stesse condizioni, con i loro pesi.
const NOMI_LIVELLO_CAMPO := ["", "magro", "discreto", "buono", "ottimo"]
var _campi_letame := {}
var _campi_granaio := {}


## I campi concimati dal letame e quelli a portata del granaio (da _aggiorna_campi_serviti).
func _aggiorna_letame_granaio() -> void:
	_campi_letame = {}
	_campi_granaio = {}
	if campi.is_empty():
		return
	var granai: Array[Vector2] = []
	if granaio_pronto():
		granai.append(granaio)
	if granaio_comune_pronto():
		granai.append(granaio_comune)
	if not granai.is_empty():
		for i in campi:
			var w := mondo_di_px(px_di(i))
			for g in granai:
				if w.distance_to(g) <= RAGGIO_GRANAIO_CAMPI:
					_campi_granaio[i] = true
					break
	var fonti := {}
	for i in pascolo:
		fonti[i] = true
	if recinto_bestiame.x >= 0.0:
		fonti[px(px_da_mondo(recinto_bestiame.x, recinto_bestiame.y))] = true
	if fonti.is_empty():
		return
	# Come per i campi al bosco: una tabella cumulata sul riquadro dei campi, quattro letture a campo.
	var r := RAGGIO_LETAME_PX
	var a := Vector2i(n, n)
	var b := Vector2i(-1, -1)
	for i in campi:
		var p := px_di(i)
		a = Vector2i(mini(a.x, p.x), mini(a.y, p.y))
		b = Vector2i(maxi(b.x, p.x), maxi(b.y, p.y))
	a = Vector2i(maxi(a.x - r, 0), maxi(a.y - r, 0))
	b = Vector2i(mini(b.x + r, n - 1), mini(b.y + r, n - 1))
	var w := b.x - a.x + 1
	var h := b.y - a.y + 1
	var somme := PackedInt32Array()
	somme.resize((w + 1) * (h + 1))
	for y in h:
		var riga := 0
		for x in w:
			if fonti.has((a.y + y) * n + a.x + x):
				riga += 1
			somme[(y + 1) * (w + 1) + x + 1] = somme[y * (w + 1) + x + 1] + riga
	for i in campi:
		var p := px_di(i) - a
		var x0 := maxi(p.x - r, 0)
		var y0 := maxi(p.y - r, 0)
		var x1 := mini(p.x + r, w - 1) + 1
		var y1 := mini(p.y + r, h - 1) + 1
		if somme[y1 * (w + 1) + x1] - somme[y0 * (w + 1) + x1] - somme[y1 * (w + 1) + x0] + somme[y0 * (w + 1) + x0] > 0:
			_campi_letame[i] = true


## Resa di un campo in un anno normale (senza clima, piene, siccità e politiche): dice il livello.
func resa_normale(i: int) -> float:
	_aggiorna_campi_serviti()
	var vie := 1.0 + (BONUS_STRADA if _campi_strada.has(i) else (BONUS_SENTIERO if _campi_serviti.has(i) else 0.0))
	var danni := 1.0 - 0.25 * selvaggina if _campi_al_bosco.has(i) else 1.0
	return RESA_CAMPO * fert(i) * (0.85 + 0.15 * acqua_qualsiasi(i)) * (BONUS_LIMO if limo.has(i) else 1.0) \
		* fattore_letame(i) * fattore_granaio(i) * resa_tecnica(tecnica_campo(i)) * vie * danni / AREA_CELLA


func fattore_letame(i: int) -> float:
	return 1.0 + concime if _campi_letame.has(i) else 1.0


func fattore_granaio(i: int) -> float:
	return 1.0 + BONUS_GRANAIO if _campi_granaio.has(i) else 1.0


## Livello di resa di un campo: 1 magro, 2 discreto, 3 buono, 4 ottimo.
func livello_campo(i: int) -> int:
	_aggiorna_campi_serviti()
	var punti := 0
	if fert(i) >= 0.75:
		punti += 1
	if acqua_qualsiasi(i) >= 0.5:
		punti += 1
	if _campi_serviti.has(i) or _campi_strada.has(i):
		punti += 1
	if _campi_granaio.has(i):
		punti += 1
	if _campi_letame.has(i) and concime > 0.005:
		punti += 1
	if limo.has(i):
		punti += 1
	if _campi_al_bosco.has(i) and selvaggina > 0.2:
		punti -= 1
	return clampi(punti, 1, 4)


## Quanti campi (in percentuale) sono al livello `lv` (per le prove e la lettura).
func quota_campi_livello(lv: int) -> int:
	if campi.is_empty():
		return 0
	var k := 0
	for i in campi:
		if livello_campo(i) == lv:
			k += 1
	return roundi(100.0 * k / campi.size())


## Le condizioni di un campo, per la scheda: [nome, true/false/null (solo informazione), testo].
func condizioni_campo(i: int) -> Array:
	_aggiorna_campi_serviti()
	var out: Array = []
	var f := fert(i)
	out.append(["Suolo", f >= 0.75, "terra grassa" if f >= 1.0 else ("terra buona" if f >= 0.75 else "terra magra")])
	var aq := acqua_qualsiasi(i)
	out.append(["Acqua", aq >= 0.5, "acqua vicina" if aq >= 0.5 else "lontano dall'acqua"])
	if _campi_strada.has(i):
		out.append(["Via", true, "lungo una strada"])
	elif _campi_serviti.has(i):
		out.append(["Via", true, "vicino a un sentiero o al villaggio"])
	else:
		out.append(["Via", false, "nessun sentiero vicino"])
	out.append(["Granaio", _campi_granaio.has(i), "il granaio è a portata" if _campi_granaio.has(i) else ("granaio lontano" if granaio.x >= 0.0 or granaio_comune.x >= 0.0 else "nessun granaio")])
	if sbloccato("pascolo"):
		if _campi_letame.has(i):
			out.append(["Letame", concime > 0.005, "letame dal pascolo vicino (+%d%%)" % roundi(concime * 100.0) if concime > 0.005 else "pascolo vicino, ma senza animali"])
		else:
			out.append(["Letame", false, "nessun pascolo vicino"])
	if _campi_al_bosco.has(i):
		if selvaggina > 0.2:
			out.append(["Bosco", false, "al margine del bosco: la selvaggina rovina il raccolto (−%d%%)" % roundi(25.0 * selvaggina)])
		else:
			out.append(["Bosco", true, "al margine del bosco, ma la caccia tiene lontana la selvaggina"])
	if limo.has(i):
		out.append(["Limo", true, "il limo della piena l'ha ingrassato"])
	out.append(["Tecnica", null, String(TECNICHE[clampi(tecnica_campo(i), 0, TECNICHE.size() - 1)])])
	return out


# ---------- case con i livelli (revisione R.1, 16/12/2026) ----------
# Decisioni di Fede del 16/12/2026 (11:01): quattro livelli; il livello dà prestigio e attrattiva, non
# più abitanti (restano ABITANTI_PER_CASA); nell'epoca 2 le famiglie eminenti sono le case al livello
# 4. Condizioni e anni di Claude (P), docs/revisione-sistemi.md § 7.3:
## 2: acqua vicina (fiume o sorgente; dall'epoca 2 anche un pozzo) e una via (sentiero, strada o
##    il centro del villaggio);
## 3: in più il luogo sacro (o il santuario) e il granaio a portata;
## 4: in più una strada vicina e, nell'epoca 2, un servizio (lo scambio o un'officina); nell'epoca 2 il
##    livello 4 è delle famiglie eminenti (le sceglie il prestigio, fra le case che hanno tutto).
## Con le condizioni una casa sale di un livello ogni ANNI_SALITA anni; senza, scende dopo
## ANNI_DISCESA. Con il consenso basso (legittimità sotto LEGITTIMITA_FERMA) le case non salgono.
const RAGGIO_SACRO_CASE := 300.0
const RAGGIO_GRANAIO_CASE := 400.0
const RAGGIO_SERVIZIO_CASE := 300.0
const ANNI_SALITA := 15
const ANNI_DISCESA := 10
const LEGITTIMITA_FERMA := 35.0
const NOMI_LIVELLO_CASA := ["", "umile", "modesta", "agiata", "ricca"]
var livello_case := {}  # lotto -> livello 1–4 (manca: 1)
var _anni_verso := {}   # lotto -> anni con le condizioni per salire (+) o senza quelle del livello (−)


func livello_casa(l: Vector2i) -> int:
	return int(livello_case.get(l, 1))


## Nome del livello di una casa (nell'epoca 2 il livello 4 è delle famiglie eminenti).
func nome_livello_casa(l: Vector2i) -> String:
	var lv := livello_casa(l)
	return "eminente" if lv == 4 and epoca >= 2 else String(NOMI_LIVELLO_CASA[lv])


## Le condizioni di una casa: [nome, presente, testo, livello a cui serve].
func condizioni_casa(l: Vector2i) -> Array:
	_aggiorna_campi_serviti()
	var w := centro_lotto(l)
	var p := px_da_mondo(w.x, w.y)
	var i := px(p)
	var out: Array = []
	var acqua := acqua_qualsiasi(i) >= 0.5
	var testo_acqua := "fiume o sorgente vicini"
	if not acqua and epoca >= 2:
		for e in pozzi_pronti():
			if (e["punto"] as Vector2).distance_to(w) <= RAGGIO_POZZO:
				acqua = true
				testo_acqua = "un pozzo vicino"
				break
	out.append(["Acqua", acqua, testo_acqua if acqua else ("lontano dall'acqua (un pozzo la porta)" if epoca >= 2 else "lontano dall'acqua"), 2])
	var via := w.distance_to(mondo_di_px(centro)) <= 200.0 or _fascia_sentieri.has(i) or _fascia_strade.has(i)
	out.append(["Via", via, "un sentiero o il centro vicini" if via else "nessun sentiero vicino", 2])
	var sacro := luogo_sacro_pronto() and w.distance_to(luogo_sacro) <= RAGGIO_SACRO_CASE
	out.append(["Sacro", sacro, ("il santuario vicino" if santuario_pronto() else "il luogo sacro vicino") if sacro else ("luogo sacro lontano" if luogo_sacro_pronto() else "nessun luogo sacro"), 3])
	var gran := (granaio_pronto() and w.distance_to(granaio) <= RAGGIO_GRANAIO_CASE) or (granaio_comune_pronto() and w.distance_to(granaio_comune) <= RAGGIO_GRANAIO_CASE)
	out.append(["Granaio", gran, "il granaio a portata" if gran else ("granaio lontano" if granaio.x >= 0.0 or granaio_comune.x >= 0.0 else "nessun granaio"), 3])
	var strada := _fascia_strade.has(i)
	out.append(["Strada", strada, "una strada vicina" if strada else "nessuna strada vicina", 4])
	if epoca >= 2:
		var serv := scambio_pronto() and w.distance_to(scambio) <= RAGGIO_SERVIZIO_CASE
		if not serv:
			for e in officine_pronte():
				if (e["punto"] as Vector2).distance_to(w) <= RAGGIO_SERVIZIO_CASE:
					serv = true
					break
		out.append(["Servizi", serv, "lo scambio o un'officina vicini" if serv else "né scambio né officina vicini", 4])
	return out


## Il livello che una casa può raggiungere con le condizioni che ha (1–4): come condizioni_casa,
## senza i testi e fermandosi alla prima che manca (si chiama per ogni casa ogni anno).
func livello_possibile(l: Vector2i) -> int:
	_aggiorna_campi_serviti()
	var w := centro_lotto(l)
	var i := px(px_da_mondo(w.x, w.y))
	var acqua := acqua_qualsiasi(i) >= 0.5
	if not acqua and epoca >= 2:
		for e in pozzi_pronti():
			if (e["punto"] as Vector2).distance_to(w) <= RAGGIO_POZZO:
				acqua = true
				break
	if not acqua or not (w.distance_to(mondo_di_px(centro)) <= 200.0 or _fascia_sentieri.has(i) or _fascia_strade.has(i)):
		return 1
	if not (luogo_sacro_pronto() and w.distance_to(luogo_sacro) <= RAGGIO_SACRO_CASE):
		return 2
	if not ((granaio_pronto() and w.distance_to(granaio) <= RAGGIO_GRANAIO_CASE) or (granaio_comune_pronto() and w.distance_to(granaio_comune) <= RAGGIO_GRANAIO_CASE)):
		return 2
	if not _fascia_strade.has(i):
		return 3
	if epoca >= 2:
		if scambio_pronto() and w.distance_to(scambio) <= RAGGIO_SERVIZIO_CASE:
			return 4
		for e in officine_pronte():
			if (e["punto"] as Vector2).distance_to(w) <= RAGGIO_SERVIZIO_CASE:
				return 4
		return 3
	return 4


## Ogni anno le case salgono e scendono verso il livello delle loro condizioni.
func _aggiorna_livelli_case() -> void:
	# Non si sale con il consenso basso, nell'anno in cui manca cibo e con la catasta vuota (revisione
	# R.2, Fede 16/12/2026: senza legna le case non salgono, ma non scendono).
	var ferma := legittimita < LEGITTIMITA_FERMA or anno_flessione >= anno - 1 or legna < COSTO_CASA
	var nuovo := {}
	var verso := {}
	for l in case:
		var lv := int(livello_case.get(l, 1))
		var meta := livello_possibile(l)
		if epoca >= 2:
			# Il livello 4 è delle famiglie eminenti (Fede, 16/12/2026): l'hanno subito, e chi
			# perde il rango torna al 3.
			if eminenti.has(l):
				nuovo[l] = 4
				continue
			meta = mini(meta, 3)
			if lv > 3:
				lv = 3
		var k := int(_anni_verso.get(l, 0))
		if meta > lv:
			k = 0 if ferma else maxi(k, 0) + 1
			if k >= ANNI_SALITA:
				lv += 1
				k = 0
		elif meta < lv:
			k = mini(k, 0) - 1
			if k <= -ANNI_DISCESA:
				lv -= 1
				k = 0
		else:
			k = 0
		nuovo[l] = lv
		if k != 0:
			verso[l] = k
	livello_case = nuovo
	_anni_verso = verso


## Media dei livelli delle case (1–4).
func livello_medio_case() -> float:
	if case.is_empty():
		return 1.0
	var t := 0
	for l in case:
		t += livello_casa(l)
	return float(t) / case.size()


## Quante case (in percentuale) sono al livello `lv`.
func quota_case_livello(lv: int) -> int:
	if case.is_empty():
		return 0
	var k := 0
	for l in case:
		if livello_casa(l) == lv:
			k += 1
	return roundi(100.0 * k / case.size())


# ---------- terramare: recinto del bestiame, campi a strisce, suolo che sale (voce J.7, 02/12/2026) ----------
# Ok di Fede del 02/12/2026 (16:39) al riepilogo di Claude; numeri di Claude (P).
## Recinto del bestiame dei clan (dalla tappa delle terramare, due lotti per due): la mandria può
## crescere di CAPI_RECINTO_BESTIAME capi, le eminenti ne traggono prestigio; le scorrerie lo puntano
## (ricchezza), ma se sta dentro il recinto difeso i capi rubati sono la metà.
const COSTO_RECINTO_BESTIAME := 60.0
const ANNI_CANTIERE_RECINTO_BESTIAME := 5
const CAPI_RECINTO_BESTIAME := 30.0
## Campi a strisce: dalle terramare i campi arati rendono un decimo in più.
const STRISCE_TERRAMARE := 1.1
## Il suolo che sale: ogni ANNI_STRATO anni, dalle terramare, le case dentro il recinto si rifanno sul
## posto e il suolo sale di ALTEZZA_STRATO (il primo strato del sottosuolo). Costa un po' di legna;
## oltre STRATI_SANI strati, senza pozzi, le case fitte su strati di rifiuti si ammalano un po' di più.
const ANNI_STRATO := 50
const ALTEZZA_STRATO := 0.3
const LEGNA_STRATO_CASA := 0.5
const STRATI_SANI := 3
var recinto_bestiame := Vector2(-1, -1)
var cantiere_recinto_bestiame := 0
var strati_abitato := 0
var anno_strato := 0


func recinto_bestiame_pronto() -> bool:
	return recinto_bestiame.x >= 0 and cantiere_recinto_bestiame <= 0


func motivo_recinto_bestiame(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if recinto_bestiame.x >= 0:
		return "Il recinto del bestiame c'è già."
	if not sbloccato("recinto_bestiame"):
		return "Il recinto del bestiame arriva con le terramare."
	if legna < COSTO_RECINTO_BESTIAME:
		return "Servono %d di legna per il recinto del bestiame (ora %d)." % [roundi(COSTO_RECINTO_BESTIAME), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)) or sentieri.has(px(p)) or p == centro:
		return "Il recinto del bestiame va su terra asciutta e libera, non su un sentiero."
	if not a_portata(p):
		return "Il recinto del bestiame va dentro il contado."
	if not _quattro_lotti_liberi(punto, true):
		return "Il recinto del bestiame occupa quattro lotti, tutti su terra asciutta e senza altri edifici."
	return ""


func costruisci_recinto_bestiame(punto: Vector2) -> String:
	var m := motivo_recinto_bestiame(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	_togli_campi_sotto(angolo)
	recinto_bestiame = angolo
	cantiere_recinto_bestiame = ANNI_CANTIERE_RECINTO_BESTIAME
	legna -= COSTO_RECINTO_BESTIAME
	_scrivi("Si piantano i pali del recinto grande del bestiame: servono %d anni di lavoro." % ANNI_CANTIERE_RECINTO_BESTIAME)
	disponi_case()
	return ""


## La resa di una tecnica dei campi: dalle terramare l'aratro fa campi a strisce che rendono di più.
func resa_tecnica(t: int) -> float:
	return RESA_TECNICA[t] * (STRISCE_TERRAMARE if t >= 1 and epoca >= 2 and tappa_epoca2 >= 2 else 1.0)


func _lavora_terramare() -> void:
	if cantiere_recinto_bestiame > 0:
		cantiere_recinto_bestiame -= 1
		if cantiere_recinto_bestiame <= 0:
			_scrivi("Il recinto del bestiame è finito: le mandrie dei clan hanno un posto loro.", "buono")
	# Il suolo che sale.
	if epoca < 2 or tappa_epoca2 < 2 or not recinto_pronto():
		return
	if anno_strato == 0:
		anno_strato = anno + ANNI_STRATO
		return
	if anno < anno_strato:
		return
	anno_strato = anno + ANNI_STRATO
	var dentro := case_dentro()
	if dentro <= 0:
		return
	strati_abitato += 1
	legna = maxf(0.0, legna - LEGNA_STRATO_CASA * dentro)
	_scrivi("Le case dentro il recinto si rifanno sulle vecchie: il suolo dell'abitato è salito di nuovo (%d strati, %.1f m)." % [strati_abitato, strati_abitato * ALTEZZA_STRATO])


## Il danno alla salute degli strati: oltre STRATI_SANI, un punto per strato, meno con i pozzi.
func malus_strati() -> float:
	return minf(5.0, maxf(0.0, strati_abitato - STRATI_SANI)) * (1.0 - copertura_pozzi())


# ---------- capo di guerra (voce J.6, 02/12/2026) ----------
# Ok di Fede del 02/12/2026 (11:51) al riepilogo di Claude; numeri di Claude (P).
## Dalla seconda scorreria dell'epoca 2 le famiglie chiedono un capo (02/12/2026: le scorrerie arrivano
## al più una ogni 250 anni, decisione di Fede del 27/11, quindi "due in 30 anni" non capitava mai): una scelta
## che ferma il gioco. "capo": le scorrerie portano via la metà, le armi contano una volta e mezza;
## finché comanda le eminenti sono più contente e le comuni meno, e dopo ANNI_CAPO_POCHI anni di
## comando l'identità scivola verso "decidono in pochi" (e il governo verso la Casa dominante).
## "insieme": turni di guardia, un ventesimo di raccolto in meno, scorrerie un quarto meno dannose,
## finché dura la guerra (anche loro finiscono dopo ANNI_PACE_CAPO anni senza scorrerie).
## "tributo": si paga un quinto delle scorte e per ANNI_TRIBUTO anni le scorrerie quasi si fermano.
## Il capo depone il comando dopo ANNI_PACE_CAPO anni senza scorrerie (più del tempo fra due scorrerie); ogni ANNI_VITA_CAPO anni di
## comando un capo muore e fuori dal recinto nasce il suo tumulo (prestigio alle eminenti).
const ANNI_TRA_RICHIESTE := 100
const PERDITE_CAPO := 0.5
const ARMI_CAPO := 1.5
const PERDITE_INSIEME := 0.75
const RACCOLTO_INSIEME := 0.95
const TRIBUTO := 0.2
const ANNI_TRIBUTO := 40
const ANNI_CAPO_POCHI := 80
const ANNI_PACE_CAPO := 300
const ANNI_VITA_CAPO := 40
const TUMULI_MASSIMI := 5
var difesa_scelta := ""        # "", "capo", "insieme", "tributo"
var capo_dal := 0              # anno in cui il comando è passato a un capo (0: nessun capo)
var capo_vivo_dal := 0         # anno in cui ha preso il comando il capo di oggi
var tributo_fino := -100000
var anno_richiesta_capo := -100000
var anni_scorrerie_recenti: Array = []
var tumuli: Array = []         # angoli dei tumuli (due lotti per due)
var capi_morti := 0


func capo_al_comando() -> bool:
	return difesa_scelta == "capo" and capo_dal != 0


func anni_di_comando() -> int:
	return anno - capo_dal if capo_al_comando() else 0


## Il fattore delle perdite di una scorreria per la difesa scelta.
func fattore_difesa() -> float:
	if capo_al_comando():
		return PERDITE_CAPO
	if difesa_scelta == "insieme":
		return PERDITE_INSIEME
	return 1.0


## Dopo una scorreria: due in pochi anni e le famiglie chiedono un capo.
func _chiedi_capo() -> void:
	if epoca < 2:
		return
	anni_scorrerie_recenti.append(anno)
	if scorrerie_epoca2 < 2 or capo_al_comando() or difesa_scelta == "insieme" or anno < tributo_fino:
		return
	if anno - anno_richiesta_capo < ANNI_TRA_RICHIESTE:
		return
	anno_richiesta_capo = anno
	tutorial(["capo_guerra"], "Un capo per la guerra")
	var chi := "la famiglia eminente più forte" if famiglie_divise else "il guerriero più forte"
	_decidi("capo_guerra", "Un capo per la guerra?",
		"Ancora una scorreria. Le famiglie si radunano: qualcuno chiede che uno solo comandi la difesa, altri vogliono fare la guardia tutti insieme, altri ancora pagare i predoni perché stiano lontani.",
		[{"id": "capo", "testo": "Affidare il comando", "nota": "Comanda %s: le scorrerie portano via la metà e le armi contano di più. Ma il comando, se la guerra dura, resta: il potere va ai pochi." % chi},
		 {"id": "insieme", "testo": "Difendersi insieme", "nota": "Turni di guardia per tutti: un ventesimo di raccolto in meno, scorrerie un quarto meno dannose. Il potere resta a tutti."},
		 {"id": "tributo", "testo": "Pagare i predoni", "nota": "Un quinto delle scorte subito, e per %d anni le scorrerie quasi si fermano. Poi si vedrà." % ANNI_TRIBUTO}])


func _applica_capo(o: String) -> void:
	match o:
		"capo":
			difesa_scelta = "capo"
			capo_dal = anno
			capo_vivo_dal = anno
			_scrivi("Il comando della difesa passa a un capo di guerra: le famiglie gli giurano obbedienza finché durano le scorrerie.", "allarme")
		"insieme":
			difesa_scelta = "insieme"
			_scrivi("Si decide di difendersi insieme: ogni famiglia dà i suoi uomini ai turni di guardia.")
		"tributo":
			difesa_scelta = "tributo"
			var pagato := cibo * TRIBUTO
			cibo -= pagato
			tributo_fino = anno + ANNI_TRIBUTO
			_scrivi("Si pagano i predoni: %d di cibo, e per un po' staranno lontani." % roundi(pagato))


## Ogni anno: il capo che depone il comando o che muore (e il suo tumulo), il tributo che scade.
func _lavora_capo() -> void:
	if difesa_scelta == "tributo" and anno >= tributo_fino:
		difesa_scelta = ""
		_scrivi("Il tributo ai predoni è finito: nessuno sa se torneranno.")
	# Anche i turni di guardia finiscono, dopo una lunga pace.
	if difesa_scelta == "insieme" and anno - int(ultima_scorreria.get("anno", anno)) >= ANNI_PACE_CAPO:
		difesa_scelta = ""
		_scrivi("Dopo tanti anni senza scorrerie si smettono i turni di guardia: le braccia tornano ai campi.", "buono")
	if not capo_al_comando():
		return
	var ultima := int(ultima_scorreria.get("anno", capo_dal))
	if anno - maxi(ultima, capo_dal) >= ANNI_PACE_CAPO:
		var anni := anni_di_comando()
		var pace := anno - maxi(ultima, capo_dal)
		difesa_scelta = ""
		capo_dal = 0
		_scrivi(("Dopo %d anni senza scorrerie il capo di guerra depone il comando: le famiglie tornano a decidere insieme." % pace) if anni < ANNI_CAPO_POCHI else "Dopo tanti anni di pace il capo di guerra depone il comando. Ma la sua famiglia resta la più forte.", "buono")
		return
	if anno - capo_vivo_dal >= ANNI_VITA_CAPO:
		capi_morti += 1
		capo_vivo_dal = anno
		var dove := _posto_tumulo()
		if dove.x >= 0:
			tumuli.append(dove)
			_scrivi("È morto il capo di guerra. Fuori dal recinto gli alzano un tumulo, con le sue armi; il comando passa a un uomo della sua famiglia.", "allarme")
			_notifica("È morto il capo di guerra: gli alzano un tumulo.", false, dove)
		else:
			_scrivi("È morto il capo di guerra; il comando passa a un uomo della sua famiglia.")


## Dove va il tumulo: due lotti per due, fuori dal recinto, lungo le vie, a 250–600 m dal centro.
func _posto_tumulo(massimo := TUMULI_MASSIMI) -> Vector2:
	if tumuli.size() >= massimo:
		return Vector2(-1, -1)
	var c := mondo_di_px(centro)
	var giro := rng.randf() * TAU
	for r in [300.0, 400.0, 500.0, 600.0, 250.0, 750.0, 900.0]:
		for k in 16:
			var w := angolo_legnaia(c + Vector2.from_angle(giro + k * TAU / 16.0) * r)
			var p := px_da_mondo(w.x, w.y)
			if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)) or sentieri.has(px(p)):
				continue
			if dentro_recinto(w) or not _quattro_lotti_liberi(w):
				continue
			return w
	return Vector2(-1, -1)


# ---------- Età del bronzo: ponte, approdo, scambio al guado, mercanti (voce J.5, 02/12/2026) ----------
# Ok di Fede del 02/12/2026 (08:56) al riepilogo di Claude; numeri di Claude (P).
## Guado: dove la rete dei sentieri attraversa un torrente. Senza ponte si passa male: i campi e le
## strade che si raggiungono solo passando un guado non hanno il vantaggio di sentieri e strade
## (`oltre_guado`). Il ponte (dalla tappa dell'Età del bronzo) si posa su un guado.
const COSTO_PONTE := 40.0
const ANNI_CANTIERE_PONTE := 5
## Approdo: un capanno sul fiume diventa approdo. Pesca fino a metà in più, e i mercanti portano un
## quarto di metallo in più.
const COSTO_APPRODO := 30.0
const ANNI_CANTIERE_APPRODO := 4
const PESCA_APPRODO := 1.5
const METALLO_APPRODO := 1.25
## Scambio al guado: solo per chi all'evento soglia si è aperto, vicino a un ponte o a un approdo
## finito. Tre volte il metallo, beni di prestigio alle eminenti; ma un terzo di scorrerie in più e
## ogni tanto una febbre portata da fuori.
const COSTO_SCAMBIO := 50.0
const ANNI_CANTIERE_SCAMBIO := 5
const DISTANZA_SCAMBIO := 200.0
const METALLO_SCAMBIO := 3.0
const SCORRERIE_SCAMBIO := 1.33
const PROB_FEBBRE_SCAMBIO := 0.02
## Mercanti di passaggio (per chi è rimasto isolato, dalla tappa dell'Età del bronzo): ogni 30–50
## anni un'offerta che ferma il gioco, cibo in cambio di metallo.
const METALLO_MERCANTI := 8.0
const CIBO_MERCANTI := 0.15  # parte delle scorte
var ponti: Array = []  # {"px": int, "punto": Vector2, "cantiere": int}
var scambio := Vector2(-1, -1)
var cantiere_scambio := 0
var anno_mercanti := 0
var febbri_scambio := 0
var _oltre_guado := {}
var _firma_guadi := 0


func e_torrente(i: int) -> bool:
	var t := dati.tipo[i]
	return t == MappaDati.TORRENTE or t == MappaDati.TORRENTE_EST


func ponte_su(i: int) -> int:
	for k in ponti.size():
		if int(ponti[k]["px"]) == i:
			return k
	return -1


## I guadi a gruppi: i punti di torrente della rete che si toccano sono un guado solo (un torrente
## largo, o un sentiero che lo segue, prende più di un punto della mappa da 40 m).
var _gruppi_guado := {}
var _firma_gruppi := 0

func gruppi_guado() -> Dictionary:
	var firma := hash([sentieri.hash(), centro])
	if firma == _firma_gruppi:
		return _gruppi_guado
	_firma_gruppi = firma
	_gruppi_guado = {}
	var collegati := sentieri_collegati()
	var gruppo := 0
	for i in collegati:
		if not e_torrente(i) or _gruppi_guado.has(i):
			continue
		var coda: Array[int] = [i]
		_gruppi_guado[i] = gruppo
		while not coda.is_empty():
			var q := px_di(coda.pop_back())
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var v := q + Vector2i(ox, oy)
					if v.x < 0 or v.y < 0 or v.x >= n or v.y >= n:
						continue
					var j := px(v)
					if collegati.has(j) and e_torrente(j) and not _gruppi_guado.has(j):
						_gruppi_guado[j] = gruppo
						coda.append(j)
		gruppo += 1
	return _gruppi_guado


## Un ponte finito serve tutto il suo guado.
func ponte_pronto_su(i: int) -> bool:
	var gruppi := gruppi_guado()
	var g := int(gruppi.get(i, -1))
	for e in ponti:
		if int(e["cantiere"]) <= 0 and (int(e["px"]) == i or (g >= 0 and int(gruppi.get(int(e["px"]), -2)) == g)):
			return true
	return false


## I guadi senza ponte finito: un punto per guado.
func guadi() -> Array:
	var out: Array = []
	var visti := {}
	var gruppi := gruppi_guado()
	for i in gruppi:
		var g := int(gruppi[i])
		if visti.has(g):
			continue
		visti[g] = true
		if not ponte_pronto_su(i):
			out.append(i)
	return out


## I punti della rete che dal centro si raggiungono solo passando un guado senza ponte.
func oltre_guado() -> Dictionary:
	var firma := hash([sentieri.hash(), centro, ponti.map(func(e: Dictionary) -> int: return int(e["px"]) * 100 + mini(int(e["cantiere"]), 1))])
	if firma == _firma_guadi:
		return _oltre_guado
	_firma_guadi = firma
	var collegati := sentieri_collegati()
	var asciutti := {}
	var coda: Array[int] = []
	for i in collegati:
		if cheb(px_di(i), centro) <= 1 and not (e_torrente(i) and not ponte_pronto_su(i)):
			asciutti[i] = true
			coda.append(i)
	while not coda.is_empty():
		var i: int = coda.pop_back()
		var p := px_di(i)
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				var v := p + Vector2i(ox, oy)
				if v.x < 0 or v.y < 0 or v.x >= n or v.y >= n:
					continue
				var j := px(v)
				if collegati.has(j) and not asciutti.has(j) and not (e_torrente(j) and not ponte_pronto_su(j)):
					asciutti[j] = true
					coda.append(j)
	_oltre_guado = {}
	for i in collegati:
		if not asciutti.has(i):
			_oltre_guado[i] = true
	return _oltre_guado


func motivo_ponte(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("ponte"):
		return "Il ponte arriva con l'Età del bronzo."
	var i := px(px_da_mondo(punto.x, punto.y))
	if not sentieri.has(i) or not e_torrente(i):
		return "Il ponte va dove un sentiero o una strada guada un torrente."
	if not sentieri_collegati().has(i):
		return "Il sentiero del guado non è collegato al villaggio."
	if ponte_su(i) >= 0:
		return "Qui c'è già un ponte."
	var g_i := int(gruppi_guado().get(i, -1))
	for e in ponti:
		if int(gruppi_guado().get(int(e["px"]), -2)) == g_i:
			return "Questo guado ha già il suo ponte."
	if legna < COSTO_PONTE:
		return "Servono %d di legna per il ponte (ora %d)." % [roundi(COSTO_PONTE), floori(legna)]
	return ""


func costruisci_ponte(punto: Vector2) -> String:
	var m := motivo_ponte(punto)
	if m != "":
		return m
	var i := px(px_da_mondo(punto.x, punto.y))
	ponti.append({"px": i, "punto": mondo_di_px(px_di(i)), "cantiere": ANNI_CANTIERE_PONTE})
	legna -= COSTO_PONTE
	_scrivi("Al guado si piantano i pali di un ponte: servono %d anni di lavoro." % ANNI_CANTIERE_PONTE)
	return ""


func approdo_pronto(e: Dictionary) -> bool:
	return e.has("approdo") and int(e["approdo"]) <= 0


func approdi_pronti() -> int:
	return capanni.filter(func(e: Dictionary) -> bool: return approdo_pronto(e)).size()


func motivo_approdo(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("approdo"):
		return "L'approdo arriva con l'Età del bronzo."
	var k := edificio_vicino(capanni, punto, 40.0)
	if k < 0:
		return "L'approdo nasce da un capanno da pesca sul fiume: fai clic su un capanno."
	var e: Dictionary = capanni[k]
	if String(e.get("acqua", "")) != "fiume":
		return "L'approdo si fa solo sul fiume, non sui torrenti."
	if int(e["cantiere"]) > 0:
		return "Il capanno è ancora in costruzione."
	if e.has("approdo"):
		return "Questo capanno è già un approdo."
	if legna < COSTO_APPRODO:
		return "Servono %d di legna per l'approdo (ora %d)." % [roundi(COSTO_APPRODO), floori(legna)]
	return ""


func costruisci_approdo(punto: Vector2) -> String:
	var m := motivo_approdo(punto)
	if m != "":
		return m
	var k := edificio_vicino(capanni, punto, 40.0)
	capanni[k]["approdo"] = ANNI_CANTIERE_APPRODO
	legna -= COSTO_APPRODO
	_scrivi("Al capanno sul fiume si costruisce un approdo per le barche: servono %d anni di lavoro." % ANNI_CANTIERE_APPRODO)
	return ""


func scambio_pronto() -> bool:
	return scambio.x >= 0 and cantiere_scambio <= 0


## I punti da cui partono le vie dello scambio: ponti e approdi finiti.
func porte_dello_scambio() -> Array:
	var out: Array = []
	for e in ponti:
		if int(e["cantiere"]) <= 0:
			out.append(e["punto"])
	for e in capanni:
		if approdo_pronto(e):
			out.append(e["punto"])
	return out


func motivo_scambio(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if scambio.x >= 0:
		return "Lo scambio al guado c'è già."
	if soglia_scelta != "aprirsi":
		return "Chi è rimasto isolato non tiene un luogo di scambio: passano solo i mercanti."
	if not sbloccato("scambio"):
		return "Lo scambio al guado arriva con l'Età del bronzo."
	var porte_s := porte_dello_scambio()
	if porte_s.is_empty():
		return "Lo scambio si tiene vicino a un ponte o a un approdo finito."
	if legna < COSTO_SCAMBIO:
		return "Servono %d di legna per lo scambio (ora %d)." % [roundi(COSTO_SCAMBIO), floori(legna)]
	punto = angolo_legnaia(punto)
	var vicino := false
	for q: Vector2 in porte_s:
		if q.distance_to(punto) <= DISTANZA_SCAMBIO:
			vicino = true
	if not vicino:
		return "Lo scambio va a meno di %d m da un ponte o da un approdo." % roundi(DISTANZA_SCAMBIO)
	var p := px_da_mondo(punto.x, punto.y)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)) or sentieri.has(px(p)):
		return "Lo scambio va su terra asciutta e libera, non su un sentiero."
	if not _quattro_lotti_liberi(punto, true):
		return "Lo scambio occupa quattro lotti, tutti su terra asciutta e senza altri edifici."
	return ""


func costruisci_scambio(punto: Vector2) -> String:
	var m := motivo_scambio(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	_togli_campi_sotto(angolo)
	scambio = angolo
	cantiere_scambio = ANNI_CANTIERE_SCAMBIO
	legna -= COSTO_SCAMBIO
	_scrivi("Presso il guado si prepara la piazza dello scambio: servono %d anni di lavoro." % ANNI_CANTIERE_SCAMBIO)
	disponi_case()
	return ""


## Il metallo che arriva ogni anno, oltre a quello delle vie o dei mercanti di passaggio.
func fattore_metallo_vie() -> float:
	var f := 1.0
	if approdi_pronti() > 0:
		f *= METALLO_APPRODO
	if scambio_pronto():
		f *= METALLO_SCAMBIO
	return f


func _lavora_vie_bronzo() -> void:
	for e in ponti:
		if int(e["cantiere"]) > 0:
			e["cantiere"] = int(e["cantiere"]) - 1
			if int(e["cantiere"]) <= 0:
				_scrivi("Il ponte è finito: al guado non ci si bagna più, e le terre oltre il torrente sono vicine.", "buono")
	for e in capanni:
		if e.has("approdo") and int(e["approdo"]) > 0:
			e["approdo"] = int(e["approdo"]) - 1
			if int(e["approdo"]) <= 0:
				_scrivi("L'approdo è finito: le barche dei pescatori e dei mercanti attraccano al fiume.", "buono")
	if scambio.x >= 0 and cantiere_scambio > 0:
		cantiere_scambio -= 1
		if cantiere_scambio <= 0:
			_scrivi("Lo scambio al guado è aperto: arrivano metallo, ambra e stoffe, e gente da lontano.", "buono")
	# Una febbre portata da fuori.
	if scambio_pronto() and rng.randf() < PROB_FEBBRE_SCAMBIO:
		febbri_scambio += 1
		salute -= 15.0
		pop -= pop * 0.03
		_scrivi("Una febbre arriva con i mercanti dello scambio: molti si ammalano.", "brutto")
		_notifica("Febbre portata dai mercanti dello scambio.", true, scambio)
	# I mercanti di passaggio, per chi è rimasto isolato.
	if epoca >= 2 and soglia_scelta != "aprirsi" and tappa_epoca2 >= 1:
		if anno_mercanti == 0:
			anno_mercanti = anno + 30 + rng.randi() % 21
		elif anno >= anno_mercanti:
			anno_mercanti = anno + 30 + rng.randi() % 21
			var costo := roundi(cibo * CIBO_MERCANTI)
			_decidi("mercanti", "Mercanti di passaggio",
				"Al guado si fermano dei mercanti con lingotti di metallo. In cambio chiedono %d di cibo." % costo,
				[{"id": "scambiare", "testo": "Scambiare", "nota": "%d di cibo per %d di metallo: il fabbro avrà di che lavorare." % [costo, roundi(METALLO_MERCANTI)]},
				 {"id": "mandarli", "testo": "Mandarli via", "nota": "Le scorte restano intere; il metallo resta poco."}])


func _lavora_opere_abitato() -> void:
	var rapide := opere_rapide("comune")
	for e in pozzi:
		var c := int(e["cantiere"])
		if c > 0:
			c -= 2 if rapide and c > 1 and anno % 3 == 0 else 1
			e["cantiere"] = c
			if c <= 0:
				_scrivi("Il pozzo è finito: acqua pulita per le case attorno.", "buono")
	if cantiere_granaio_comune > 0:
		cantiere_granaio_comune -= 2 if rapide and cantiere_granaio_comune > 1 and anno % 3 == 0 else 1
		if cantiere_granaio_comune <= 0:
			_scrivi("Il granaio comune è finito: le scorte dell'abitato stanno dentro il recinto.", "buono")
			_notifica("Il granaio comune è finito: clic sul granaio per decidere chi ne tiene le chiavi.", false, granaio_comune)
			tutorial(["granaio_chiavi"], "Il granaio comune")
	if santuario and cantiere_santuario > 0:
		cantiere_santuario -= 2 if rapide and cantiere_santuario > 1 and anno % 3 == 0 else 1
		if cantiere_santuario <= 0:
			_scrivi("Il santuario è finito: il sacerdote ha la sua casa, e da lontano si viene a vederlo.", "buono")


# ---------- scorrerie e torre di avvistamento (decisioni di Fede del 26/11/2026) ----------

func _azzera_scorrerie() -> void:
	torre = Vector2(-1, -1)
	cantiere_torre = 0
	# Una rifondazione riparte senza officina e senza recinto (il metallo e il livello di attrezzi e
	# armi restano).
	officine = []
	presagi_soglia2 = 0
	soglia2_chiesta = false
	cittadinanza = ""
	governo_citta = ""
	anno_necropoli = 0
	anno_unione = 0
	unioni = 0
	unioni_chieste = 0
	recinto_bestiame = Vector2(-1, -1)
	cantiere_recinto_bestiame = 0
	strati_abitato = 0
	anno_strato = 0
	difesa_scelta = ""
	capo_dal = 0
	capo_vivo_dal = 0
	tributo_fino = -100000
	anno_richiesta_capo = -100000
	anni_scorrerie_recenti = []
	tumuli = []
	capi_morti = 0
	ponti = []
	scambio = Vector2(-1, -1)
	cantiere_scambio = 0
	anno_mercanti = 0
	febbri_scambio = 0
	pozzi = []
	granaio_comune = Vector2(-1, -1)
	cantiere_granaio_comune = 0
	chiavi_granaio = "comuni"
	santuario = false
	cantiere_santuario = 0
	recinto_punti = []
	recinto_tratti = 0
	recinto_fatti = 0
	porte = []
	zona_abitato = {}
	segni_tra = -1
	segni_punto = Vector2(-1, -1)
	segni_da = ""
	memoria_scorrerie = 0.0
	case_razziate = {}
	rischio_scorrerie = {}


## Le scorrerie sono possibili dalla tappa del pascolo (100 abitanti).
func scorrerie_aperte() -> bool:
	return fondato and tappa >= tappa_di("pascolo")


## Vero tra i segni e la scorreria annunciata.
func in_allerta() -> bool:
	return segni_tra > 0


func torre_pronta() -> bool:
	return torre.x >= 0 and cantiere_torre <= 0


## Da dove, a parole, guardando dal centro (x verso est, z verso sud).
static func direzione(v: Vector2) -> String:
	var a := rad_to_deg(atan2(v.x, -v.y))
	return ["nord", "nord-est", "est", "sud-est", "sud", "sud-ovest", "ovest", "nord-ovest"][posmod(roundi(a / 45.0), 8)]


## Quanto un punto sta sopra i dintorni (metri): un dosso o un colle si vede da lontano.
func rilievo(p: Vector2i) -> float:
	var somma := 0.0
	var conta := 0
	for dy in range(-8, 9, 2):
		for dx in range(-8, 9, 2):
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			somma += dati.altezze[px(q)]
			conta += 1
	return dati.altezze[px(p)] - somma / maxf(conta, 1)


## Il rischio di una scorreria quest'anno, con le sue parti (per i pannelli e le prove):
## ricchezza visibile × esposizione × (1 − difesa), più alto dal Neolitico recente.
func calcola_rischio_scorrerie() -> Dictionary:
	var c := mondo_di_px(centro)
	var ricchezza := clampf(capi / CAPI_RICCHEZZA, 0.0, 1.0) * 0.6 + clampf(mesi_di_scorta() / MESI_RICCHEZZA, 0.0, 1.0) * 0.4
	var lontani := 0
	for i in pascolo:
		if mondo_di_px(px_di(i)).distance_to(c) > PASCOLO_LONTANO:
			lontani += 1
	var pascolo_lontano := float(lontani) / maxf(pascolo.size(), 1.0) if capi >= 1.0 else 0.0
	var r_px := raggio_campi()
	var usati := float(campi.size() + pascolo.size())
	var margini_vuoti := 1.0 - clampf(usati / maxf(PI * r_px * r_px * 0.35, 1.0), 0.0, 1.0)
	var esposizione := 0.3 + 0.25 * clampf(casali_vivi().size() / 3.0, 0.0, 1.0) + 0.25 * pascolo_lontano + 0.2 * margini_vuoti
	var nucleo := case_nel_nucleo()
	var distanza := 0.0
	for l in nucleo:
		distanza += centro_lotto(l).distance_to(c)
	distanza /= maxf(nucleo.size(), 1.0)
	var compatto := clampf(1.0 - (distanza - 60.0) / 140.0, 0.0, 1.0)
	var difesa := clampf(0.55 * _difesa_sito + 0.45 * compatto, 0.0, 1.0)
	var tempo := 2.0 if anno >= ANNO_SCORRERIE_FREQUENTI else 1.0
	return {"p": PROB_SCORRERIA * ricchezza * esposizione * (1.0 - 0.7 * difesa) * tempo * (SCORRERIE_SCAMBIO if scambio_pronto() else 1.0) * (0.2 if anno < tributo_fino else 1.0),
		"ricchezza": ricchezza, "esposizione": esposizione, "difesa": difesa, "pascolo_lontano": pascolo_lontano,
		"margini_vuoti": margini_vuoti, "compatto": compatto, "sito": _difesa_sito}


## Ogni anno: la scorreria annunciata arriva, oppure (se non c'è) forse arrivano i segni.
## Solo per le prove: senza scorrerie (per misurare quanto pesano sulla crescita).
var scorrerie_spente := false

func _scorrerie() -> void:
	if not scorrerie_aperte() or scorrerie_spente:
		return
	memoria_scorrerie = maxf(0.0, memoria_scorrerie - 100.0 / ANNI_MEMORIA_RAZZIA / 2.0)
	if segni_tra > 0:
		segni_tra -= 1
		if segni_tra == 0:
			segni_tra = -1
			_scorreria()
		return
	rischio_scorrerie = calcola_rischio_scorrerie()
	var p := float(rischio_scorrerie["p"])
	if decenni:
		if not ultima_scorreria.is_empty() and anno - int(ultima_scorreria["anno"]) < ANNI_TRA_SCORRERIE_DECENNI:
			return
		p *= FATTORE_SCORRERIE_DECENNI
	if not in_attesa() and rng_scorrerie.randf() < p:
		_segni()


## Dove colpirà: un casale, un pascolo lontano o il margine del contado.
func _bersaglio_scorreria() -> Vector2:
	var c := mondo_di_px(centro)
	var vivi := casali_vivi()
	if not vivi.is_empty() and rng_scorrerie.randf() < 0.5:
		return centro_lotto(casali[int(vivi[rng_scorrerie.randi() % vivi.size()])])
	var lontani: Array = []
	for i in pascolo:
		if mondo_di_px(px_di(i)).distance_to(c) > PASCOLO_LONTANO:
			lontani.append(i)
	if not lontani.is_empty() and capi >= 1.0:
		return mondo_di_px(px_di(lontani[rng_scorrerie.randi() % lontani.size()]))
	var a := rng_scorrerie.randf() * TAU
	return c + Vector2(cos(a), sin(a)) * raggio_contado() * 0.8


func _segni() -> void:
	segni_punto = _bersaglio_scorreria()
	segni_da = direzione(segni_punto - mondo_di_px(centro))
	segni_tra = (2 + rng_scorrerie.randi() % 2) if torre_pronta() else (1 + rng_scorrerie.randi() % 2)
	stat["segni"] += 1
	var testi := [
		"Fuochi sulle colline a %s: qualcuno si muove ai margini del contado.",
		"Tracce di sconosciuti nel bosco a %s: impronte, un bivacco spento.",
		"Dei fuggiaschi arrivano da %s: un villaggio vicino è stato razziato.",
	]
	var testo: String = testi[rng_scorrerie.randi() % testi.size()] % segni_da
	if torre_pronta():
		testo = "Dalla torre: " + testo.substr(0, 1).to_lower() + testo.substr(1)
	_scrivi(testo)
	_notifica(testo, false, segni_punto)
	# I primi segni fermano il gioco una volta: tutorial e scelta, che diventa la regola.
	if not gia_segni:
		gia_segni = true
		_pericolo_prima = true
		tutorial(["scorrerie", "torre"], "Primi segni di pericolo")
		_decidi("pericolo", "Segni di pericolo",
			testo + "\nGli anziani si riuniscono: cosa si fa ai segni di pericolo? La scelta di oggi diventa l'usanza del villaggio: potrai cambiarla dalle politiche.",
			[{"id": "avanti", "testo": "Andare avanti", "nota": "Nessun costo oggi; se arrivano, prendono quello che trovano."},
			 {"id": "raccogliere", "testo": "Raccogliere animali e scorte", "nota": "Perdite dimezzate; finché dura il pericolo meno caccia e la mandria non cresce."},
			 {"id": "vegliare", "testo": "Vegliare ai margini", "nota": "Perdite minori e case più sicure; gli anziani sono contenti, ma qualche braccio lascia i campi."}])
		return
	_reagisci_ai_segni()


func _reagisci_ai_segni() -> void:
	match politica("pericolo"):
		"vegliare":
			_cambia_consenso("anziani", 2.0)
			_scrivi("Gli uomini vegliano ai margini del contado.")
		"raccogliere":
			_scrivi("Animali e scorte si raccolgono vicino alle case.")


## La scorreria: animali e scorte persi, a volte case bruciate ai margini; gli anziani perdono
## credito; la paura stringe l'abitato.
func _scorreria() -> void:
	var r := calcola_rischio_scorrerie()
	var f_politica: float = {"avanti": 1.0, "raccogliere": 0.5, "vegliare": 0.6}.get(politica("pericolo"), 1.0)
	var f := lerpf(1.0, f_politica, efficacia_usanze()) * (PERDITE_TORRE if torre_pronta() else 1.0) * (1.0 - RIDUZIONE_ARMI * armi * fattore_armi_governo() * fattore_armi_ferro() * (ARMI_CAPO if capo_al_comando() else 1.0)) * fattore_difesa()
	var quota_capi := clampf((0.1 + 0.3 * float(r["pascolo_lontano"]) * rng_scorrerie.randf_range(0.5, 1.0)) * f, 0.0, 0.4)
	var capi_persi := floori(capi * quota_capi * (0.5 if recinto_bestiame_pronto() and dentro_recinto(recinto_bestiame) else 1.0))
	var cibo_perso := cibo * rng_scorrerie.randf_range(0.1, 0.25) * f * (0.7 if granaio_pronto() else 1.0)
	# Il granaio dentro il recinto: le scorte sono al sicuro (epoca 2).
	if (granaio_pronto() and dentro_recinto(granaio)) or granaio_comune_pronto():
		cibo_perso *= SCORTE_DENTRO
	if epoca >= 2:
		scorrerie_epoca2 += 1
		_chiedi_capo()
	capi -= capi_persi
	cibo -= cibo_perso
	# Case: i casali e le case del nucleo ai margini, le più vicine a dove colpiscono.
	var c := mondo_di_px(centro)
	# Le case dentro il recinto finito non bruciano (epoca 2).
	var esposte: Array = case.filter(func(l: Vector2i) -> bool: return (case_casale.has(l) or centro_lotto(l).distance_to(c) > MARGINE_ABITATO) and not dentro_recinto(centro_lotto(l)))
	esposte.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return centro_lotto(a).distance_to(segni_punto) < centro_lotto(b).distance_to(segni_punto))
	var bruciate := 0
	var p_case := 0.35 * (1.0 - float(r["difesa"])) * (0.5 if politica("pericolo") == "vegliare" else 1.0) * (PERDITE_TORRE if torre_pronta() else 1.0) * (1.0 - RIDUZIONE_ARMI * armi * fattore_armi_governo() * fattore_armi_ferro()) * fattore_difesa()
	if not esposte.is_empty() and rng_scorrerie.randf() < p_case:
		bruciate = mini(esposte.size(), 2 if rng_scorrerie.randf() < 0.3 else 1)
		for k in bruciate:
			var l: Vector2i = esposte[k]
			case.erase(l)
			case_casale.erase(l)
			macerie[l] = ANNI_MACERIE
			rovine.append(centro_lotto(l))
		case_in_piedi -= bruciate
		pop -= minf(pop, bruciate * 2.5)
	for l in case:
		if centro_lotto(l).distance_to(segni_punto) < 300.0:
			case_razziate[l] = anno
	_cambia_consenso("anziani", -8.0 * f)
	_cambia_consenso("famiglie", -3.0 - 3.0 * bruciate)
	memoria_scorrerie = 100.0
	stat["scorrerie"] += 1
	stat["case_bruciate"] += bruciate
	ultima_scorreria = {"anno": anno, "capi": capi_persi, "cibo": roundi(cibo_perso), "case": bruciate, "da": segni_da}
	if stat["scorrerie"] == 1:
		_scrivi("Le scorrerie le attirano gli animali e le scorte che si vedono, i casali e i pascoli lontani, i margini del contado lasciati vuoti; le frenano un villaggio in alto e le case raccolte. Finché il ricordo resta vivo, le famiglie costruiranno più vicine al centro.")
	var cosa: Array[String] = []
	if capi_persi > 0:
		cosa.append("%d capi" % capi_persi)
	if roundi(cibo_perso) > 0:
		cosa.append("%d di cibo" % roundi(cibo_perso))
	var testo := "Scorreria da %s: portati via %s" % [segni_da, " e ".join(cosa) if not cosa.is_empty() else "poco o niente"]
	if bruciate > 0:
		testo += "; %s ai margini" % ("bruciata una casa" if bruciate == 1 else "bruciate %d case" % bruciate)
	# Senza case bruciate è un furto, non una crisi: cronaca normale e avviso grigio.
	_scrivi(testo + ".", "allarme" if bruciate > 0 else "")
	_notifica(testo + ".", bruciate > 0, segni_punto)
	segni_punto = Vector2(-1, -1)
	disponi_case()


## Solo per le prove (menù Prova): fa arrivare subito i segni di una scorreria, o anticipa quella
## già annunciata all'anno prossimo.
func prova_scorreria() -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if in_allerta():
		segni_tra = 1
		return "La scorreria annunciata arriverà l'anno prossimo."
	_segni()
	return "Segni di scorreria (prova): la scorreria arriverà tra %d anni." % segni_tra


## Prova dell'evento soglia (menù Prova): il tempo salta al 3000 a.C. (se è prima), a decenni, con
## i presagi già arrivati, e l'evento arriva subito anche se il territorio non è pieno.
## Tappa dell'epoca 2 di prova (voce J.1, 01/12/2026): il calendario salta alla prossima tappa
## dell'abitato, per vederla senza giocare secoli.
func prova_tappa_epoca2() -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if epoca < 2:
		return "Le tappe dell'abitato vengono dopo l'evento del metallo (Prova, Metallo)."
	if tappa_epoca2 + 1 >= TAPPE_EPOCA2.size():
		return "Tutte le tappe dell'abitato sono raggiunte."
	var t: Dictionary = TAPPE_EPOCA2[tappa_epoca2 + 1]
	anno = maxi(anno, int(t["anno"]))
	if not _condizione_tappa_epoca2(t):
		anno = maxi(anno, int(t["anno"]) + int(t["anni_comunque"]))
	_aggiorna_tappa_epoca2()
	return "Tappa dell'abitato (prova): il tempo è saltato al %s." % anno_testo(anno)


func prova_soglia() -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if soglia_scelta != "":
		return "L'evento del metallo c'è già stato."
	anno = maxi(anno, ANNO_SOGLIA)
	decenni = true
	presagi_soglia = maxi(presagi_soglia, 2)
	var prima := anno
	anno = maxi(anno, ANNO_SOGLIA_COMUNQUE)
	_soglia()
	anno = prima
	return "Evento del metallo (prova): il tempo è saltato al %s." % anno_testo(anno)


func motivo_torre(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if torre.x >= 0:
		return "La torre di avvistamento c'è già."
	if not sbloccato("torre"):
		return "La torre di avvistamento si apre con i primi segni di pericolo."
	if legna < COSTO_TORRE:
		return "Servono %d di legna per la torre (ora %d)." % [roundi(COSTO_TORRE), floori(legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var i := px(p)
	if not edificabile(i) or campi.has(i) or sentieri.has(i) or p == centro:
		return "La torre va su terra asciutta e libera, non su campi o sentieri."
	if not _quattro_lotti_liberi(punto):
		return "La torre occupa quattro lotti, tutti su terra asciutta e libera."
	# Si può costruire ovunque (Fede, 27/11/2026 sera): prima andava solo su un dosso o un colle.
	if punto.distance_to(mondo_di_px(centro)) > DISTANZA_TORRE:
		return "La torre va entro %d m dal centro del villaggio." % roundi(DISTANZA_TORRE)
	return ""


func costruisci_torre(punto: Vector2) -> String:
	var m := motivo_torre(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	torre = angolo
	legna -= COSTO_TORRE
	cantiere_torre = ANNI_CANTIERE_TORRE
	_scrivi("Si comincia a costruire la torre di avvistamento: servono %d anni di lavoro." % ANNI_CANTIERE_TORRE)
	disponi_case()
	return ""


# ---------- epoca 2: l'officina del fabbro (decisioni di Fede del 27/11/2026) ----------
# Il fabbro è il primo edificio che si sblocca con l'epoca 2 (Fede, 27/11, 09:38); la scheda di
# `docs/epoca2-proposte.md` § 2b è approvata (Fede, 27/11, 11:15). Numeri: proposte di Claude.
# L'officina si posa come la torre (legna, braccia, cantiere). Per lavorare toglie una famiglia ai
# campi, brucia legna (il carbone) e consuma metallo, che arriva poco da isolati e di più con le vie
# aperte. Nella scheda si sceglie cosa fa: attrezzi (campi, caccia, pesca e legnaie rendono di più),
# armi (le scorrerie portano via meno) o metà e metà. Attrezzi e armi sono due livelli da 0 a 1 che
# salgono piano finché il fabbro lavora e calano con l'usura quando smette. Il forno vicino alle case
# può bruciarne una; la famiglia del fabbro guadagna prestigio (diventerà eminente).

## L'epoca della partita: 1 il villaggio, 2 l'abitato protourbano (dopo l'evento soglia 1).
var epoca := 1
## L'epoca 2 è giocabile solo in parte (il fabbro; recinto, zone e clan arriveranno): il prototipo
## finisce quando la città si dà le leggi, verso il 700 a.C. (evento soglia 2, `era-origini.md`).
const ANNO_FINE_EPOCA2 := -700
var officine: Array = []  # [{punto: Vector2, cantiere: int, lavoro: "attrezzi" | "armi" | "meta"}]
var metallo := 0.0
var attrezzi := 0.0  # 0–1: quanto l'abitato ha attrezzi di metallo
var armi := 0.0      # 0–1: quanto l'abitato ha armi di metallo
var lavoro_fabbro := 0.0  # quanto ha lavorato il fabbro quest'anno (0–1)
var carbone_anno := 0.0   # legna bruciata nel forno quest'anno
var metallo_arrivato := 0.0
## Legna presa in prestito dal taglio dell'anno (l'officina costruita con la scorta vuota): si somma
## al consumo dell'anno dopo.
var legna_da_scontare := 0.0
const COSTO_OFFICINA := 12.0
const ANNI_CANTIERE_OFFICINA := 3
const DISTANZA_OFFICINA := 600.0  # dal centro
const DISTANZA_FUOCO := 20.0      # sotto questa distanza da una casa il forno può bruciarla
const PROB_INCENDIO_OFFICINA := 0.006  # all'anno, se c'è una casa troppo vicina
const METALLO_ISOLATI := 0.4   # all'anno, dai mercanti di passaggio
const METALLO_APERTI := 1.2    # all'anno, se all'evento soglia ci si è aperti alle vie
const METALLO_LAVORO := 1.0    # quanto ne consuma il fabbro a pieno lavoro
const METALLO_MASSIMO := 20.0
## Carbone (Fede, 27/11/2026: "legato al legno, dagli scarti, una piccolissima percentuale"): il
## fabbro brucia gli scarti del taglio (SCARTI_CARBONE della legna dell'anno); a pieno lavoro gliene
## servono CARBONE_OFFICINA. Non pesa sulla scorta né sul consumo di legna.
const CARBONE_OFFICINA := 2.0
const SCARTI_CARBONE := 0.05
const BRACCIA_FABBRO := 5.0    # una famiglia tolta ai campi
const RITMO_FABBRO := 0.05     # quanto in fretta attrezzi e armi raggiungono il livello del lavoro
const BONUS_CAMPI := 0.2
const BONUS_CACCIA_PESCA := 0.25
const BONUS_LEGNAIA := 0.2
const RIDUZIONE_ARMI := 0.4    # perdite delle scorrerie con le armi al massimo
const LAVORI_OFFICINA := {"attrezzi": [1.0, 0.0], "armi": [0.0, 1.0], "meta": [0.5, 0.5]}


func officina_pronta(e: Dictionary) -> bool:
	return int(e["cantiere"]) <= 0


func officine_pronte() -> Array:
	return officine.filter(officina_pronta)


## Rende di più vicino all'acqua (la vasca per temprare) e a una legnaia (il carbone): da 0,8 a 1.
func rendimento_officina(e: Dictionary) -> float:
	var w: Vector2 = e["punto"]
	var r := 0.8
	if acqua_qualsiasi(px(px_da_mondo(w.x, w.y))) > 0.3:
		r += 0.1
	for l in legnaie:
		if (l["punto"] as Vector2).distance_to(w) < 300.0:
			r += 0.1
			break
	return r


## Le case troppo vicine al forno (meno di DISTANZA_FUOCO).
func case_vicine_al_forno(punto: Vector2) -> Array:
	return case.filter(func(l: Vector2i) -> bool: return centro_lotto(l).distance_to(punto) < DISTANZA_FUOCO)


func officina_vicina(punto: Vector2, raggio := 24.0) -> int:
	for k in officine.size():
		if (officine[k]["punto"] as Vector2).distance_to(punto) <= raggio:
			return k
	return -1


func motivo_officina(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("officina"):
		return "L'officina del fabbro arriva con il metallo."
	if not officine.is_empty():
		return "L'officina del fabbro c'è già: il metallo basta per una sola."
	# Nell'abitato grande la scorta di legna è spesso vuota (i focolari bruciano più del taglio):
	# l'officina si paga anche con la legna tagliata quest'anno (27/11/2026, proposta di Claude).
	if legna + ultima_legna < COSTO_OFFICINA:
		return "Servono %d di legna per l'officina (ora %d, più %d tagliata quest'anno)." % [roundi(COSTO_OFFICINA), floori(legna), floori(ultima_legna)]
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var i := px(p)
	if not edificabile(i) or campi.has(i) or sentieri.has(i) or p == centro:
		return "L'officina va su terra asciutta e libera, non su campi o sentieri."
	if not _quattro_lotti_liberi(punto):
		return "L'officina occupa quattro lotti, tutti su terra asciutta e libera."
	if punto.distance_to(mondo_di_px(centro)) > DISTANZA_OFFICINA:
		return "L'officina va entro %d m dal centro del villaggio." % roundi(DISTANZA_OFFICINA)
	return ""


func costruisci_officina(punto: Vector2) -> String:
	var m := motivo_officina(punto)
	if m != "":
		return m
	var angolo := angolo_legnaia(punto)
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(angolo, c))
	officine.append({"punto": angolo, "cantiere": ANNI_CANTIERE_OFFICINA, "lavoro": "attrezzi"})
	var dalla_scorta := minf(legna, COSTO_OFFICINA)
	legna -= dalla_scorta
	legna_da_scontare += COSTO_OFFICINA - dalla_scorta
	_scrivi("Si comincia a costruire l'officina del fabbro: servono %d anni di lavoro." % ANNI_CANTIERE_OFFICINA)
	disponi_case()
	return ""


func scegli_lavoro_officina(k: int, lavoro: String) -> void:
	if k < 0 or k >= officine.size() or not LAVORI_OFFICINA.has(lavoro):
		return
	officine[k]["lavoro"] = lavoro
	_scrivi({"attrezzi": "Il fabbro forgia attrezzi: falcetti, asce, punte e ami.",
		"armi": "Il fabbro forgia armi: punte di lancia, spade, umboni per gli scudi.",
		"meta": "Il fabbro divide il lavoro fra attrezzi e armi."}[lavoro])


## Ogni anno: arriva il metallo, il fabbro lavora quanto glielo permettono metallo e legna, attrezzi
## e armi si avvicinano a ciò che produce (o calano con l'usura), il forno può bruciare una casa.
func _lavora_officine() -> void:
	metallo_arrivato = 0.0
	lavoro_fabbro = 0.0
	carbone_anno = 0.0
	var verso := [0.0, 0.0]
	if epoca >= 2:
		metallo_arrivato = (METALLO_APERTI if soglia_scelta == "aprirsi" else METALLO_ISOLATI) * (METALLO_CASA_DOMINANTE if primo_governo == "Casa dominante" else 1.0) * fattore_metallo_vie() + (METALLO_FERRO if ferro() else 0.0)
		metallo = minf(metallo + metallo_arrivato, METALLO_MASSIMO)
	for e in officine:
		# La Casa dominante fa prima l'officina (voce J.2).
		if int(e["cantiere"]) > 1 and opere_rapide("capi"):
			e["cantiere"] = int(e["cantiere"]) - 1
		if int(e["cantiere"]) > 0:
			e["cantiere"] = int(e["cantiere"]) - 1
			if int(e["cantiere"]) == 0:
				_scrivi("L'officina del fabbro è finita: dal camino esce il fumo della fornace.", "buono")
				tutorial(["officina_lavoro"], "L'officina al lavoro")
			continue
		var q := 1.0
		q = minf(q, metallo / METALLO_LAVORO)
		# Il carbone viene dagli scarti del taglio dell'anno.
		q = minf(q, ultima_legna * SCARTI_CARBONE / CARBONE_OFFICINA)
		q = clampf(q, 0.0, 1.0)
		metallo -= METALLO_LAVORO * q
		carbone_anno += CARBONE_OFFICINA * q
		lavoro_fabbro = maxf(lavoro_fabbro, q)
		var quote: Array = LAVORI_OFFICINA.get(e["lavoro"], [1.0, 0.0])
		var r := rendimento_officina(e)
		verso[0] += q * r * float(quote[0])
		verso[1] += q * r * float(quote[1])
		# Il forno vicino alle case: ogni tanto ne brucia una.
		var vicine := case_vicine_al_forno(e["punto"])
		if not vicine.is_empty() and rng.randf() < PROB_INCENDIO_OFFICINA:
			var l: Vector2i = vicine[0]
			_brucia_casa(l, "Una scintilla dal forno del fabbro: la casa accanto all'officina è bruciata.")
	attrezzi += (clampf(verso[0], 0.0, 1.0) - attrezzi) * RITMO_FABBRO
	armi += (clampf(verso[1], 0.0, 1.0) - armi) * RITMO_FABBRO
	if attrezzi < 0.005:
		attrezzi = 0.0
	if armi < 0.005:
		armi = 0.0


## Una casa che brucia (scorrerie, forno): resta la maceria, la famiglia si sistema altrove.
func _brucia_casa(l: Vector2i, testo: String) -> void:
	if not case.has(l):
		return
	case.erase(l)
	case_casale.erase(l)
	case_in_piedi -= 1
	macerie[l] = ANNI_MACERIE
	rovine.append(centro_lotto(l))
	stat["case_bruciate"] += 1
	_scrivi(testo)
	_notifica(testo, false, centro_lotto(l))


# ---------- epoca 2: il recinto e le zone dell'abitato (decisioni di Fede del 27/11/2026) ----------
# Approvati da Fede (13:39): recinto tracciato a punti come un sentiero e chiuso ad anello; porte che
# nascono da sole dove sentieri e strade attraversano il recinto; 3 di legna ogni 10 m, 10 tratti
# l'anno (15 con la Comunità); si sblocca con la prima scorreria dell'epoca 2 o 100 anni dopo
# l'inizio dell'epoca. Dentro le scorrerie non bruciano le case e con il granaio dentro rubano meno
# scorte; la casa dentro dà prestigio. Zone dell'abitato a pennello, una sola densità: le case nuove
# nascono prima nella zona dentro il recinto, poi in quella fuori, poi da sole fuori dalle zone
# (borgo spontaneo); nella zona i lotti lungo strade e sentieri valgono di più (le case sulla via).
# Numeri: proposte di Claude.

var anno_epoca2 := 0
var scorrerie_epoca2 := 0
var gia_recinto := false
var recinto_punti: Array = []  # vertici dell'anello (metri), in ordine
var recinto_tratti := 0        # tratti da 10 m in tutto
var recinto_fatti := 0         # tratti finiti
var porte: Array = []          # [{punto: Vector2, verso: Vector2 (direzione del recinto lì)}]
var zona_abitato := {}         # lotto -> true
## Posti in più nel nucleo che la zona dell'abitato apre (abitanti): crescono piano verso la
## capienza della zona, e i casali del contado entrano nell'abitato (epoca2-proposte § 1, voce 11).
var posti_zona := 0.0
const POSTI_ANNO := 20.0
const LATO_TRATTO := 10.0
const COSTO_TRATTO := 3.0
const TRATTI_ANNO := 10
const TRATTI_ANNO_COMUNITA := 15
const RECINTO_MASSIMO := 3000.0  # metri di perimetro
const RECINTO_MINIMO := 1.0      # ettari dentro
const ANNI_SBLOCCO_RECINTO := 100
const SCORTE_DENTRO := 0.3       # le scorte rubate con il granaio dentro il recinto


## Il villaggio che attira (voce J.3; Fede, 01/12/2026: al posto della concessione dei lotti, "il
## villaggio che attira, l'unione fa la forza"; numeri di Claude). L'abitato attira (`attrattiva`,
## 0–100): la alzano il recinto finito, una scorreria recente, il luogo sacro, il granaio, il Consiglio
## dei clan; la abbassano le febbri (salute bassa) e le comuni scontente. Ogni casale sente l'attrattiva
## meno la sua distanza (`spinta_casale`). Ogni ANNI_ATTRAZIONE anni i casali sopra SOGLIA_ATTRAZIONE
## chiedono di entrare: se nelle zone dell'abitato c'è posto, le famiglie entrano (i posti si aprono in
## pochi anni, le case del casale restano come macerie); se non c'è, il casale aspetta e le comuni si
## spazientiscono. Finché l'abitato attira, anche le famiglie nuove restano dentro invece di fondare
## casali. Quando quasi tutti sono entrati (`quota_sinecismo`) si apre la strada all'evento soglia 2
## (voce J.10).
const ANNI_ATTRAZIONE := 10
const SOGLIA_ATTRAZIONE := 60.0
const UMORE_CASALE_IN_ATTESA := -3.0
var casali_entrati := {}       # indice del casale -> posti aperti per lui (le sue case restano finché la zona non li apre)
var posti_attratti := 0.0      # abitanti dei casali entrati: i posti che la zona apre
var casale_in_attesa := -1     # il casale che chiede di entrare e non trova posto
var richieste_casali := 0


## Quanto attira l'abitato (0–100), senza contare la distanza dei casali.
func attrattiva() -> float:
	var v := 20.0
	if recinto_pronto():
		v += 20.0
	if not ultima_scorreria.is_empty() and anno - int(ultima_scorreria["anno"]) < 50:
		v += 25.0
	if luogo_sacro_pronto():
		v += 10.0
	if santuario_pronto():
		v += 10.0
	if granaio_pronto():
		v += 10.0
	if granaio_comune_pronto():
		v += 10.0
	if scambio_pronto():
		v += 10.0
	if primo_governo == "Consiglio dei clan":
		v += 10.0
	# Le case che salgono di livello (revisione R.1): fino a 15 punti.
	v += 15.0 * (livello_medio_case() - 1.0) / 3.0
	if salute < 60.0:
		v -= 10.0
	if comuni_svogliate():
		v -= 10.0
	return clampf(v, 0.0, 100.0)


## Quanto un casale vuole entrare nell'abitato (0–100): l'attrattiva, meno la distanza.
func spinta_casale(k: int) -> float:
	var d := centro_lotto(casali[k]).distance_to(mondo_di_px(centro))
	return clampf(attrattiva() - 10.0 * clampf((d - 600.0) / 600.0, 0.0, 1.0), 0.0, 100.0)


## Le case di un casale.
func case_del_casale(k: int) -> int:
	var t := 0
	for l in case_casale:
		if int(case_casale[l]) == k:
			t += 1
	return t


## Quanti casali vivi (con case e non ancora entrati).
func casali_vivi() -> Array:
	var out := []
	for k in casali.size():
		if not casali_entrati.has(k) and case_del_casale(k) > 0:
			out.append(k)
	return out


## Parte delle famiglie che vivono nell'abitato e non nei casali (0–1), contando solo quelle oltre il
## villaggio di una volta (NUCLEO_MASSIMO).
func quota_sinecismo() -> float:
	var dentro := maxf(0.0, abitanti_nucleo() - NUCLEO_MASSIMO)
	return dentro / maxf(1.0, dentro + abitanti_casali())


func _attira_casali() -> void:
	if epoca < 2 or zona_abitato.is_empty():
		return
	var capienza := zona_abitato.size() * ABITANTI_PER_CASA
	var forte := attrattiva() >= SOGLIA_ATTRAZIONE
	# Quando l'abitato attira, le famiglie nuove restano dentro invece di fondare altri casali.
	if forte:
		var nei_casali := 0.0
		for k in casali_vivi():
			nei_casali += case_del_casale(k) * ABITANTI_PER_CASA
		posti_attratti = clampf(maxf(posti_attratti, pop - NUCLEO_MASSIMO - nei_casali), 0.0, capienza)
	if (anno - ANNO_INIZIO) % ANNI_ATTRAZIONE != 0:
		return
	# I casali che vogliono entrare, dal più convinto.
	var chiedono := casali_vivi().filter(func(k: int) -> bool: return spinta_casale(k) >= SOGLIA_ATTRAZIONE)
	chiedono.sort_custom(func(a: int, b: int) -> bool: return spinta_casale(a) > spinta_casale(b))
	var entrati: Array[String] = []
	var aspetta := -1
	var n_entrati := 0
	for k in chiedono:
		var abitanti := case_del_casale(k) * ABITANTI_PER_CASA
		if capienza - posti_attratti < abitanti:
			aspetta = k
			break
		posti_attratti += abitanti
		casali_entrati[k] = posti_attratti
		n_entrati += 1
		var dove := direzione(centro_lotto(casali[k]) - mondo_di_px(centro))
		if not entrati.has(dove):
			entrati.append(dove)
	richieste_casali += chiedono.size()
	if not chiedono.is_empty():
		tutorial(["attrazione"], "Il centro che attira")
	if not entrati.is_empty():
		var perche := "l'unione fa la forza" if not ultima_scorreria.is_empty() and anno - int(ultima_scorreria["anno"]) < 50 else "dentro si sta più sicuri"
		var chi := ("Le famiglie del casale a %s entrano" % entrati[0]) if entrati.size() == 1 else (("Le famiglie dei casali a %s entrano" % (entrati[0] + " e " + entrati[1])) if entrati.size() == 2 else "Le famiglie di %d casali, da ogni parte, entrano" % n_entrati)
		_scrivi("%s nell'abitato: %s. Le loro case restano vuote nel contado." % [chi, perche], "buono")
		_notifica("%s nell'abitato." % chi, false, centro_lotto(casali[int(casali_entrati.keys()[-1])]))
	if aspetta >= 0 and aspetta != casale_in_attesa:
		_notifica("Il casale a %s chiede di entrare nell'abitato, ma nelle zone non c'è posto: allarga le zone dell'abitato." % direzione(centro_lotto(casali[aspetta]) - mondo_di_px(centro)), false, centro_lotto(casali[aspetta]))
	casale_in_attesa = aspetta


func recinto_tracciato() -> bool:
	return recinto_punti.size() >= 3


func recinto_pronto() -> bool:
	return recinto_tracciato() and recinto_fatti >= recinto_tratti


func perimetro(punti: Array) -> float:
	var tot := 0.0
	for k in punti.size():
		tot += (punti[k] as Vector2).distance_to(punti[(k + 1) % punti.size()])
	return tot


func _poligono(punti: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for v in punti:
		p.append(v)
	return p


## Vero se il punto sta dentro il recinto finito (con `anche_in_cantiere` basta che sia tracciato).
func dentro_recinto(w: Vector2, anche_in_cantiere := false) -> bool:
	if not (recinto_pronto() or (anche_in_cantiere and recinto_tracciato())):
		return false
	_controlla_cache_recinto()
	if not _cache_dentro.has(w):
		_cache_dentro[w] = Geometry2D.is_point_in_polygon(w, _poligono_recinto)
	return _cache_dentro[w]


## Cache del recinto (03/12/2026, città grandi): il poligono e le risposte per punto si rifanno solo
## quando la linea cambia. Stessi risultati, meno calcoli (case, prestigio, zone ogni anno).
var _firma_cache_recinto := 0
var _poligono_recinto := PackedVector2Array()
var _cache_dentro := {}
var _cache_distanza := {}


func _controlla_cache_recinto() -> void:
	var firma := recinto_punti.hash()
	if firma != _firma_cache_recinto:
		_firma_cache_recinto = firma
		_poligono_recinto = _poligono(recinto_punti)
		_cache_dentro = {}
		_cache_distanza = {}


## Distanza di un punto dalla linea del recinto (INF se non c'è).
func distanza_recinto(w: Vector2) -> float:
	if not recinto_tracciato():
		return INF
	_controlla_cache_recinto()
	if _cache_distanza.has(w):
		return _cache_distanza[w]
	var d := _distanza_recinto_calcolata(w)
	_cache_distanza[w] = d
	return d


func _distanza_recinto_calcolata(w: Vector2) -> float:
	var d := INF
	for k in recinto_punti.size():
		var a: Vector2 = recinto_punti[k]
		var b: Vector2 = recinto_punti[(k + 1) % recinto_punti.size()]
		d = minf(d, w.distance_to(Geometry2D.get_closest_point_to_segment(w, a, b)))
	return d


## Perché un recinto con questi punti non si può tracciare ("" se va bene). Con `chiuso` falso si
## controlla solo la linea aperta (mentre si traccia).
func motivo_recinto(punti: Array, chiuso: bool) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("recinto"):
		return "Il recinto arriva con le prime razzie dell'abitato."
	if recinto_tracciato():
		return "Il recinto c'è già: per rifarlo, demoliscilo."
	var c := mondo_di_px(centro)
	var lati := punti.size() if chiuso else punti.size() - 1
	for k in maxi(lati, 0):
		var a: Vector2 = punti[k]
		var b: Vector2 = punti[(k + 1) % punti.size()]
		var passi := maxi(1, ceili(a.distance_to(b) / 5.0))
		for j in passi + 1:
			var w := a.lerp(b, float(j) / passi)
			if w.distance_to(c) > raggio_contado():
				return "Il recinto va dentro il contado (fino a %d m dal villaggio)." % roundi(raggio_contado())
			var p := px_da_mondo(w.x, w.y)
			if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n:
				return "Fuori dalla mappa."
			var t := dati.tipo[px(p)]
			if t == MappaDati.FIUME or t == MappaDati.PALUDE:
				return "Il recinto non attraversa il fiume né la palude."
		# Niente incroci con i lati di prima.
		for h in range(0, k - 1):
			if chiuso and k == lati - 1 and h == 0:
				continue
			if Geometry2D.segment_intersects_segment(a, b, punti[h], punti[h + 1]) != null:
				return "Il recinto non può incrociarsi."
	if perimetro(punti) - (0.0 if chiuso else (punti[-1] as Vector2).distance_to(punti[0])) > RECINTO_MASSIMO:
		return "Il recinto è lungo al massimo %d m." % roundi(RECINTO_MASSIMO)
	if chiuso:
		if punti.size() < 3:
			return "Servono almeno tre punti."
		if absf(_area(punti)) / 10000.0 < RECINTO_MINIMO:
			return "Dentro il recinto ci vuole almeno un ettaro."
	return ""


static func _area(punti: Array) -> float:
	var a := 0.0
	for k in punti.size():
		var p: Vector2 = punti[k]
		var q: Vector2 = punti[(k + 1) % punti.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


## Traccia il recinto chiuso: comincia il cantiere, le case sulla linea si spostano, nascono le porte.
func traccia_recinto(punti: Array) -> String:
	var m := motivo_recinto(punti, true)
	if m != "":
		return m
	recinto_punti = punti.duplicate()
	recinto_tratti = maxi(1, ceili(perimetro(recinto_punti) / LATO_TRATTO))
	recinto_fatti = 0
	calcola_porte()
	var prima := case.size()
	case = case.filter(func(l: Vector2i) -> bool: return distanza_recinto(centro_lotto(l)) > 12.0)
	if case.size() != prima:
		disponi_case()
	_scrivi("Si comincia il recinto: %d m di terrapieno, fossato e palizzata, %d tratti. Servono %d di legna e circa %d anni di lavoro." % [roundi(perimetro(recinto_punti)), recinto_tratti, roundi(recinto_tratti * COSTO_TRATTO), ceili(float(recinto_tratti) / tratti_anno())])
	return ""


## Le famiglie comuni sono scontente e lavorano ai lavori comuni (recinto) a metà.
func comuni_svogliate() -> bool:
	return famiglie_divise and consenso["famiglie"] < 40.0


func tratti_anno() -> int:
	return TRATTI_ANNO_COMUNITA if primo_governo == "Comunità" else TRATTI_ANNO


## Le porte: dove un sentiero o una strada attraversa il recinto; se non ne passa nessuno, una porta
## verso il centro del villaggio (o verso i campi, se il centro è dentro).
func calcola_porte() -> void:
	porte = []
	if not recinto_tracciato():
		return
	var nr := recinto_punti.size()
	for t in tratti_sentiero:
		var sa := mondo_di_px(t[0])
		var sb := mondo_di_px(t[1])
		for k in nr:
			var a: Vector2 = recinto_punti[k]
			var b: Vector2 = recinto_punti[(k + 1) % nr]
			var x = Geometry2D.segment_intersects_segment(sa, sb, a, b)
			if x == null:
				continue
			var nuovo := true
			for p in porte:
				if (p["punto"] as Vector2).distance_to(x) < 40.0:
					nuovo = false
			if nuovo:
				porte.append({"punto": x, "verso": (b - a).normalized()})
	if porte.is_empty():
		var meta := mondo_di_px(centro)
		if Geometry2D.is_point_in_polygon(meta, _poligono(recinto_punti)) and not campi.is_empty():
			var s := Vector2.ZERO
			for i in campi:
				s += mondo_di_px(px_di(i))
			meta = s / campi.size()
		var meglio := INF
		var scelta := {}
		for k in nr:
			var a: Vector2 = recinto_punti[k]
			var b: Vector2 = recinto_punti[(k + 1) % nr]
			var q := Geometry2D.get_closest_point_to_segment(meta, a, b)
			if q.distance_to(meta) < meglio:
				meglio = q.distance_to(meta)
				scelta = {"punto": q, "verso": (b - a).normalized()}
		porte.append(scelta)


## Ogni anno: il cantiere del recinto avanza di qualche tratto, se c'è la legna (anche dal taglio
## dell'anno, come per l'officina); lo sblocco e la scheda di tutorial.
func _lavora_recinto() -> void:
	if epoca >= 2 and not gia_recinto and sbloccato("recinto"):
		gia_recinto = true
		_scrivi("Le famiglie chiedono un recinto: un terrapieno con il fossato e la palizzata, che tenga fuori le razzie.", "buono")
		tutorial(["recinto"], "Il recinto")
	# I casali entrano nell'abitato quando il centro li attira (voce J.3, Fede 01/12/2026): i posti
	# della zona si aprono per le famiglie dei casali entrati (`posti_attratti`), un po' ogni anno.
	_attira_casali()
	var capienza := zona_abitato.size() * ABITANTI_PER_CASA
	var meta := minf(capienza, posti_attratti)
	# Solo se le case nuove tengono il passo: senza legna per le case i casali restano dove sono (dal
	# 01/12/2026 conta la legna per quattro case, non l'affollamento: con i casali al limite le case
	# mancano proprio perché le famiglie non entrano).
	if affollamento < 0.05 or legna >= COSTO_CASA * POSTI_ANNO / ABITANTI_PER_CASA or meta < posti_zona:
		posti_zona = move_toward(posti_zona, meta, POSTI_ANNO)
	if not recinto_tracciato() or recinto_pronto():
		return
	# Comuni scontente (sotto 40): ai lavori comuni vanno un anno sì e uno no (Fede, 27/11/2026).
	if comuni_svogliate() and anno % 2 != 0:
		return
	var disponibile := legna + maxf(0.0, ultima_legna * 0.5 - legna_da_scontare)
	var fatti := mini(mini(tratti_anno(), recinto_tratti - recinto_fatti), floori(disponibile / COSTO_TRATTO))
	if fatti <= 0:
		return
	var costo := fatti * COSTO_TRATTO
	var dalla_scorta := minf(legna, costo)
	legna -= dalla_scorta
	legna_da_scontare += costo - dalla_scorta
	recinto_fatti += fatti
	if recinto_pronto():
		_scrivi("Il recinto è chiuso: terrapieno, fossato e palizzata girano attorno all'abitato. Dentro le case sono al sicuro.", "buono")
		_notifica("Il recinto è finito: dentro le case sono al sicuro dalle razzie.", false, recinto_punti[0])
		tutorial(["abitato", "pozzo", "granaio_comune"], "Le zone dell'abitato")


func demolisci_recinto() -> void:
	recinto_punti = []
	recinto_tratti = 0
	recinto_fatti = 0
	porte = []
	_scrivi("Demolito il recinto.")


# ---- zone dell'abitato ----

## Perché la zona dell'abitato non va su questo lotto ("" se va bene).
func motivo_abitato(l: Vector2i) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("abitato"):
		return "Le zone dell'abitato arrivano con il recinto."
	var w := centro_lotto(l)
	var p := px_da_mondo(w.x, w.y)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n or not edificabile(px(p)):
		return "Qui non si costruisce: acqua o palude."
	if not a_portata(p):
		return "La zona dell'abitato va dentro il contado."
	if sentieri.has(px(p)) or distanza_recinto(w) < 12.0:
		return "Qui passano un sentiero o il recinto."
	return ""


func aggiungi_zona_abitato(lotti: Array) -> int:
	var aggiunti := 0
	for l in lotti:
		if not zona_abitato.has(l) and motivo_abitato(l) == "":
			zona_abitato[l] = true
			aggiunti += 1
	return aggiunti


func togli_zona_abitato(lotti: Array) -> int:
	var tolti := 0
	for l in lotti:
		if zona_abitato.erase(l):
			tolti += 1
	return tolti


## I lotti lungo strade e sentieri (accanto a un punto della rete, non sopra).
func lotti_lungo_le_vie() -> Dictionary:
	var out := {}
	for i in sentieri:
		var w := mondo_di_px(px_di(i))
		var l0 := lotto_da_mondo(w.x, w.y)
		for oy in range(-2, 3):
			for ox in range(-2, 3):
				var l := l0 + Vector2i(ox, oy)
				var c := centro_lotto(l)
				var d := c.distance_to(w)
				if d > 18.0 and d < 45.0:
					out[l] = true
	return out


## Le case nell'epoca 2 nascono prima nella zona dell'abitato: dentro il recinto, poi fuori; lungo
## le vie valgono di più. Restituisce quante ne ha messe.
func _disponi_nelle_zone(servono: int, ci_sono: int, occupati: Dictionary, paga: bool) -> int:
	if zona_abitato.is_empty():
		return ci_sono
	# Niente da posare: si esce prima di dare i punteggi (03/12/2026, stessi risultati).
	if ci_sono >= servono or not _puo_costruire_casa(paga):
		return ci_sono
	var c := mondo_di_px(centro)
	var vie := lotti_lungo_le_vie()
	var granaio_l := lotto_da_mondo(granaio.x, granaio.y) if granaio.x >= 0 else Vector2i(-99999, -99999)
	var sacro_l := lotto_da_mondo(luogo_sacro.x, luogo_sacro.y) if luogo_sacro.x >= 0 else Vector2i(-99999, -99999)
	var punteggi := {}
	for l in zona_abitato:
		if occupati.has(l) or macerie.has(l) or cheb(l, granaio_l) <= 1 or cheb(l, sacro_l) <= 1 or _vicino_a_legnaia(l):
			continue
		if officina_vicina(centro_lotto(l), 30.0) >= 0:
			continue
		var w := centro_lotto(l)
		var i := px(px_da_mondo(w.x, w.y))
		if not edificabile(i) or sentieri.has(i) or distanza_recinto(w) < 12.0:
			continue
		var sc := 4.0 - w.distance_to(c) / 80.0 + float((l.x * 73856093 ^ l.y * 19349663) & 0xffff) / 65536.0 * 0.1
		if dentro_recinto(w):
			sc += 3.0
		if vie.has(l):
			sc += 2.5
		punteggi[l] = sc
	var ordine := punteggi.keys()
	ordine.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return punteggi[a] > punteggi[b])
	for l in ordine:
		if ci_sono >= servono or not _puo_costruire_casa(paga):
			break
		# Dentro il recinto le case si toccano (case fitte); fuori lasciano un lotto libero di lato.
		var w := centro_lotto(l)
		if not dentro_recinto(w):
			var vicina := false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if occupati.has(l + o):
					vicina = true
			if vicina:
				continue
		if occupati.has(l):
			continue
		# La zona dell'abitato prende il posto dei campi quando servono case.
		var i := px(px_da_mondo(w.x, w.y))
		if campi.has(i):
			campi.erase(i)
		case.append(l)
		_segna_casa(l)
		occupati[l] = true
		ci_sono += 1
		_paga_casa(paga)
	return ci_sono


## Le case dell'epoca 2 sono su impalcato: quelle nate dopo l'inizio dell'epoca subito, le vecchie
## quando si rifanno (ognuna entro 30 anni, in un anno suo).
func casa_su_impalcato(l: Vector2i) -> bool:
	if epoca < 2:
		return false
	if int(nascita_case.get(l, -99999)) >= anno_epoca2:
		return true
	var rifacimento := anno_epoca2 + int(float((l.x * 19349663 ^ l.y * 83492791) & 0xffff) / 65536.0 * ANNI_VITA_CASA)
	return anno >= rifacimento


## Quante case stanno dentro il recinto (per la salute: le case fitte).
func case_dentro() -> int:
	if not recinto_pronto():
		return 0
	var poli := _poligono(recinto_punti)
	var k := 0
	for l in case:
		if Geometry2D.is_point_in_polygon(centro_lotto(l), poli):
			k += 1
	return k


# ---------- sentieri che diventano strade (voce 5, 26/11/2026) ----------

static func chiave_tratto(t: Array) -> Vector4i:
	var a: Vector2i = t[0]
	var b: Vector2i = t[1]
	return Vector4i(a.x, a.y, b.x, b.y)


## La rete dei sentieri come grafo: pixel -> vicini (anche in diagonale), con il centro.
func rete() -> Dictionary:
	var firma := hash([sentieri.hash(), centro])
	# (I secchi mancano nei salvataggi di prima del 01/12/2026: allora si rifà tutto.)
	if firma == _firma_rete and _ordine_rete.size() == _padri.size():
		return _rete
	_firma_rete = firma
	_rete = {}
	var nodi := {}
	for i in sentieri:
		nodi[i] = true
	if fondato:
		nodi[px(centro)] = true
	for i in nodi:
		var p := px_di(i)
		var vicini: Array[int] = []
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				if ox == 0 and oy == 0:
					continue
				var q := p + Vector2i(ox, oy)
				if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and nodi.has(px(q)):
					vicini.append(px(q))
		_rete[i] = vicini
	# Cammini più brevi dal centro (in passi della rete).
	_padri = {}
	if fondato and _rete.has(px(centro)):
		var coda: Array[int] = [px(centro)]
		_padri[px(centro)] = -1
		var testa := 0
		while testa < coda.size():
			var i: int = coda[testa]
			testa += 1
			for j in _rete[i]:
				if not _padri.has(j):
					_padri[j] = i
					coda.append(j)
	_ordine_rete = PackedInt32Array()
	_pos_rete = PackedVector2Array()
	_secchi_rete = {}
	for i in _padri:
		var w := mondo_di_px(px_di(i))
		var k := Vector2i(floori(w.x / SECCHIO_RETE), floori(w.y / SECCHIO_RETE))
		if not _secchi_rete.has(k):
			_secchi_rete[k] = PackedInt32Array()
		var lista: PackedInt32Array = _secchi_rete[k]
		lista.append(_ordine_rete.size())
		_secchi_rete[k] = lista
		_ordine_rete.append(i)
		_pos_rete.append(w)
	return _rete


## Il punto della rete collegato al centro più vicino a `w` (metri), entro `entro`; -1 se nessuno.
func nodo_vicino(w: Vector2, entro: float) -> int:
	rete()
	# Solo i secchi entro `entro`; a pari distanza vince il primo nell'ordine dei cammini, come
	# quando si guardavano tutti i punti uno dopo l'altro.
	var migliore := -1
	var indice := 1 << 30
	var dm := entro
	var r := ceili(entro / SECCHIO_RETE)
	var k0 := Vector2i(floori(w.x / SECCHIO_RETE), floori(w.y / SECCHIO_RETE))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var lista = _secchi_rete.get(k0 + Vector2i(dx, dy))
			if lista == null:
				continue
			for j in (lista as PackedInt32Array):
				var d := _pos_rete[j].distance_to(w)
				if d < dm or (d == dm and j < indice and migliore >= 0):
					dm = d
					indice = j
					migliore = _ordine_rete[j]
	return migliore


## Cammino sulla rete tra due punti della rete (pixel, dal primo all'ultimo); vuoto se non collegati.
func cammino_rete(da: int, a: int) -> Array[int]:
	var r := rete()
	if not r.has(da) or not r.has(a):
		return []
	var padri := {da: -1}
	var coda: Array[int] = [da]
	var testa := 0
	while testa < coda.size():
		var i: int = coda[testa]
		testa += 1
		if i == a:
			break
		for j in r[i]:
			if not padri.has(j):
				padri[j] = i
				coda.append(j)
	if not padri.has(a):
		return []
	var out: Array[int] = []
	var k := a
	while k != -1:
		out.push_front(k)
		k = padri[k]
	return out


## Per le figure: i punti (metri) da seguire lungo sentieri e strade per andare da `da` ad `a`; vuoto
## se conviene andare dritti (vicini, rete lontana o giro troppo lungo).
func percorso_rete(da: Vector2, a: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var diretto := da.distance_to(a)
	if diretto < 150.0 or sentieri.is_empty():
		return out
	var n1 := nodo_vicino(da, 200.0)
	var n2 := nodo_vicino(a, 200.0)
	if n1 < 0 or n2 < 0 or n1 == n2:
		return out
	var c := cammino_rete(n1, n2)
	if c.size() < 2:
		return out
	var lungo := da.distance_to(mondo_di_px(px_di(c[0]))) + mondo_di_px(px_di(c[-1])).distance_to(a) + (c.size() - 1) * dati.metri_per_px
	if lungo > diretto * 1.5:
		return out
	for k in c.size():
		if k == 0 or k == c.size() - 1 or k % 2 == 0:
			out.append(mondo_di_px(px_di(c[k])))
	return out


## Vero se c'è una strada entro `entro` metri dal punto.
func _vicino_a_strada(w: Vector2, entro: float) -> bool:
	if pixel_strada.is_empty():
		return false
	var p := px_da_mondo(w.x, w.y)
	var r := ceili(entro / dati.metri_per_px)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if pixel_strada.has(px(p + Vector2i(dx, dy))) and mondo_di_px(p + Vector2i(dx, dy)).distance_to(w) <= entro:
				return true
	return false


## Chi va a lavorare lontano dal centro passa sulla rete: ogni anno si conta quante persone passano
## su ogni pixel di sentiero; i tratti battuti abbastanza a lungo diventano strade.
func _aggiorna_traffico() -> void:
	traffico = {}
	if not fondato or sentieri.is_empty():
		_aggiorna_strade()
		return
	var _t_rete := Time.get_ticks_usec() if misura_tempi else 0
	rete()
	if misura_tempi:
		_segna_tempo("traffico: rete", _t_rete)
	var _t_mete := Time.get_ticks_usec() if misura_tempi else 0
	var c := mondo_di_px(centro)
	# Mete raggruppate in riquadri di 160 m: posizione media e persone.
	var gruppi := {}
	var aggiungi := func(w: Vector2, persone: float) -> void:
		if persone <= 0.0:
			return
		var k := Vector2i(floori(w.x / 160.0), floori(w.y / 160.0))
		var g: Array = gruppi.get(k, [Vector2.ZERO, 0.0])
		gruppi[k] = [g[0] + w * persone, float(g[1]) + persone]
	if not campi.is_empty() and fonti["agricoltura"]:
		var a_testa := pop * 0.45 / campi.size()
		for i in campi:
			aggiungi.call(mondo_di_px(px_di(i)), a_testa)
	if capi >= 1.0 and not pascolo.is_empty():
		var a_testa_p := capi / 15.0 / pascolo.size()
		for i in pascolo:
			aggiungi.call(mondo_di_px(px_di(i)), a_testa_p)
	var attive := legnaie.filter(func(l: Dictionary) -> bool: return legnaia_attiva(l))
	for l in attive:
		aggiungi.call(l["punto"], ultima_legna / 3.0 / attive.size())
	for e in poste + capanni:
		if int(e["cantiere"]) <= 0:
			aggiungi.call(e["punto"], 3.0)
	if luogo_sacro_pronto():
		aggiungi.call(luogo_sacro, pop * 0.1)
	var per_casale := {}
	for v in case_casale.values():
		per_casale[v] = int(per_casale.get(v, 0)) + 1
	for k in casali.size():
		var nel := int(per_casale.get(k, 0))
		aggiungi.call(centro_lotto(casali[k]), nel * ABITANTI_PER_CASA * 0.5)
	if misura_tempi:
		_segna_tempo("traffico: mete", _t_mete)
	var _t_cammini := Time.get_ticks_usec() if misura_tempi else 0
	for k in gruppi:
		var g: Array = gruppi[k]
		var w: Vector2 = g[0] / float(g[1])
		if w.distance_to(c) < 150.0:
			continue
		var nodo := nodo_vicino(w, 250.0)
		if nodo < 0:
			continue
		var i := nodo
		while i != -1 and i != px(centro):
			traffico[i] = float(traffico.get(i, 0.0)) + float(g[1])
			i = _padri.get(i, -1)
	if misura_tempi:
		_segna_tempo("traffico: cammini", _t_cammini)
	var _t_strade := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_strade()
	if misura_tempi:
		_segna_tempo("traffico: strade", _t_strade)


func _aggiorna_strade() -> void:
	var presenti := {}
	for i in sentieri:
		presenti[i] = true
	pixel_strada = {}
	var aperte := sbloccato("strade")
	for t in tratti_sentiero:
		var k := chiave_tratto(t)
		var somma := 0.0
		var conta := 0
		var pixel: Array[int] = []
		for q in punti_tratto(t[0], t[1]):
			var i := px(q)
			if presenti.has(i):
				pixel.append(i)
				somma += float(traffico.get(i, 0.0))
				conta += 1
		if conta == 0:
			strade.erase(k)
			anni_battuto.erase(k)
			continue
		var media := somma / conta
		anni_battuto[k] = int(anni_battuto.get(k, 0)) + 1 if media >= SOGLIA_STRADA else 0
		if aperte and not strade.has(k) and int(anni_battuto[k]) >= ANNI_STRADA:
			strade[k] = anno
			var m := mondo_di_px((Vector2(t[0]) + Vector2(t[1])) * 0.5)
			if not gia_strada:
				gia_strada = true
				_scrivi("Il sentiero più battuto è diventato una strada: chi ci passa ogni giorno l'ha allargato e consumato. Le strade restano: i campi vicini rendono di più e le case cominciano a crescere lungo la via.", "buono")
			else:
				_scrivi("Un altro sentiero è diventato una strada.", "buono")
			_notifica("Un sentiero è diventato una strada.", false, m)
		if strade.has(k):
			for i in pixel:
				pixel_strada[i] = true


## Dopo una demolizione: le strade restano solo dove resta il sentiero (una strada si toglie solo
## demolendola).
func _togli_strade_demolite() -> void:
	var presenti := {}
	for i in sentieri:
		presenti[i] = true
	for i in pixel_strada.keys():
		if not presenti.has(i):
			pixel_strada.erase(i)
	for t in tratti_sentiero:
		if not punti_tratto(t[0], t[1]).any(func(q: Vector2i) -> bool: return presenti.has(px(q))):
			strade.erase(chiave_tratto(t))
			anni_battuto.erase(chiave_tratto(t))


## Traffico di un tratto (persone l'anno, media dei suoi pixel) e anni di fila sopra la soglia.
func traffico_tratto(t: Array) -> Array:
	var somma := 0.0
	var conta := 0
	for q in punti_tratto(t[0], t[1]):
		if sentieri.has(px(q)):
			somma += float(traffico.get(px(q), 0.0))
			conta += 1
	return [somma / maxf(conta, 1), int(anni_battuto.get(chiave_tratto(t), 0))]


## Il tratto di sentiero più vicino a un punto (metri), entro `entro`; vuoto se nessuno.
func tratto_vicino(w: Vector2, entro := 30.0) -> Array:
	var migliore: Array = []
	var dm := entro
	for t in tratti_sentiero:
		var a := mondo_di_px(t[0])
		var b := mondo_di_px(t[1])
		var ab := b - a
		var f := clampf((w - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
		var d := w.distance_to(a + ab * f)
		if d < dm:
			dm = d
			migliore = t
	return migliore


## Ettari di bosco sacro ancora in piedi.
func ettari_bosco_sacro() -> float:
	var n_px := 0
	for i in bosco_sacro:
		if bosco_in_piedi(i):
			n_px += 1
	return n_px * AREA_PIXEL_HA


## Perché il bosco sacro non si può stendere qui ("" se si può).
func motivo_bosco_sacro(p: Vector2i) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	if not sbloccato("bosco_sacro"):
		return "Il bosco sacro si apre con la tappa \"%s\" (%d abitanti)." % [TAPPE[tappa_di("bosco_sacro")]["nome"], TAPPE[tappa_di("bosco_sacro")]["abitanti"]]
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n:
		return "Fuori dalla mappa."
	var i := px(p)
	if not bosco_in_piedi(i) or campi.has(i):
		return "Il bosco sacro va dove c'è il bosco."
	if mondo_di_px(p).distance_to(mondo_di_px(centro)) > DISTANZA_BOSCO_SACRO:
		return "Il bosco sacro va entro %d m dal villaggio." % roundi(DISTANZA_BOSCO_SACRO)
	return ""


## Stende il bosco sacro sui pixel di bosco indicati; restituisce quanti sono stati aggiunti.
func aggiungi_bosco_sacro(lista: Array[Vector2i]) -> int:
	var aggiunti := 0
	for p in lista:
		if motivo_bosco_sacro(p) == "" and not bosco_sacro.has(px(p)):
			bosco_sacro[px(p)] = true
			aggiunti += 1
	return aggiunti


## Cosa vuole il sacerdote: il luogo sacro, un bosco sacro grande (dalla sua tappa) e i presagi
## ascoltati (questi passano dai bonus delle scelte).
func obiettivo_sacerdote() -> float:
	var o := 48.0
	# Senza luogo sacro il sacerdote è contrariato (sotto 40): presagi ambigui, consenso più basso.
	o += 10.0 if luogo_sacro_pronto() else -18.0
	if santuario_pronto():
		o += 10.0
	if sbloccato("bosco_sacro"):
		o += 14.0 * clampf(ettari_bosco_sacro() / ETTARI_BOSCO_SACRO, 0.0, 1.0)
	else:
		o += 7.0
	return o


## [anni minimi fra due presagi, probabilità all'anno dopo l'attesa].
func ritmo_presagi() -> Array:
	var attesa := float(ANNI_TRA_PRESAGI_DECENNI if decenni else ANNI_TRA_PRESAGI)
	var prob := PROB_PRESAGIO_DECENNI if decenni else PROB_PRESAGIO
	if sacerdote_attivo and consenso["sacerdote"] < SACERDOTE_SCONTENTO:
		attesa *= 0.5
		prob *= 2.0
	return [roundi(attesa), prob]


func quota_presagi_falsi() -> float:
	if not sacerdote_attivo:
		return PRESAGI_FALSI
	if consenso["sacerdote"] >= 60.0:
		return 0.15
	if consenso["sacerdote"] < 40.0:
		return 0.4
	return PRESAGI_FALSI


## Il presagio delle sorgenti: più chiaro con il sacerdote contento, ambiguo se è scontento.
func _testo_sorgenti() -> String:
	if sacerdote_attivo and consenso["sacerdote"] < 40.0:
		return "Le sorgenti danno un po' meno acqua. Il sacerdote, scontento, non dice cosa significhi; c'è chi parla di un'annata qualunque.\nControlla la mappa dell'acqua."
	var t := "Le sorgenti danno meno acqua del solito e l'erba ingiallisce presto. Gli anziani chiedono di mettere da parte il raccolto."
	if sacerdote_attivo and consenso["sacerdote"] >= 60.0:
		t += " Il sacerdote conferma: l'acqua nei pozzi scende da settimane, e le rondini sono partite presto."
	return t + "\nControlla la mappa dell'acqua."


## Bosco in piedi: c'è nella mappa (e nel gioco non è stato tagliato) e le legnaie non l'hanno
## abbattuto da meno di ANNI_RICRESCITA anni.
func bosco_in_piedi(i: int) -> bool:
	if tagliati.has(i):
		# Il pascolo tiene aperte le radure: lì il bosco non ricresce.
		if pascolo.has(i) or anno - int(tagliati[i]) < _anni_ricrescita_px(i):
			return false
		tagliati.erase(i)
		_tagli_px.erase(i)
		pixel_spogli.erase(i)
	return bosco_presente.call(i)


## Legno da tagliare per le legnaie: bosco in piedi, oppure palude non tagliata di recente.
func legno_in_piedi(i: int) -> bool:
	if bosco_sacro.has(i):
		return false
	if dati.tipo[i] == MappaDati.PALUDE:
		return not (tagliati.has(i) and anno - int(tagliati[i]) < _anni_ricrescita_px(i))
	return bosco_in_piedi(i) and not campi.has(i)


## La legnaia occupa due lotti per due (richiesta di Fede del 28/11/2026): sta sull'incrocio di
## quattro lotti, il più vicino al punto scelto. Dal 01/12/2026 anche granaio e officina (Fede:
## "modelli 2x2 per gli edifici, come legnaia"); capanno e posta hanno il cortile di due lotti per
## due dietro la riva o il margine (`centro_cortile`).
func angolo_legnaia(punto: Vector2) -> Vector2:
	return Vector2(roundf(punto.x / LOTTO), roundf(punto.y / LOTTO)) * LOTTO


## Il primo (a nord-ovest) dei quattro lotti di una legnaia.
func lotto_legnaia(p: Vector2) -> Vector2i:
	return lotto_da_mondo(p.x - LOTTO * 0.5, p.y - LOTTO * 0.5)


## I quattro lotti della legnaia e quelli attorno (il cortile non si costruisce addosso).
func _lotto_presso_legnaia(p: Vector2, l: Vector2i) -> bool:
	var a := lotto_legnaia(p)
	return l.x >= a.x - 1 and l.x <= a.x + 2 and l.y >= a.y - 1 and l.y <= a.y + 2


## I quattro lotti di un edificio due per due sono tutti su terra asciutta e libera?
## Gli angoli degli edifici su due lotti per due (02/12/2026: due edifici non si sovrappongono).
func angoli_edifici() -> Array:
	var out: Array = []
	for e in legnaie:
		out.append(e["punto"])
	for e in officine:
		out.append(e["punto"])
	for e in pozzi:
		out.append(e["punto"])
	for v in tumuli:
		out.append(v)
	for v in [granaio, luogo_sacro, torre, granaio_comune, scambio, recinto_bestiame]:
		if v.x >= 0:
			out.append(v)
	return out


func _quattro_lotti_liberi(angolo: Vector2, sui_campi := false) -> bool:
	for v in angoli_edifici():
		if absf(v.x - angolo.x) < 2.0 * LOTTO - 0.5 and absf(v.y - angolo.y) < 2.0 * LOTTO - 0.5:
			return false
	var a := lotto_legnaia(angolo)
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var w := centro_lotto(a + d)
		if w.x < 0.0 or w.y < 0.0 or w.x > dati.lato_metri() or w.y > dati.lato_metri():
			return false
		var i := px(px_da_mondo(w.x, w.y))
		if not edificabile(i) or (campi.has(i) and not sui_campi):
			return false
	return true


## Le opere dell'abitato (pozzo, granaio comune) prendono il posto dei campi, come le case nelle zone.
func _togli_campi_sotto(angolo: Vector2) -> void:
	var a := lotto_legnaia(angolo)
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var w := centro_lotto(a + d)
		var i := px(px_da_mondo(w.x, w.y))
		if campi.has(i):
			campi.erase(i)
			_tecnica_campi.erase(i)


## Capanno e posta: il punto è sulla riva o al margine del bosco, il cortile di due lotti per due sta
## dietro, verso la terra aperta (01/12/2026).
const PROFONDITA_CORTILE := 20.0
func centro_cortile(e: Dictionary) -> Vector2:
	return (e["punto"] as Vector2) - (e["verso"] as Vector2) * PROFONDITA_CORTILE


func motivo_legnaia(punto: Vector2) -> String:
	if not fondato:
		return "Prima bisogna fondare il villaggio."
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var i := px(p)
	if not edificabile(i) or campi.has(i) or sentieri.has(i) or p == centro:
		return "La legnaia va su terra asciutta e libera, non su campi o sentieri."
	var a := lotto_legnaia(punto)
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var w := centro_lotto(a + d)
		if w.x < 0.0 or w.y < 0.0 or w.x > dati.lato_metri() or w.y > dati.lato_metri() or not edificabile(px(px_da_mondo(w.x, w.y))):
			return "La legnaia va su terra asciutta: occupa quattro lotti, tutti fuori dall'acqua."
	if punto.distance_to(mondo_di_px(centro)) > DISTANZA_MASSIMA_LEGNAIA:
		return "Troppo lontano dal villaggio: la legnaia va entro %d m dal centro." % roundi(DISTANZA_MASSIMA_LEGNAIA)
	# Nessuna distanza minima tra legnaie (Fede, 25/11/2026): chi ne mette tante nello stesso
	# bosco lo esaurisce prima, ed è una scelta sua. Solo non una sopra l'altra.
	for q: Vector2 in angoli_edifici():
		if absf(q.x - punto.x) < 2.0 * LOTTO - 0.5 and absf(q.y - punto.y) < 2.0 * LOTTO - 0.5:
			return "C'è già una legnaia qui." if legnaie.any(func(l: Dictionary) -> bool: return l["punto"] == q) else "C'è già un edificio qui."
	# La legnaia non costa legna, solo braccia: senza legna si deve poterne fare una (altrimenti un
	# villaggio rimasto senza legna non ne uscirebbe più).
	return ""


## Bosco attorno a un punto, entro RAGGIO_LEGNAIA (per la lettura sotto il puntatore): quota da 0
## a 1 dei pixel di bosco in piedi e distanza dal più vicino (metri, -1 se nessuno).
func bosco_per_legnaia(punto: Vector2) -> Dictionary:
	var p := px_da_mondo(punto.x, punto.y)
	var r := ceili(RAGGIO_LEGNAIA / dati.metri_per_px)
	var tot := 0
	var bosco := 0
	var vicino := -1.0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			var d := mondo_di_px(q).distance_to(punto)
			if d > RAGGIO_LEGNAIA:
				continue
			tot += 1
			if legno_in_piedi(px(q)):
				bosco += 1
				if vicino < 0.0 or d < vicino:
					vicino = d
	return {"quota": float(bosco) / maxf(1.0, tot), "vicino": vicino}


func costruisci_legnaia(punto: Vector2) -> String:
	var m := motivo_legnaia(punto)
	if m != "":
		return m
	punto = angolo_legnaia(punto)
	var p := px_da_mondo(punto.x, punto.y)
	var r := ceili(RAGGIO_LEGNAIA / dati.metri_per_px)
	var lista: Array = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			var d := mondo_di_px(q).distance_to(punto)
			# Anche le paludi danno legna (ontani, salici, canne), meno del bosco.
			if d <= RAGGIO_LEGNAIA and (dati.copertura[px(q)] > 127 or dati.tipo[px(q)] == MappaDati.PALUDE):
				lista.append([d, px(q)])
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var centro_l := punto
	case = case.filter(func(c: Vector2i) -> bool: return not _lotto_presso_legnaia(centro_l, c))
	legnaie.append({"punto": centro_l, "cantiere": ANNI_CANTIERE_LEGNAIA, "bosco": lista, "celle": _celle_di_alberi(centro_l),
		"debito": 0.0, "raggio": 0.0, "ultimo": anno, "riposo": false, "risemina": false, "pixel": {}, "fatte": {}, "attiva": true})
	_scrivi("Si comincia a costruire una legnaia: tra %d anni i boscaioli taglieranno gli alberi attorno." % ANNI_CANTIERE_LEGNAIA)
	disponi_case()
	return ""


func _alberi() -> Alberi:
	if alberi == null:
		alberi = Alberi.new(dati)
	return alberi


## Valore in legna (m³) di un albero della mappa, dal modello e dalla scala.
static func valore_albero(modello: int, scala: float) -> float:
	var specie := 0
	for k in Alberi.VARIANTI.size():
		if modello >= int(Alberi.VARIANTI[k][0]):
			specie = k
	return float(VALORE_SPECIE[specie]) * pow(scala / 1.15, 2.0)


## Le celle da 10 m con alberi entro RAGGIO_LEGNAIA da un punto, dalla più vicina: [distanza, cella,
## valore (somma degli alberi della cella), numero di alberi, alberi uno per uno (x, z, valore, dal
## più vicino alla legnaia; vuoto per le paludi)]. Le celle di campi e del bosco sacro restano fuori.
func _celle_di_alberi(punto: Vector2) -> Array:
	var a := _alberi()
	var k := Alberi.CAMPI
	var valori := {}
	var quanti := {}
	var singoli := {}
	var b0 := Vector2i(floori((punto.x - RAGGIO_LEGNAIA) / Alberi.LATO_BLOCCO), floori((punto.y - RAGGIO_LEGNAIA) / Alberi.LATO_BLOCCO))
	var b1 := Vector2i(floori((punto.x + RAGGIO_LEGNAIA) / Alberi.LATO_BLOCCO), floori((punto.y + RAGGIO_LEGNAIA) / Alberi.LATO_BLOCCO))
	var nb := ceili(dati.lato_metri() / Alberi.LATO_BLOCCO)
	for by in range(maxi(b0.y, 0), mini(b1.y, nb - 1) + 1):
		for bx in range(maxi(b0.x, 0), mini(b1.x, nb - 1) + 1):
			var arr := a.alberi_nel_blocco(Vector2i(bx, by))
			for t in arr.size() / k:
				var x := arr[t * k]
				var z := arr[t * k + 1]
				if Vector2(x, z).distance_to(punto) > RAGGIO_LEGNAIA:
					continue
				var v := valore_albero(int(arr[t * k + 4]), arr[t * k + 3])
				if v <= 0.0:
					continue
				var c := Vector2i(floori(x / LATO_CELLA_TAGLIO), floori(z / LATO_CELLA_TAGLIO))
				valori[c] = float(valori.get(c, 0.0)) + v
				quanti[c] = float(quanti.get(c, 0.0)) + 1.0
				# Gli alberi della cella, uno per uno (30/11/2026: si tagliano un albero alla volta).
				if not singoli.has(c):
					singoli[c] = []
				(singoli[c] as Array).append([Vector2(x, z).distance_to(punto), x, z, v])
	# Le paludi danno legno anche senza alberi grandi: salici e ontani a ceppaia, fascine (27/11/2026
	# sera; prima la legna di palude veniva dalla raccolta). Poco per cella, leggero da portare.
	var pc := px_da_mondo(punto.x, punto.y)
	var rp := ceili(RAGGIO_LEGNAIA / dati.metri_per_px)
	var lato := int(dati.metri_per_px / LATO_CELLA_TAGLIO)
	for dy in range(-rp, rp + 1):
		for dx in range(-rp, rp + 1):
			var q := pc + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n or dati.tipo[px(q)] != MappaDati.PALUDE:
				continue
			var w0 := mondo_di_px(q) - Vector2(dati.metri_per_px, dati.metri_per_px) * 0.5
			for cy in lato:
				for cx in lato:
					var c := Vector2i(floori(w0.x / LATO_CELLA_TAGLIO) + cx, floori(w0.y / LATO_CELLA_TAGLIO) + cy)
					var wc := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
					if valori.has(c) or wc.distance_to(punto) > RAGGIO_LEGNAIA:
						continue
					valori[c] = VALORE_CELLA_PALUDE
					quanti[c] = ALBERI_CELLA_PALUDE
	var lista: Array = []
	for c in valori:
		var w := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
		var i := px(px_da_mondo(w.x, w.y))
		if campi.has(i) or bosco_sacro.has(i):
			continue
		# [distanza, cella, valore, alberi, singoli: x, z, valore di ciascuno dal più vicino]
		var uno := PackedFloat32Array()
		if singoli.has(c):
			var sl: Array = singoli[c]
			sl.sort_custom(func(a1: Array, b1: Array) -> bool: return a1[0] < b1[0])
			for t2 in sl:
				uno.append_array([t2[1], t2[2], t2[3]])
		lista.append([w.distance_to(punto), c, valori[c], quanti[c], uno])
		if not _celle_px.has(i) or int(_celle_px[i]) < 1:
			_celle_px[i] = 0
	lista.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	# Quante celle con alberi ha ogni pixel (per dire quando un pixel di bosco è abbattuto).
	var conta := {}
	for voce in lista:
		var w2 := (Vector2(voce[1]) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
		var i2 := px(px_da_mondo(w2.x, w2.y))
		conta[i2] = int(conta.get(i2, 0)) + 1
	for i3 in conta:
		_celle_px[i3] = maxi(int(_celle_px.get(i3, 0)), int(conta[i3]))
	return lista


## Una cella ha ancora alberi da tagliare: non tagliata, o ricresciuta fuori dalle zone di passaggio.
func cella_in_piedi(c: Vector2i) -> bool:
	if celle_tagliate.has(c):
		if anno - int(celle_tagliate[c]) < anni_ricrescita_cella(c):
			return false
		celle_tagliate.erase(c)
		celle_spoglie.erase(c)
	var w := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
	var i := px(px_da_mondo(w.x, w.y))
	if (_insieme_campi.has(i) if _campi_fermi else campi.has(i)) or bosco_sacro.has(i) or pascolo.has(i):
		return false
	return albero_presente.call(w.x, w.y)


## Mentre le legnaie lavorano i campi non cambiano: si guardano in un insieme invece che nella lista
## (cercare in una lista di mille campi per ogni cella era il punto più lento delle legnaie).
var _insieme_campi := {}
var _campi_fermi := false


## Distanza dalla legnaia agli alberi in piedi più vicini (metri; -1 se non ce ne sono più).
func _bosco_vicino_legnaia(l: Dictionary) -> float:
	var celle: Array = l["celle"]
	for k in range(_primo_in_piedi(l), celle.size()):
		if cella_in_piedi(celle[k][1]):
			return float(celle[k][0])
	return -1.0


## Le celle di una legnaia sono in ordine di distanza e quelle vicine, tagliate, restano giù finché
## la legnaia lavora: si ricorda da dove ricominciare a cercare (prima si ripartiva ogni anno dalla
## prima cella, scorrendo migliaia di celle già tagliate). Si riparte da capo quando qualcosa può
## far tornare in piedi una cella: una legnaia che si ferma o riparte, campi o pascoli tolti, e
## comunque ogni 25 anni (`_controlla_puntatori`).
func _primo_in_piedi(l: Dictionary) -> int:
	var celle: Array = l["celle"]
	# Una cella saltata perché tagliata può ricrescere (risemina): ogni cella saltata si segna
	# nell'anno in cui ricresce (anno -> prima cella che ricresce quell'anno), e quando l'anno arriva
	# si riprende da lì. Fino al 30/11/2026 si ripartiva dalla prima cella: con la risemina succedeva
	# quasi ogni anno e scorrere da capo le migliaia di celle tagliate costava fino a 15 ms per
	# legnaia (anno da 94 ms nel villaggio di Fede del 30/11 sera). Il risultato è lo stesso.
	var rinascite: Dictionary = l.get("rinascite", {})
	l["rinascite"] = rinascite
	var k := int(l.get("primo", 0))
	if not rinascite.is_empty():
		for a in rinascite.keys():
			if anno >= int(a):
				k = mini(k, int(rinascite[a]))
				rinascite.erase(a)
	while k < celle.size() and not cella_in_piedi(celle[k][1]):
		var c: Vector2i = celle[k][1]
		if celle_tagliate.has(c) and not celle_spoglie.has(c):
			var a := int(celle_tagliate[c]) + anni_ricrescita_cella(c)
			rinascite[a] = mini(int(rinascite.get(a, k)), k)
		k += 1
	l["primo"] = k
	return k


var _misure_puntatori := []

func _controlla_puntatori() -> void:
	var attive := legnaie.map(func(l: Dictionary) -> bool: return legnaia_attiva(l))
	var ora := [campi.size(), pascolo.size(), bosco_sacro.size(), attive, anno / 25]
	var prima := _misure_puntatori
	_misure_puntatori = ora
	# Più campi, più pascolo o più bosco sacro tolgono celle, non ne fanno tornare: si continua.
	if prima.size() == ora.size() and int(ora[0]) >= int(prima[0]) and int(ora[1]) >= int(prima[1]) \
			and int(ora[2]) >= int(prima[2]) and ora[3] == prima[3] and ora[4] == prima[4]:
		return
	for l in legnaie:
		l["primo"] = 0
		l["rinascite"] = {}
		l["radure_da"] = 0


## Quanti tronchi l'anno può tagliare una legnaia (27/11/2026 sera): ALBERI_TAGLIO alberi con il bosco
## a ridosso, la metà a DISTANZA_META_LEGNAIA, niente oltre RAGGIO_LEGNAIA; un po' meno con la risemina.
func capacita_legnaia(l: Dictionary) -> float:
	if int(l["cantiere"]) > 0 or bool(l["riposo"]):
		return 0.0
	var d := _bosco_vicino_legnaia(l)
	if d < 0.0:
		return 0.0
	# Una legnaia su una strada porta i tronchi in fretta (accesso).
	var strada := 1.1 if _vicino_a_strada(l["punto"], 80.0) else 1.0
	var risemina := RESA_RISEMINA if risemina_legnaia(l) else 1.0
	return ALBERI_TAGLIO * float(famiglie_legnaia()) / FAMIGLIE_LEGNAIA * valore_medio_legnaia(l) * strada * risemina * (1.0 + BONUS_LEGNAIA * attrezzi) * (BONUS_LEGNA_EPOCA2 if epoca >= 2 else 1.0) / (1.0 + d / DISTANZA_META_LEGNAIA)


## Famiglie di boscaioli per legnaia: due, quattro con la catasta quasi vuota.
func famiglie_legnaia() -> int:
	return FAMIGLIE_LEGNAIA_RINFORZO if boscaioli_rinforzo else FAMIGLIE_LEGNAIA


## Partite salvate prima del 28/11/2026: le celle delle legnaie hanno i valori vecchi degli alberi.
## Le ricalcola dal bosco di adesso (le celle già tagliate restano tagliate in celle_tagliate).
func ricalcola_valori_legnaie() -> void:
	for l in legnaie:
		l["celle"] = _celle_di_alberi(l["punto"])
		l.erase("valore_medio")
		l["primo"] = 0
		l["rinascite"] = {}
		l["debito"] = 0.0
		l["avviate"] = {}


## La risemina si sblocca con l'epoca 2 (30/11/2026, Fede; passerà alla 3 quando ci sarà).
func risemina_possibile() -> bool:
	return epoca >= 2


## La risemina di una legnaia: accesa dal giocatore, e solo dall'epoca 2.
func risemina_legnaia(l: Dictionary) -> bool:
	return risemina_possibile() and bool(l.get("risemina", false))


## Quanta legna vale in media un albero attorno alla legnaia (m³): si calcola una volta sola.
func valore_medio_legnaia(l: Dictionary) -> float:
	if l.has("valore_medio"):
		return float(l["valore_medio"])
	var tot := 0.0
	var n := 0.0
	for voce in l["celle"]:
		tot += float(voce[2])
		# Le partite salvate prima del 27/11/2026 non hanno il numero di alberi della cella.
		n += float(voce[3]) if (voce as Array).size() > 3 else float(voce[2]) / 1.5
	var v := tot / n if n > 0.0 else 0.0
	l["valore_medio"] = v
	return v


## La legna da ardere non si raccoglie più nel conto (27/11/2026 sera).
func _offerta_raccolta() -> float:
	return 0.0


## Una legnaia è al lavoro: finita e non a riposo (anche se ferma perché la catasta è piena).
func legnaia_attiva(l: Dictionary) -> bool:
	return int(l["cantiere"]) <= 0 and not bool(l["riposo"])


## Il bosco riseminato ricresce in ANNI_RICRESCITA anni, quello senza risemina torna da solo in
## ANNI_BOSCO_SPONTANEO (poi le sue celle si possono tagliare di nuovo). Le legnaie ricordano le celle ancora giù, per il
## raggio della zona di taglio che si vede.
func _aggiorna_zone_taglio() -> void:
	zona_attiva = pixel_spogli
	celle_zona_attiva = celle_spoglie
	for l in legnaie:
		l["attiva"] = legnaia_attiva(l)
		for i in (l["pixel"] as Dictionary).keys():
			if not tagliati.has(i) or anno - int(tagliati[i]) >= _anni_ricrescita_px(i):
				(l["pixel"] as Dictionary).erase(i)
		var piu_lontana := 0.0
		for c in (l["fatte"] as Dictionary).keys():
			if not celle_tagliate.has(c) or anno - int(celle_tagliate[c]) >= anni_ricrescita_cella(c):
				(l["fatte"] as Dictionary).erase(c)
			else:
				var w := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
				piu_lontana = maxf(piu_lontana, w.distance_to(l["punto"]))
		l["raggio"] = piu_lontana


## La legnaia più vicina al punto, entro `entro` metri (-1 se nessuna).
func legnaia_vicina(punto: Vector2, entro := 40.0) -> int:
	for k in legnaie.size():
		if (legnaie[k]["punto"] as Vector2).distance_to(punto) <= entro:
			return k
	return -1


## Mette una legnaia a riposo o la rimette al lavoro: a riposo i boscaioli tornano ai campi.
func metti_a_riposo(k: int, riposo: bool) -> void:
	if k < 0 or k >= legnaie.size():
		return
	var l: Dictionary = legnaie[k]
	l["riposo"] = riposo
	_aggiorna_zone_taglio()


## Accende o spegne la risemina di una legnaia (Fede, 27/11/2026 sera).
func imposta_risemina(k: int, risemina: bool) -> void:
	if k < 0 or k >= legnaie.size() or (risemina and not risemina_possibile()):
		return
	legnaie[k]["risemina"] = risemina
	legnaie[k]["radure_da"] = 0


## Stato di una legnaia per il giocatore.
func stato_legnaia(l: Dictionary) -> String:
	if int(l["cantiere"]) > 0:
		return "in costruzione (ancora %d anni)" % int(l["cantiere"])
	if bool(l["riposo"]):
		return "a riposo: i boscaioli sono ai campi"
	if _bosco_vicino_legnaia(l) < 0.0:
		# Aspetta solo se qualche cella è stata tagliata con la risemina: le radure di prima non
		# ricrescono (30/11/2026: la scheda diceva "aspetta" anche quando non sarebbe tornato niente).
		if risemina_legnaia(l) and (l["fatte"] as Dictionary).keys().any(func(c: Vector2i) -> bool: return not celle_spoglie.has(c)):
			return "aspetta che il bosco riseminato ricresca"
		if risemina_legnaia(l):
			return "esaurita: il bosco vicino fu tagliato prima della risemina e non ricresce"
		return "esaurita: entro %d m non restano alberi" % roundi(RAGGIO_LEGNAIA)
	if float(l.get("tagliato", 1.0)) <= 0.0 and legna >= massimo_legna() - 1.0:
		return "ferma: la catasta è piena"
	return "al lavoro, alberi a %d m%s" % [roundi(_bosco_vicino_legnaia(l)), " (quattro famiglie: la catasta è quasi vuota)" if boscaioli_rinforzo else ""]


## Un anno di lavoro delle legnaie (27/11/2026 sera): i boscaioli tagliano gli alberi uno alla volta,
## dal più vicino, quanto ne possono portare e quanto ne sta nella catasta.
func _lavora_legnaie() -> void:
	_insieme_campi = {}
	for i in campi:
		_insieme_campi[i] = true
	_campi_fermi = true
	_lavora_legnaie_dentro()
	_campi_fermi = false


func _lavora_legnaie_dentro() -> void:
	_controlla_puntatori()
	tagli_anno = []
	alberi_anno = []
	raccolta_legna = 0.0
	tronchi_legna = 0.0
	capacita_taglio = 0.0
	offerta_raccolta = 0.0
	legna_famiglie = 0.0
	# Rinforzo dei boscaioli: con la catasta quasi vuota vanno quattro famiglie per legnaia.
	var riempita := legna / maxf(massimo_legna(), 1.0)
	if not boscaioli_rinforzo and riempita < SOGLIA_RINFORZO and legna_serve():
		boscaioli_rinforzo = true
		if legnaie.any(func(l: Dictionary) -> bool: return legnaia_attiva(l)):
			_scrivi_raro("rinforzo", "La catasta è quasi vuota: altre famiglie vanno con i boscaioli alle legnaie.", 30)
	elif boscaioli_rinforzo and riempita > SOGLIA_FINE_RINFORZO:
		boscaioli_rinforzo = false
		_scrivi_raro("fine_rinforzo", "La catasta è risalita: le famiglie in più tornano dalle legnaie ai campi.", 30)
	var capacita: Array[float] = []
	for l in legnaie:
		if int(l["cantiere"]) > 0:
			l["cantiere"] = int(l["cantiere"]) - 1
			if int(l["cantiere"]) == 0:
				_scrivi("La legnaia è pronta: i boscaioli cominciano a tagliare gli alberi vicini.", "buono")
		var c := capacita_legnaia(l)
		capacita.append(c)
		capacita_taglio += c
	offerta_legna = capacita_taglio
	# Si taglia quanto sta nella catasta, contando ciò che si consuma quest'anno.
	var spazio := maxf(0.0, massimo_legna() - legna + consumo_legna)
	var voluti := minf(capacita_taglio, spazio)
	var boscaioli := 0.0
	for k in legnaie.size():
		var l: Dictionary = legnaie[k]
		l["tagliato"] = 0.0
		if capacita[k] <= 0.0:
			continue
		var quota := voluti * capacita[k] / capacita_taglio
		boscaioli += float(famiglie_legnaia()) * ABITANTI_PER_CASA * quota / capacita[k]
		l["debito"] = float(l["debito"]) + quota
		var celle: Array = l["celle"]
		var ultimo := 5.0
		var avviate: Dictionary = l.get("avviate", {})
		l["avviate"] = avviate
		var ripianta := risemina_legnaia(l)
		for j in range(_primo_in_piedi(l), celle.size()):
			var voce: Array = celle[j]
			if float(l["debito"]) <= 0.0:
				break
			var c: Vector2i = voce[1]
			if not cella_in_piedi(c):
				continue
			# Un albero alla volta, dal più vicino (30/11/2026, Fede): la cella è finita quando non
			# ha più alberi. Le paludi (senza alberi singoli) si tagliano tutte insieme.
			var uno: PackedFloat32Array = voce[4] if (voce as Array).size() > 4 else PackedFloat32Array()
			var preso := 0.0
			if uno.is_empty():
				preso = float(voce[2])
				l["debito"] = float(l["debito"]) - preso
			else:
				var t := int(avviate.get(c, 0))
				while t * 3 < uno.size() and float(l["debito"]) > 0.0:
					var v := uno[t * 3 + 2]
					alberi_anno.append([uno[t * 3], uno[t * 3 + 1], ripianta])
					l["debito"] = float(l["debito"]) - v
					preso += v
					t += 1
				if t * 3 < uno.size():
					avviate[c] = t
				else:
					avviate.erase(c)
			if not avviate.has(c):
				_taglia_cella(l, c, float(voce[0]))
			ultimo = maxf(preso, 5.0)
			tronchi_legna += preso
			l["tagliato"] = float(l["tagliato"]) + preso
		# Il debito non si porta avanti oltre un albero: se il bosco è finito, si azzera. La legna
		# presa in più con l'ultimo albero si sconta l'anno dopo.
		l["debito"] = clampf(float(l["debito"]), -ultimo, 5.0)
	ultima_legna = tronchi_legna
	fatica_legna = boscaioli
	_ripianta_radure()
	_aggiorna_zone_taglio()
	# Boschi e acque si ricontano l'anno dopo solo se un pixel di bosco è caduto.
	if _pixel_caduto:
		_anni_risorse = mini(_anni_risorse, 1)
	_pixel_caduto = false


## Le legnaie al lavoro con la risemina ripiantano le radure lasciate prima, dalla più vicina.
## Una cella ripiantata ricresce come una tagliata con la risemina (ANNI_RICRESCITA), poi si taglia.
func _ripianta_radure() -> void:
	ripiantate_anno = []
	if not risemina_possibile():
		return
	for l in legnaie:
		if not legnaia_attiva(l) or not risemina_legnaia(l):
			continue
		var celle: Array = l["celle"]
		var k := int(l.get("radure_da", 0))
		var fatte := 0
		while k < celle.size() and fatte < RADURE_RIPIANTATE_ANNO:
			var c: Vector2i = celle[k][1]
			if celle_spoglie.has(c):
				var w := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
				var i := px(px_da_mondo(w.x, w.y))
				# Solo dove c'era bosco e oggi non ci sono campi, pascolo o bosco sacro.
				if not (_insieme_campi.has(i) or campi.has(i) or pascolo.has(i) or bosco_sacro.has(i)):
					celle_spoglie.erase(c)
					celle_tagliate[c] = anno
					if pixel_spogli.has(i):
						pixel_spogli.erase(i)
						tagliati[i] = anno
					var rinascite: Dictionary = l.get("rinascite", {})
					l["rinascite"] = rinascite
					var a := anno + ANNI_RICRESCITA
					rinascite[a] = mini(int(rinascite.get(a, k)), k)
					ripiantate_anno.append(c)
					fatte += 1
			k += 1
		l["radure_da"] = k


func _taglia_cella(l: Dictionary, c: Vector2i, d: float) -> void:
	celle_tagliate[c] = anno
	var spoglia := not risemina_legnaia(l)
	if spoglia:
		celle_spoglie[c] = true
	else:
		celle_spoglie.erase(c)
	(l["fatte"] as Dictionary)[c] = true
	tagli_anno.append(c)
	l["raggio"] = maxf(float(l["raggio"]), d)
	l["ultimo"] = anno
	var w := (Vector2(c) + Vector2(0.5, 0.5)) * LATO_CELLA_TAGLIO
	var i := px(px_da_mondo(w.x, w.y))
	_tagli_px[i] = int(_tagli_px.get(i, 0)) + 1
	if int(_tagli_px[i]) * 2 >= maxi(int(_celle_px.get(i, 1)), 1) and not tagliati.has(i):
		tagliati[i] = anno
		_pixel_caduto = true
		(l["pixel"] as Dictionary)[i] = true
		if spoglia:
			pixel_spogli[i] = true


# ---------- capanni da pesca e poste di caccia ----------

## Pendenza attorno a un punto (metri di dislivello su 12 m, nelle due direzioni).
func _pendenza(p: Vector2) -> float:
	return absf(dati.quota(p.x + 6.0, p.y) - dati.quota(p.x - 6.0, p.y)) + absf(dati.quota(p.x, p.y + 6.0) - dati.quota(p.x, p.y - 6.0))


## Dove andrebbe un capanno con il puntatore in `puntatore` (decisione di Fede del 25/11/2026): la
## terra asciutta a circa 2 m dall'acqua più vicina, entro AGGANCIO_RIVA metri, fuori dalla palude e
## poco inclinata, girata verso l'acqua. Restituisce {punto, verso, acqua, motivo}; motivo vuoto se
## si può costruire (il punto c'è anche quando c'è un motivo, se la riva è stata trovata).
func posa_capanno(puntatore: Vector2) -> Dictionary:
	if not fondato:
		return {"motivo": "Prima bisogna fondare il villaggio."}
	var migliore := Vector2.INF
	var costo := INF
	var r := int(AGGANCIO_RIVA / 2.0) + 2
	for gz in range(-r, r + 1):
		for gx in range(-r, r + 1):
			var p := puntatore + Vector2(gx, gz) * 2.0
			var d := p.distance_to(puntatore)
			if d > AGGANCIO_RIVA + 2.0:
				continue
			if absf(dati.distanza_riva(p.x, p.y) - 2.0) > 1.5 or dati.palude_in(p.x, p.y) > 0.4:
				continue
			var c := d + _pendenza(p) * 40.0
			if c < costo:
				costo = c
				migliore = p
	if migliore == Vector2.INF:
		return {"motivo": "Serve la riva di un fiume o di un torrente."}
	var h := 4.0
	var verso := -Vector2(dati.distanza_riva(migliore.x + h, migliore.y) - dati.distanza_riva(migliore.x - h, migliore.y),
		dati.distanza_riva(migliore.x, migliore.y + h) - dati.distanza_riva(migliore.x, migliore.y - h)).normalized()
	# Il tipo d'acqua: il fiume se c'è, altrimenti il torrente, nei punti della mappa attorno alla riva.
	var acqua := ""
	var q := px_da_mondo(migliore.x, migliore.y)
	for raggio in [1, 2]:
		for dy in range(-raggio, raggio + 1):
			for dx in range(-raggio, raggio + 1):
				var k := q + Vector2i(dx, dy)
				if k.x < 0 or k.y < 0 or k.x >= n or k.y >= n:
					continue
				var t := dati.tipo[px(k)]
				if t == MappaDati.FIUME:
					acqua = "fiume"
				elif acqua == "" and (t == MappaDati.TORRENTE or t == MappaDati.TORRENTE_EST):
					acqua = "torrente"
		if acqua != "":
			break
	var esito := {"punto": migliore, "verso": verso, "acqua": acqua if acqua != "" else "torrente", "motivo": ""}
	esito["motivo"] = _motivo_edificio(esito, capanni, "C'è già un capanno qui.")
	return esito


## Dove andrebbe una posta con il puntatore in `puntatore`: appena fuori dal bosco (il margine è
## 0,5), entro AGGANCIO_MARGINE metri, asciutta, poco inclinata, con il bosco ancora in piedi alle
## spalle; girata con la schiena al bosco. Stesso formato di posa_capanno.
func posa_posta(puntatore: Vector2) -> Dictionary:
	if not fondato:
		return {"motivo": "Prima bisogna fondare il villaggio."}
	var migliore := Vector2.INF
	var verso_migliore := Vector2.ZERO
	var costo := INF
	var r := int(AGGANCIO_MARGINE / 3.0) + 1
	var h := 8.0
	for gz in range(-r, r + 1):
		for gx in range(-r, r + 1):
			var p := puntatore + Vector2(gx, gz) * 3.0
			var d := p.distance_to(puntatore)
			if d > AGGANCIO_MARGINE + 3.0:
				continue
			if absf(dati.bosco_in(p.x, p.y) - 0.4) > 0.04 or dati.palude_in(p.x, p.y) > 0.4 or dati.distanza_riva(p.x, p.y) < 20.0:
				continue
			var i := px(px_da_mondo(p.x, p.y))
			if not edificabile(i) or campi.has(i) or sentieri.has(i):
				continue
			var v := Vector2(dati.bosco_in(p.x + h, p.y) - dati.bosco_in(p.x - h, p.y), dati.bosco_in(p.x, p.y + h) - dati.bosco_in(p.x, p.y - h)).normalized()
			# Alle spalle il bosco deve essere ancora in piedi (le legnaie e i campi lo tolgono).
			var dietro := v * 40.0 + p
			if not bosco_in_piedi(px(px_da_mondo(dietro.x, dietro.y))):
				continue
			var c := d + _pendenza(p) * 40.0
			if c < costo:
				costo = c
				migliore = p
				verso_migliore = v
	if migliore == Vector2.INF:
		return {"motivo": "Serve il margine di un bosco, entro %d m." % roundi(AGGANCIO_MARGINE)}
	var esito := {"punto": migliore, "verso": verso_migliore}
	esito["motivo"] = _motivo_edificio(esito, poste, "C'è già una posta qui.")
	return esito


func _motivo_edificio(posa: Dictionary, elenco: Array, gia: String) -> String:
	var punto: Vector2 = posa["punto"]
	if punto.distance_to(mondo_di_px(centro)) > DISTANZA_MASSIMA_RISORSE:
		return "Troppo lontano dal villaggio: va entro %d m dal centro." % roundi(DISTANZA_MASSIMA_RISORSE)
	var cortile := centro_cortile(posa)
	for e in elenco:
		if (e["punto"] as Vector2).distance_to(punto) < 8.0:
			return gia
		# Il cortile di due lotti per due (01/12/2026): non uno sopra l'altro.
		if centro_cortile(e).distance_to(cortile) < 2.0 * LOTTO:
			return "Troppo vicino a un altro: il cortile occupa due lotti per due."
	var i := px(px_da_mondo(cortile.x, cortile.y))
	if cortile.x < 0.0 or cortile.y < 0.0 or cortile.x > dati.lato_metri() or cortile.y > dati.lato_metri() or not edificabile(i) or dati.distanza_riva(cortile.x, cortile.y) < 8.0:
		return "Dietro serve terra asciutta per il cortile (due lotti per due)."
	return ""


func costruisci_capanno(puntatore: Vector2) -> String:
	var posa := posa_capanno(puntatore)
	if posa["motivo"] != "":
		return posa["motivo"]
	if legna < COSTO_EDIFICIO_RISORSE:
		return "Servono %d di legna per il capanno (ora %d)." % [roundi(COSTO_EDIFICIO_RISORSE), floori(legna)]
	legna -= COSTO_EDIFICIO_RISORSE
	capanni.append({"punto": posa["punto"], "verso": posa["verso"], "acqua": posa["acqua"], "cantiere": ANNI_CANTIERE_RISORSE, "preso": 0.0, "offerta": 0.0})
	_scrivi("Si comincia a costruire un capanno da pesca sulla riva del %s." % posa["acqua"])
	_dopo_edificio_risorse(centro_cortile(posa))
	return ""


func costruisci_posta(puntatore: Vector2) -> String:
	var posa := posa_posta(puntatore)
	if posa["motivo"] != "":
		return posa["motivo"]
	if legna < COSTO_EDIFICIO_RISORSE:
		return "Servono %d di legna per la posta (ora %d)." % [roundi(COSTO_EDIFICIO_RISORSE), floori(legna)]
	legna -= COSTO_EDIFICIO_RISORSE
	poste.append({"punto": posa["punto"], "verso": posa["verso"], "cantiere": ANNI_CANTIERE_RISORSE, "preso": 0.0, "offerta": 0.0})
	_scrivi("Si comincia a costruire una posta di caccia al margine del bosco.")
	_dopo_edificio_risorse(centro_cortile(posa))
	return ""


## Un edificio nuovo: le case non gli nascono sopra e i riquadri attorno si contano subito.
func _dopo_edificio_risorse(punto: Vector2) -> void:
	var l := lotto_da_mondo(punto.x, punto.y)
	case = case.filter(func(c: Vector2i) -> bool: return cheb(c, l) > 1)
	_conta_riquadri()
	disponi_case()


func _avanza_cantieri_risorse() -> void:
	for e in poste + capanni:
		if int(e["cantiere"]) > 0:
			e["cantiere"] = int(e["cantiere"]) - 1
			if int(e["cantiere"]) == 0:
				_scrivi("Il capanno da pesca è pronto." if e.has("acqua") else "La posta di caccia è pronta.", "buono")


## L'edificio (posta o capanno) più vicino al punto, entro `entro` metri (-1 se nessuno).
func edificio_vicino(elenco: Array, punto: Vector2, entro := 30.0) -> int:
	var k_migliore := -1
	var d_migliore := entro
	for k in elenco.size():
		var d := (elenco[k]["punto"] as Vector2).distance_to(punto)
		if d <= d_migliore:
			d_migliore = d
			k_migliore = k
	return k_migliore


## Stato di una posta o di un capanno per il giocatore.
func stato_edificio(e: Dictionary) -> String:
	if int(e["cantiere"]) > 0:
		return "in costruzione (ancora %d anni)" % int(e["cantiere"])
	if scorta_attorno(e) < 0.4:
		return "pesce scarso in questo tratto" if e.has("acqua") else "selvaggina scarsa qui"
	return "al lavoro" if not e.has("acqua") else "al lavoro sul " + String(e["acqua"])


## Il livello di un luogo di caccia o di pesca (revisione R.2, Fede 16/12/2026): si legge come i
## campi, senza numeri. 0 scarso, 1 medio, 2 ricco.
static func livello_luogo(scorta: float) -> int:
	return 2 if scorta >= 0.66 else (1 if scorta >= 0.33 else 0)


static func nome_luogo(scorta: float, caccia: bool) -> String:
	return (["scarsa", "discreta", "ricca"] if caccia else ["scarso", "medio", "ricco"])[livello_luogo(scorta)]


## Scorta media (0–1) attorno a un edificio, pesata con la vicinanza.
func scorta_attorno(e: Dictionary) -> float:
	var caccia := not e.has("acqua")
	var celle: Dictionary = celle_bosco if caccia else celle_acqua
	var scorta: Dictionary = scorta_selvaggina if caccia else scorta_pesce
	var raggio := RAGGIO_POSTA if caccia else RAGGIO_CAPANNO
	var somma := 0.0
	var pesi := 0.0
	for c in celle:
		var w := 1.0 - centro_riquadro(c).distance_to(e["punto"]) / raggio
		if w > 0.0 and float(celle[c]) > 0.0:
			somma += w * float(celle[c]) * float(scorta.get(c, 1.0))
			pesi += w * float(celle[c])
	return somma / pesi if pesi > 0.0 else 0.0


func riquadro_di(p: Vector2i) -> Vector2i:
	return Vector2i(p.x / BLOCCO_RISORSE, p.y / BLOCCO_RISORSE)


func centro_riquadro(c: Vector2i) -> Vector2:
	return (Vector2(c * BLOCCO_RISORSE) + Vector2.ONE * (BLOCCO_RISORSE - 1) * 0.5) * dati.metri_per_px


## Raggio in metri entro cui le famiglie cacciano e pescano attorno al villaggio.
func raggio_famiglie() -> float:
	return RAGGIO_RISORSE * dati.metri_per_px


## Conta bosco in piedi e acqua nei riquadri che servono: attorno al villaggio e agli edifici.
func _conta_riquadri() -> void:
	celle_bosco = {}
	celle_acqua = {}
	if not fondato:
		return
	var coltivati := {}
	for c in campi:
		coltivati[c] = true
	var fonti_risorse: Array = [[mondo_di_px(centro), raggio_famiglie()]]
	for e in poste:
		fonti_risorse.append([e["punto"], RAGGIO_POSTA])
	for e in capanni:
		fonti_risorse.append([e["punto"], RAGGIO_CAPANNO])
	var lato := BLOCCO_RISORSE * dati.metri_per_px
	var nb := ceili(float(n) / BLOCCO_RISORSE)
	for f in fonti_risorse:
		var pr: Vector2 = f[0]
		var r: float = f[1]
		var a := Vector2i(clampi(floori((pr.x - r) / lato), 0, nb - 1), clampi(floori((pr.y - r) / lato), 0, nb - 1))
		var b := Vector2i(clampi(floori((pr.x + r) / lato) + 1, 0, nb - 1), clampi(floori((pr.y + r) / lato) + 1, 0, nb - 1))
		for cy in range(a.y, b.y + 1):
			for cx in range(a.x, b.x + 1):
				var c := Vector2i(cx, cy)
				if celle_bosco.has(c) or centro_riquadro(c).distance_to(pr) > r:
					continue
				var conta := _conta_riquadro(c, coltivati)
				celle_bosco[c] = conta.x
				celle_acqua[c] = conta.y


## Bosco in piedi (x) e acqua pesata per tipo (y) in un riquadro.
func _conta_riquadro(c: Vector2i, coltivati: Dictionary) -> Vector2:
	var bosco := 0.0
	var acqua := 0.0
	for y in range(c.y * BLOCCO_RISORSE, mini((c.y + 1) * BLOCCO_RISORSE, n)):
		for x in range(c.x * BLOCCO_RISORSE, mini((c.x + 1) * BLOCCO_RISORSE, n)):
			var j := y * n + x
			var t := dati.tipo[j]
			if t == MappaDati.FIUME:
				acqua += 1.0
			elif t == MappaDati.TORRENTE or t == MappaDati.TORRENTE_EST:
				acqua += 0.6
			elif t == MappaDati.PALUDE:
				acqua += 0.5
				bosco += 0.3
			elif not coltivati.has(j) and bosco_in_piedi(j):
				bosco += 1.0
	return Vector2(bosco, acqua)


## Stima per un edificio che si potrebbe costruire (lettura sotto il puntatore): resa possibile
## l'anno, già divisa con gli edifici vicini; scorta attorno (0–1); quanto è ricca la risorsa
## attorno (0–1, per il bosco la quota di terra boscosa); quanti edifici uguali sono vicini.
func stima_edificio(e: Dictionary) -> Dictionary:
	var caccia := not e.has("acqua")
	var scorta: Dictionary = scorta_selvaggina if caccia else scorta_pesce
	var resa := RESA_BOSCO if caccia else RESA_ACQUA
	var raggio := RAGGIO_POSTA if caccia else RAGGIO_CAPANNO
	var elenco: Array = poste if caccia else capanni
	var punto: Vector2 = e["punto"]
	var coltivati := {}
	for c in campi:
		coltivati[c] = true
	var lato := BLOCCO_RISORSE * dati.metri_per_px
	var nb := ceili(float(n) / BLOCCO_RISORSE)
	var a := Vector2i(clampi(floori((punto.x - raggio) / lato), 0, nb - 1), clampi(floori((punto.y - raggio) / lato), 0, nb - 1))
	var b := Vector2i(clampi(floori((punto.x + raggio) / lato) + 1, 0, nb - 1), clampi(floori((punto.y + raggio) / lato) + 1, 0, nb - 1))
	var disponibile := 0.0
	var somma_scorta := 0.0
	var pesi := 0.0
	var ricchezza := 0.0
	var pesi_tutti := 0.0
	for cy in range(a.y, b.y + 1):
		for cx in range(a.x, b.x + 1):
			var c := Vector2i(cx, cy)
			var cc := centro_riquadro(c)
			var w := 1.0 - cc.distance_to(punto) / raggio
			if w <= 0.0:
				continue
			var quanto: float
			if celle_bosco.has(c):
				quanto = float(celle_bosco[c] if caccia else celle_acqua[c])
			else:
				var conta := _conta_riquadro(c, coltivati)
				quanto = conta.x if caccia else conta.y
			ricchezza += w * quanto / float(BLOCCO_RISORSE * BLOCCO_RISORSE)
			pesi_tutti += w
			if quanto <= 0.0:
				continue
			var pressione := w
			for altro in elenco:
				if int(altro["cantiere"]) <= 0:
					pressione += maxf(0.0, 1.0 - cc.distance_to(altro["punto"]) / raggio)
			var s := float(scorta.get(c, 1.0))
			disponibile += quanto * resa * s * w / maxf(1.0, pressione)
			somma_scorta += w * quanto * s
			pesi += w * quanto
	var vicini := 0
	for altro in elenco:
		if (altro["punto"] as Vector2).distance_to(punto) < raggio:
			vicini += 1
	return {"resa": minf(disponibile, CAPACITA_POSTA if caccia else CAPACITA_CAPANNO),
		"scorta": somma_scorta / pesi if pesi > 0.0 else 0.0,
		"risorsa": clampf(ricchezza / maxf(pesi_tutti, 0.001), 0.0, 1.0), "vicini": vicini}


## Boschi e acque attorno al villaggio, pesati con la vicinanza (1 al centro, 0 a 1,6 km), dai
## riquadri: servono al disboscamento.
func _risorse_dai_riquadri() -> Dictionary:
	var c0 := mondo_di_px(centro)
	var rc := raggio_famiglie()
	var bosco := 0.0
	var acqua := 0.0
	for c in celle_bosco:
		var w := 1.0 - centro_riquadro(c).distance_to(c0) / rc
		if w > 0.0:
			bosco += w * float(celle_bosco[c])
			acqua += w * float(celle_acqua[c])
	return {"bosco": bosco, "acqua": acqua}


func _riprendi_scorte(scorta: Dictionary, ripresa: float) -> void:
	for c in scorta.keys():
		var s: float = scorta[c] + (1.0 - scorta[c]) * ripresa
		if s >= 0.995:
			scorta.erase(c)
		else:
			scorta[c] = s


## Un anno di caccia (o di pesca). Prima lavorano poste e capanni finiti, che rendono pieno: ognuno
## prende dai riquadri attorno, pesati con la vicinanza, fino alla sua capacità; dove gli edifici si
## sovrappongono la scorta si divide. Poi le famiglie cacciano o pescano attorno al villaggio con
## ciò che resta, rendendo un terzo. Il preso fa calare le scorte dei riquadri. Restituisce
## [preso, offerta].
func _caccia_o_pesca(caccia: bool, domanda: float) -> Array:
	var celle: Dictionary = celle_bosco if caccia else celle_acqua
	var scorta: Dictionary = scorta_selvaggina if caccia else scorta_pesce
	var resa := RESA_BOSCO if caccia else RESA_ACQUA
	var raggio := RAGGIO_POSTA if caccia else RAGGIO_CAPANNO
	var capacita := CAPACITA_POSTA if caccia else CAPACITA_CAPANNO
	var edifici: Array = poste if caccia else capanni
	var offerta := {}
	for c in celle:
		offerta[c] = float(celle[c]) * resa * float(scorta.get(c, 1.0))
	# Pesi degli edifici sui riquadri e pressione (somma dei pesi) per dividere la scorta.
	var pesi: Array = []
	var pressione := {}
	for e in edifici:
		var pw := {}
		if int(e["cantiere"]) <= 0:
			for c in celle:
				var w := 1.0 - centro_riquadro(c).distance_to(e["punto"]) / raggio
				if w > 0.0 and float(celle[c]) > 0.0:
					pw[c] = w
					pressione[c] = float(pressione.get(c, 0.0)) + w
		pesi.append(pw)
	var disponibile: Array[float] = []
	var dagli_edifici := 0.0
	for k in edifici.size():
		var a := 0.0
		for c in pesi[k]:
			a += float(offerta[c]) * float(pesi[k][c]) / maxf(1.0, float(pressione[c]))
		disponibile.append(a)
		var cap_k := capacita * (PESCA_APPRODO if not caccia and approdo_pronto(edifici[k]) else 1.0)
		edifici[k]["offerta"] = minf(a, cap_k)
		dagli_edifici += minf(a, cap_k)
	var quota := minf(1.0, domanda / dagli_edifici) if dagli_edifici > 0.0 else 0.0
	var presi := {}
	var preso := 0.0
	for k in edifici.size():
		edifici[k]["preso"] = float(edifici[k]["offerta"]) * quota
		preso += float(edifici[k]["preso"])
		if disponibile[k] <= 0.0:
			continue
		var f := float(edifici[k]["preso"]) / disponibile[k]
		for c in pesi[k]:
			presi[c] = float(presi.get(c, 0.0)) + float(offerta[c]) * float(pesi[k][c]) / maxf(1.0, float(pressione[c])) * f
	# Le famiglie attorno al villaggio, con ciò che resta.
	var c0 := mondo_di_px(centro)
	var rc := raggio_famiglie()
	var dalle_famiglie := {}
	var disp_famiglie := 0.0
	for c in celle:
		var w := 1.0 - centro_riquadro(c).distance_to(c0) / rc
		if w <= 0.0:
			continue
		var v := maxf(0.0, float(offerta[c]) - float(presi.get(c, 0.0))) * w * RESA_SENZA_EDIFICIO
		if v > 0.0:
			dalle_famiglie[c] = v
			disp_famiglie += v
	var resto := clampf(domanda - preso, 0.0, disp_famiglie)
	if resto > 0.0:
		for c in dalle_famiglie:
			presi[c] = float(presi.get(c, 0.0)) + float(dalle_famiglie[c]) * resto / disp_famiglie
		preso += resto
	# Le scorte calano con ciò che si prende (come prima per la selvaggina del villaggio).
	for c in presi:
		var portata := float(celle[c]) * resa
		scorta[c] = clampf(float(scorta.get(c, 1.0)) - float(presi[c]) / maxf(portata * 8.0, 0.5), 0.05, 1.0)
	return [preso, dagli_edifici + disp_famiglie]


## Selvaggina del villaggio (0–1): la scorta media dei boschi dove si caccia, pesata con il bosco e
## con quanto ci si caccia (attorno al villaggio e alle poste). La selvaggina vicina rovina i campi.
func _selvaggina_media() -> float:
	var c0 := mondo_di_px(centro)
	var rc := raggio_famiglie()
	var somma := 0.0
	var pesi := 0.0
	for c in celle_bosco:
		var cc := centro_riquadro(c)
		var w := maxf(0.0, 1.0 - cc.distance_to(c0) / rc)
		for e in poste:
			w += maxf(0.0, 1.0 - cc.distance_to(e["punto"]) / RAGGIO_POSTA)
		var b := float(celle_bosco[c]) * w
		somma += b * float(scorta_selvaggina.get(c, 1.0))
		pesi += b
	return somma / pesi if pesi > 0.0 else 1.0


## Demolisce ciò che è demolibile dentro il cerchio (strumento Demolisci, decisione di Fede del
## 24/11/2026, come in Cities: Skylines): case, campi, sentieri, granaio. Il centro del villaggio
## (il focolare) non si demolisce. Fiumi e paludi non sono affare di questo strumento: si
## gestiranno con dighe, canali, deviazioni e bonifiche, quando l'epoca lo permetterà.
## Restituisce quanto è stato demolito.
func demolisci(punto: Vector2, raggio: float) -> Dictionary:
	var esito := {"case": 0, "campi": 0, "sentieri": 0, "granaio": false}
	if not fondato:
		return esito
	var rimaste: Array[Vector2i] = []
	for c in case:
		if centro_lotto(c).distance_to(punto) <= raggio:
			esito["case"] += 1
			macerie[c] = ANNI_MACERIE
		else:
			rimaste.append(c)
	case = rimaste
	var dentro := func(i: int) -> bool: return mondo_di_px(px_di(i)).distance_to(punto) <= raggio
	var n_campi := campi.size()
	campi = campi.filter(func(i: int) -> bool: return not dentro.call(i))
	esito["campi"] = n_campi - campi.size()
	esito["zona"] = 0
	for i in zona.keys():
		if dentro.call(i):
			zona.erase(i)
			esito["zona"] += 1
	var n_sentieri := sentieri.size()
	sentieri = sentieri.filter(func(i: int) -> bool: return not dentro.call(i))
	esito["sentieri"] = n_sentieri - sentieri.size()
	if esito["sentieri"] > 0:
		_togli_strade_demolite()
	var n_legnaie := legnaie.size()
	for l in legnaie:
		# Demolita la legnaia, il bosco tagliato resta com'è: ricresce se era riseminato, altrimenti resta
		# radura (27/11/2026 sera).
		pass
	legnaie = legnaie.filter(func(l: Dictionary) -> bool: return (l["punto"] as Vector2).distance_to(punto) > raggio)
	_aggiorna_zone_taglio()
	esito["legnaie"] = n_legnaie - legnaie.size()
	if esito["legnaie"] > 0:
		_scrivi("Demolita la legnaia.")
	var fuori := func(e: Dictionary) -> bool: return (e["punto"] as Vector2).distance_to(punto) > raggio
	var n_poste := poste.size()
	poste = poste.filter(fuori)
	esito["poste"] = n_poste - poste.size()
	var n_capanni := capanni.size()
	capanni = capanni.filter(fuori)
	esito["capanni"] = n_capanni - capanni.size()
	if esito["poste"] > 0:
		_scrivi("Demolita la posta di caccia.")
	if esito["capanni"] > 0:
		_scrivi("Demolito il capanno da pesca.")
	if torre.x >= 0 and torre.distance_to(punto) <= raggio:
		torre = Vector2(-1, -1)
		cantiere_torre = 0
		esito["torre"] = true
		_scrivi("Demolita la torre di avvistamento.")
	if recinto_tracciato() and distanza_recinto(punto) <= raggio:
		demolisci_recinto()
		esito["recinto"] = true
	var n_officine := officine.size()
	officine = officine.filter(fuori)
	esito["officine"] = n_officine - officine.size()
	if esito["officine"] > 0:
		_scrivi("Demolita l'officina del fabbro.")
	var n_pozzi := pozzi.size()
	pozzi = pozzi.filter(fuori)
	if n_pozzi > pozzi.size():
		esito["pozzi"] = n_pozzi - pozzi.size()
		_scrivi("Demolito il pozzo.")
	var n_ponti := ponti.size()
	ponti = ponti.filter(fuori)
	if n_ponti > ponti.size():
		esito["ponti"] = n_ponti - ponti.size()
		_scrivi("Demolito il ponte: al torrente si torna a guadare.")
	if recinto_bestiame.x >= 0 and recinto_bestiame.distance_to(punto) <= raggio:
		recinto_bestiame = Vector2(-1, -1)
		cantiere_recinto_bestiame = 0
		esito["recinto_bestiame"] = true
		_scrivi("Il recinto del bestiame è stato demolito.")
	if scambio.x >= 0 and scambio.distance_to(punto) <= raggio:
		scambio = Vector2(-1, -1)
		cantiere_scambio = 0
		esito["scambio"] = true
		_scrivi("La piazza dello scambio è stata demolita.")
	if granaio_comune.x >= 0 and granaio_comune.distance_to(punto) <= raggio:
		granaio_comune = Vector2(-1, -1)
		cantiere_granaio_comune = 0
		esito["granaio_comune"] = true
		_scrivi("Il granaio comune è stato demolito.")
	if luogo_sacro.x >= 0 and luogo_sacro.distance_to(punto) <= raggio:
		luogo_sacro = Vector2(-1, -1)
		cantiere_luogo_sacro = 0
		santuario = false
		cantiere_santuario = 0
		esito["luogo_sacro"] = true
		_cambia_consenso("sacerdote", -30.0)
		_scrivi("Il luogo sacro è stato abbattuto: il sacerdote è furioso.", "allarme")
	var sacri_tagliati := 0
	for i in bosco_sacro.keys():
		if dentro.call(i):
			if bosco_in_piedi(i):
				sacri_tagliati += 1
			bosco_sacro.erase(i)
	esito["bosco_sacro"] = sacri_tagliati
	if sacri_tagliati > 0:
		_cambia_consenso("sacerdote", -minf(25.0, 3.0 * sacri_tagliati))
		_scrivi("Si è tagliato il bosco sacro: il sacerdote è offeso.")
	if granaio.x >= 0 and granaio.distance_to(punto) <= raggio:
		granaio = Vector2(-1, -1)
		esito["granaio"] = true
		_scrivi("Il granaio è stato demolito.")
	if esito["case"] > 0:
		_scrivi("Demolite %d case: le famiglie cercano posto altrove." % esito["case"])
	disponi_case()
	return esito


## Boschi e acque attorno a un punto, pesati con la vicinanza (1 al centro, 0 a 1,6 km): da qui
## vengono caccia, raccolta e pesca.
func risorse_attorno(p: Vector2i) -> Dictionary:
	var bosco := 0.0
	var acqua := 0.0
	# I campi tolgono il bosco anche senza la grafica (nel gioco lo sa già l'uso del suolo).
	var coltivati := {}
	for c in campi:
		coltivati[c] = true
	for dy in range(-RAGGIO_RISORSE, RAGGIO_RISORSE + 1):
		for dx in range(-RAGGIO_RISORSE, RAGGIO_RISORSE + 1):
			var d := sqrt(float(dx * dx + dy * dy)) / RAGGIO_RISORSE
			if d > 1.0:
				continue
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			var j := px(q)
			var w := 1.0 - d
			var t := dati.tipo[j]
			if t == MappaDati.FIUME:
				acqua += w
			elif t == MappaDati.TORRENTE or t == MappaDati.TORRENTE_EST:
				acqua += w * 0.6
			elif t == MappaDati.PALUDE:
				acqua += w * 0.5
				bosco += w * 0.3
			elif bosco_in_piedi(j) and not coltivati.has(j):
				bosco += w
	return {"bosco": bosco, "acqua": acqua}


## Campi serviti (sentiero collegato entro 120 m o centro entro 200 m) e campi al margine del bosco.
## Vero mentre si scorrono tutti i campi senza cambiarli (resa, resa attesa): la firma dei campi
## serviti non si ricalcola a ogni campo (era il punto più lento della simulazione: un hash di tutti
## i campi per ogni campo, ogni anno).
var _serviti_fermi := false

func _aggiorna_campi_serviti() -> void:
	if _serviti_fermi:
		return
	var firma := hash([campi.hash(), sentieri.hash(), centro, _anni_risorse, pixel_strada.size(), oltre_guado().size(), _firma_guadi, pascolo.size(), granaio, granaio_comune, recinto_bestiame, granaio_pronto(), granaio_comune_pronto()])
	if firma == _firma_serviti:
		return
	_firma_serviti = firma
	_campi_serviti = {}
	_campi_strada = {}
	if not pixel_strada.is_empty():
		# La fascia attorno alle strade si ricalcola solo quando cambiano le strade.
		var firma_s := hash([pixel_strada.hash(), _firma_guadi])
		if firma_s != _firma_fascia:
			_firma_fascia = firma_s
			_fascia_strade = {}
			var r := DISTANZA_CAMPI_STRADA
			var oltre_s := oltre_guado()
			for ip in pixel_strada:
				if oltre_s.has(ip):
					continue
				var ps := px_di(ip)
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var q := ps + Vector2i(dx, dy)
						if dx * dx + dy * dy <= r * r and q.x >= 0 and q.y >= 0 and q.x < n and q.y < n:
							_fascia_strade[px(q)] = true
		for i in campi:
			if _fascia_strade.has(i):
				_campi_strada[i] = true
	var collegati := sentieri_collegati()
	# Al guado si passa male (voce J.5): i sentieri oltre un guado senza ponte non servono i campi.
	var oltre := oltre_guado()
	# La fascia di 120 m attorno ai sentieri collegati si ricalcola solo quando cambiano i sentieri
	# (prima si guardavano 49 punti per ogni campo ogni anno: troppo lento con mille campi).
	var firma_c := hash([sentieri.hash(), centro, _firma_guadi])
	if firma_c != _firma_fascia_sentieri:
		_firma_fascia_sentieri = firma_c
		_fascia_sentieri = {}
		for ic in collegati:
			if oltre.has(ic):
				continue
			var pc := px_di(ic)
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if dx * dx + dy * dy <= 9:
						_fascia_sentieri[px(pc + Vector2i(dx, dy))] = true
	for i in campi:
		var p := px_di(i)
		if mondo_di_px(p).distance_to(mondo_di_px(centro)) <= 200.0 or _fascia_sentieri.has(i):
			_campi_serviti[i] = true
	_campi_al_bosco = {}
	# Campi al margine del bosco (bosco entro 2 punti): il bosco del riquadro che contiene i campi si
	# legge una volta sola e si somma in una tabella cumulata, così ogni campo chiede la sua finestra
	# 5 × 5 con quattro letture (stesso risultato di prima; prima erano 25 letture del bosco per campo).
	if not campi.is_empty():
		var a := Vector2i(n, n)
		var b := Vector2i(-1, -1)
		for i in campi:
			var p := px_di(i)
			a = Vector2i(mini(a.x, p.x), mini(a.y, p.y))
			b = Vector2i(maxi(b.x, p.x), maxi(b.y, p.y))
		a = Vector2i(maxi(a.x - 2, 0), maxi(a.y - 2, 0))
		b = Vector2i(mini(b.x + 2, n - 1), mini(b.y + 2, n - 1))
		var w := b.x - a.x + 1
		var h := b.y - a.y + 1
		var somme := PackedInt32Array()
		somme.resize((w + 1) * (h + 1))
		for y in h:
			var riga := 0
			for x in w:
				if bosco_presente.call((a.y + y) * n + a.x + x):
					riga += 1
				somme[(y + 1) * (w + 1) + x + 1] = somme[y * (w + 1) + x + 1] + riga
		for i in campi:
			var p := px_di(i) - a
			var x0 := maxi(p.x - 2, 0)
			var y0 := maxi(p.y - 2, 0)
			var x1 := mini(p.x + 2, w - 1) + 1
			var y1 := mini(p.y + 2, h - 1) + 1
			if somme[y1 * (w + 1) + x1] - somme[y0 * (w + 1) + x1] - somme[y1 * (w + 1) + x0] + somme[y0 * (w + 1) + x0] > 0:
				_campi_al_bosco[i] = true
	_aggiorna_letame_granaio()


func servito(i: int) -> bool:
	_aggiorna_campi_serviti()
	return _campi_serviti.has(i)


## Abitanti per ettaro nell'abitato (il cerchio che contiene le case).
func densita() -> float:
	if case_nel_nucleo().is_empty():
		return 0.0
	var r := raggio_case()
	return abitanti_nucleo() / (PI * r * r / 10000.0)


## Raggio in metri del cerchio che contiene le case del nucleo (l'abitato).
func raggio_case() -> float:
	var c := mondo_di_px(centro)
	var r := 10.0
	for l in case_nel_nucleo():
		r = maxf(r, centro_lotto(l).distance_to(c) + LOTTO * 0.5)
	return r


func tecnica_campo(i: int) -> int:
	return _tecnica_campi.get(i, 0)


## Campi fatti con una tecnica più vecchia di quella dell'epoca.
func campi_da_ammodernare() -> int:
	var k := 0
	for i in campi:
		if tecnica_campo(i) < tecnica_corrente:
			k += 1
	return k


## Un anno di ammodernamento: i campi vecchi più vicini al centro passano alla tecnica nuova. È un
## investimento (Fede, 30/11/2026): quell'anno le braccia che rifanno i campi non raccolgono, poi i
## campi rifatti rendono di più e chiedono meno braccia. Restituisce quanti campi sono stati rifatti.
func _ammoderna() -> int:
	var vecchi: Array[int] = []
	for i in campi:
		if tecnica_campo(i) < tecnica_corrente:
			vecchi.append(i)
	if vecchi.is_empty():
		return 0
	vecchi.sort_custom(func(a: int, b: int) -> bool: return cheb(px_di(a), centro) < cheb(px_di(b), centro))
	# Si paga in braccia (30/11/2026, Fede): chi rifà un campo quell'anno non lavora un campo.
	var quanti := mini(vecchi.size(), maxi(1, int(pop * 0.55 / 3.0 * AREA_CELLA * QUOTA_AMMODERNAMENTO)))
	for k in quanti:
		_tecnica_campi[vecchi[k]] = tecnica_corrente
	braccia_ammodernamento = quanti * COSTO_AMMODERNAMENTO
	if quanti > 0 and quanti == vecchi.size():
		_scrivi("Tutti i campi sono lavorati con la tecnica nuova (%s)." % TECNICHE[tecnica_corrente], "buono")
	return quanti


## Avvia o sospende l'ammodernamento di un settore. Non costa consenso: il costo sono le braccia tolte
## ogni anno per il lavoro.
func imposta_ammodernamento(settore: String, attivo: bool) -> bool:
	if not ammodernamenti.has(settore) or ammodernamenti[settore] == attivo:
		return false
	ammodernamenti[settore] = attivo
	if fondato and settore == "agricolo":
		_scrivi("Si comincia a rifare i campi con la tecnica nuova." if attivo else "L'ammodernamento dei campi è sospeso.")
	return true


## Accende o spegne una fonte di cibo. Almeno una resta accesa. Restituisce vero se è cambiata.
## Gli interruttori delle fonti sono tolti (revisione R.2, Fede 16/12/2026): le famiglie lavorano
## dove c'è lavoro, e il giocatore sceglie le fonti costruendo. Restano tutte accese.
func imposta_fonte(fonte: String, accesa: bool) -> bool:
	if not accesa:
		return false
	if not fonti.has(fonte) or fonti[fonte] == accesa:
		return false
	if not accesa and fonti.values().count(true) <= 1:
		return false
	fonti[fonte] = accesa
	if fondato:
		_cambia_consenso("anziani", -2.0)
		var nomi := {"agricoltura": "i campi", "caccia": "la caccia", "pesca": "la pesca"}
		_scrivi(("Si riprende %s." if accesa else "Gli anziani sospendono %s: le braccia vanno alle altre fonti di cibo.") % nomi[fonte])
	return true


## La tappa (indice in TAPPE) che apre uno strumento o una politica; 0 se non è nell'elenco.
static func tappa_di(cosa: String) -> int:
	for k in TAPPE.size():
		if cosa in TAPPE[k]["apre"]:
			return k
	return 0


## Vero se lo strumento o la politica è già aperto (le tappe raggiunte restano).
func sbloccato(cosa: String) -> bool:
	# La politica sul pericolo e la torre si aprono con i primi segni di una scorreria.
	if cosa in ["pericolo", "torre"]:
		return gia_segni
	if cosa == "sorgenti":
		return gia_sorgenti
	# L'officina del fabbro è il primo edificio dell'epoca 2 (Fede, 27/11/2026).
	if cosa == "officina":
		return epoca >= 2
	# Recinto: con la prima scorreria dell'epoca 2, o comunque 100 anni dopo (Fede, 27/11/2026).
	if cosa == "recinto":
		return epoca >= 2 and (scorrerie_epoca2 > 0 or anno >= anno_epoca2 + ANNI_SBLOCCO_RECINTO)
	# Pozzo con le zone dell'abitato, granaio comune con il recinto finito (voce J.4).
	if cosa == "pozzo":
		return sbloccato("abitato")
	if cosa == "granaio_comune":
		return epoca >= 2 and (recinto_pronto() or granaio_comune.x >= 0)
	# Le zone dell'abitato si aprono con il recinto.
	if cosa == "abitato":
		return epoca >= 2 and (recinto_tracciato() or not zona_abitato.is_empty())
	# Gli strumenti dell'epoca 2 aperti da una tappa dell'epoca (voce J.1, 01/12/2026).
	for k in TAPPE_EPOCA2.size():
		if cosa in TAPPE_EPOCA2[k]["apre"]:
			return epoca >= 2 and tappa_epoca2 >= k
	return tappa >= tappa_di(cosa)


## Il nome della tappa di oggi: quella dell'epoca 2 dopo il metallo, altrimenti quella del villaggio.
func nome_tappa() -> String:
	if epoca >= 2 and tappa_epoca2 >= 0:
		return String(TAPPE_EPOCA2[tappa_epoca2]["nome"])
	return String(TAPPE[tappa]["nome"])


## Quando arriva la prossima tappa dell'epoca 2 (per i pannelli): "" se non ce ne sono altre.
func prossima_tappa_epoca2() -> String:
	if epoca < 2 or tappa_epoca2 + 1 >= TAPPE_EPOCA2.size():
		return ""
	var t: Dictionary = TAPPE_EPOCA2[tappa_epoca2 + 1]
	var quando := "dal %s" % anno_testo(int(t["anno"]))
	if String(t["condizione"]) == "recinto":
		quando += ", con il recinto finito"
	return "«%s» arriva %s." % [t["nome"], quando]


## La condizione di una tappa dell'epoca 2 è soddisfatta?
func _condizione_tappa_epoca2(t: Dictionary) -> bool:
	if anno < int(t["anno"]):
		return false
	if int(t["anni_comunque"]) > 0 and anno >= int(t["anno"]) + int(t["anni_comunque"]):
		return true
	match String(t["condizione"]):
		"recinto":
			return recinto_pronto()
	return true


func _aggiorna_tappa_epoca2() -> void:
	if epoca < 2:
		return
	if tappa_epoca2 < 0:
		tappa_epoca2 = 0  # l'abitato comincia con l'evento del metallo, che ha già la sua scena
	while tappa_epoca2 + 1 < TAPPE_EPOCA2.size() and _condizione_tappa_epoca2(TAPPE_EPOCA2[tappa_epoca2 + 1]):
		tappa_epoca2 += 1
		var t: Dictionary = TAPPE_EPOCA2[tappa_epoca2]
		var testo := "Nuova tappa: %s. %s" % [String(t["nome"]).to_lower(), t["testo"]]
		_scrivi(testo, "buono")
		_notifica("Nuova tappa: %s." % t["nome"], false, mondo_di_px(centro))
		if not (t["apre"] as Array).is_empty():
			# Lo scambio al guado solo per chi si è aperto; chi è rimasto isolato avrà i mercanti (J.5).
			var apre: Array = (t["apre"] as Array).duplicate()
			if apre.has("scambio") and soglia_scelta != "aprirsi":
				apre[apre.find("scambio")] = "mercanti"
			annuncia_tecnologie(apre, String(t["nome"]), String(t["testo"]))


## Quando una tappa apre strumenti nuovi (Fede, 01/12/2026: "quando si sblocca lo strumento serve un
## avviso a schermo, con richiesta di tutorial"): il gioco si ferma, dice cosa si apre e chiede se
## seguire il tutorial. Sì: i passi guidati; no: le novità restano scritte nell'avviso.
func annuncia_tecnologie(chiavi: Array, tappa_nome: String, testo := "") -> void:
	var nuove := chiavi.filter(func(c: String) -> bool: return Tutorial.ha(c) and not _tutorial_visti.has(c))
	if nuove.is_empty():
		return
	var elenco: Array = []
	for c in nuove:
		elenco.append(String(Tutorial.scheda(c)["avviso"]))
	var corpo := (testo + "\n\n" if testo != "" else "") + "Cosa si apre:\n· " + "\n· ".join(elenco) + "\n\nVuoi seguire il tutorial?"
	_decidi("nuove_tecnologie", "%s: hai accesso a nuove tecnologie!" % tappa_nome, corpo, [{"id": "si", "testo": "Sì, guidami", "nota": ""}, {"id": "no", "testo": "No, scopro da solo", "nota": ""}])
	decisioni[-1]["chiavi"] = nuove
	decisioni[-1]["tappa"] = tappa_nome


## Il granaio funziona (costruito e finito).
func granaio_pronto() -> bool:
	return granaio.x >= 0 and cantiere_granaio <= 0


func _aggiorna_tappa() -> void:
	_aggiorna_tappa_epoca2()
	while tappa + 1 < TAPPE.size() and pop >= TAPPE[tappa + 1]["abitanti"]:
		tappa += 1
		var t: Dictionary = TAPPE[tappa]
		var nomi := {"granaio": "il granaio", "raccolto": "la divisione del raccolto", "luogo_sacro": "il luogo sacro",
			"pascolo": "il pascolo", "stranieri": "la regola sugli stranieri", "affollati": "la regola per il villaggio affollato", "bosco_sacro": "il bosco sacro",
			"casali": "i casali nel contado", "strade": "le strade"}
		var aperti: Array[String] = []
		for a in t["apre"]:
			aperti.append(nomi.get(a, a))
		# Elenco in italiano: "a, b e c".
		var elenco := aperti[-1] if aperti.size() < 2 else ", ".join(aperti.slice(0, -1)) + " e " + aperti[-1]
		_scrivi("Nuova tappa: %s. Compaiono %s." % [String(t["nome"]).to_lower(), elenco], "buono")
		# Il sacerdote ha voce dalla tappa del luogo sacro, ed è contrariato finché non c'è; lo
		# chiede quando se ne sblocca la costruzione (Fede, 26/11/2026: nel tutorial della tappa).
		if "luogo_sacro" in t["apre"] and not sacerdote_attivo:
			sacerdote_attivo = true
			consenso["sacerdote"] = 45.0
			_scrivi("Il sacerdote chiede un luogo sacro: finché non sarà eretto, è contrariato.")
		_notifica("Nuova tappa: %s. Compaiono %s." % [t["nome"], elenco], false, mondo_di_px(centro))
		# Tutorial della tappa (Fede, 26/11/2026): il gioco si ferma e spiega le novità.
		# Alla tappa dei 60 abitanti anche lo specchietto dei rapporti di forza (Fede, 26/11/2026):
		# da qui le famiglie cominciano a contare.
		var schede: Array = t["apre"].duplicate()
		if "raccolto" in t["apre"]:
			schede.append("rapporti")
			schede.append("resa_campi")
		if "luogo_sacro" in t["apre"]:
			schede.append("livelli_case")
		tutorial(schede, "%s (%d abitanti)" % [t["nome"], t["abitanti"]])


func politica(id: String) -> String:
	return politiche.get(id, "")


## Cambia una politica. Prima della fondazione si sceglie gratis (non c'è ancora un'abitudine).
func imposta_politica(id: String, valore: String) -> bool:
	if not POLITICHE.has(id) or not valore in POLITICHE[id] or politiche[id] == valore:
		return false
	if fondato and not sbloccato(id):
		return false
	politiche[id] = valore
	if not fondato:
		return true
	# Le abitudini pesano: cambiare una regola costa consenso, meno se gli anziani sono contenti
	# (decisione di Fede del 25/11/2026).
	_cambia_consenso("anziani", -4.0 * (1.5 - consenso["anziani"] / 100.0) * (COSTO_POLITICHE_CLAN if primo_governo == "Consiglio dei clan" and consenso["anziani"] >= 55.0 else 1.0))
	match id + ":" + valore:
		"raccolto:comune":
			_scrivi("Il raccolto torna a essere diviso in comune.")
		"raccolto:famiglie":
			_scrivi("Ogni famiglia tiene il proprio raccolto.")
		"stranieri:aperta":
			_scrivi("Gli anziani decidono: chi arriva in pace è accolto.")
		"stranieri:chiusa":
			_scrivi("Gli anziani decidono: gli stranieri non restano.")
		"stranieri:caso":
			_scrivi("Gli anziani decideranno ogni volta chi accogliere.")
		"sorgenti:razionare":
			_scrivi("Gli anziani decidono: quando le sorgenti calano, si raziona il cibo.")
		"sorgenti:ignorare":
			_scrivi("Gli anziani decidono: le sorgenti basse non fanno paura.")
		"sorgenti:caso":
			_scrivi("Gli anziani decideranno ogni volta che le sorgenti calano.")
		"pericolo:avanti":
			_scrivi("Gli anziani decidono: ai segni di pericolo si va avanti come sempre.")
		"pericolo:raccogliere":
			_scrivi("Gli anziani decidono: ai segni di pericolo animali e scorte si raccolgono vicino alle case.")
		"pericolo:vegliare":
			_scrivi("Gli anziani decidono: ai segni di pericolo gli uomini vegliano ai margini.")
	return true


## Un gruppo di stranieri chiede di fermarsi (proposta di Claude, numeri da tarare).
## Accolti: più braccia e tecniche nuove (campi più fertili per 15 anni), ma malattie nuove e
## un po' di attrito. Respinti: nulla cambia, il villaggio resta unito.
func _arrivo_stranieri() -> void:
	var n_persone := 6 + rng_stranieri.randi() % 13
	# Il primo arrivo ferma il gioco una volta e la scelta diventa la regola (decisione di Fede del
	# 25/11/2026); poi decide la politica, e il gioco si ferma solo con "caso per caso".
	if not gia_stranieri:
		gia_stranieri = true
		_stranieri_prima = true
		_gruppo_stranieri = n_persone
		_decidi("stranieri", "Arrivano degli stranieri",
			"Un gruppo di %d persone arriva dalla valle con i suoi animali e chiede di fermarsi. Coltivano in un modo che qui non si conosce.\nLa scelta di oggi diventa l'usanza del villaggio: potrai cambiarla dalle politiche." % n_persone,
			[{"id": "accogliere", "testo": "Accoglierli", "nota": "Più braccia e tecniche nuove per i campi; qualche malattia nuova e un po' di attrito."},
			 {"id": "respingere", "testo": "Mandarli via", "nota": "Nulla cambia. Il villaggio resta unito."}])
		return
	match politica("stranieri"):
		"aperta":
			_accogli(n_persone)
		"chiusa":
			_cambia_consenso("anziani", 1.0)
			_scrivi_raro("respinti", "Un gruppo di %d stranieri chiede di fermarsi: viene mandato via." % n_persone, 20)
		_:
			_gruppo_stranieri = n_persone
			_decidi("stranieri", "Arrivano degli stranieri",
				"Un gruppo di %d persone arriva dalla valle con i suoi animali e chiede di fermarsi. Coltivano in un modo che qui non si conosce." % n_persone,
				[{"id": "accogliere", "testo": "Accoglierli", "nota": "Più braccia e tecniche nuove per i campi; qualche malattia nuova e un po' di attrito."},
				 {"id": "respingere", "testo": "Mandarli via", "nota": "Nulla cambia. Il villaggio resta unito."}])


func _accogli(n_persone: int) -> void:
	pop += n_persone
	salute -= 3.0
	_cambia_consenso("famiglie", -1.5)
	anni_sapere = 15
	stranieri_accolti += n_persone
	_case_stranieri_da_fare = ceili(n_persone / ABITANTI_PER_CASA)
	_anno_stranieri = anno
	if sbloccato("pascolo"):
		capi += n_persone * CAPI_PER_STRANIERO
	_scrivi_raro("accolti", "%d stranieri si fermano al villaggio e portano nuovi modi di coltivare." % n_persone, 20, "buono")


## Risolve una decisione in attesa con l'opzione scelta.
func scegli(id_decisione: int, opzione: String) -> void:
	for k in decisioni.size():
		var d: Dictionary = decisioni[k]
		if d["id"] != id_decisione:
			continue
		decisioni.remove_at(k)
		_applica_scelta(d["tipo"], opzione, d)
		return


func _applica_scelta(tipo: String, o: String, d := {}) -> void:
	match tipo:
		"capo_guerra":
			_applica_capo(o)
		"crollo":
			pass
		"unione":
			_applica_unione(o)
		"soglia2":
			_applica_soglia2(o)
		"mercanti":
			if o == "scambiare":
				var costo := cibo * CIBO_MERCANTI
				cibo -= costo
				metallo = minf(metallo + METALLO_MERCANTI, METALLO_MASSIMO)
				_scrivi("Si scambiano %d di cibo con il metallo dei mercanti di passaggio." % roundi(costo))
			else:
				_scrivi("I mercanti di passaggio ripartono con il loro metallo.")
		"tutorial":
			if o == "salta":
				salta_tutorial()
		"nuove_tecnologie":
			tutorial_attivi = o == "si"
			# Le tecnologie di una tappa dell'abitato (01/12/2026) o quelle del metallo.
			var chiavi: Array = d.get("chiavi", ["fabbro", "aratro", "risemina", "identita", "strade_tracciate"])
			if o == "si" or not d.has("chiavi"):
				tutorial(chiavi, String(d.get("tappa", "Il metallo")))
			else:
				# "Scopro da solo": l'avviso ha già detto cosa si apre; niente seconda scheda.
				for c in chiavi:
					_tutorial_visti[c] = true
		"soglia":
			_transizione(o)
		"sorgenti":
			# La prima scelta diventa l'usanza del villaggio (come gli stranieri).
			if not gia_sorgenti:
				gia_sorgenti = true
				politiche["sorgenti"] = o
			_reagisci_sorgenti(o)
		"cometa":
			cometa["scelta"] = o
			if o == "offerte":
				cibo *= 0.8
				razionamento = maxi(razionamento, 2)
				_cambia_consenso("sacerdote", 4.0)
				_scrivi("Il villaggio offre parte del raccolto e digiuna.")
			else:
				_cambia_consenso("sacerdote", -5.0)
				_scrivi("Gli anziani non danno ascolto al sacerdote.")
		"primo_cattivo":
			if o == "razionare":
				razionamento = 3
				_cambia_consenso("famiglie", -2.0)
			elif o == "caccia":
				var bosco := 0
				for dy in range(-8 * PX_CELLA, 8 * PX_CELLA + 1):
					for dx in range(-8 * PX_CELLA, 8 * PX_CELLA + 1):
						var q := centro + Vector2i(dx, dy)
						if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and bosco_presente.call(px(q)):
							bosco += 1
				var guadagno := minf(pop * 0.6, bosco / float(AREA_CELLA) * 1.2)
				cibo += guadagno
				salute -= 3.0
				_scrivi("La caccia porta %d unità di cibo." % roundi(guadagno))
		"stranieri":
			if _stranieri_prima:
				_stranieri_prima = false
				politiche["stranieri"] = "aperta" if o == "accogliere" else "chiusa"
			if o == "accogliere":
				_accogli(_gruppo_stranieri)
			else:
				_cambia_consenso("anziani", 1.0)
				_scrivi("Gli stranieri vengono mandati via.")
			_gruppo_stranieri = 0
		"pericolo":
			if _pericolo_prima:
				_pericolo_prima = false
				politiche["pericolo"] = o
			_reagisci_ai_segni()
		"affollamento":
			if o == "restare":
				raggio_extra += 1
				salute -= 3.0
				_scrivi("Le famiglie restano: l'abitato si allarga.")
			else:
				_emigra()


# ---------- un anno ----------

## Misura del costo dell'anno (01/12/2026, voce I.9 del todo): con misura_tempi acceso passo()
## somma in `tempi` i microsecondi delle sue parti più pesanti (test/misura_passo.gd).
var misura_tempi := false
var tempi := {}


func _segna_tempo(nome: String, da: int) -> void:
	tempi[nome] = int(tempi.get(nome, 0)) + Time.get_ticks_usec() - da


func passo() -> void:
	if not fondato or finito or in_attesa():
		return
	# Le fonti di cibo restano tutte accese (revisione R.2; anche nei salvataggi di prima).
	for f in FONTI:
		fonti[f] = true
	allagati = {}
	clima = 0.75 + rng.randf() * 0.4
	# Piene (decisioni di Fede del 24–25/11/2026). Le disastrose sono rare, coerenti con il sito (il
	# danno lo decide il rischio della mappa) e con le azioni (il bosco tagliato attorno al villaggio
	# le rende più probabili), e arrivano dopo un segno. Quelle di stagione portano limo.
	var disastrosa_ora := false
	if piena_tra > 0:
		piena_tra -= 1
		if piena_tra == 0:
			piena_tra = -1
			disastrosa_ora = true
			_piena(true)
	elif rng.randf() < PROB_PIENA_DISASTROSA * (1.0 + PESO_DISBOSCAMENTO_PIENE * maxf(disboscamento, 0.5 * pascolo_eccessivo)):
		piena_tra = 1 + rng.randi() % 2
		if _esposto_alle_piene():
			_scrivi("Piove da settimane sui colli: i corsi d'acqua sono torbidi e gonfi.")
	if not disastrosa_ora and rng.randf() < PROB_PIENA_STAGIONALE:
		_piena(false)
	for k in limo.keys():
		limo[k] -= 1
		if limo[k] <= 0:
			limo.erase(k)
	# Siccità: arriva sempre dopo il presagio delle sorgenti (decisione di Fede del 25/11/2026).
	if siccita > 0:
		siccita -= 1
		if siccita == 0:
			sorgenti_basse = false
			siccita_grave = false
			_scrivi("Tornano le piogge. Le sorgenti si riempiono.", "buono")
	if siccita_tra > 0:
		siccita_tra -= 1
		if siccita_tra == 0:
			_inizia_siccita()
			siccita_tra = -1
	# Presagi: al massimo uno ogni secolo circa; sono le sole scelte che fermano il gioco ogni volta.
	# A decenni più radi, con il sacerdote scontento più fitti (Fede, 26/11/2026; `ritmo_presagi`).
	var ritmo := ritmo_presagi()
	var presagio_possibile := anno - _ultimo_presagio >= int(ritmo[0]) and anno > ANNO_INIZIO + 20 \
		and siccita == 0 and siccita_tra < 0 and cometa.is_empty() and presagio_vero.is_empty()
	if presagio_possibile and rng.randf() < float(ritmo[1]):
		_ultimo_presagio = anno
		stat["presagi_totali"] += 1
		if rng.randf() >= quota_presagi_falsi():
			siccita_tra = 2 + rng.randi() % 2
			presagio_sorgenti()
		else:
			cometa = {"scelta": "", "anni": 3}
			_decidi("cometa", "Una cometa nel cielo",
				"Una cometa attraversa il cielo per molte notti. Il sacerdote annuncia una carestia e chiede offerte e digiuno.",
				[{"id": "offerte", "testo": "Offerte e digiuno", "nota": "Si sacrifica parte delle scorte e si raziona per due anni. Il sacerdote è soddisfatto."},
				 {"id": "ignorare", "testo": "Ignorare il presagio", "nota": "Il sacerdote protesta e il consenso cala, almeno per ora."}])
	elif not cometa.is_empty() and cometa["scelta"] != "":
		cometa["anni"] -= 1
		if cometa["anni"] <= 0:
			if cometa["scelta"] == "ignorare":
				_cambia_consenso("anziani", 9.0)
				stat["presagi_letti"] += 1
				_scrivi("Nessuna carestia dopo la cometa: gli anziani avevano visto giusto.", "buono")
			elif cometa["scelta"] == "offerte":
				_cambia_consenso("famiglie", -3.0)
				_scrivi("Nessuna carestia dopo la cometa: il digiuno è stato inutile.")
			cometa = {}
	# Stranieri: li attira l'abbondanza (decisione di Fede del 25/11/2026); in un villaggio prospero
	# arriva un gruppo ogni 60 anni circa.
	# Gli stranieri arrivano dalla tappa che apre la loro politica (Fede, 26/11/2026: il primo arrivo
	# era venuto prima della politica).
	if anno > ANNO_INIZIO + 10 and sbloccato("stranieri") and not in_attesa() and rng_stranieri.randf() < PROB_STRANIERI * abbondanza:
		_arrivo_stranieri()
	var _t_scorrerie := Time.get_ticks_usec() if misura_tempi else 0
	_scorrerie()
	if misura_tempi:
		_segna_tempo("scorrerie", _t_scorrerie)
	var _t_soglia := Time.get_ticks_usec() if misura_tempi else 0
	_soglia()
	if misura_tempi:
		_segna_tempo("soglia", _t_soglia)
	if anni_sapere > 0:
		anni_sapere -= 1
	braccia_ammodernamento = 0.0
	if ammodernamenti["agricolo"]:
		_ammoderna()
	var _t_dissoda_zona := Time.get_ticks_usec() if misura_tempi else 0
	_dissoda_zona()
	if misura_tempi:
		_segna_tempo("dissoda_zona", _t_dissoda_zona)
	# La Comunità fa le opere comuni prima (voce J.2): un anno di lavoro in più ogni tre.
	if cantiere_granaio > 1 and opere_rapide("comune"):
		cantiere_granaio -= 1
	if cantiere_luogo_sacro > 1 and opere_rapide("comune"):
		cantiere_luogo_sacro -= 1
	if cantiere_granaio > 0:
		cantiere_granaio -= 1
		if cantiere_granaio == 0:
			_scrivi("Il granaio è finito: le scorte si conservano meglio.", "buono")
	if cantiere_luogo_sacro > 0:
		cantiere_luogo_sacro -= 1
		if cantiere_luogo_sacro == 0:
			_scrivi("Il luogo sacro è finito: il sacerdote è soddisfatto.", "buono")
	_lavora_opere_abitato()
	_lavora_vie_bronzo()
	_lavora_capo()
	_lavora_terramare()
	_lavora_ferro()
	if cantiere_torre > 0:
		cantiere_torre -= 1
		if cantiere_torre == 0:
			_scrivi("La torre di avvistamento è finita: dall'alto si vedono i margini del contado.", "buono")
	# Raccolto: le braccia lavorano prima i campi più fertili. Famiglie contente lavorano di più
	# (decisione di Fede del 25/11/2026); un cantiere aperto toglie un po' di braccia.
	var in_cantiere := func(e: Dictionary) -> bool: return int(e["cantiere"]) > 0
	var cantieri := (1 if cantiere_granaio > 0 else 0) + (1 if cantiere_luogo_sacro > 0 else 0) + (1 if cantiere_torre > 0 else 0) + legnaie.filter(in_cantiere).size() + poste.filter(in_cantiere).size() + capanni.filter(in_cantiere).size() + officine.filter(in_cantiere).size()
	# Officina del fabbro (epoca 2): cantiere, metallo, carbone, attrezzi e armi; il recinto.
	var _t_lavora_officine := Time.get_ticks_usec() if misura_tempi else 0
	_lavora_officine()
	if misura_tempi:
		_segna_tempo("lavora_officine", _t_lavora_officine)
	var _t_lavora_recinto := Time.get_ticks_usec() if misura_tempi else 0
	_lavora_recinto()
	if misura_tempi:
		_segna_tempo("lavora_recinto", _t_lavora_recinto)
	if recinto_tracciato() and not recinto_pronto():
		cantieri += 1
	var lavoro: float = (0.9 + 0.2 * consenso["famiglie"] / 100.0) * (1.0 - 0.05 * mini(cantieri, 3))
	# Ai segni di pericolo, con la veglia ai margini, un po' di braccia lascia i campi.
	if in_allerta() and politica("pericolo") == "vegliare":
		lavoro *= 1.0 - 0.08 * efficacia_usanze()
	var braccia: float = pop * 0.55 * lavoro * (1.0 + (0.0 if fonti["caccia"] else 0.2) + (0.0 if fonti["pesca"] else 0.1))
	# La famiglia del fabbro lavora all'officina, non ai campi; chi va a far legna da sé, nemmeno.
	braccia = maxf(braccia - BRACCIA_FABBRO * 0.55 * lavoro_fabbro - fatica_legna * 0.55, 0.0)
	var lavorabili := int(braccia / 3.0 * AREA_CELLA) if fonti["agricoltura"] else 0
	# Le braccia si contano in campi a zappa: un campo con una tecnica nuova ne chiede meno
	# (BRACCIA_TECNICA); chi ammoderna non lavora i campi quell'anno.
	var lavoro_campi := maxf(float(lavorabili) - braccia_ammodernamento, 0.0)
	var _t_raccolto := Time.get_ticks_usec() if misura_tempi else 0
	var ordinati := campi.duplicate()
	# Si lavorano prima i campi che rendono di più.
	# (Il valore di ogni campo si calcola una volta sola prima di ordinare: stesso ordine di prima.)
	var valore := {}
	var fe_r := dati.fertilita
	for i in ordinati:
		valore[i] = (fe_r[i] / 255.0 * 1.2) * 1.0  # fert(i) * fattore_stanchezza(i), che vale 1
	ordinati.sort_custom(func(a: int, b: int) -> bool: return valore[a] > valore[b])
	var raccolto := 0.0
	raccolto_potenziale = 0.0
	var lavorati := {}
	var _t_aggiorna_campi_serviti := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_campi_serviti()
	if misura_tempi:
		_segna_tempo("aggiorna_campi_serviti", _t_aggiorna_campi_serviti)
	_serviti_fermi = true
	var n_lavorati := 0
	# Come _resa(i) campo per campo, con i fattori dell'anno calcolati una volta sola (01/12/2026,
	# voce I.9: stesse moltiplicazioni nello stesso ordine, stessi risultati).
	var aq_s := dati.acqua_stagionale
	var aq_a := dati.acqua
	var fam := 1.0 + 0.12 * efficacia_usanze() if politica("raccolto") == "famiglie" else 1.0
	var conc_r := 1.0 + concime
	var sapere := 1.08 if anni_sapere > 0 else 1.0
	var danno_b := 1.0 - 0.25 * selvaggina
	var gran_r := 1.0 + BONUS_GRANAIO
	for k in ordinati.size():
		var i: int = ordinati[k]
		var r := 0.0
		if not allagati.has(i):
			var fattore := 0.0
			if siccita > 0:
				fattore = (0.25 + 0.5 * (aq_a[i] / 255.0)) if siccita_grave else (0.35 + 0.6 * (aq_a[i] / 255.0))
			else:
				fattore = clima * (0.85 + 0.15 * (aq_s[i] / 255.0))
			var vie := 1.0 + (BONUS_STRADA if _campi_strada.has(i) else (BONUS_SENTIERO if _campi_serviti.has(i) else 0.0))
			var danni := danno_b if _campi_al_bosco.has(i) else 1.0
			r = RESA_CAMPO * (fe_r[i] / 255.0 * 1.2) * fattore * fam * (BONUS_LIMO if limo.has(i) else 1.0) * (conc_r if _campi_letame.has(i) else 1.0) \
				* (gran_r if _campi_granaio.has(i) else 1.0) * sapere * resa_tecnica(_tecnica_campi.get(i, 0)) * vie * danni / AREA_CELLA
		raccolto_potenziale += r
		var fatica: float = BRACCIA_TECNICA[tecnica_campo(i)]
		if lavoro_campi >= fatica:
			raccolto += r
			lavorati[i] = true
			n_lavorati += 1
			lavoro_campi -= fatica
	_serviti_fermi = false
	# Gli attrezzi del fabbro: falcetti e zappe di metallo (epoca 2).
	raccolto *= 1.0 + BONUS_CAMPI * attrezzi * fattore_attrezzi_ferro()
	if difesa_scelta == "insieme":
		raccolto *= RACCOLTO_INSIEME  # i turni di guardia (voce J.6)
	ultimo_raccolto = raccolto
	ultimi_lavorati = n_lavorati
	if misura_tempi:
		_segna_tempo("raccolto (con campi serviti)", _t_raccolto)
	var _t_pascola := Time.get_ticks_usec() if misura_tempi else 0
	_pascola(lavorati)
	if misura_tempi:
		_segna_tempo("pascola", _t_pascola)
	var piu_braccia := 1.0 if fonti["agricoltura"] else 1.5
	# Caccia, raccolta e pesca (economia mista): la selvaggina cala se si caccia troppo e ricresce
	# lentamente; boschi e acque si ricontano ogni 5 anni (tagli e campi tolgono bosco).
	if _anni_risorse <= 0:
		_conta_riquadri()
		_risorse = _risorse_dai_riquadri()
		_anni_risorse = 5
		if bosco_iniziale > 0.0:
			disboscamento = clampf(1.0 - _risorse["bosco"] / bosco_iniziale, 0.0, 1.0)
	_anni_risorse -= 1
	# Le scorte lasciate stare si riprendono; poi lavorano poste e capanni (pieni), e le famiglie
	# cacciano e pescano attorno al villaggio con ciò che resta (un terzo).
	var _t_avanza_cantieri_risorse := Time.get_ticks_usec() if misura_tempi else 0
	_avanza_cantieri_risorse()
	if misura_tempi:
		_segna_tempo("avanza_cantieri_risorse", _t_avanza_cantieri_risorse)
	_riprendi_scorte(scorta_selvaggina, RIPRESA_SELVAGGINA)
	_riprendi_scorte(scorta_pesce, RIPRESA_PESCE)
	var esito_caccia := _caccia_o_pesca(true, pop * QUOTA_CACCIA * piu_braccia if fonti["caccia"] else 0.0)
	ultima_caccia = esito_caccia[0] * (1.0 + BONUS_CACCIA_PESCA * attrezzi)
	# Animali e scorte raccolti vicino alle case: si caccia meno lontano finché dura il pericolo.
	if in_allerta() and politica("pericolo") == "raccogliere":
		ultima_caccia *= 1.0 - 0.3 * efficacia_usanze()
	offerta_caccia = esito_caccia[1]
	var esito_pesca := _caccia_o_pesca(false, pop * QUOTA_PESCA * piu_braccia if fonti["pesca"] else 0.0)
	ultima_pesca = esito_pesca[0] * (1.0 + BONUS_CACCIA_PESCA * attrezzi)
	offerta_pesca = esito_pesca[1]
	selvaggina = _selvaggina_media()
	_storia_selvaggina.append(selvaggina)
	if _storia_selvaggina.size() > 6:
		_storia_selvaggina.pop_front()
	andamento_selvaggina = selvaggina - _storia_selvaggina[0]
	# Si caccia troppo: notifica discreta quando la selvaggina scende sotto la soglia, e quando torna.
	if not _caccia_eccessiva and selvaggina < SOGLIA_SELVAGGINA:
		_caccia_eccessiva = true
		_scrivi("Si caccia troppo: nei boschi attorno al villaggio la selvaggina si fa rara.")
		_notifica("Si caccia troppo: la selvaggina cala (%d%%)." % roundi(selvaggina * 100.0), false, mondo_di_px(centro))
	elif _caccia_eccessiva and selvaggina > SOGLIA_SELVAGGINA + 0.2:
		_caccia_eccessiva = false
		_scrivi("La selvaggina torna nei boschi.", "buono")
	# Legna: la tagliano le legnaie; serve a costruire e a tenere in piedi le case (il fuoco dei
	# focolari non passa più dalla scorta: Fede, 27/11/2026 sera).
	consumo_focolari = 0.0
	consumo_legna = case.size() * COSTO_CASA / float(ANNI_VITA_CASA) + legna_da_scontare
	legna_da_scontare = 0.0
	var _t_lavora_legnaie := Time.get_ticks_usec() if misura_tempi else 0
	_lavora_legnaie()
	if misura_tempi:
		_segna_tempo("lavora_legnaie", _t_lavora_legnaie)
	legna = clampf(legna + ultima_legna - consumo_legna, 0.0, massimo_legna())
	var _t_aggiorna_traffico := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_traffico()
	if misura_tempi:
		_segna_tempo("aggiorna_traffico", _t_aggiorna_traffico)
	# Cibo. Le annate magre fanno parte del ciclo normale: si vedono solo nelle scorte, senza avvisi
	# (decisione di Fede del 25/11/2026). La carestia arriva quando le scorte finiscono.
	var consumo := pop * (0.8 if razionamento > 0 else 1.0)
	cibo += raccolto + ultima_caccia + ultima_pesca + cibo_animali - consumo
	# Scorta viva: nelle annate cattive le famiglie macellano quanto serve, fino a metà della mandria.
	ultimi_macellati = 0
	if cibo < 0.0 and capi >= 1.0:
		ultimi_macellati = mini(floori(capi * 0.5), ceili(-cibo / CIBO_PER_CAPO))
		if ultimi_macellati > 0:
			capi -= ultimi_macellati
			cibo += ultimi_macellati * CIBO_PER_CAPO
			# Una riga ogni 5 anni al massimo (ritmo meditativo, decisione di Fede del 24/11/2026).
			# A decenni al più una ogni ANNI_RIGHE_DECENNI anni (ripasso del ritmo, 27/11/2026 sera).
			if anno - _anno_macellazione >= (ANNI_RIGHE_DECENNI if decenni else 5):
				_scrivi("Annate cattive: si macellano gli animali per passare l'inverno (%d capi quest'anno)." % ultimi_macellati)
			_anno_macellazione = anno
	if razionamento > 0:
		razionamento -= 1
	var carestia := 0.0
	if cibo < 0.0:
		carestia = minf(1.0, -cibo / maxf(1.0, consumo))
		cibo = 0.0
		if carestia >= SOGLIA_CARESTIA:
			causa_fame = _causa_fame(raccolto + ultima_caccia + ultima_pesca + cibo_animali)
			# Le parole (Fede, 27/11/2026 sera: "sei molto pesante coi termini, io la chiamo flessione"):
			# fino a SOGLIA_CARESTIA_VERA è una flessione; oltre, carestia (proposta di Claude).
			# Revisione R.2 (Fede, 16/12/2026): la flessione rallenta soltanto (la crescita si ferma e
			# le case non salgono), senza togliere abitanti; la carestia vera resta, con la causa.
			anno_flessione = anno
			if carestia < SOGLIA_CARESTIA_VERA:
				stat["flessioni"] = int(stat.get("flessioni", 0)) + 1
				_cambia_consenso("anziani", -carestia * 10.0)
				_cambia_consenso("famiglie", -carestia * 8.0)
				_scrivi_raro("flessione", "Un anno di flessione: manca il %d%% del cibo, le famiglie stringono la cinghia (%s)." % [roundi(carestia * 100.0), causa_fame], 10)
			else:
				# Il granaio comune nelle mani delle comuni distribuisce: la fame fa metà del danno (J.4).
				var distribuisce := granaio_comune_pronto() and chiavi_granaio == "comuni"
				pop -= pop * carestia * (0.15 if distribuisce else 0.3)
				salute -= carestia * (12.5 if distribuisce else 25.0)
				_cambia_consenso("anziani", -carestia * 30.0)
				_cambia_consenso("famiglie", -carestia * 20.0)
				stat["carestie"] += 1
				_scrivi("Carestia: manca il %d%% del cibo necessario. Perché: %s." % [roundi(carestia * 100.0), causa_fame], "allarme")
				_notifica("Carestia: manca il %d%% del cibo (%s)." % [roundi(carestia * 100.0), causa_fame], true, mondo_di_px(centro))
		else:
			carestia = 0.0
	else:
		var tiene := 0.95 if granaio_comune_pronto() else (0.9 if granaio_pronto() else 0.7)
		ultimo_guasto = cibo * (1.0 - tiene)
		cibo *= tiene
	if carestia > 0.0:
		ultimo_guasto = 0.0
	ultimo_consumo = consumo
	# Il primo cattivo raccolto: una notifica una volta, quando la fame è davvero vicina (dal
	# 25/11/2026 non ferma più il gioco; il pannello del cibo spiega cosa fare).
	# Revisione R.2 (Fede, 16/12/2026): da tre anni si mangia più di quanto si produce e le scorte
	# coprono meno di sei mesi: un avviso con la causa e il rimedio, senza pause, una volta finché non
	# si torna in pari (prima: una sola notifica nella partita).
	var prodotto := raccolto + ultima_caccia + ultima_pesca + cibo_animali
	produzione_media += (prodotto - produzione_media) * 0.1
	if prodotto >= consumo:
		avviso_fame_dato = false
	elif anni_deficit >= 2 and mesi_di_scorta() < 6.0 and not avviso_fame_dato and anno > ANNO_INIZIO + 2 and anno - anno_avviso_fame >= ANNI_AVVISO_FAME:
		avviso_fame_dato = true
		anno_avviso_fame = anno
		gia_primo_cattivo = true
		causa_fame = _causa_fame(prodotto)
		_scrivi("Da tre anni si mangia più di quanto si produce (%s): le scorte bastano per %.0f mesi." % [causa_fame, mesi_di_scorta()])
		_notifica("Le scorte calano: %s. %s" % [causa_fame, _rimedio_fame(causa_fame)], false, mondo_di_px(centro))
	# Salute: acqua, paludi, affollamento, fame, focolari senza legna.
	var dm := _d_palude[px(centro)]
	var obiettivo := 72.0 + 15.0 * acqua_qualsiasi(px(centro)) - (25.0 if dm <= 3.0 else (10.0 if dm <= 6.0 else 0.0)) \
		- affollamento * 25.0 - (5.0 if razionamento > 0 else 0.0) - (8.0 if cibo < pop * 0.1 else 0.0) \
		- 6.0 * clampf(float(case_dentro()) / 80.0, 0.0, 1.0) * (1.0 - 0.5 * copertura_pozzi()) - malus_strati()  # le case fitte dentro il recinto (epoca 2), meno con i pozzi
	salute += (clampf(obiettivo, 5.0, 95.0) - salute) * 0.15
	# Febbri (decisione di Fede del 25/11/2026): estati di febbri vicino alle paludi e nelle case affollate.
	# In una città sana una febbre è solo una flessione; si scrive in cronaca solo se è grave.
	if rng.randf() < (0.05 if dm <= 3.0 else (0.025 if dm <= 6.0 else 0.0)) + affollamento * 0.05:
		var danno := 1.0 + 11.0 * (1.0 - salute / 100.0)
		salute -= danno
		stat["febbri"] += 1
		if danno >= 8.0:
			_scrivi("Un'estate di febbri: molti si ammalano.")
	salute = clampf(salute, 0.0, 100.0)
	# Popolazione: le nascite seguono l'abbondanza (decisione di Fede del 25/11/2026).
	var _t_aggiorna_abbondanza := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_abbondanza()
	if misura_tempi:
		_segna_tempo("aggiorna_abbondanza", _t_aggiorna_abbondanza)
	abbondanza_lenta += (abbondanza - abbondanza_lenta) / ANNI_NASCITE
	anni_deficit = anni_deficit + 1 if raccolto + ultima_caccia + ultima_pesca + cibo_animali < consumo else 0
	var _t_aggiorna_freni_crescita := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_freni_crescita()
	if misura_tempi:
		_segna_tempo("aggiorna_freni_crescita", _t_aggiorna_freni_crescita)
	if carestia == 0.0:
		var spinta := (abbondanza_lenta - SOGLIA_CRESCITA) / (1.0 - SOGLIA_CRESCITA)
		# Le famiglie nuove (un campo e un tetto) frenano solo la crescita, non il calo.
		if spinta > 0.0:
			spinta *= minf(freno_terra, freno_tetto)
		pop *= 1.0 + CRESCITA_MASSIMA * spinta
	if salute < 35.0:
		pop *= 0.98
	var _t_aggiorna_consenso := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_consenso()
	if misura_tempi:
		_segna_tempo("aggiorna_consenso", _t_aggiorna_consenso)
	# Famiglie molto scontente: qualcuna se ne va da sola, poche alla volta.
	if consenso["famiglie"] < 30.0 and pop > 20.0 and rng.randf() < 0.1:
		pop -= ABITANTI_PER_CASA
		_scrivi("Una famiglia comune, scontenta, lascia l'abitato." if famiglie_divise else "Una famiglia scontenta lascia il villaggio.")
	# Il contado cresce con gli abitanti: lo si annuncia ogni 100 m.
	var passo_contado := floorf(raggio_contado() / 100.0) * 100.0
	if passo_contado > _contado_annunciato and passo_contado > CONTADO_MIN:
		_scrivi("Il villaggio cresce: ora si coltiva fino a %d m dal centro." % roundi(passo_contado), "buono")
	_contado_annunciato = maxf(_contado_annunciato, passo_contado)
	_deriva_governo()
	var _t_aggiorna_tappa := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_tappa()
	if misura_tempi:
		_segna_tempo("aggiorna_tappa", _t_aggiorna_tappa)
	memoria = maxf(0.0, memoria - 1.5)
	for l in macerie.keys():
		macerie[l] -= 1
		if macerie[l] <= 0:
			macerie.erase(l)
	var _t_disponi_case := Time.get_ticks_usec() if misura_tempi else 0
	disponi_case(true)
	if misura_tempi:
		_segna_tempo("disponi_case", _t_disponi_case)
	var _t_aggiorna_prestigio := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_prestigio()
	_aggiorna_livelli_case()
	if misura_tempi:
		_segna_tempo("aggiorna_prestigio", _t_aggiorna_prestigio)
	# Villaggio affollato (dal 25/11/2026 una politica, non una pausa): quando mancano case per più
	# di un sesto delle famiglie, ogni dieci anni l'abitato si allarga oppure qualcuno emigra.
	if sbloccato("affollati") and affollamento > 0.15 and (anno - ANNO_INIZIO) % 10 == 0:
		if politica("affollati") == "allargare":
			if raggio_extra < 4 and legna >= COSTO_CASA:
				raggio_extra += 1
				_scrivi("Le case si stringono: l'abitato si allarga verso i campi.")
		else:
			var via := roundi(pop * affollamento * 0.8)
			if via >= 3:
				pop -= via
				_scrivi("%d persone partono in cerca di terra: al villaggio non c'è posto per tutti." % via)
	if legittimita <= 5.0:
		anni_legittimita_bassa += 1
	else:
		anni_legittimita_bassa = 0
	if anni_legittimita_bassa >= 4:
		pop *= 0.6
		for g in consenso:
			consenso[g] = 35.0
		legittimita = 35.0
		anni_legittimita_bassa = 0
		_scrivi("Il villaggio si divide: molte famiglie se ne vanno.", "allarme")
	if pop < 6.0:
		_abbandona()
	for k in ["pop", "cibo", "salute", "legittimita", "abbondanza", "legna", "capi"]:
		if not storia.has(k):
			storia[k] = []
		var arr: Array = storia[k]
		arr.append(get(k))
		if arr.size() > 200:
			arr.pop_front()
	for g in storia_consenso:
		var arr_g: Array = storia_consenso[g]
		arr_g.append(consenso[g])
		if arr_g.size() > 30:
			arr_g.pop_front()
	anno += 1
	var _t_aggiorna_decenni := Time.get_ticks_usec() if misura_tempi else 0
	_aggiorna_decenni()
	if misura_tempi:
		_segna_tempo("aggiorna_decenni", _t_aggiorna_decenni)
	if epoca == 1 and anno >= ANNO_FINE and not finito:
		_fine()
	_prova_soglia2()


## I due freni della crescita (30/11/2026): la terra che ha ancora cibo da dare e le case.
func _aggiorna_freni_crescita() -> void:
	if campi.is_empty() and zona.is_empty():
		# Prima dei campi (villaggio appena fondato o senza agricoltura): niente freno della terra.
		capacita_terra = 0.0
		freno_terra = 1.0
	else:
		if zona.is_empty() or not fonti["agricoltura"]:
			# Senza zona agricola (o con l'agricoltura spenta) _dissoda_zona non conta i campi.
			_zona_libera = 0
			_attesa_campi = 0.0
			if fonti["agricoltura"]:
				_aggiorna_campi_serviti()
				_serviti_fermi = true
				for i in campi:
					_attesa_campi += _resa_attesa(i)
				_serviti_fermi = false
		var media := _attesa_campi / float(campi.size()) if not campi.is_empty() else RESA_CAMPO * 0.6 / AREA_CELLA
		if _attesa_campi > 0.0 and raccolto_potenziale > 0.0:
			var vero := raccolto_potenziale * (1.0 + BONUS_CAMPI * attrezzi) / _attesa_campi
			rapporto_resa += (clampf(vero, 0.3, 3.0) - rapporto_resa) / ANNI_RAPPORTO_RESA
		capacita_terra = (_attesa_campi + _zona_libera * media) * rapporto_resa + ultima_caccia + ultima_pesca + cibo_animali
		var riserva := RISERVA_TERRA if granaio_pronto() else RISERVA_TERRA_SENZA_GRANAIO
		freno_terra = clampf((capacita_terra / maxf(pop, 1.0) - 1.0 - riserva) / MARGINE_TERRA, 0.0, 1.0)
	freno_tetto = clampf(1.0 - affollamento / SENZA_CASA_FERMO, 0.0, 1.0)


## Abbondanza (decisione di Fede del 25/11/2026): cibo che avanza (scorte in mesi), salute, spazio.
func _aggiorna_abbondanza() -> void:
	var mesi := cibo / maxf(pop, 1.0) * 12.0
	parti_abbondanza = {"cibo": clampf(mesi / MESI_PIENI, 0.0, 1.0), "salute": salute / 100.0, "spazio": 1.0 - affollamento}
	abbondanza = 0.0
	for k in PESI_ABBONDANZA:
		abbondanza += PESI_ABBONDANZA[k] * parti_abbondanza[k]


## Quanta legna si può tenere da parte (le cataste marciscono): due anni di consumo più il legname per
## costruire (26/11/2026 sera: prima la catasta era enorme e le legnaie tagliavano per riempirla).
## Ogni legnaia finita accatasta MAGAZZINO_LEGNAIA in più (Fede, 27/11/2026: la legnaia serve il
## taglio e l'accumulo).
const MAGAZZINO_LEGNAIA := 150.0
## La catasta (27/11/2026 sera): il legname da tenere da parte, due case, e quanto accatasta ogni
## legnaia finita; quando è piena i boscaioli si fermano.
func massimo_legna() -> float:
	var pronte := 0
	for l in legnaie:
		if int(l["cantiere"]) <= 0:
			pronte += 1
	return RISERVA_LEGNAME + 2.0 * COSTO_CASA + maxf(consumo_legna, 0.0) + MAGAZZINO_LEGNAIA * pronte


## Mesi di cibo in scorta.
func fattore_stanchezza(_i: int) -> float:
	return 1.0


## Campi stanchi: sempre zero dal 28/11/2026 (stanchezza tolta).
func campi_stanchi() -> int:
	return 0


func mesi_di_scorta() -> float:
	return cibo / maxf(pop, 1.0) * 12.0


func _cambia_consenso(gruppo: String, d: float) -> void:
	bonus[gruppo] += d


## Gli anziani scontenti fanno rispettare meno le usanze: sotto 40 le politiche valgono meno, fino
## a metà (decisione di Fede del 25/11/2026).
func efficacia_usanze() -> float:
	return 1.0 if consenso["anziani"] >= 40.0 else 0.5 + 0.5 * consenso["anziani"] / 40.0


## Consenso per gruppo e indicatore unico (media pesata; il sacerdote conta dal luogo sacro).
func _aggiorna_consenso() -> void:
	var comune := politica("raccolto") == "comune"
	var obiettivi := {
		"anziani": 55.0 + (10.0 if cibo > pop * 0.5 else -6.0) + (8.0 if comune else -4.0),
		"famiglie": 52.0 + (8.0 if affollamento < 0.15 else -8.0) + (-2.0 if comune else 8.0 * efficacia_usanze()) + (6.0 if abbondanza > 0.75 else 0.0),
		"sacerdote": obiettivo_sacerdote(),
	}
	if famiglie_divise:
		obiettivi["anziani"] = obiettivo_eminenti()
		obiettivi["famiglie"] = obiettivo_comuni()
	for g in consenso:
		consenso[g] = clampf(consenso[g] + (clampf(obiettivi[g], 0.0, 100.0) - consenso[g]) * 0.1 + bonus[g] * 0.4, 0.0, 100.0)
		bonus[g] *= 0.6
		if absf(bonus[g]) < 0.2:
			bonus[g] = 0.0
	var pesi := pesi_consenso()
	legittimita = 0.0
	for g in pesi:
		legittimita += pesi[g] * consenso[g]
	_aggiorna_identita()


## Quanto conta ogni gruppo con il governo di oggi (nel villaggio: gli anziani; il sacerdote dal
## luogo sacro).
func pesi_consenso() -> Dictionary:
	var pesi := {"anziani": 0.4, "famiglie": 0.4, "sacerdote": 0.2} if sacerdote_attivo else {"anziani": 0.5, "famiglie": 0.5, "sacerdote": 0.0}
	if famiglie_divise and not case.is_empty():
		# Epoca 2: il consenso è la media degli umori delle case, con le eminenti che pesano di più
		# (Fede, 27/11/2026). Gli scarti delle case si bilanciano dentro il gruppo, quindi la media
		# pesata delle case è la media pesata dei due gruppi.
		var e := float(mini(eminenti.size(), case.size()))
		var k: float = PESO_EMINENTI.get(primo_governo, 3.0)
		var resto := 1.0 - float(pesi["sacerdote"])
		pesi["anziani"] = resto * k * e / (k * e + float(case.size()) - e)
		pesi["famiglie"] = resto - float(pesi["anziani"])
	return pesi


## Cosa vogliono le famiglie eminenti (epoca 2, proposta di Claude approvata da Fede il 27/11/2026):
## prestigio, difesa e scambi; il raccolto alle famiglie, le armi del fabbro, il recinto, l'apertura.
func obiettivo_eminenti() -> float:
	var alle_famiglie := politica("raccolto") == "famiglie"
	return 52.0 + (8.0 if alle_famiglie else -6.0) + (4.0 if cibo > pop * 0.5 else -6.0) \
		+ 8.0 * armi + (4.0 if recinto_pronto() else 0.0) + 6.0 * clampf(identita["apertura"], -1.0, 1.0) \
		+ (3.0 if santuario_pronto() else 0.0) + (_umore_chiavi("eminenti") if granaio_comune_pronto() else 0.0) + (4.0 if scambio_pronto() else 0.0) \
		+ (4.0 if capo_al_comando() else 0.0) + minf(2.0 * tumuli.size(), 6.0) + (3.0 if recinto_bestiame_pronto() else 0.0) + (3.0 if lotto_casa_del_capo().x > -99999 else 0.0)


## Cosa vogliono le famiglie comuni: terra, cibo e protezione; il raccolto in comune con il granaio,
## case per tutti, gli attrezzi del fabbro, il recinto che le protegge.
func obiettivo_comuni() -> float:
	var comune := politica("raccolto") == "comune"
	return 50.0 + (8.0 if affollamento < 0.15 else -8.0) + (8.0 if comune else -4.0) \
		+ (4.0 if comune and granaio_pronto() else 0.0) + (6.0 if abbondanza > 0.75 else 0.0) \
		+ 6.0 * attrezzi + (4.0 if recinto_pronto() else 0.0) + umore_comuni_governo() + (UMORE_CASALE_IN_ATTESA if casale_in_attesa >= 0 else 0.0) \
		+ (_umore_chiavi("comuni") if granaio_comune_pronto() else 0.0) + (-2.0 if capo_al_comando() else (2.0 if difesa_scelta == "insieme" else 0.0))


## Chi tiene le chiavi del granaio comune è contento (+4), l'altro gruppo un po' meno (−3).
func _umore_chiavi(gruppo: String) -> float:
	return 4.0 if chiavi_granaio == gruppo else -3.0


## Gli assi dell'identità seguono piano le politiche (non toccano nessuna regola del villaggio).
func _aggiorna_identita() -> void:
	var comune := politica("raccolto") == "comune"
	var apertura: float = {"aperta": 0.6, "caso": 0.1, "chiusa": -0.6}.get(politica("stranieri"), 0.0)
	identita_verso = {
		"terra": clampf((-0.5 if comune else 0.5) + 0.5 * indice_disuguaglianza(), -1.0, 1.0),
		"apertura": clampf(apertura + clampf(stranieri_accolti / 200.0, 0.0, 0.3), -1.0, 1.0),
		"decide": clampf((0.3 if comune else -0.1) - 0.8 * indice_disuguaglianza() + (0.0 if not granaio_comune_pronto() else (0.2 if chiavi_granaio == "comuni" else -0.3)) - (0.0 if not capo_al_comando() else (0.4 if anni_di_comando() >= ANNI_CAPO_POCHI else 0.1)), -1.0, 1.0),
		"governo": clampf((0.3 if comune else -0.3) + (0.2 if granaio_pronto() else 0.0), -1.0, 1.0),
	}
	for k in identita:
		identita[k] = clampf(identita[k] + (float(identita_verso[k]) - identita[k]) * PLASTICITA_IDENTITA, -1.0, 1.0)


## Tensione tra i gruppi (0–1): quanto sono lontani tra loro i gruppi che contano e quanto è basso
## il consenso. Nel villaggio si legge soltanto; nelle epoche dopo prepara le crisi.
func tensione() -> float:
	var pesi := pesi_consenso()
	var lo := 100.0
	var hi := 0.0
	for g in pesi:
		if pesi[g] > 0.0:
			lo = minf(lo, consenso[g])
			hi = maxf(hi, consenso[g])
	return clampf(0.5 * (hi - lo) / 50.0 + 0.5 * maxf(0.0, 55.0 - legittimita) / 40.0, 0.0, 1.0)


## Come è cambiato il consenso di un gruppo negli ultimi dieci anni.
func andamento_consenso(gruppo: String) -> float:
	var s: Array = storia_consenso[gruppo]
	if s.size() < 2:
		return 0.0
	return float(consenso[gruppo]) - float(s[maxi(0, s.size() - 10)])


## Ci sono campi o case dove una piena può arrivare (per dare il segno solo se serve).
func _esposto_alle_piene() -> bool:
	for i in campi:
		if piena(i) > 0.25:
			return true
	for c in case:
		var w := centro_lotto(c)
		if piena(px(px_da_mondo(w.x, w.y))) > 0.25:
			return true
	return false


func _resa(i: int) -> float:
	if allagati.has(i):
		return 0.0
	var fattore := 0.0
	if siccita > 0:
		fattore = (0.25 + 0.5 * acqua_affidabile(i)) if siccita_grave else (0.35 + 0.6 * acqua_affidabile(i))
	else:
		fattore = clima * (0.85 + 0.15 * acqua_qualsiasi(i))
	_aggiorna_campi_serviti()
	# Sentiero: si va e si torna più in fretta. Bosco: la selvaggina rovina i campi al suo margine
	# (meno, se la caccia la tiene bassa).
	var vie := 1.0 + (BONUS_STRADA if _campi_strada.has(i) else (BONUS_SENTIERO if _campi_serviti.has(i) else 0.0))
	var danni := 1.0 - 0.25 * selvaggina if _campi_al_bosco.has(i) else 1.0
	var famiglie := 1.0 + 0.12 * efficacia_usanze() if politica("raccolto") == "famiglie" else 1.0
	return RESA_CAMPO * fert(i) * fattore * famiglie * (BONUS_LIMO if limo.has(i) else 1.0) * fattore_letame(i) * fattore_granaio(i) \
		* (1.08 if anni_sapere > 0 else 1.0) * resa_tecnica(tecnica_campo(i)) * vie * danni / AREA_CELLA


## Piene (decisione di Fede del 24/11/2026). Di stagione (disastrosa = false): frequenti, arrivano
## solo dove il rischio di piena è alto e tolgono il raccolto dei campi più bassi, senza toccare
## le case. Disastrose: rare, l'acqua arriva ovunque con la probabilità del rischio della mappa e
## travolge anche le case. Nessuna delle due ferma il gioco; una piena che non tocca il villaggio
## (campi, case, granaio) non si nota nemmeno nella cronaca.
func _piena(disastrosa: bool) -> void:
	var case_perse := 0
	var campi_persi := 0
	var colpiti := {}
	var vicino := Rect2i(centro - Vector2i(40, 40), Vector2i(81, 81))
	for y in range(maxi(vicino.position.y, 0), mini(vicino.end.y, n)):
		for x in range(maxi(vicino.position.x, 0), mini(vicino.end.x, n)):
			var i := y * n + x
			if not edificabile(i) or piena(i) <= 0.0:
				continue
			var prob := piena(i) if disastrosa else clampf((piena(i) - 0.55) / 0.45, 0.0, 1.0) * 0.6
			if rng.randf() < prob:
				colpiti[i] = true
	if disastrosa:
		var rimaste: Array[Vector2i] = []
		for c in case:
			var p := centro_lotto(c)
			if colpiti.has(px(px_da_mondo(p.x, p.y))):
				case_perse += 1
			else:
				rimaste.append(c)
		case = rimaste
		case_in_piedi -= case_perse
	var dove := Vector2.ZERO
	for f in campi:
		if colpiti.has(f):
			campi_persi += 1
			allagati[f] = true
			dove += mondo_di_px(px_di(f))
	# Per la grafica: l'acqua che sale (VistaVillaggio._anima_piena). Le piene di stagione sono la
	# normalità del fiume (Fede, 27/11/2026 sera: "anche le piene vanno gestite"): si vedono solo
	# quando allagano dei campi, e salgono poco.
	if disastrosa and not colpiti.is_empty() or campi_persi > 0:
		ultima_piena = {"anno": anno, "disastrosa": disastrosa}
	var granaio_colpito := disastrosa and granaio.x >= 0 and colpiti.has(px(px_da_mondo(granaio.x, granaio.y)))
	if granaio_colpito:
		cibo *= 0.6
	if case_perse == 0 and campi_persi == 0 and not granaio_colpito:
		return
	dove = dove / campi_persi if campi_persi > 0 else mondo_di_px(centro)
	pop -= minf(pop, case_perse * 2.5)
	if not disastrosa:
		# Il limo rende più fertili i campi allagati (decisione di Fede del 25/11/2026). Niente
		# notifica: i campi allagati si vedono sulla mappa; la cronaca la ricorda solo se è grande.
		for f in allagati:
			limo[f] = ANNI_LIMO
			stanchezza.erase(f)
		if campi_persi >= maxi(3, int(campi.size() * 0.1)):
			_scrivi("Piena di stagione: %d campi allagati. Il raccolto è perso, ma il limo li renderà più fertili." % campi_persi)
		return
	memoria = 100.0
	stat["piene"] += 1
	for f in allagati:
		limo[f] = ANNI_LIMO
		stanchezza.erase(f)
	# La prima piena grande si spiega in cronaca (dal 25/11/2026 fermano il gioco solo le scelte).
	if not gia_piena_disastrosa:
		gia_piena_disastrosa = true
		_scrivi("Le piene grandi sono rare, ma arrivano dove la mappa del rischio di piena è rossa, e più spesso se si taglia il bosco attorno al villaggio. Le famiglie ricostruiranno lontano dall'acqua finché il ricordo resta vivo.")
	if case_perse > 0:
		_case_piena_da_fare = case_perse
		_anno_piena = anno
		_cambia_consenso("famiglie", -minf(8.0, case_perse))
		_scrivi("Il fiume esce dal letto: %d case distrutte, %d campi allagati. Il ricordo del pericolo torna vivo." % [case_perse, campi_persi], "allarme")
	else:
		_scrivi("Il fiume esce dal letto: %d campi allagati, raccolto perso. Il limo li renderà più fertili." % campi_persi)


## Il presagio delle sorgenti (vero): la prima volta, o con l'usanza "caso per caso", ferma il gioco
## con la scelta; altrimenti decide l'usanza, con una notifica grigia (ritmo meditativo).
func presagio_sorgenti() -> void:
	sorgenti_basse = true
	presagio_vero = {"scelta": ""}
	var usanza := politica("sorgenti")
	if gia_sorgenti and usanza in ["razionare", "ignorare"]:
		_reagisci_sorgenti(usanza)
		_notifica("Le sorgenti calano: secondo l'usanza %s." % ("si raziona il cibo" if usanza == "razionare" else "non ci si dà peso"), false, mondo_di_px(centro))
		return
	_decidi("sorgenti", "Le sorgenti calano", _testo_sorgenti() + ("" if gia_sorgenti else "\nLa scelta di oggi diventa l'usanza del villaggio: potrai cambiarla dalle politiche."),
		[{"id": "razionare", "testo": "Razionare e accumulare", "nota": "Per tre anni si mangia meno: salute e consenso calano un poco."},
		 {"id": "ignorare", "testo": "Ignorare", "nota": "Nessun costo oggi."}])


## Cosa si fa al presagio delle sorgenti (scelta nella pausa o usanza del villaggio).
func _reagisci_sorgenti(o: String) -> void:
	presagio_vero["scelta"] = o
	if o == "razionare":
		razionamento = 3
		_cambia_consenso("famiglie", -3.0)
		_cambia_consenso("sacerdote", 3.0)
		_scrivi("Gli anziani ordinano di razionare il cibo.")
	else:
		_scrivi("Il villaggio non dà peso alle sorgenti basse.")


func _inizia_siccita() -> void:
	siccita = 1 + rng.randi() % 2
	siccita_grave = false
	sorgenti_basse = true
	stat["siccita"] += 1
	if not presagio_vero.is_empty():
		if presagio_vero["scelta"] != "razionare":
			# Presagio ignorato: la siccità dura di più e morde di più (carestie B).
			siccita = 2 + rng.randi() % 2
			siccita_grave = true
		if presagio_vero["scelta"] == "razionare":
			_cambia_consenso("anziani", 6.0)
			stat["presagi_letti"] += 1
			_scrivi("Arriva la siccità: le scorte accumulate ascoltando il presagio aiutano il villaggio.", "buono")
		else:
			_cambia_consenso("anziani", -8.0)
			_scrivi("Arriva la siccità annunciata dalle sorgenti: gli anziani non l'hanno ascoltata e perdono credito.")
		presagio_vero = {}
	_scrivi("Siccità per %s: rendono solo i campi vicini al fiume e alle sorgenti." % ("un anno" if siccita == 1 else "%d anni" % siccita))


## Abitato spontaneo (decisione di Fede): le case nascono da sole vicino al centro, all'acqua e
## lontano dal pericolo di piena finché la memoria del rischio è viva; il giocatore orienta la
## crescita con campi, sentieri e granaio.
## Con `paga` le case nuove costano legna (decisione di Fede del 25/11/2026: le case spontanee
## crescono solo se c'è legna); senza, si ridispongono gratis (fondazione, case spostate).
## Dalla tappa "Territorio" il nucleo tiene fino a NUCLEO_MASSIMO abitanti e le famiglie in più
## vanno nei casali del contado (decisione di Fede del 25/11/2026).
func disponi_case(paga := false) -> void:
	if not fondato:
		return
	# Case tolte da altre parti (piene, demolizioni, sentieri): via anche dai casali.
	var presenti := {}
	for c in case:
		presenti[c] = true
	for l in case_casale.keys():
		if not presenti.has(l):
			case_casale.erase(l)
	var servono_n := ceili(abitanti_nucleo() / ABITANTI_PER_CASA)
	var servono_c := ceili(abitanti_casali() / ABITANTI_PER_CASA)
	# Case gratis (28/11/2026): fuori dal passo annuale si rimettono solo le case spostate da un
	# edificio, un sentiero o una demolizione, non quelle bruciate o mai costruite (prima una
	# scorreria senza legna rimetteva in piedi decine di case).
	if case_in_piedi < 0:
		case_in_piedi = case.size()
	_case_gratis = 0 if paga else maxi(0, case_in_piedi - case.size())
	# Troppe case: si tolgono prima quelle dei casali, poi quelle del nucleo (le più recenti). Una
	# casa vuota resta in piedi qualche anno (28/11/2026): si tolgono solo oltre un margine, così
	# un anno con qualche abitante in meno non butta giù case che senza legna non si rifanno.
	# Le case dei casali entrati nell'abitato (voce J.3) restano vuote, macerie nel contado, quando
	# le zone hanno aperto i posti per le loro famiglie.
	for l in case_casale.keys():
		var kc := int(case_casale[l])
		if casali_entrati.has(kc) and posti_zona >= float(casali_entrati[kc]) - 1.0:
			case.erase(l)
			case_casale.erase(l)
			macerie[l] = ANNI_MACERIE
	var nel_casale := case.filter(func(c: Vector2i) -> bool: return case_casale.has(c))
	while nel_casale.size() > servono_c + _margine_case(servono_c):
		var via: Vector2i = nel_casale.pop_back()
		case.erase(via)
		case_casale.erase(via)
	var nel_nucleo := case.filter(func(c: Vector2i) -> bool: return not case_casale.has(c))
	while nel_nucleo.size() > servono_n + _margine_case(servono_n):
		var via: Vector2i = nel_nucleo.pop_back()
		case.erase(via)
	var _t_nucleo := Time.get_ticks_usec() if misura_tempi else 0
	_disponi_nucleo(servono_n, nel_nucleo.size(), paga)
	if misura_tempi:
		_segna_tempo("case: nucleo", _t_nucleo)
	var _t_casali := Time.get_ticks_usec() if misura_tempi else 0
	_disponi_casali(servono_c, paga)
	if misura_tempi:
		_segna_tempo("case: casali", _t_casali)
	_case_gratis = 0
	case_in_piedi = case.size()
	var servono := servono_n + servono_c
	affollamento = clampf(float(servono - case.size()) / servono, 0.0, 1.0) if servono > 0 else 0.0


## Case in piedi dopo l'ultima sistemazione (-1: non ancora contate) e case da rimettere gratis.
var case_in_piedi := -1
var _case_gratis := 0


## Case vuote tollerate prima di toglierne: una ogni dieci, almeno una.
static func _margine_case(servono: int) -> int:
	return maxi(1, ceili(servono * 0.1))


## Una casa nuova: pagando costa legna; fuori dal passo annuale conta tra quelle da rimettere.
func _puo_costruire_casa(paga: bool) -> bool:
	return legna >= COSTO_CASA if paga else _case_gratis > 0


func _paga_casa(paga: bool) -> void:
	if paga:
		legna -= COSTO_CASA
	else:
		_case_gratis -= 1


## Abitanti del nucleo e dei casali.
func abitanti_nucleo() -> float:
	return minf(pop, NUCLEO_MASSIMO + posti_zona) if sbloccato("casali") else pop


func abitanti_casali() -> float:
	return pop - abitanti_nucleo()


func case_nel_nucleo() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in case:
		if not case_casale.has(c):
			out.append(c)
	return out


func _disponi_nucleo(servono: int, ci_sono: int, paga: bool) -> void:
	var lc := lotto_da_mondo(mondo_di_px(centro).x, mondo_di_px(centro).y)
	var r := 3 + ceili(1.4 * sqrt(servono)) + raggio_extra * 3
	var paura := memoria / 100.0
	var occupati := {}
	for c in case:
		occupati[c] = true
	# Epoca 2: prima la zona dell'abitato (dentro il recinto, poi fuori); il resto cresce da solo,
	# come borgo spontaneo (decisioni di Fede del 26–27/11/2026).
	if epoca >= 2:
		var _t_zone := Time.get_ticks_usec() if misura_tempi else 0
		ci_sono = _disponi_nelle_zone(servono, ci_sono, occupati, paga)
		if misura_tempi:
			_segna_tempo("case: zone", _t_zone)
		if ci_sono >= servono:
			return
	# Niente da posare: si esce prima di cercare i posti (03/12/2026, stessi risultati).
	if ci_sono >= servono or not _puo_costruire_casa(paga):
		return
	var granaio_l := lotto_da_mondo(granaio.x, granaio.y) if granaio.x >= 0 else Vector2i(-99999, -99999)
	var sacro_l := lotto_da_mondo(luogo_sacro.x, luogo_sacro.y) if luogo_sacro.x >= 0 else Vector2i(-99999, -99999)
	# Candidati: i lotti attorno al centro e, dalle strade, i lotti lungo le strade (il borgo
	# lungo la via: chi abita sulla strada è vicino a tutto anche se è lontano dal focolare).
	var candidati: Array[Vector2i] = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			candidati.append(lc + Vector2i(dx, dy))
	var lungo_strada := {}
	for ip in pixel_strada:
		var wp := mondo_di_px(px_di(ip))
		if wp.distance_to(mondo_di_px(centro)) > STRADA_ATTRAE_CASE:
			continue
		var lp := lotto_da_mondo(wp.x, wp.y)
		for oy in range(-2, 3):
			for ox in range(-2, 3):
				var lq := lp + Vector2i(ox, oy)
				if not lungo_strada.has(lq):
					lungo_strada[lq] = true
					if cheb(lq, lc) > r:
						candidati.append(lq)
	# Più veloce (03/12/2026, città grandi; stessi risultati): le prove che non cambiano mentre si
	# posano le case (posto, terreno, distanze, punteggio di base) si fanno una volta sola; a ogni
	# casa si guardano solo i vicini già occupati e i campi, scorrendo i candidati dal punteggio di
	# base più alto e fermandosi quando nessuno può più superare il migliore trovato.
	var sui_campi := raggio_extra > 0 and politica("affollati") == "allargare"
	var stretti := memoria_scorrerie > 50.0
	var buoni: Array = []   # [punteggio di base, indice fra i candidati, lotto, pixel]
	for k in candidati.size():
		var l: Vector2i = candidati[k]
		var dx := l.x - lc.x
		var dy := l.y - lc.y
		if l == lc or cheb(l, granaio_l) <= 1 or cheb(l, sacro_l) <= 1 or macerie.has(l) or _vicino_a_legnaia(l) or (recinto_tracciato() and distanza_recinto(centro_lotto(l)) < 12.0):
			continue
		var w := centro_lotto(l)
		var p := px_da_mondo(w.x, w.y)
		if w.x < 0 or w.y < 0 or w.x > dati.lato_metri() or w.y > dati.lato_metri():
			continue
		var i := px(p)
		# Con la politica "Allargare l'abitato", quando l'abitato si è già allargato (raggio_extra),
		# le case possono prendere i campi attorno, come dice la politica ("l'abitato cresce verso
		# i campi"; corretto il 27/11/2026 sera: prima i campi bloccavano sempre le case).
		if not edificabile(i) or sentieri.has(i):
			continue
		var d := Vector2(dx, dy).length() * LOTTO / 40.0
		# Lungo la strada la distanza pesa meno: si cammina in fretta.
		if lungo_strada.has(l):
			d = minf(d, 2.0 + d * 0.25)
		var caso := float((l.x * 73856093 ^ l.y * 19349663) & 0xffff) / 65536.0
		var sc := -d * (1.2 + 1.5 * memoria_scorrerie / 100.0) - piena(i) * paura * 8.0 + acqua_qualsiasi(i) - (1.0 if dati.tipo[i] == MappaDati.GESSI else 0.0) + caso * 0.25
		# Il luogo sacro attira le case (decisione di Fede del 24/11/2026: il germe della piazza).
		if luogo_sacro.x >= 0:
			sc += 2.5 * clampf(1.0 - w.distance_to(luogo_sacro) / 400.0, 0.0, 1.0)
		buoni.append([sc, k, l, i])
	buoni.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var tentativi := 0
	while ci_sono < servono and tentativi < 200 and _puo_costruire_casa(paga):
		tentativi += 1
		var migliore := Vector2i(-1, -1)
		var punteggio := -1e9
		var indice := 1 << 30
		for b in buoni:
			if float(b[0]) < punteggio:
				break
			var l: Vector2i = b[2]
			var i: int = b[3]
			var sul_campo := campi.has(i)
			if sul_campo and not sui_campi:
				continue
			# Le case lasciano un lotto libero attorno; dopo una scorreria (memoria della paura) si
			# stringono e basta un lotto libero di lato: in diagonale possono toccarsi.
			var vicina := false
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if stretti and ox != 0 and oy != 0:
						continue
					if occupati.has(l + Vector2i(ox, oy)):
						vicina = true
			if vicina:
				continue
			# Prima la terra libera, poi i campi.
			var sc: float = float(b[0]) - (1.5 if sul_campo else 0.0)
			if sc > punteggio or (sc == punteggio and int(b[1]) < indice):
				punteggio = sc
				indice = int(b[1])
				migliore = l
		if migliore.x == -1 and migliore.y == -1:
			break
		var wm := centro_lotto(migliore)
		var im := px(px_da_mondo(wm.x, wm.y))
		if campi.has(im):
			campi.erase(im)
		case.append(migliore)
		_segna_casa(migliore)
		occupati[migliore] = true
		ci_sono += 1
		_paga_casa(paga)


## Memoria della scheda della famiglia: quando nasce una casa e se è di chi è arrivato da fuori.
func _segna_casa(l: Vector2i) -> void:
	nascita_case[l] = anno
	prestigio_case.erase(l)
	eminenti.erase(l)
	if _case_stranieri_da_fare > 0 and anno - _anno_stranieri <= 10:
		case_straniere[l] = _anno_stranieri
		_case_stranieri_da_fare -= 1
	else:
		case_straniere.erase(l)
	if _case_piena_da_fare > 0 and anno - _anno_piena <= 10:
		case_dopo_piena[l] = _anno_piena
		_case_piena_da_fare -= 1
	else:
		case_dopo_piena.erase(l)


## Prestigio delle famiglie (nascosto, per l'epoca 2): ogni anno un po' di più a chi abita vicino al
## focolare e al luogo sacro; con il raccolto alle famiglie anche gli animali, che vanno di più a chi
## ha già più prestigio. Conta solo dall'epoca 2 (Fede, 01/12/2026): nel villaggio ogni casa resta a
## zero, così i fondatori non arrivano all'evento soglia con millenni di prestigio accumulato e la
## divisione in eminenti e comuni nasce da come si gioca l'abitato.
func _aggiorna_prestigio() -> void:
	if epoca < 2:
		var zero := {}
		for l in case:
			zero[l] = 0.0
		prestigio_case = zero
		_aggiorna_eminenti()
		return
	var c := mondo_di_px(centro)
	var sacro := luogo_sacro_pronto()
	var alle_famiglie := politica("raccolto") == "famiglie" and capi >= 1.0
	# La famiglia del fabbro: la casa più vicina all'officina al lavoro (il metallo arricchisce).
	var fabbro := Vector2i(-9999, -9999)
	if lavoro_fabbro > 0.0 and not officine.is_empty():
		var w: Vector2 = officine[0]["punto"]
		var meglio := INF
		for l in case:
			var dl := centro_lotto(l).distance_to(w)
			if dl < meglio:
				meglio = dl
				fabbro = l
	var massimo := 0.0
	for l in case:
		massimo = maxf(massimo, float(prestigio_case.get(l, 0.0)))
	var nuovo := {}
	for l in case:
		var w := centro_lotto(l)
		var p := float(prestigio_case.get(l, 0.0))
		var d := clampf(1.0 - w.distance_to(c) / 250.0, 0.0, 1.0)
		# Il livello della casa (revisione R.1): chi abita meglio conta di più.
		d += 0.25 * (livello_casa(l) - 1)
		if sacro:
			d += 0.8 * clampf(1.0 - w.distance_to(luogo_sacro) / 150.0, 0.0, 1.0)
		if alle_famiglie:
			d += 0.5 * (p / massimo if massimo > 0.0 else 0.5)
		if l == fabbro:
			d += 1.5 * lavoro_fabbro
		# Una casa dentro il recinto vale di più.
		if recinto_pronto() and dentro_recinto(w):
			d += 0.5
		# Con la Casa dominante il prestigio va a chi ne ha già (voce J.2).
		if primo_governo == "Casa dominante" and eminenti.has(l):
			d *= PRESTIGIO_CASA_DOMINANTE
		nuovo[l] = p + 0.02 * d
	prestigio_case = nuovo
	_aggiorna_eminenti()


## Le case in ordine di prestigio, dalla più alta.
func _case_per_prestigio() -> Array:
	var ordine: Array = case.duplicate()
	ordine.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(prestigio_case.get(a, 0.0)) > float(prestigio_case.get(b, 0.0)))
	return ordine


## Quante case possono essere eminenti (una su sei).
func tetto_eminenti() -> int:
	return maxi(1, floori(case.size() * QUOTA_EMINENTI))


## Famiglie eminenti e comuni (epoca 2, Fede 27/11/2026): la quota di prestigio del sesto più alto;
## sopra la soglia la divisione si apre (una volta sola, con il tutorial) e poi, finché il prestigio
## resta concentrato, una famiglia nuova sale fra le eminenti ogni ANNI_NUOVA_EMINENTE anni, fino al
## tetto. Chi perde la casa perde il rango.
func _aggiorna_eminenti() -> void:
	for l in eminenti.keys():
		if not prestigio_case.has(l):
			eminenti.erase(l)
	if epoca < 2 or case.size() < CASE_DIVISIONE:
		quota_prestigio = 0.0
		return
	var ordine := _case_per_prestigio()
	var totale := 0.0
	for l in ordine:
		totale += float(prestigio_case.get(l, 0.0))
	var alte := 0.0
	var n := maxi(1, ceili(ordine.size() * QUOTA_EMINENTI))
	for k in n:
		alte += float(prestigio_case.get(ordine[k], 0.0))
	quota_prestigio = alte / totale if totale > 0.0 else 0.0
	if not famiglie_divise:
		if quota_prestigio < SOGLIA_DIVISIONE or float(prestigio_case.get(ordine[0], 0.0)) < PRESTIGIO_DIVISIONE:
			return
		# Solo le case che hanno tutto possono diventare eminenti (revisione R.1: livello 4).
		var adatte: Array = ordine.filter(func(x: Vector2i) -> bool: return livello_possibile(x) >= 4)
		if adatte.is_empty():
			return
		famiglie_divise = true
		anno_divisione = anno
		_anno_eminente = anno
		# Alla divisione salgono subito le prime: metà del tetto, almeno due.
		var prime := mini(adatte.size(), mini(tetto_eminenti(), maxi(2, tetto_eminenti() / 2)))
		for k in prime:
			eminenti[adatte[k]] = anno
		_scrivi("Alcune famiglie si sono alzate sopra le altre: %d case eminenti, che guardano al prestigio; le altre sono comuni, e chiedono terra e cibo." % prime, "buono")
		tutorial(["eminenti"], "Famiglie eminenti e comuni")
		return
	if eminenti.size() >= tetto_eminenti() or quota_prestigio < SOGLIA_DIVISIONE or anno - _anno_eminente < ANNI_NUOVA_EMINENTE:
		return
	for l in ordine:
		if not eminenti.has(l) and livello_possibile(l) >= 4:
			eminenti[l] = anno
			_anno_eminente = anno
			_scrivi_raro("eminente", "Una famiglia sale fra le eminenti: ora sono %d." % eminenti.size(), 50)
			break


## È eminente la famiglia di questa casa?
func eminente(l: Vector2i) -> bool:
	return eminenti.has(l)


## Disuguaglianza da leggere (0–1): nel villaggio la mandria delle famiglie; dall'epoca 2 anche il
## prestigio concentrato nelle case più alte (0 se è diviso alla pari, 1 se lo tiene tutto il sesto
## più alto).
func indice_disuguaglianza() -> float:
	if epoca < 2:
		return disuguaglianza
	return maxf(disuguaglianza, clampf((quota_prestigio - QUOTA_EMINENTI) / (1.0 - QUOTA_EMINENTI), 0.0, 1.0))


## Umore di ogni famiglia: il consenso delle famiglie più uno scarto dalla sua situazione; gli
## scarti si bilanciano, così la media resta il consenso del gruppo. lotto -> [umore 0–100, motivi].
func umore_famiglie() -> Dictionary:
	var c := mondo_di_px(centro)
	var sacro := luogo_sacro_pronto()
	var scarti := {}
	for l in case:
		var w := centro_lotto(l)
		var i := px(px_da_mondo(w.x, w.y))
		var s := 0.0
		var motivi: Array[String] = []
		if case_dopo_piena.has(l) and anno - int(case_dopo_piena[l]) < 20:
			s -= 12.0 * (1.0 - (anno - int(case_dopo_piena[l])) / 20.0)
			motivi.append("pesa: ha perso la casa nella piena del " + anno_testo(int(case_dopo_piena[l])))
		if piena(i) > 0.5:
			s -= 8.0
			motivi.append("pesa: la casa è dove arrivano le piene")
		if case_razziate.has(l) and anno - int(case_razziate[l]) < ANNI_MEMORIA_RAZZIA:
			s -= 10.0 * (1.0 - (anno - int(case_razziate[l])) / float(ANNI_MEMORIA_RAZZIA))
			motivi.append("pesa: la scorreria del " + anno_testo(int(case_razziate[l])))
		if case_casale.has(l):
			var sentiero := false
			var p := px_da_mondo(w.x, w.y)
			for q in sentieri:
				if Vector2(px_di(q) - p).length() <= 3.0:
					sentiero = true
					break
			if not sentiero:
				s -= 5.0
				motivi.append("pesa: nessun sentiero verso il paese")
			elif _vicino_a_strada(w, 120.0):
				s += 3.0
				motivi.append("aiuta: una strada verso il paese")
		if w.distance_to(c) < 80.0:
			s += 3.0
			motivi.append("aiuta: vive vicino al focolare")
		if sacro and w.distance_to(luogo_sacro) < 120.0:
			s += 3.0
			motivi.append("aiuta: il luogo sacro è vicino")
		# Il livello della casa (revisione R.1).
		var lv := livello_casa(l)
		if lv >= 3:
			s += 2.0 * (lv - 2)
			motivi.append("aiuta: abita in una casa %s" % nome_livello_casa(l))
		elif _anni_verso.get(l, 0) < 0:
			s -= 3.0
			motivi.append("pesa: la casa va in rovina")
		# Epoca 2: le eminenti vogliono la casa dentro il recinto (prestigio), le comuni ci stanno più
		# sicure (Fede, 27/11/2026).
		if famiglie_divise and recinto_pronto():
			var dentro := dentro_recinto(w)
			if eminenti.has(l):
				s += 4.0 if dentro else -6.0
				motivi.append("aiuta: la casa è dentro il recinto" if dentro else "pesa: la casa è fuori dal recinto")
			elif dentro:
				s += 3.0
				motivi.append("aiuta: dentro il recinto è al sicuro")
		scarti[l] = [s, motivi]
	# Gli scarti si bilanciano dentro il gruppo: la media di ogni gruppo resta il suo consenso.
	var somme := {true: 0.0, false: 0.0}
	var quante := {true: 0, false: 0}
	for l in scarti:
		var g := famiglie_divise and eminenti.has(l)
		somme[g] += float(scarti[l][0])
		quante[g] += 1
	var out := {}
	for l in scarti:
		var g := famiglie_divise and eminenti.has(l)
		var base := float(consenso["anziani"] if g else consenso["famiglie"])
		var media := float(somme[g]) / maxf(1.0, float(quante[g]))
		out[l] = [clampf(base + float(scarti[l][0]) - media, 0.0, 100.0), scarti[l][1]]
	return out


## Lotti dove le case non nascono: attorno agli edifici di due lotti per due (legnaie, granaio,
## officina) e ai cortili di capanni e poste.
func _vicino_a_legnaia(l: Vector2i) -> bool:
	for g in legnaie + officine:
		if _lotto_presso_legnaia(g["punto"], l):
			return true
	for e in [granaio, luogo_sacro, torre]:
		if e.x >= 0 and _lotto_presso_legnaia(e, l):
			return true
	for g in poste + capanni:
		var p := centro_cortile(g)
		if cheb(lotto_da_mondo(p.x, p.y), l) <= 1:
			return true
	return false


## Casali: le famiglie in più si stabiliscono nel contado, vicino ai campi, lontano dal pericolo
## di piena finché il ricordo è vivo, in gruppi di 2–4 case distanti tra loro.
func _disponi_casali(servono: int, paga: bool) -> void:
	var ci_sono := case_casale.size()
	var occupati := {}
	for c in case:
		occupati[c] = true
	var tentativi := 0
	while ci_sono < servono and tentativi < 60 and _puo_costruire_casa(paga):
		tentativi += 1
		# Un casale con posto, altrimenti uno nuovo.
		var k := -1
		var conta := {}
		for l in case_casale:
			conta[case_casale[l]] = int(conta.get(case_casale[l], 0)) + 1
		for j in casali.size():
			if not casali_entrati.has(j) and int(conta.get(j, 0)) < CASE_PER_CASALE:
				k = j
				break
		if k < 0:
			var _t_sito := Time.get_ticks_usec() if misura_tempi else 0
			var nuovo := _sito_casale(occupati)
			if misura_tempi:
				_segna_tempo("case: sito casale", _t_sito)
			if nuovo.x == -99999:
				break
			casali.append(nuovo)
			k = casali.size() - 1
		var _t_lotto := Time.get_ticks_usec() if misura_tempi else 0
		var lotto := _lotto_nel_casale(casali[k], occupati)
		if misura_tempi:
			_segna_tempo("case: lotto casale", _t_lotto)
		if lotto.x == -99999:
			# Il casale è chiuso (niente terra libera attorno): si segna come pieno.
			for t in CASE_PER_CASALE:
				case_casale[Vector2i(-100000 - k * 10 - t, 0)] = k
			continue
		case.append(lotto)
		_segna_casa(lotto)
		case_casale[lotto] = k
		occupati[lotto] = true
		ci_sono += 1
		_paga_casa(paga)
	# Le chiavi fittizie dei casali pieni non contano come case.
	for l in case_casale.keys():
		if l.x <= -100000:
			case_casale.erase(l)


## Il posto per un casale nuovo. Dal 16/12/2026 (Fede: "procedi" sulla correzione dei casali
## fantasma) si sceglie il posto migliore dove entra davvero una casa (la stessa prova di
## _lotto_nel_casale): prima nasceva a volte un casale dove nessuna casa poteva stare, e restava
## nell'elenco vuoto, contato nel pannello Popolazione e preso di mira dalle scorrerie.
func _sito_casale(occupati: Dictionary = {}) -> Vector2i:
	var c := mondo_di_px(centro)
	var migliore := Vector2i(-99999, 0)
	var punteggio := -1e9
	var posti: Array = []   # [punteggio, ordine, lotto]
	var paura := memoria / 100.0
	var passo := 2
	var r := ceili(CASALE_DISTANZA_MAX / dati.metri_per_px)
	var coltivati := {}
	for i in campi:
		coltivati[i] = true
	# I centri dei casali una volta sola (03/12/2026, città grandi: stesso risultato).
	var centri_casali: Array[Vector2] = []
	for cs in casali:
		centri_casali.append(centro_lotto(cs))
	for dy in range(-r, r + 1, passo):
		for dx in range(-r, r + 1, passo):
			var q := centro + Vector2i(dx, dy)
			if q.x < 1 or q.y < 1 or q.x >= n - 1 or q.y >= n - 1:
				continue
			var w := mondo_di_px(q)
			var d := w.distance_to(c)
			if d < CASALE_DISTANZA_MIN or d > CASALE_DISTANZA_MAX:
				continue
			var i := px(q)
			if not edificabile(i) or coltivati.has(i) or sentieri.has(i):
				continue
			var lontano := true
			for sc_w in centri_casali:
				if sc_w.distance_to(w) < CASALE_SPAZIO:
					lontano = false
					break
			if not lontano:
				continue
			var vicini := 0
			for oy in range(-3, 4):
				for ox in range(-3, 4):
					var v := q + Vector2i(ox, oy)
					if v.x >= 0 and v.y >= 0 and v.x < n and v.y < n and coltivati.has(px(v)):
						vicini += 1
			# Dopo una scorreria i casali nuovi nascono più vicini al villaggio (memoria della paura).
			var sc := vicini * 0.2 - piena(i) * (0.5 + paura) * 8.0 + acqua_qualsiasi(i) - d / 1000.0 * (1.0 + 3.0 * memoria_scorrerie / 100.0)
			# Niente casali in mezzo al bosco (30/11/2026, Fede: "nascono case in mezzo ai boschi";
			# dopo le piene la paura dell'acqua li spingeva nel bosco): nel bosco solo se non c'è
			# altro posto.
			if bosco_in_piedi(i):
				sc -= BOSCO_CASALE
			posti.append([sc, posti.size(), lotto_da_mondo(w.x, w.y)])
	posti.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for p in posti:
		if _lotto_nel_casale(p[2], occupati).x != -99999:
			return p[2]
	return migliore


func _lotto_nel_casale(centro_casale: Vector2i, occupati: Dictionary) -> Vector2i:
	# Prima i lotti fuori dal bosco; nel bosco solo se il casale non ha altro posto (30/11/2026).
	var l := _lotto_nel_casale_dove(centro_casale, occupati, false)
	return l if l.x > -99999 else _lotto_nel_casale_dove(centro_casale, occupati, true)


func _lotto_nel_casale_dove(centro_casale: Vector2i, occupati: Dictionary, anche_bosco: bool) -> Vector2i:
	for raggio in [0, 2, 3]:
		for dy in range(-raggio, raggio + 1):
			for dx in range(-raggio, raggio + 1):
				var l := centro_casale + Vector2i(dx, dy)
				if occupati.has(l):
					continue
				# Le case lasciano un lotto libero attorno; dopo una scorreria (memoria della paura) si
				# stringono e basta un lotto libero di lato: in diagonale possono toccarsi.
				var stretti := memoria_scorrerie > 50.0
				var vicina := false
				for oy in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						if stretti and ox != 0 and oy != 0:
							continue
						if occupati.has(l + Vector2i(ox, oy)):
							vicina = true
				if vicina:
					continue
				var w := centro_lotto(l)
				var i := px(px_da_mondo(w.x, w.y))
				if edificabile(i) and not campi.has(i) and not sentieri.has(i) and (anche_bosco or not bosco_in_piedi(i)):
					return l
	return Vector2i(-99999, 0)


## Emigrazione (decisione di Fede: al posto del villaggio figlio): un terzo delle famiglie parte.
func _emigra() -> void:
	pop *= 0.67
	stat["emigrazioni"] = stat.get("emigrazioni", 0) + 1
	_scrivi("Un terzo delle famiglie emigra in cerca di terra altrove.")
	disponi_case()


func _abbandona() -> void:
	stat["abbandoni"] += 1
	rovine.append(mondo_di_px(centro))
	for c in case:
		rovine.append(centro_lotto(c))
	_scrivi("Il villaggio è abbandonato. Le rovine restano nel terreno.", "allarme")
	fondato = false
	centro = Vector2i(-1, -1)
	case = []
	casali = []
	case_casale = {}
	casali_entrati = {}
	posti_attratti = 0.0
	casale_in_attesa = -1
	nascita_case = {}
	case_straniere = {}
	prestigio_case = {}
	famiglie_divise = false
	anno_divisione = 0
	eminenti = {}
	quota_prestigio = 0.0
	_anno_eminente = 0
	case_dopo_piena = {}
	legnaie = []
	poste = []
	capanni = []
	luogo_sacro = Vector2(-1, -1)
	cantiere_luogo_sacro = 0
	bosco_sacro = {}
	_azzera_scorrerie()
	campi = []
	_tecnica_campi = {}
	zona = {}
	sentieri = []
	tratti_sentiero = []
	traffico = {}
	strade = {}
	anni_battuto = {}
	pixel_strada = {}
	granaio = Vector2(-1, -1)
	pop = 0.0
	cibo = 0.0
	raggio_extra = 0
	_decidi("abbandono", "Il villaggio è abbandonato",
		"Le ultime famiglie se ne vanno. Le case crollano e diventano uno strato nel terreno: un giorno qualcuno ci scaverà sopra.\nPuoi fondare di nuovo, qui o altrove sulla mappa.", [{"id": "ok", "testo": "Scegli un nuovo sito", "nota": ""}])


func _fine() -> void:
	finito = true
	var testo := "Il villaggio conta %d abitanti%s.\nFlessioni: %d · Carestie: %d · Piene: %d · Siccità: %d\nPresagi letti correttamente: %d su %d · Fondazioni: %d%s\nLa domanda del prototipo: la scelta del sito ha pesato? Prova un'altra partita da un sito diverso e confronta." % [
		roundi(pop), (" (emigrazioni: %d)" % stat["emigrazioni"]) if stat.get("emigrazioni", 0) > 0 else "",
		stat.get("flessioni", 0), stat["carestie"], stat["piene"], stat["siccita"], stat["presagi_letti"], stat["presagi_totali"], stat["fondazioni"],
		(" (abbandoni: %d)" % stat["abbandoni"]) if stat["abbandoni"] > 0 else ""]
	_decidi("fine", "%s: la fine dei tempi del villaggio" % anno_testo(anno), testo, [{"id": "ok", "testo": "Resta a guardare la mappa", "nota": ""}])


# ---------- passo elastico ed evento soglia 1 (todo voce 6, 26/11/2026) ----------

## Quanti anni fa un passo della partita: uno nei primi secoli, dieci dopo (ANNI_DECENNIO).
## Un anno per passo sempre (28/11/2026, Fede: "terrei la velocità più bassa, come nella prima
## fase"): dopo le prime tappe il tempo non passa più a decenni. Il segno `decenni` resta per il
## ritmo degli avvisi e dei presagi, più radi nella seconda parte della partita.
func anni_per_passo() -> int:
	return 1


func _aggiorna_decenni() -> void:
	if decenni or not fondato or anno < ANNO_DECENNI:
		return
	if tappa < tappa_di("casali") and anno < ANNO_DECENNI_COMUNQUE:
		return
	decenni = true
	_scrivi("Il villaggio ha messo radici: le generazioni passano, e conta ciò che resta.", "buono")
	tutorial(["decenni"], "Il villaggio ha messo radici")


## La terra coltivabile del contado al raggio massimo (pixel), ricalcolata se il centro cambia.
func terra_contado() -> int:
	if _firma_terra_contado == px(centro):
		return _terra_contado
	_firma_terra_contado = px(centro)
	_terra_contado = 0
	var r := ceili(CONTADO_MAX / dati.metri_per_px)
	var c := mondo_di_px(centro)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := centro + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
				continue
			if mondo_di_px(q).distance_to(c) <= CONTADO_MAX and edificabile(px(q)):
				_terra_contado += 1
	return _terra_contado


## Il territorio è pieno: contado al raggio massimo e quasi tutta la sua terra in campi o pascolo,
## oppure un villaggio grande.
func territorio_pieno() -> bool:
	if pop >= ABITANTI_TERRITORIO_PIENO:
		return true
	if raggio_contado() < CONTADO_MAX:
		return false
	return campi.size() + pascolo.size() >= QUOTA_TERRITORIO_PIENO * maxi(terra_contado(), 1)


## Quanto manca all'evento soglia, per lo specchietto (vuoto se non è ancora tempo di parlarne).
func attesa_soglia() -> String:
	if soglia_scelta != "" or anno < ANNO_PRESAGI_SOGLIA:
		return ""
	if anno < ANNO_SOGLIA:
		return "le voci del metallo arrivano dalla valle"
	return "il villaggio è pronto" if territorio_pieno() else "serve un territorio pieno"


func _soglia() -> void:
	if not fondato or soglia_scelta != "" or finito:
		return
	if anno >= ANNO_PRESAGI_SOGLIA and presagi_soglia < PRESAGI_SOGLIA.size() and anno >= _prossimo_presagio_soglia:
		var testo: String = PRESAGI_SOGLIA[presagi_soglia]
		presagi_soglia += 1
		_prossimo_presagio_soglia = anno + rng_soglia.randi_range(60, 140)
		_scrivi(testo)
		_notifica(testo, false, mondo_di_px(centro))
	if in_attesa() or anno < ANNO_SOGLIA:
		return
	if not (anno >= ANNO_SOGLIA_COMUNQUE or (territorio_pieno() and presagi_soglia >= 2)):
		return
	soglia_scelta = "attesa"
	_decidi("soglia", "Il metallo e lo scambio",
		"Lungo la valle passano mercanti con oggetti di rame, e i villaggi che commerciano crescono e si armano. Il villaggio ha riempito la sua terra: deve scegliere se aprirsi alle vie di passaggio o restare com'è sempre stato. La scelta resterà nella città che verrà.",
		[{"id": "aprirsi", "testo": "Aprirsi alle vie di passaggio", "nota": "Arrivano il metallo, la ricchezza e gente nuova; ma anche più razzie, più malattie, e più potere a chi commercia."},
		 {"id": "isolarsi", "testo": "Restare isolati", "nota": "Più sicuro, con le usanze di sempre; ma senza metallo il villaggio resterà indietro."}])


## Il primo governo con un nome (era-origini.md § 5), dalla tabella delle condizioni: raccolto in
## comune, poca disuguaglianza e anziani contenti danno la Comunità; raccolto alle famiglie e
## disuguaglianza alta (mandrie delle famiglie) la Casa dominante; il resto, alcune famiglie più forti,
## il Consiglio dei clan. Il raccolto si legge dall'asse "terra" dell'identità (lento: conta come si è
## vissuto, non l'ultima scelta); la disuguaglianza viene dagli animali delle famiglie (una mandria
## di 300 capi la porta a 1). Soglie rifatte il 27/11/2026 (Fede: "ok da fare"; prima la Casa
## dominante usciva con ogni raccolto alle famiglie e il Consiglio dei clan mai). Numeri: proposta di
## Claude, tarati sulle partite lunghe (a fine partita la disuguaglianza sta fra 0 e 0,2).
const SOGLIA_TERRA_COMUNE := 0.0
const SOGLIA_TERRA_FAMIGLIE := 0.25
const DISUGUAGLIANZA_COMUNITA := 0.3
const DISUGUAGLIANZA_CASA := 0.12  # mandrie delle famiglie di una quarantina di capi
const ANZIANI_COMUNITA := 45.0

## Il governo conta (voce J.2, decisione di Fede del 01/12/2026: "resto perfetto"; numeri di Claude).
## Ogni forma fa bene qualcosa e costa qualcos'altro:
## - Comunità: le opere comuni (recinto, granaio, luogo sacro) vanno avanti un anno in più ogni tre;
##   le comuni sono più contente; la difesa è più debole (le armi del fabbro rendono l'80%).
## - Consiglio dei clan: cambiare una politica costa meno (60%) quando le eminenti sono contente;
##   le alleanze fra le famiglie faranno entrare prima i casali (voce J.3).
## - Casa dominante: l'officina si fa prima e il metallo arriva un quinto in più; le comuni sono più
##   scontente e il prestigio delle eminenti cresce una volta e mezza.
## Il governo cambia da solo (deriva): ogni ANNI_CONTROLLO_GOVERNO anni si guarda verso quale forma
## spingono le politiche (`governo_da_identita`); se la spinta dura ANNI_CAMBIO_GOVERNO anni, il
## governo cambia, con cronaca e notifica, senza fermare il gioco.
const UMORE_COMUNITA := 4.0
const UMORE_CASA_DOMINANTE := -5.0
const ARMI_COMUNITA := 0.8
const COSTO_POLITICHE_CLAN := 0.6
const METALLO_CASA_DOMINANTE := 1.2
const PRESTIGIO_CASA_DOMINANTE := 1.5
const ANNI_CONTROLLO_GOVERNO := 50
const ANNI_CAMBIO_GOVERNO := 100
var governo_verso := ""  # la forma verso cui si scivola ("" se nessuna)
var anni_spinta_governo := 0
var cambi_governo := 0


## L'umore delle comuni secondo il governo.
func umore_comuni_governo() -> float:
	match primo_governo:
		"Comunità":
			return UMORE_COMUNITA
		"Casa dominante":
			return UMORE_CASA_DOMINANTE
	return 0.0


## Quanto rendono le armi del fabbro con il governo di oggi.
func fattore_armi_governo() -> float:
	return ARMI_COMUNITA if primo_governo == "Comunità" else 1.0


## Le opere vanno avanti di un anno in più ogni tre: "comune" con la Comunità, "capi" con la Casa
## dominante.
func opere_rapide(chi: String) -> bool:
	if epoca < 2 or (anno - ANNO_INIZIO) % 3 != 0:
		return false
	return primo_governo == ("Comunità" if chi == "comune" else "Casa dominante")


## La deriva del governo (voce J.2): verso quale forma spingono le politiche, e se dura un secolo il
## governo cambia.
func _deriva_governo() -> void:
	if epoca < 2 or primo_governo == "" or (anno - ANNO_INIZIO) % ANNI_CONTROLLO_GOVERNO != 0:
		return
	var verso := governo_da_identita()
	if verso == primo_governo:
		governo_verso = ""
		anni_spinta_governo = 0
		return
	if verso != governo_verso:
		governo_verso = verso
		anni_spinta_governo = 0
		return
	anni_spinta_governo += ANNI_CONTROLLO_GOVERNO
	if anni_spinta_governo < ANNI_CAMBIO_GOVERNO:
		return
	var prima := primo_governo
	primo_governo = verso
	governo_verso = ""
	anni_spinta_governo = 0
	cambi_governo += 1
	_scrivi("Il governo cambia: da %s a %s. %s" % [prima.to_lower(), primo_governo.to_lower(), DESCRIZIONE_GOVERNI[primo_governo]], "buono")
	_notifica("Il governo cambia: ora %s." % primo_governo.to_lower(), false, mondo_di_px(centro))


## Fra quanti anni cambia il governo, se la spinta continua (-1 se non si sta scivolando).
func anni_al_cambio_governo() -> int:
	if governo_verso == "":
		return -1
	return maxi(0, ANNI_CAMBIO_GOVERNO - anni_spinta_governo)


func governo_da_identita() -> String:
	var terra := float(identita["terra"])
	if terra < SOGLIA_TERRA_COMUNE and disuguaglianza < DISUGUAGLIANZA_COMUNITA and consenso["anziani"] >= ANZIANI_COMUNITA:
		return "Comunità"
	if terra > SOGLIA_TERRA_FAMIGLIE and disuguaglianza >= DISUGUAGLIANZA_CASA:
		return "Casa dominante"
	return "Consiglio dei clan"


const DESCRIZIONE_GOVERNI := {
	"Comunità": "Le famiglie riunite decidono insieme: lavori comuni rapidi e consenso largo, ma scelte lente e poca difesa.",
	"Consiglio dei clan": "I capi dei clan decidono insieme: alleanze fra le famiglie e regole che cambiano senza strappi, ma i clan si contendono il potere.",
	"Casa dominante": "Un clan sta sopra gli altri: prestigio, scambi e opere in fretta, ma i comuni sono scontenti.",
}


## Dopo la scelta dell'evento soglia: l'identità prende il segno della scelta, nasce il primo governo,
## arriva l'aratro, e il prototipo finisce con il riepilogo del villaggio (l'epoca 2 è sulla carta).
func _transizione(o: String) -> void:
	soglia_scelta = o
	identita["apertura"] = clampf(float(identita["apertura"]) + (0.5 if o == "aprirsi" else -0.5), -1.0, 1.0)
	primo_governo = governo_da_identita()
	tecnica_corrente = maxi(tecnica_corrente, 1)
	_scrivi("Il villaggio sceglie di %s. Nasce il primo governo: %s." % ["aprirsi alle vie di passaggio" if o == "aprirsi" else "restare isolato", primo_governo.to_lower()], "buono")
	_scrivi("Arriva l'aratro: i campi nuovi rendono di più, e quelli vecchi si possono rifare (Ammodernamento).")
	_scrivi("Con l'aratro migliorano anche le altre fatiche: asce più dure e carri portano un quarto di legna in più dalle legnaie, bestie più robuste un quarto di cibo in più dagli animali.")
	# Comincia l'epoca 2 (Fede, 27/11/2026: il primo edificio che si sblocca è il fabbro). Il gioco
	# continua, a decenni, fino a quando la città si darà le leggi.
	epoca = 2
	anno_epoca2 = anno
	var anni := anno - ANNO_INIZIO
	var chi := consenso.keys().filter(func(g: String) -> bool: return g != "sacerdote" or sacerdote_attivo)
	chi.sort_custom(func(a: String, b: String) -> bool: return consenso[a] > consenso[b])
	var testo := "%d anni dalla fondazione. Il villaggio conta %d abitanti in %d case, %d nei casali; %d ettari di campi, %d strade.\nFlessioni: %d · Carestie: %d · Piene grandi: %d · Scorrerie: %d · Abbandoni: %d\nConta di più: %s.\n\nIl primo governo: %s. %s\n%s\n\nArriva l'aratro, e con il metallo il fabbro. Comincia l'epoca dell'abitato." % [
		anni, roundi(pop), case.size(), case_casale.size(), roundi(campi.size() * 0.16), strade.size(),
		stat.get("flessioni", 0), stat["carestie"], stat["piene"], stat["scorrerie"], stat["abbandoni"], ", ".join(chi.map(func(g: String) -> String: return {"anziani": "gli anziani", "famiglie": "le famiglie", "sacerdote": "il sacerdote"}[g])),
		primo_governo, DESCRIZIONE_GOVERNI[primo_governo],
		"La città nascerà aperta alle vie del commercio." if o == "aprirsi" else "La città nascerà chiusa e agricola, fedele alle usanze."]
	_decidi("epoca", "%s: il metallo e lo scambio" % anno_testo(anno), testo, [{"id": "ok", "testo": "Comincia l'epoca dell'abitato", "nota": ""}])
	_scrivi("Comincia l'epoca dell'abitato. Il metallo arriva %s: si può costruire l'officina del fabbro." % ("con i mercanti delle vie" if o == "aprirsi" else "poco, dai mercanti di passaggio"), "buono")
	# Al cambio d'epoca si chiede di nuovo se seguire il tutorial (30/11/2026, Fede).
	_decidi("nuove_tecnologie", "Hai accesso a nuove tecnologie!", "Con il metallo arrivano il fabbro, l'abitato, la risemina dei boschi e le strade tracciate. Vuoi seguire il tutorial?", [{"id": "si", "testo": "Sì, guidami", "nota": ""}, {"id": "no", "testo": "No, scopro da solo", "nota": ""}])


## Fine del prototipo nell'epoca 2: dell'abitato si gioca per ora solo il fabbro.
## Il riepilogo dell'epoca e la fine del prototipo (voce J.10): cosa la città porta nell'Antichità.
func _fine_epoca2() -> void:
	finito = true
	var righe: Array[String] = []
	righe.append("%d abitanti in %d case. Governa: %s; la cittadinanza va %s." % [roundi(pop), case.size(), (governo_citta if governo_citta != "" else "nessuna legge ancora").to_lower(), {"tutti": "a tutti i capifamiglia", "antichi": "alle famiglie di antica residenza", "grandi": "alle grandi famiglie"}.get(cittadinanza, "a chi la terrà")])
	var tappe_viste: Array[String] = []
	for k in mini(tappa_epoca2 + 1, TAPPE_EPOCA2.size()):
		tappe_viste.append(String(TAPPE_EPOCA2[k]["nome"]))
	righe.append("Le tappe vissute: %s." % ", ".join(tappe_viste))
	var porta: Array[String] = []
	if not strade.is_empty():
		porta.append("le strade battute, che diventeranno gli assi della città")
	if recinto_pronto():
		porta.append("il recinto, futura linea delle mura")
	if santuario_pronto():
		porta.append("il santuario sul luogo sacro, dove sorgerà il tempio")
	elif luogo_sacro_pronto():
		porta.append("il luogo sacro, dove sorgerà il tempio")
	if not tumuli.is_empty():
		porta.append("%d tumuli lungo le vie" % tumuli.size())
	if strati_abitato > 0:
		porta.append("%d strati sotto le case (%.1f m)" % [strati_abitato, strati_abitato * ALTEZZA_STRATO])
	if not porta.is_empty():
		righe.append("Nell'Antichità la città porta: %s." % ", ".join(porta))
	righe.append("Scorrerie dell'epoca: %d · Case bruciate: %d · Abitati vicini accolti: %d · Casali entrati: %d" % [stat["scorrerie"], stat["case_bruciate"], unioni, casali_entrati.size()])
	righe.append("\nL'Antichità è ancora sulla carta: il prototipo finisce qui.")
	_decidi("fine", "%s: la città si dà le leggi" % anno_testo(anno), "\n".join(righe), [{"id": "ok", "testo": "Resta a guardare la mappa", "nota": ""}])


# ---------- cause, per i pannelli di focus (decisione di Fede del 25/11/2026) ----------

## Le 2–4 cause che oggi spingono un indicatore, scritte in chiaro per il giocatore.
func cause_di(nome: String) -> Array[String]:
	var out: Array[String] = []
	if not fondato:
		return out
	var cibo_anno := ultimo_raccolto + ultima_caccia + ultima_pesca + cibo_animali + cibo_animali
	match nome:
		"Abbondanza", "Popolazione":
			if not casali.is_empty():
				out.append("%d abitanti nel villaggio e %d nei %d casali del contado: il villaggio tiene fino a %d abitanti, le famiglie in più vanno a vivere vicino ai loro campi%s." % [roundi(abitanti_nucleo()), roundi(abitanti_casali()), casali_vivi().size(), roundi(NUCLEO_MASSIMO + posti_zona), " (la zona dell'abitato apre altri posti)" if posti_zona > 0.0 else ""])
			if abbondanza >= SOGLIA_CRESCITA + 0.02:
				out.append("La popolazione cresce: c'è cibo da parte, salute e spazio.")
			elif abbondanza <= SOGLIA_CRESCITA - 0.02:
				out.append("La popolazione cala piano: l'abbondanza è sotto %d." % roundi(SOGLIA_CRESCITA * 100.0))
			else:
				out.append("La popolazione è ferma: il villaggio ha quasi raggiunto ciò che la terra può dare.")
			if anni_deficit >= 3 and abbondanza_lenta > abbondanza:
				out.append("Siete più di quanti la terra possa sfamare: le nascite vengono dagli anni buoni, ma da %d anni il cibo non basta. Servono più campi, o meno bocche." % anni_deficit)
			if parti_abbondanza["cibo"] < 0.4:
				out.append("Le scorte bastano per %.0f mesi: servono più campi, o più caccia e pesca." % mesi_di_scorta())
			if zona_piena:
				out.append("La zona agricola è piena: le famiglie non trovano altra terra da dissodare.")
			if not granaio_pronto() and sbloccato("granaio"):
				out.append("Senza granaio un quarto delle scorte si guasta ogni anno.")
			if affollamento > 0.05:
				out.append("Mancano case per %d%% delle famiglie%s." % [roundi(affollamento * 100.0), ": serve legna" if legna < COSTO_CASA else ""])
			if salute < 55.0:
				out.append("La salute è bassa (%d): pesa sulle nascite." % roundi(salute))
		"Cibo":
			if sbloccato("pascolo"):
				out.append("Quest'anno: %d dai campi, %d da caccia e raccolta, %d dalla pesca, %d dagli animali; se ne mangiano %d." % [roundi(ultimo_raccolto), roundi(ultima_caccia), roundi(ultima_pesca), roundi(cibo_animali), roundi(pop)])
				if concime > 0.005:
					out.append("Il letame degli animali concima i %d campi entro 200 m dal pascolo: rendono il %d%% in più (al massimo il %d%%, con un capo ogni %d campi concimati)." % [_campi_letame.size(), roundi(concime * 100.0), roundi(CONCIME_MASSIMO * 100.0), roundi(1.0 / CAPI_PER_CAMPO)])
			else:
				out.append("Quest'anno: %d dai campi, %d da caccia e raccolta, %d dalla pesca; se ne mangiano %d." % [roundi(ultimo_raccolto), roundi(ultima_caccia), roundi(ultima_pesca), roundi(pop)])
			if attrezzi >= 0.05:
				out.append("Gli attrezzi di metallo del fabbro: i campi rendono il %d%% in più, caccia e pesca il %d%%." % [roundi(BONUS_CAMPI * attrezzi * 100.0), roundi(BONUS_CACCIA_PESCA * attrezzi * 100.0)])
			if cibo_anno < pop:
				out.append("Annata magra: si attinge alle scorte.")
			if siccita > 0:
				out.append("Siccità: rendono solo i campi vicini al fiume e alle sorgenti.")
			if not limo.is_empty():
				out.append("%d campi hanno il limo di una piena: rendono di più per qualche anno." % limo.size())
			if _caccia_eccessiva:
				out.append("Si caccia troppo: la selvaggina è al %d%%." % roundi(selvaggina * 100.0))
			# Senza edifici caccia e pesca rendono un terzo (decisione di Fede del 25/11/2026).
			if fonti["caccia"] and poste.is_empty():
				out.append("Senza posta di caccia le famiglie cacciano attorno al villaggio e rendono un terzo: costruiscine una al margine del bosco (Edifici).")
			if fonti["pesca"] and capanni.is_empty() and float(_risorse["acqua"]) > 5.0:
				out.append("Senza capanno da pesca le famiglie pescano come capita e rendono un terzo: costruiscine uno sulla riva (Edifici).")
			for e in poste:
				if int(e["cantiere"]) <= 0 and scorta_attorno(e) < 0.4:
					out.append("Attorno a una posta la selvaggina è scarsa (%d%%)." % roundi(scorta_attorno(e) * 100.0))
					break
			for e in capanni:
				if int(e["cantiere"]) <= 0 and scorta_attorno(e) < 0.4:
					out.append("In un tratto di riva il pesce è scarso (%d%%)." % roundi(scorta_attorno(e) * 100.0))
					break
			if ultimi_lavorati < campi.size():
				out.append("Mancano braccia: %d campi su %d restano incolti." % [campi.size() - ultimi_lavorati, campi.size()])
		"Salute":
			var dm := _d_palude[px(centro)]
			if dm <= 6.0:
				out.append("La palude è vicina: aria cattiva e febbri d'estate.")
			if affollamento > 0.05:
				out.append("Le case sono affollate.")
			if razionamento > 0:
				out.append("Si raziona il cibo.")
			if acqua_qualsiasi(px(centro)) > 0.6:
				out.append("L'acqua è vicina e buona.")
		"Consenso":
			if famiglie_divise:
				# Epoca 2: eminenti e comuni (Fede, 27/11/2026).
				out.append("Le eminenti sono %d case su %d, ma il loro umore pesa %d volte: contano per il %d%% del consenso." % [eminenti.size(), case.size(), roundi(float(PESO_EMINENTI.get(primo_governo, 3.0))), roundi(float(pesi_consenso()["anziani"]) * 100.0)])
				if politica("raccolto") == "comune":
					out.append("Il raccolto in comune piace alle comuni; le eminenti vorrebbero tenerne di più.")
				else:
					out.append("Il raccolto alle famiglie piace alle eminenti; le comuni lo vedono male.")
				if armi > 0.2 or attrezzi > 0.2:
					out.append("Le armi del fabbro piacciono alle eminenti, gli attrezzi alle comuni.")
				if affollamento >= 0.15:
					out.append("Le comuni sono scontente: mancano case.")
				if recinto_pronto():
					out.append("Le eminenti vogliono la casa dentro il recinto; le comuni ci stanno più sicure.")
				if efficacia_usanze() < 1.0:
					out.append("Le eminenti sono scontente: le usanze si rispettano meno.")
				if comuni_svogliate():
					out.append("Le comuni sono scontente: ai lavori del recinto vanno a metà.")
				if consenso["famiglie"] < 30.0:
					out.append("Le comuni molto scontente cominciano ad andarsene.")
			else:
				if politica("raccolto") == "comune":
					out.append("Il raccolto in comune piace agli anziani; le famiglie vorrebbero tenerne di più.")
				else:
					out.append("Il raccolto alle famiglie piace alle famiglie; gli anziani lo vedono male.")
				if cibo <= pop * 0.5:
					out.append("Gli anziani si preoccupano: le scorte sono poche.")
				if affollamento >= 0.15:
					out.append("Le famiglie sono scontente: mancano case.")
				if efficacia_usanze() < 1.0:
					out.append("Gli anziani sono scontenti: le usanze si rispettano meno.")
				if consenso["famiglie"] < 30.0:
					out.append("Le famiglie molto scontente cominciano ad andarsene.")
			var chi := "Le eminenti" if famiglie_divise else "Gli anziani"
			if not ultima_scorreria.is_empty() and anno - int(ultima_scorreria["anno"]) < 10:
				out.append("%s hanno perso credito con la scorreria del %s." % [chi, anno_testo(int(ultima_scorreria["anno"]))])
			if in_allerta() and politica("pericolo") == "vegliare":
				out.append("Gli uomini vegliano ai margini: %s, ma lavorano meno nei campi." % ("le eminenti sono contente" if famiglie_divise else "gli anziani sono contenti"))
			# Il sacerdote (decisioni di Fede del 24–25/11/2026).
			if sbloccato("luogo_sacro") and luogo_sacro.x < 0:
				out.append("Il sacerdote è contrariato finché non si erige il luogo sacro (Edifici): i presagi si fanno ambigui e più frequenti.")
			elif cantiere_luogo_sacro > 0:
				out.append("Il luogo sacro è in costruzione: ancora %d anni." % cantiere_luogo_sacro)
			if sacerdote_attivo:
				if consenso["sacerdote"] >= 60.0:
					out.append("Il sacerdote è contento: i presagi sono chiari e le voci false poche.")
				elif consenso["sacerdote"] < 40.0:
					out.append("Il sacerdote è scontento: i presagi si fanno ambigui e più frequenti, e girano più voci false.")
				if sbloccato("bosco_sacro") and ettari_bosco_sacro() < ETTARI_BOSCO_SACRO:
					out.append("Il sacerdote vuole un bosco sacro più grande (ora %s ha su %d)." % [String.num(ettari_bosco_sacro(), 1).replace(".", ","), roundi(ETTARI_BOSCO_SACRO)])
		"Legna":
			# Legna alla maniera dei giochi di strategia (Fede, 27/11/2026 sera): serve solo a costruire.
			out.append("La legna serve a costruire e a rifare le case: %d l'anno per %d case." % [roundi(consumo_legna), case.size()])
			if legnaie.is_empty():
				out.append("Senza legnaia non arriva legna: costruiscine una vicino al bosco (Edifici).")
			else:
				out.append("I boscaioli hanno tagliato %d di tronchi quest'anno (fino a %d)." % [roundi(tronchi_legna), roundi(capacita_taglio)])
				# Quando il taglio possibile non basta più alle case (28/11/2026): lo si dice chiaro.
				var servono := consumo_legna + maxf(0.0, ceili(pop / ABITANTI_PER_CASA) - case.size()) * COSTO_CASA / 10.0
				if capacita_taglio > 0.0 and capacita_taglio < servono * 0.95:
					out.append("Le legnaie al lavoro portano fino a %d l'anno, le case ne chiedono circa %d: serve un'altra legnaia vicino al bosco, o rimetterne al lavoro una a riposo." % [roundi(capacita_taglio), roundi(servono)])
				for k in legnaie.size():
					var l: Dictionary = legnaie[k]
					var d := _bosco_vicino_legnaia(l)
					var stato := stato_legnaia(l)
					if int(l["cantiere"]) <= 0 and not bool(l["riposo"]) and d > DISTANZA_META_LEGNAIA * 2.0:
						stato += "; gli alberi sono ormai a %d m: i boscaioli camminano di più e portano meno, conviene una legnaia più vicina al bosco" % roundi(d)
					out.append("Legnaia %d: %s%s." % [k + 1, stato, "" if risemina_legnaia(l) or int(l["cantiere"]) > 0 else " (senza risemina: dietro resta la radura)"])
			if disboscamento > 0.1:
				out.append("Attorno al villaggio è sparito il %d%% del bosco: meno legna e selvaggina, piene più frequenti." % roundi(disboscamento * 100.0))
			if legna < COSTO_CASA:
				out.append("Senza legna non nascono case nuove.")
			if legna >= massimo_legna() - 1.0:
				out.append("La catasta è piena: i boscaioli aspettano ai campi.")
		"Animali":
			if not sbloccato("pascolo"):
				out.append("Il villaggio non ha ancora animali da pascolo.")
				return out
			if pascolo.is_empty():
				out.append("Senza zona di pascolo gli animali stanno attorno alle case: non più di %d capi. Stendi il pascolo (Territorio) su prati, radure e margini del bosco." % roundi(CAPI_ATTORNO_CASE))
			else:
				var e := ettari_pascolo()
				out.append("Il pascolo nutre fino a %d capi: %s ha di prato, %s di bosco, %s di stoppie." % [roundi(portata_capi), _ha(e["prato"]), _ha(e["bosco"]), _ha(e["stoppie"])])
			if erba < 0.05:
				out.append("L'erba è finita: la mandria non cresce più. Serve più pascolo.")
			if pascolo_eccessivo > 0.3:
				out.append("Troppi animali sui pendii: la terra scende e le piene arrivano più spesso.")
			if ultimi_macellati > 0:
				out.append("Quest'anno si sono macellati %d capi per l'annata cattiva." % ultimi_macellati)
			if politica("raccolto") == "famiglie":
				out.append("Gli animali sono delle famiglie: la mandria cresce più in fretta, ma chi ne ha di più si arricchisce (disuguaglianza %d%%)." % roundi(disuguaglianza * 100.0))
			out.append_array(cause_scorrerie())
	return out


## Le scorrerie a parole (pannelli degli Animali e del Consenso): il rischio, i segni, l'ultima.
func cause_scorrerie() -> Array[String]:
	var out: Array[String] = []
	if not gia_segni:
		return out
	if in_allerta():
		var pol: String = {"avanti": "si va avanti come sempre", "raccogliere": "animali e scorte sono raccolti vicino alle case: la mandria non cresce", "vegliare": "gli uomini vegliano ai margini"}.get(politica("pericolo"), "")
		out.append("Segni di pericolo da %s: %s." % [segni_da, pol])
	if not rischio_scorrerie.is_empty():
		var p := float(rischio_scorrerie["p"])
		var livello := "alto" if p > 0.008 else ("medio" if p > 0.003 else "basso")
		var attira: Array[String] = []
		if float(rischio_scorrerie["ricchezza"]) > 0.4:
			attira.append("gli animali e le scorte che si vedono")
		if not casali.is_empty():
			attira.append("i casali")
		if float(rischio_scorrerie["pascolo_lontano"]) > 0.4:
			attira.append("i pascoli lontani")
		if float(rischio_scorrerie["margini_vuoti"]) > 0.6:
			attira.append("i margini del contado vuoti")
		var testo := "Rischio di scorrerie %s" % livello
		if not attira.is_empty():
			testo += ": attirano " + ", ".join(attira)
		if float(rischio_scorrerie["difesa"]) > 0.5:
			testo += "; il sito e le case raccolte aiutano a difendersi"
		out.append(testo + ".")
	if not ultima_scorreria.is_empty() and anno - int(ultima_scorreria["anno"]) < 15:
		out.append("Scorreria del %s da %s: %d capi, %d di cibo, %d case perse." % [anno_testo(int(ultima_scorreria["anno"])), ultima_scorreria["da"], ultima_scorreria["capi"], ultima_scorreria["cibo"], ultima_scorreria["case"]])
	if torre.x >= 0:
		out.append(("La torre di avvistamento è in costruzione: ancora %d anni." % cantiere_torre) if cantiere_torre > 0 else "La torre di avvistamento dà i segni prima e le perdite sono minori.")
	return out


func _ha(v: float) -> String:
	return String.num(v, 1).replace(".", ",")
