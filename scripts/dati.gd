class_name Dati
## Dati fissi di Family Business (edizione Mayfair 1989): famiglie, mafiosi, carte azione.

const FAMIGLIE := [
	{"nome": "New York Mob", "breve": "New York", "colore": Color("3a6ee0"), "modello": "newyork"},
	{"nome": "Murder Inc.", "breve": "Murder Inc.", "colore": Color("c0353a"), "modello": "murder"},
	{"nome": "Capone Mob", "breve": "Capone", "colore": Color("a9b4c2"), "modello": "capone"},
	{"nome": "Bank Robbers", "breve": "Rapinatori", "colore": Color("e07a2c"), "modello": "rapinatori"},
	{"nome": "Purple Gang", "breve": "Purple Gang", "colore": Color("9a52d6"), "modello": "purple"},
	{"nome": "Moran Gang", "breve": "Moran", "colore": Color("3aa856"), "modello": "moran"},
]

## 54 mafiosi: id = famiglia * 9 + k (stesso ordine delle immagini assets/img/mafiosi/mNN.webp)
const MAFIOSI := [
	"Albert «The Executioner» Anastasia", "Benjamin «Bugsy» Siegel", "Joseph «Joe Bananas» Bonanno", "Dutch Schultz", "Vito Genovese",
	"Charles «Lucky» Luciano", "Frank Costello", "Joe Valachi", "Meyer Lansky",
	"Abraham «Pretty» Levine", "Harry «Pittsburgh Phil» Strauss", "Albert «Allie Tick Tock» Tannenbaum", "Martin «Bugsy» Goldstein",
	"Frank «The Dasher» Abbandando", "Harry «Happy» Maione", "Abraham «Kid Twist» Reles", "Irving «Knadles» Nitzberg", "Anthony «The Duke» Maffetore",
	"Paul «The Waiter» Ricca", "Jack «Machinegun» McGurn", "Anthony «Big Tuna» Accardo", "Charlie Fischetti", "Frank «The Enforcer» Nitti",
	"Murray «The Camel» Humphries", "Jacob «Greasy Thumb» Guzik", "William «Three Fingered Jack» White", "Alphonse «Scarface» Capone",
	"George «Machine Gun» Kelly", "Kate «Ma» Barker", "Charles «Pretty Boy» Floyd", "Alvin Karpis", "Arthur «Dock» Barker",
	"Clyde Barrow", "Bonnie Parker", "«Baby Face» Nelson", "John Dillinger",
	"Joseph Massel", "Eddie Fletcher", "Peter Licavoli", "Harry Fleisher", "Louis Fleisher", "Joseph Bernstein", "Benjamin Bernstein",
	"Joseph Zerilli", "Samuel «Sammy Purple» Cohen",
	"Hymie Weiss", "Al Weinshank", "John May", "Willie Marks", "Adam Heyer", "Pete Gusenberg", "Frank Gusenberg", "James Clark",
	"George «Bugs» Moran",
]

