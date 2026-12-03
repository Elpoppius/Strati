class_name Tutorial
extends RefCounted
## Tutorial alle tappe (decisione di Fede del 26/11/2026): quando la partita sblocca qualcosa
## (la fondazione, una tappa, una costruzione, una regola) il gioco si ferma e un riquadro spiega
## la novità in due o tre righe; un tasto apre la spiegazione completa ("Cosa fa…?"). La casella
## "Salta i tutorial" vale per tutti i riquadri della partita in corso (serve al giocatore esperto):
## da lì le novità arrivano come notifica grigia, con la loro riga di cronaca.
## Proposte di Claude confermate da Fede il 26/11/2026: anche la fondazione e la tappa dei 60
## abitanti; più novità della stessa tappa come pagine dello stesso riquadro; nelle prove con i
## giocatori "umani" le pause dei tutorial si contano a parte. Il menù delle impostazioni, con
## l'opzione dei tutorial, è nel todo.
##
## Ogni scheda: titolo, testo (le due o tre righe del riquadro), domanda (il tasto che apre la
## spiegazione), dettaglio (la spiegazione), avviso (la riga nella scheda breve "Hai accesso a una
## nuova tecnologia" quando il tutorial è spento). Dal 30/11/2026 (Fede) il tutorial è guidato, un passo
## alla volta con il tempo fermo: `tipo` dice se il passo è un compito ("azione", si va avanti quando
## lo si è fatto: `SimVillaggio.passo_fatto`), un'attesa ("attesa", il tempo scorre finché non succede)
## o una spiegazione ("info", si va avanti con Continua); `passo` è il compito da fare.
## Testi del gioco: nessun riferimento ad altri giochi (decisione di Fede del 24/11/2026). Il tutorial
## parla con la voce del mondo del gioco, non dei suoi meccanismi (Fede, 26/11/2026: "meno annunci
## falsi" è tecnico): si dicono il comando e il costo, niente percentuali né gergo.

## Le schede che apre la fondazione, nell'ordine in cui si mostrano.
const DOPO_FONDAZIONE := ["zona", "campi", "legnaia", "sentiero", "capanno", "posta", "fonti"]

const SCHEDE := {
	"fondare": {
		"titolo": "Fondare il villaggio",
		"testo": "Un gruppo di famiglie cerca una terra dove fermarsi. Scegli tu il luogo: le generazioni che verranno vivranno di questa scelta.",
		"domanda": "Come si sceglie un buon luogo?",
		"dettaglio": "Guarda la terra prima di fermarti. Passando con il puntatore, gli anziani ti dicono com'è il luogo: se c'è acqua, se la terra è grassa, se i boschi danno selvaggina e il fiume pesce, se le piene arrivano fin lì, se ci si può difendere, se l'aria è buona. Le voci in rosso sono i loro timori. Il cerchio mostra fin dove le famiglie andranno a coltivare, e si allargherà con il villaggio. Vicino al fiume si mangia meglio, ma il fiume a volte si riprende la sua terra. Quando hai deciso, fai clic.",
		"avviso": "Scegli il luogo del villaggio: gli anziani ti dicono com'è la terra.",
		"tipo": "azione",
		"passo": "Fonda il tuo villaggio: passa con il puntatore sulla valle, ascolta gli anziani e fai clic dove vuoi fermarti.",
		"solo_guida": true,
	},
	"zona": {
		"titolo": "Campi",
		"testo": "Le famiglie vivono di campi, di caccia e di pesca. Mostra loro dove possono dissodare la terra: coltiveranno da sole quello che serve.",
		"domanda": "Come lavorano le famiglie la terra?",
		"dettaglio": "In Territorio (Z), stendi la zona come con un pennello, dentro il cerchio del contado. Le famiglie non dissodano più del necessario: prima guardano quanto danno la caccia e la pesca, poi aprono nuovi campi un po' ogni anno, lontano dalle case. Con Togli restituisci la terra al prato senza toccare i campi già fatti.",
		"avviso": "Campi (Z): mostra alle famiglie dove possono coltivare.",
		"tipo": "azione",
		"passo": "Disegna la zona agricola attorno al villaggio: Costruzione › Territorio › Campi, poi trascina il pennello sulla terra buona.",
	},
	"campi": {
		"titolo": "Orto",
		"testo": "A volte conviene dire alle famiglie proprio dove dissodare.",
		"domanda": "Quando conviene scegliere i campi a mano?",
		"dettaglio": "In Territorio (C), un clic apre i campi nel cerchio. Serve a guidare il villaggio: per tenere i campi lontano dalle terre che il fiume allaga, o vicini a un sentiero. La terra grassa e l'acqua vicina danno più grano. Per abbandonare un campo si usa Demolisci.",
		"avviso": "Orto (C): scegli tu dove dissodare.",
		"tipo": "attesa",
		"passo": "Ora lascia scorrere il tempo: le famiglie dissodano da sole i primi campi nella zona.",
	},
	"sentiero": {
		"titolo": "Sentiero",
		"testo": "Un sentiero battuto accorcia la fatica: il raccolto arriva prima a casa e i campi lungo la via rendono di più.",
		"domanda": "Come si tracciano i sentieri?",
		"dettaglio": "In Vie (V): un clic dove comincia il sentiero, uno dove finisce, e si continua da lì; Esc chiude il tracciato. Con Collega alla rete ogni sentiero parte dal punto più vicino di quelli che ci sono già. Contano i sentieri che arrivano al villaggio: un tratto isolato in mezzo ai campi non porta nessun vantaggio.",
		"avviso": "Sentiero (V): i campi lungo le vie del villaggio rendono di più.",
		"tipo": "azione",
		"passo": "Traccia un sentiero dalla legnaia al villaggio: Gestione › Sentiero, un clic per ogni curva, Esc o un clic destro per finire.",
	},
	"legnaia": {
		"titolo": "Legnaia",
		"testo": "Per costruire e rifare le case serve legna. Manda i boscaioli nel bosco.",
		"domanda": "Cosa fa una legnaia?",
		"dettaglio": "In Edifici (L), vicino al bosco; costa solo braccia. Due famiglie di boscaioli abbattono gli alberi uno alla volta, dai più vicini alla legnaia, e portano i tronchi alla catasta; ogni albero vale secondo la sua specie e la sua grandezza. Più gli alberi si allontanano, più i boscaioli camminano e meno portano: allora conviene una legnaia nuova più vicina al bosco. Quando la catasta è piena tornano ai campi; quando è quasi vuota vanno a tagliare altre due famiglie. Ogni albero vale molto: se ne tagliano pochi l'anno e il bosco arretra piano. Il bosco tagliato resta tagliato: ripiantare si impara più avanti, con l'abitato. Il fuoco delle case lo fanno le famiglie da sole, con i rami del bosco. Attento ai boschi lungo il fiume: senza alberi, le piene corrono più forti.",
		"avviso": "Legnaia (L): senza boscaioli non arriva legna.",
		"tipo": "azione",
		"passo": "Costruisci una legnaia vicino al bosco: Edifici › Legnaia, poi fai clic al margine degli alberi.",
	},
	"capanno": {
		"titolo": "Capanno da pesca",
		"testo": "Le famiglie pescano anche dalla riva, ma con un capanno, le reti e la piroga il fiume dà molto di più.",
		"domanda": "Cosa fa un capanno da pesca?",
		"dettaglio": "In Edifici (K): il capanno si posa sulla riva più vicina, rivolto all'acqua. Il fiume grande è più generoso dei torrenti, la palude dà poco. Se troppi capanni pescano nello stesso tratto il pesce si fa raro; lasciato in pace, torna. Servono due anni per costruirlo.",
		"avviso": "Capanno da pesca (K): con il capanno il fiume dà più pesce.",
		"tipo": "info",
	},
	"posta": {
		"titolo": "Posta di caccia",
		"testo": "Le famiglie cacciano anche attorno alle case, ma con una posta al margine del bosco tornano con molta più selvaggina.",
		"domanda": "Cosa fa una posta di caccia?",
		"dettaglio": "In Edifici (T): la posta si mette appena fuori dal bosco, con gli alberi alle spalle. Dove il bosco è fitto la caccia è più ricca. Se si caccia troppo nello stesso bosco gli animali spariscono e conviene spostarsi; lasciati in pace, tornano. Servono due anni per costruirla.",
		"avviso": "Posta di caccia (T): al margine del bosco si torna con più selvaggina.",
		"tipo": "info",
	},
	"fonti": {
		"titolo": "Fonti di cibo",
		"testo": "Il villaggio mangia ciò che dà la terra, il bosco e il fiume. Puoi decidere dove mandare le braccia.",
		"domanda": "Come si sceglie dove lavorare?",
		"dettaglio": "In Gestione, tra le Politiche (P). Se le famiglie smettono di cacciare, o di pescare, o di coltivare, le loro braccia vanno nelle altre fatiche; almeno una resta sempre. Cambiare le abitudini scontenta un po' il villaggio. A sinistra, sotto Fonti di cibo, vedi quanto si prende da ciascuna e quanto potrebbe dare.",
		"avviso": "Fonti di cibo: nelle Politiche (P) decidi dove lavorano le famiglie.",
		"tipo": "info",
	},
	# Specchietto dei rapporti di forza (Fede, 26/11/2026): alla tappa dei 60 abitanti.
	"rapporti": {
		"titolo": "Chi conta nel villaggio",
		"testo": "Gli anziani, le famiglie e, più avanti, il sacerdote non vogliono le stesse cose. Ogni tua scelta piace a qualcuno e scontenta qualcun altro.",
		"domanda": "Come vedo chi è contento e chi conta?",
		"dettaglio": "Lo specchietto dei rapporti di forza (R, o un clic su Consenso) dice, per ogni gruppo, quanto conta e di che umore è, e se sta cambiando. Sotto, quanta tensione c'è nel villaggio e verso dove lo stanno portando le sue usanze. Prima di usare uno strumento, sopra la sua scheda le Conseguenze dicono chi ci guadagna, chi ci perde, cosa cambia sulla terra e cosa ne resterà. Un clic su una persona o su una casa apre la scheda della sua famiglia: dove abita, che lavoro fa, di che umore è e cosa vorrebbe.",
		"avviso": "Rapporti di forza (R): chi conta nel villaggio e di che umore è.",
		"tipo": "info",
	},
	"granaio": {
		"titolo": "Granaio",
		"testo": "Le famiglie sono abbastanza da mettere da parte il raccolto. Senza un granaio le scorte marciscono e gli anni magri fanno paura.",
		"domanda": "Cosa fa il granaio?",
		"dettaglio": "In Edifici (H), non lontano dal centro. Servono 15 di legna e tre anni di lavoro. Sopra i pali, al riparo dai topi e dall'umido, il grano si conserva a lungo: è la prima difesa contro la fame, insieme agli animali e ai segni ascoltati.",
		"avviso": "Granaio (H): conserva il grano per gli anni magri.",
		"tipo": "azione",
		"passo": "Costruisci un granaio vicino alle case: Edifici › Granaio.",
	},
	"raccolto": {
		"titolo": "Divisione del raccolto",
		"testo": "Ora che il grano avanza, bisogna decidere di chi è: di tutto il villaggio o di ogni famiglia.",
		"domanda": "Cosa cambia tra le due usanze?",
		"dettaglio": "In Gestione, tra le Politiche (P). In comune, il raccolto si divide tra tutti e gli anziani ne sono contenti. Alle famiglie, ognuna tiene il suo: si lavora con più impegno e le mandrie crescono, le famiglie sono contente, ma gli anziani mormorano e qualcuno comincia ad avere più degli altri.",
		"avviso": "Divisione del raccolto: nelle Politiche (P), in comune o alle famiglie.",
		"tipo": "info",
	},
	"luogo_sacro": {
		"titolo": "Luogo sacro",
		"testo": "La popolazione ha bisogno di fede e il sacerdote chiede un luogo sacro. Lì saprà leggere meglio i segni del cielo e delle acque; senza, potrebbe adirarsi.",
		"domanda": "Cosa fa un luogo sacro?",
		"dettaglio": "In Edifici (O): un cerchio di pali attorno a una pietra eretta, uno solo, non lontano dalle case. Servono 10 di legna e tre anni di lavoro. Da oggi il sacerdote ha voce nel villaggio e non avrà pace finché il luogo sacro non sarà eretto. Contento, i suoi segni saranno chiari e affidabili; scontento, parlerà per enigmi, più spesso, e più spesso si sbaglierà. Le famiglie amano costruire le case vicino al luogo sacro.",
		"avviso": "Luogo sacro (O): il sacerdote lo chiede; senza, si adira.",
		"tipo": "azione",
		"passo": "Erigi un luogo sacro: Edifici › Luogo sacro. Il sacerdote lo aspetta.",
	},
	"pascolo": {
		"titolo": "Pascolo",
		"testo": "Le famiglie tengono qualche animale attorno alle case. Dagli un pascolo e la mandria crescerà: dà cibo ogni anno e il suo letame fa rendere di più i campi.",
		"domanda": "Come funziona il pascolo?",
		"dettaglio": "In Territorio (N), si stende come la zona agricola. Il prato nutre molti animali, il bosco pochi, le stoppie dei campi un po'; la mandria cresce finché c'è erba, e dove pascola il bosco non ricresce. Ogni capo dà latte, formaggio e qualche bestia ogni anno; il letame concima i campi (fino a un quinto di raccolto in più, con un capo ogni quattro campi). Negli anni magri qualche bestia in più si macella. Troppi animali sui pendii smuovono la terra, e le piene peggiorano.",
		"avviso": "Pascolo (N): la mandria dà cibo e concima i campi.",
		"tipo": "azione",
		"passo": "Disegna un pascolo per gli animali: Gestione › Pascolo, poi trascina il pennello sul prato.",
	},
	"stranieri": {
		"titolo": "Accoglienza degli stranieri",
		"testo": "L'abbondanza del villaggio si vede dalla valle: qualcuno arriverà a chiedere di fermarsi. Quello che deciderai la prima volta diventerà l'usanza.",
		"domanda": "Cosa portano gli stranieri?",
		"dettaglio": "In Gestione, tra le Politiche (P). Se il villaggio è aperto, chi arriva resta: porta braccia, animali e nuovi modi di coltivare, ma anche qualche malattia e un po' di attrito. Caso per caso: a ogni arrivo ci si ferma e gli anziani decidono. Se è chiuso, gli stranieri vengono mandati via e il villaggio resta com'è.",
		"avviso": "Stranieri: nelle Politiche (P) decidi l'usanza dell'accoglienza.",
	},
	# Scorrerie (decisioni di Fede del 26/11/2026): le due schede si mostrano ai primi segni.
	"scorrerie": {
		"titolo": "Scorrerie",
		"testo": "Il villaggio ora ha animali e scorte, e qualcuno dalle colline se n'è accorto. Prima di una scorreria arrivano sempre dei segni.",
		"domanda": "Cosa attira le scorrerie?",
		"dettaglio": "Le attira la ricchezza che si vede: la mandria, le scorte che avanzano. Colpiscono dove il villaggio è scoperto: i casali sparsi, gli animali al pascolo lontano dalle case, i margini del contado che nessuno usa. Un villaggio su un'altura e con le case raccolte si difende meglio. Ai segni (fuochi sulle colline, tracce, fuggiaschi) passano uno o due anni. In Gestione, tra le Politiche (P), decidi cosa si fa ai segni: andare avanti, raccogliere animali e scorte vicino alle case, oppure vegliare ai margini. Dopo una scorreria le famiglie costruiscono più vicine al centro, finché il ricordo resta vivo.",
		"avviso": "Scorrerie: nelle Politiche (P) decidi cosa si fa ai segni di pericolo.",
	},
	"torre": {
		"titolo": "Torre di avvistamento",
		"testo": "Dall'alto si vede arrivare chi viene dalle colline. Una torre dà il tempo di prepararsi.",
		"domanda": "A cosa serve la torre?",
		"dettaglio": "In Edifici (U): una piattaforma su quattro pali, con la catasta per il fuoco di segnalazione. Si fa dove vuoi, non lontano dal villaggio, e ne basta una. Servono 8 di legna e due anni di lavoro. Dalla torre i segni arrivano prima, e quando la scorreria arriva si perde meno.",
		"avviso": "Torre di avvistamento (U): dà i segni prima e si perde meno.",
	},
	# Strade (voce 5, 26/11/2026): con la tappa dei 250 abitanti, insieme ai casali.
	"strade": {
		"titolo": "Strade",
		"testo": "Un sentiero che tanta gente percorre ogni giorno, anno dopo anno, si allarga e diventa una strada. Le strade restano.",
		"domanda": "Cosa cambia con una strada?",
		"dettaglio": "Nessuno costruisce le strade: le fanno i piedi di chi va ai campi, al pascolo, alla legnaia, al luogo sacro, ai casali. Con lo strumento Sentiero (V), passando con il puntatore su un tratto, vedi quanta gente ci passa e fra quanto diventerà strada. I campi vicini a una strada rendono più di quelli lungo un sentiero, le case nuove cominciano a nascere anche lungo la via, e i casali e le legnaie collegati ne guadagnano. Dove la strada passa un torrente o un terreno fradicio, si posano tronchi di traverso. Una strada si toglie solo demolendola.",
		"avviso": "Strade: i sentieri più battuti diventano strade, e le strade restano.",
	},
	# Passo elastico (voce 6, 26/11/2026): quando il villaggio ha messo radici.
	"decenni": {
		"titolo": "Il villaggio ha messo radici",
		"testo": "Il villaggio ha messo radici: le generazioni passano, e conta ciò che resta.",
		"domanda": "Cosa cambia adesso?",
		"dettaglio": "Le regole del villaggio sono le stesse e il tempo scorre come prima, un anno alla volta. Gli avvisi e i presagi si fanno più radi: guarda il villaggio crescere. Più avanti, quando il villaggio avrà riempito la sua terra, dalla valle arriveranno voci di un materiale nuovo: il metallo.",
		"avviso": "Il villaggio ha messo radici.",
	},
	# Epoca 2 (Fede, 27/11/2026): il fabbro è il primo edificio che si sblocca.
	"fabbro": {
		"titolo": "Il metallo",
		"testo": "Dalla valle arriva il metallo: lame che non si scheggiano, punte che non si spezzano. Chi sa lavorarlo può cambiare la vita del villaggio.",
		"domanda": "Cosa fa il fabbro?",
		"dettaglio": "In Edifici (M): l'officina del fabbro, una tettoia con la fornace e l'incudine. Servono 12 di legna e tre anni di lavoro, entro 600 m dal centro; ne basta una. Il fabbro e la sua famiglia lasciano i campi per l'officina; la fornace brucia gli scarti delle legnaie. Il metallo arriva poco dai mercanti di passaggio, di più se il villaggio si è aperto alle vie. Il fabbro lavora meglio vicino all'acqua e a una legnaia. Tienilo lontano dalle case: una scintilla basta a bruciarne una.",
		"avviso": "Officina del fabbro (M): attrezzi e armi di metallo.",
		"tipo": "azione",
		"passo": "Costruisci l'officina del fabbro: Edifici › Officina (M).",
	},
	# Recinto e zone dell'abitato (epoca 2; Fede, 27/11/2026).
	"recinto": {
		"titolo": "Il recinto",
		"testo": "Le razzie si fanno più audaci. Le famiglie chiedono un recinto: un terrapieno con il fossato e la palizzata, che tenga fuori chi viene a prendere.",
		"domanda": "Come si traccia il recinto?",
		"dettaglio": "In Edifici (J): un clic dopo l'altro attorno all'abitato; un doppio clic, o un clic sul primo punto, chiude l'anello. Il clic destro toglie l'ultimo punto, Esc ricomincia. Ogni 10 m costano 3 di legna; le braccia ne fanno una decina di tratti l'anno, e finché l'anello non è finito non protegge. Le porte si aprono da sole dove passano i sentieri e le strade. Dentro il recinto le razzie non bruciano le case e, se il granaio è dentro, rubano poco delle scorte. Fuori si resta esposti.",
		"avviso": "Recinto (J): terrapieno e palizzata attorno all'abitato.",
		"tipo": "azione",
		"passo": "Traccia il recinto attorno all'abitato: Edifici › Recinto (J), un clic per ogni angolo, doppio clic per chiudere l'anello.",
	},
	"identita": {
		"titolo": "Il governo e l'identità",
		"testo": "Con il metallo il villaggio si è dato un governo. Ogni governo fa bene qualcosa e costa qualcos'altro, e cambia piano piano con le tue regole.",
		"domanda": "Come cambia il governo?",
		"dettaglio": "La Comunità fa prima le opere comuni e tiene contente le comuni, ma si difende peggio. Il Consiglio dei clan cambia le regole senza strappi quando le eminenti sono contente. La Casa dominante fa prima l'officina e porta più metallo, ma le comuni si scontentano e il prestigio va a chi ne ha già. Le regole che scegli spingono la città da una parte: il raccolto alle famiglie e la disuguaglianza verso la Casa dominante, il raccolto in comune e il granaio verso la Comunità. Se la spinta dura un secolo, il governo cambia. Premi R due volte per vedere l'identità della città: il governo, dove spingono le regole e verso cosa si sta scivolando.",
		"avviso": "Il governo e l'identità della città: R due volte.",
		"tipo": "info",
	},
	"eminenti": {
		"titolo": "Famiglie eminenti e comuni",
		"testo": "Alcune famiglie si sono alzate sopra le altre. Le eminenti guardano al prestigio; le comuni chiedono terra, cibo e protezione.",
		"domanda": "Chi sono le eminenti?",
		"dettaglio": "Sono le case che hanno accumulato più prestigio: vicine al focolare e al luogo sacro, con più animali, la casa del fabbro, la casa dentro il recinto. Al più una casa su sei, e restano eminenti finché hanno la casa. Il loro umore pesa tre volte quello di una famiglia comune (di meno con la Comunità, di più con la Casa dominante). Le eminenti vogliono il raccolto alle famiglie, le armi del fabbro, il recinto e le vie aperte; le comuni il raccolto in comune con il granaio, case per tutti e gli attrezzi del fabbro. Se le eminenti sono scontente le usanze valgono meno; se lo sono le comuni, ai lavori del recinto vanno a metà, e qualcuna se ne va. Rapporti di forza (R) mostra chi pesa e quanto.",
		"avviso": "Le famiglie si dividono in eminenti e comuni: Rapporti di forza (R).",
	},
	"abitato": {
		"titolo": "Le zone dell'abitato",
		"testo": "Con il recinto l'abitato si dà una regola: dove si costruisce e dove no.",
		"domanda": "Come funzionano le zone?",
		"dettaglio": "In Territorio, Zona dell'abitato: dipingi i lotti dove le famiglie possono costruire. Le case nuove nascono lì quando servono, prima dentro il recinto e poi fuori; preferiscono i lotti lungo le vie, con la porta sulla strada. Dentro il recinto si stringono l'una all'altra: sono più sicure, ma le case fitte fanno ammalare di più. Dove servono case la zona prende il posto dei campi. Se la zona è piena, le case crescono da sole fuori, come prima.",
		"avviso": "Zona dell'abitato: le case nuove nascono lì, prima dentro il recinto.",
		"tipo": "azione",
		"passo": "Disegna una zona dell'abitato: dove vuoi che crescano le case.",
	},
	# Pozzo, granaio comune e santuario (voce J.4, 01/12/2026; ok di Fede, testi di Claude).
	"pozzo": {
		"titolo": "Il pozzo",
		"testo": "Le case fitte dentro il recinto bevono acqua cattiva e si ammalano di più. Un pozzo dà acqua pulita alle case attorno.",
		"domanda": "Dove va un pozzo?",
		"dettaglio": "Edifici › Pozzo (W): occupa quattro lotti, costa 30 di legna e tre anni di lavoro. Le case dentro il recinto a meno di 150 m dal pozzo si ammalano la metà per le case fitte. Ne bastano tre, lontani fra loro, per tutto l'abitato.",
		"avviso": "Pozzo (W): acqua pulita per le case fitte.",
		"tipo": "azione",
		"passo": "Scava un pozzo fra le case dentro il recinto (W).",
	},
	"granaio_comune": {
		"titolo": "Il granaio comune",
		"testo": "Dentro il recinto l'abitato può tenere le scorte di tutti in un granaio grande, al sicuro dalle razzie.",
		"domanda": "Cosa cambia con il granaio comune?",
		"dettaglio": "Edifici › Granaio comune (A): va dentro il recinto, occupa quattro lotti, costa 60 di legna e sei anni di lavoro. Le scorte si guastano la metà, le razzie non le toccano, e un abitato con le scorte al sicuro attira i casali. Quando è finito si decide chi ne tiene le chiavi.",
		"avviso": "Granaio comune (A): le scorte di tutti, dentro il recinto.",
		"tipo": "azione",
		"passo": "Costruisci il granaio comune dentro il recinto (A).",
	},
	"granaio_chiavi": {
		"titolo": "Le chiavi del granaio",
		"testo": "Il granaio comune è finito. Chi tiene le chiavi decide a chi servono le scorte: chi tiene il granaio dice chi comanda.",
		"domanda": "Comuni o eminenti?",
		"dettaglio": "Fai clic sul granaio comune per scegliere. Alle famiglie comuni: nelle annate cattive il granaio distribuisce e la fame fa metà del danno; le comuni sono contente, le eminenti meno, e la città va verso il governo di tutti. Alle famiglie eminenti: le scorte sono loro da dare; le eminenti sono contente, le comuni meno, e la città va verso il governo dei pochi. Si può cambiare quando si vuole.",
		"avviso": "Granaio comune finito: clic per decidere chi ne tiene le chiavi.",
		"tipo": "info",
	},
	"santuario": {
		"titolo": "Il santuario",
		"testo": "Sul luogo sacro si può alzare un santuario: una casa per il dio, con il recinto e il focolare sempre acceso.",
		"domanda": "Cosa fa il santuario?",
		"dettaglio": "Edifici › Santuario (S): fai clic sul luogo sacro. Costa 50 di legna e sei anni di lavoro. Il sacerdote è più contento e i suoi presagi più chiari; le famiglie eminenti ne traggono prestigio; da lontano si viene a vederlo, e i casali sono più attratti dall'abitato.",
		"avviso": "Santuario (S): si alza sul luogo sacro.",
		"tipo": "azione",
		"passo": "Alza il santuario sul luogo sacro (S).",
	},
	# Età del bronzo: ponte, approdo, scambio al guado, mercanti (voce J.5, 02/12/2026; ok di Fede,
	# testi di Claude).
	"ponte": {
		"titolo": "Il ponte",
		"testo": "Dove un sentiero guada un torrente si passa male: i campi e le strade oltre il guado non hanno il vantaggio della via. Un ponte di legno lo cambia.",
		"domanda": "Dove va il ponte?",
		"dettaglio": "Edifici › Ponte (D): fai clic dove un sentiero o una strada attraversa un torrente. Costa 40 di legna e cinque anni di lavoro. Finito, le terre oltre il torrente contano come vicine: i campi lungo il sentiero rendono come di qua.",
		"avviso": "Ponte (D): sui guadi dei torrenti.",
		"tipo": "azione",
		"passo": "Getta un ponte su un guado (D).",
	},
	"approdo": {
		"titolo": "L'approdo",
		"testo": "Un capanno da pesca sul fiume può diventare un approdo, con il pontile per le barche.",
		"domanda": "Cosa dà l'approdo?",
		"dettaglio": "Edifici › Approdo: fai clic su un capanno da pesca sul fiume (non sui torrenti). Costa 30 di legna e quattro anni di lavoro. Il capanno pesca fino a metà in più, e le barche dei mercanti portano un quarto di metallo in più.",
		"avviso": "Approdo: un capanno sul fiume diventa porto.",
		"tipo": "azione",
		"passo": "Fai un approdo a un capanno da pesca sul fiume (Edifici › Approdo).",
	},
	"scambio": {
		"titolo": "Lo scambio al guado",
		"testo": "Chi si è aperto alle vie può tenere un luogo di scambio vicino a un ponte o a un approdo: arrivano metallo, ambra, stoffe. E gente da lontano.",
		"domanda": "Cosa porta lo scambio?",
		"dettaglio": "Edifici › Scambio al guado: a meno di 200 m da un ponte o da un approdo finito, su quattro lotti. Costa 50 di legna e cinque anni di lavoro. Il metallo arriva tre volte tanto (un secondo fabbro avrà di che lavorare), le eminenti si arricchiscono e l'abitato attira di più. Ma la ricchezza si vede: un terzo di scorrerie in più, e ogni tanto una febbre portata da fuori.",
		"avviso": "Scambio al guado: metallo e ricchezza, ma razzie e febbri.",
		"tipo": "azione",
		"passo": "Apri lo scambio vicino a un ponte o a un approdo (Edifici › Scambio al guado).",
	},
	# Terramare (voce J.7, 02/12/2026; ok di Fede, testi di Claude).
	"recinto_bestiame": {
		"titolo": "Il recinto del bestiame",
		"testo": "Nelle terramare le mandrie sono la ricchezza dei clan: un recinto grande le tiene insieme e le mostra a tutti.",
		"domanda": "Cosa dà il recinto del bestiame?",
		"dettaglio": "Edifici › Recinto del bestiame: su quattro lotti, 60 di legna e cinque anni. La mandria può crescere di 30 capi e le famiglie eminenti ne traggono prestigio. Le razzie cercano le mandrie grandi; se il recinto sta dentro il recinto difeso, i capi rubati sono la metà. Dalle terramare, anche i campi arati a strisce rendono un decimo in più, e il suolo dell'abitato comincia a salire: le case si rifanno sulle vecchie.",
		"avviso": "Recinto del bestiame: le mandrie dei clan.",
		"tipo": "azione",
		"passo": "Pianta il recinto del bestiame (Edifici › Recinto del bestiame).",
	},
	# Il ciclo della terra (voce J.8, 03/12/2026; ok di Fede, testi di Claude).
	"terra": {
		"titolo": "La terra",
		"testo": "La terra non è infinita: i campi arati senza riposo si stancano, il bosco tagliato non torna da solo, troppi capi pelano i pascoli.",
		"domanda": "Come si salva la terra?",
		"dettaglio": "Gestione › Cibo e risorse mostra la terra da 0 a 100. Sotto 60 i raccolti calano un poco; sotto 40 di più, e qualche famiglia parte. Dal 1200 a.C., se resta sotto 25 per trent'anni, l'abitato crolla. Rimedi: la politica del maggese (un terzo dei campi riposa), la risemina del bosco nelle legnaie, la politica delle mandrie (contenere i capi).",
		"avviso": "La terra si stanca: maggese, risemina, meno capi.",
		"tipo": "info",
	},
	# Altre novità dell'epoca 2 (03/12/2026, Fede: "tieni aggiornato anche il tutorial").
	"attrazione": {
		"titolo": "Il centro che attira",
		"testo": "Un casale del contado chiede di entrare nell'abitato: dentro il recinto si sta più sicuri, e l'unione fa la forza.",
		"domanda": "Cosa fa entrare i casali?",
		"dettaglio": "I casali entrano quando l'abitato attira abbastanza: il recinto finito, la paura dopo una scorreria, il luogo sacro e il santuario, il granaio e il granaio comune, lo scambio, il Consiglio dei clan. Le febbri e le famiglie comuni scontente li tengono lontani, e più il casale è lontano meno sente il richiamo. Per entrare serve posto nelle zone dell'abitato: se manca, il casale aspetta e le famiglie comuni si spazientiscono. Gestione › Persone dice quanti casali ci sono e quanti chiedono di entrare.",
		"avviso": "I casali chiedono di entrare: servono zone dell'abitato.",
	},
	"capo_guerra": {
		"titolo": "Un capo per la guerra",
		"testo": "Le scorrerie non finiscono. Le famiglie si chiedono se affidare la difesa a uno solo, difendersi tutti insieme o pagare i predoni.",
		"domanda": "Cosa cambia con un capo?",
		"dettaglio": "Con un capo le scorrerie portano via la metà e le armi del fabbro contano di più; le famiglie eminenti sono contente, le comuni meno. Ma se la guerra dura, il comando resta: dopo ottant'anni il potere scivola verso i pochi. Quando un capo muore, fuori dal recinto gli alzano un tumulo. Difendersi insieme costa un po' di raccolto e lascia il potere a tutti; pagare i predoni costa una parte delle scorte e compra qualche decennio di pace. Il capo depone il comando dopo una lunga pace.",
		"avviso": "Le famiglie chiedono un capo per la guerra.",
	},
	"maggese": {
		"titolo": "Il maggese",
		"testo": "Una terra che non riposa mai si stanca: lasciare ogni anno una parte dei campi a riposo la fa riprendere.",
		"domanda": "Quando conviene il maggese?",
		"dettaglio": "Gestione › Politiche › Il maggese: un campo su tre riposa ogni anno, a turno. Si raccoglie meno, ma i campi arati stanchi si riprendono. Conviene quando la terra (Gestione › Cibo e risorse) scende; quando si è ripresa si può tornare a seminare tutto.",
		"avviso": "Il maggese: far riposare i campi.",
		"tipo": "azione",
		"passo": "Apri Gestione › Politiche e guarda Il maggese: mettilo quando la terra si stanca.",
	},
	"mandria": {
		"titolo": "Le mandrie",
		"testo": "Le mandrie grandi sono ricchezza, ma troppi capi pelano i pascoli e la terra ne soffre.",
		"domanda": "Come si tengono i pascoli?",
		"dettaglio": "Gestione › Politiche › Le mandrie: \"Contenere\" tiene i capi sotto quanti il pascolo ne regge; meno carne, ma i pascoli si riprendono. \"Crescere\" lascia crescere la mandria quanto il pascolo permette, e oltre.",
		"avviso": "Le mandrie: contenere i capi salva i pascoli.",
	},
	"crollo": {
		"titolo": "Dopo il crollo",
		"testo": "L'abitato si è svuotato: chi resta vive nei casali, le case dentro il recinto sono cadute e la terra le copre.",
		"domanda": "Da dove si riparte?",
		"dettaglio": "La terra si riprende piano: i campi abbandonati riposano, i pascoli ricrescono. Il recinto resta in piedi; le zone dell'abitato si riempiranno di nuovo quando i casali torneranno a sentirne il richiamo. Questa volta tieni d'occhio la terra in Gestione › Cibo e risorse: il maggese, la risemina e le mandrie contenute la salvano.",
		"avviso": "Dopo il crollo: si riparte dai casali.",
	},
	# L'età del ferro (voce J.9, 03/12/2026; ok di Fede, testi di Claude).
	"ferro": {
		"titolo": "Il ferro",
		"testo": "Il nuovo metallo si trova anche nelle colline vicine: più duro del bronzo, più facile da avere.",
		"domanda": "Cosa cambia con il ferro?",
		"dettaglio": "Il metallo arriva a tutti, anche a chi è rimasto isolato. Le armi di ferro difendono meglio dalle scorrerie e gli attrezzi rendono di più: la scheda del fabbro lo dice. Con un capo di guerra al comando o con la Casa dominante, la famiglia eminente più antica abita la casa del capo; e quando muore il capo di una famiglia eminente, lungo le vie si alza il suo tumulo.",
		"avviso": "Il ferro: più metallo, armi e attrezzi migliori.",
	},
	"unione": {
		"titolo": "Gli abitati vicini",
		"testo": "Sulle colline intorno altri abitati guardano a questo: alcuni chiedono di venire a vivere qui.",
		"domanda": "Cosa porta accoglierli?",
		"dettaglio": "Accogliere gli abitati vicini porta molte famiglie in più nelle zone dell'abitato, se c'è posto: senza zone libere vanno altrove. È così che l'abitato diventa una città. Succede poche volte, prima che la città si dia le leggi.",
		"avviso": "Gli abitati vicini chiedono di unirsi.",
	},
	# L'evento soglia 2 (voce J.10, 03/12/2026; ok di Fede, testi di Claude).
	"soglia2": {
		"titolo": "La città si dà le leggi",
		"testo": "Quando le famiglie dei casali sono entrate e l'abitato è grande, la città si dà le leggi: è la fine dell'epoca dell'abitato.",
		"domanda": "Cosa si decide?",
		"dettaglio": "A chi dare la cittadinanza. A tutti i capifamiglia: decidono in molti, nasce un'assemblea dei cittadini, le grandi famiglie si scontentano. Alle famiglie di antica residenza: chi è arrivato da poco resta fuori, e la città pende come pende il governo di oggi. Alle grandi famiglie: decidono in pochi, e se oggi c'è la Casa dominante con il sacerdote contento nasce un capo sacro della città. Il riepilogo dice cosa la città porta nell'epoca che viene.",
		"avviso": "La città si dà le leggi: a chi la cittadinanza?",
	},
	"mercanti": {
		"titolo": "I mercanti di passaggio",
		"testo": "Il villaggio è rimasto isolato: niente luogo di scambio. Ma ogni tanto al guado si fermano dei mercanti con il loro metallo.",
		"domanda": "Cosa chiedono?",
		"dettaglio": "Ogni trenta-cinquant'anni i mercanti propongono uno scambio: una parte delle scorte di cibo per otto di metallo. Si può accettare o mandarli via. Ponte e approdo si possono costruire comunque.",
		"avviso": "Mercanti di passaggio: ogni tanto, cibo per metallo.",
		"tipo": "info",
	},
	"officina_lavoro": {
		"titolo": "L'officina al lavoro",
		"testo": "Il fabbro ha acceso la fornace. Fai clic sull'officina per decidere cosa forgia: attrezzi, armi, o un po' e un po'.",
		"domanda": "Attrezzi o armi?",
		"dettaglio": "Con gli attrezzi (falcetti, asce, punte, ami) i campi rendono di più, si caccia e si pesca meglio, i boscaioli tagliano più in fretta. Con le armi (punte di lancia, spade, scudi) le scorrerie portano via meno e bruciano meno case. Gli attrezzi e le armi si consumano: se il fabbro smette, in qualche decennio si torna come prima. Il metallo è poco: quello che forgia per una cosa non lo forgia per l'altra.",
		"avviso": "Officina al lavoro: clic sull'officina per scegliere attrezzi o armi.",
	},
	"affollati": {
		"titolo": "Villaggio affollato",
		"testo": "Quando le case non bastano per tutte le famiglie, il villaggio deve scegliere: stringersi o lasciar partire qualcuno.",
		"domanda": "Cosa cambia tra le due scelte?",
		"dettaglio": "In Gestione, tra le Politiche (P). Allargare l'abitato: le case si stringono e crescono verso i campi, e per qualche anno ci si ammala di più. Emigrare: chi non trova posto parte in cerca di terra altrove; ci sono meno bocche da sfamare, ma anche meno braccia.",
		"avviso": "Villaggio affollato: nelle Politiche (P), allargare o emigrare.",
	},
	"bosco_sacro": {
		"titolo": "Bosco sacro",
		"testo": "Il sacerdote vuole un bosco che nessuno tocchi. Sarà anche una riserva: lì nessuno taglia la legna.",
		"domanda": "Cosa fa un bosco sacro?",
		"dettaglio": "In Territorio (B), si stende come un pennello sul bosco vicino al villaggio. I boscaioli lo rispettano e le famiglie non vi aprono campi. Più è grande, più il sacerdote è contento. Abbatterlo lo offende profondamente.",
		"avviso": "Bosco sacro (B): un bosco che il sacerdote vuole intatto.",
	},
	"aratro": {
		"titolo": "L'aratro",
		"testo": "Con l'abitato arriva l'aratro: i campi rendono di più e chiedono meno braccia. Quelli nuovi nascono già arati; i vecchi vanno rifatti.",
		"domanda": "Come si rifanno i campi vecchi?",
		"dettaglio": "In Gestione › Ammodernamento accendi l'Agricolo: ogni anno una parte dei campi vecchi passa all'aratro, dai più vicini al centro. È un investimento: chi rifà i campi quell'anno non raccoglie, ma poi ogni campo rifatto rende un terzo in più e chiede un quinto di braccia in meno.",
		"avviso": "Aratro (Gestione › Ammodernamento): i campi rifatti rendono di più e chiedono meno braccia.",
		"tipo": "azione",
		"passo": "Apri Gestione › Ammodernamento e accendi l'Agricolo per rifare i campi vecchi con l'aratro.",
	},
	"risemina": {
		"titolo": "La risemina",
		"testo": "Con il metallo e l'abitato si impara a ripiantare il bosco: ogni albero tagliato ne lascia uno nuovo.",
		"domanda": "Come funziona la risemina?",
		"dettaglio": "Nella scheda della legnaia (clic sulla legnaia) accendi la risemina: i boscaioli ripiantano ogni albero che tagliano, dove il terreno lo consente. Portano un quinto di tronchi in meno, ma il bosco ricresce in una sessantina d'anni e si taglia di nuovo, per sempre. Senza risemina il bosco tagliato resta radura.",
		"avviso": "Risemina (scheda della legnaia): ogni albero tagliato si ripianta e il bosco ricresce.",
		"tipo": "azione",
		"passo": "Fai clic su una legnaia e accendi la risemina: il bosco tagliato ricrescerà.",
	},
	"casali": {
		"titolo": "Casali nel contado",
		"testo": "Il villaggio è pieno: le famiglie nuove vanno a vivere nel contado, in piccoli casali vicino ai loro campi.",
		"domanda": "Come nascono i casali?",
		"dettaglio": "Nascono da soli, quando nel villaggio non c'è più posto: poche case insieme, non troppo lontane, vicino ai campi e lontano dalle terre che il fiume allaga. Si costruiscono con la legna come le altre case. Li vedi bene nella mappa Abitato e contado.",
		"avviso": "Casali: le famiglie nuove vanno a vivere nel contado.",
	},
}


static func ha(chiave: String) -> bool:
	return SCHEDE.has(chiave)


static func scheda(chiave: String) -> Dictionary:
	return SCHEDE.get(chiave, {})