## categorie: A attacco, S salvataggio, R risposta (si gioca fuori turno)
const CARTE := {
	"CON": {"nome": "Contratto", "cat": "A", "n": 14, "testo": "Un mafioso libero dell'avversario scelto va in fondo alla Lista nera. Risposte: Influenza di Famiglia o Potere Mafioso."},
	"CON_NP": {"nome": "Contratto (no Potere Mafioso)", "cat": "A", "n": 3, "testo": "Come il Contratto, ma si può fermare solo con Influenza di Famiglia."},
	"CON_NF": {"nome": "Contratto (no Influenza)", "cat": "A", "n": 2, "testo": "Come il Contratto, ma si può rispondere solo con Potere Mafioso."},
	"CON_NN": {"nome": "Contratto (senza risposta)", "cat": "A", "n": 1, "testo": "Come il Contratto, ma nessuna carta lo può fermare."},
	"DOP": {"nome": "Doppio Contratto", "cat": "A", "n": 3, "testo": "Due mafiosi liberi dello stesso avversario in fondo alla Lista nera. Una risposta salva solo il primo."},
	"PRI": {"nome": "Contratto Prioritario", "cat": "A", "n": 3, "testo": "Un mafioso dell'avversario va in testa alla Lista nera, contro il Muro. Risposte: Influenza o Potere Mafioso."},
	"ESE": {"nome": "Esecuzione", "cat": "A", "n": 1, "testo": "Elimina subito un mafioso di un avversario. Poi metti uno dei tuoi in fondo alla Lista nera. Nessuna risposta."},
	"MAS": {"nome": "Massacro di San Valentino", "cat": "A", "n": 1, "testo": "Elimina tutti i mafiosi della Lista nera e chiude la guerra. Nessuna risposta."},
	"DGI": {"nome": "Doppio Gioco", "cat": "A", "n": 1, "testo": "Un mafioso libero di ogni avversario va sulla Lista nera, nell'ordine che scegli. Nessuna risposta."},
	"GUE": {"nome": "Guerra di Mafia", "cat": "A", "n": 1, "testo": "Comincia la guerra: a ogni inizio turno muore il primo mafioso della Lista. Nessuna risposta."},
	"AGG": {"nome": "Agguato", "cat": "A", "n": 1, "testo": "Guerra a ritmo doppio (due morti a ogni turno), o raddoppia quella in corso. Nessuna risposta."},
	"VEN": {"nome": "Vendetta", "cat": "A", "n": 1, "testo": "Due mafiosi liberi di ogni avversario sulla Lista nera nell'ordine che scegli, e guerra a ritmo doppio. Risposta: Covo Sicuro."},
	"LAT": {"nome": "Latitanza", "cat": "S", "n": 4, "testo": "Togli un mafioso dalla Lista nera: torna libero. Risposta: Soffiata."},
	"PRO": {"nome": "Protezione della Polizia", "cat": "S", "n": 2, "testo": "Togli un mafioso dalla Lista nera: torna libero. Nessuna risposta."},
	"SOS": {"nome": "Sostituzione", "cat": "S", "n": 2, "testo": "Un mafioso della Lista nera prende il posto di un altro: libero (il primo torna libero) o già in lista (si scambiano)."},
	"INT": {"nome": "Intrigo", "cat": "S", "n": 2, "testo": "Rimetti in ordine la Lista nera come vuoi."},
	"TRE": {"nome": "Tregua", "cat": "S", "n": 1, "testo": "Ferma la guerra. Se le condizioni ci sono ancora, ne riparte una a ritmo normale."},
	"BUS": {"nome": "Bustarella", "cat": "S", "n": 1, "testo": "Tutti i mafiosi di una famiglia escono dalla Lista nera."},
	"RET": {"nome": "Retata Federale", "cat": "S", "n": 1, "testo": "Tutti i mafiosi della Lista nera tornano liberi."},
	"INF": {"nome": "Influenza di Famiglia", "cat": "R", "n": 5, "testo": "Fuori turno: annulla un Contratto o un Contratto Prioritario (del Doppio, salva il primo)."},
	"POT": {"nome": "Potere Mafioso", "cat": "R", "n": 3, "testo": "Fuori turno: ribalta un Contratto. Chi l'ha giocato mette sulla Lista uno dei suoi."},
	"SOF": {"nome": "Soffiata", "cat": "R", "n": 2, "testo": "Fuori turno: annulla una Latitanza."},
	"COV": {"nome": "Covo Sicuro", "cat": "R", "n": 1, "testo": "Fuori turno: i tuoi mafiosi non vanno sulla Lista per la Vendetta (la guerra parte lo stesso)."},
}

## quali risposte fermano quali carte
const FERMA := {
	"INF": ["CON", "CON_NP", "PRI", "DOP"],
	"POT": ["CON", "CON_NF", "PRI", "DOP"],
	"SOF": ["LAT"],
	"COV": ["VEN"],
}

static func famiglia(id: int) -> int:
	return id / 9

static func nome_carta(c: String) -> String:
	return CARTE[c]["nome"] if CARTE.has(c) else c

static func breve(id: int) -> String:
	var n: String = MAFIOSI[id]
	return n
