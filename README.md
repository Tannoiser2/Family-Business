# Family Business - versione digitale

Versione digitale in Godot 4.7 di **Family Business** (David B. Bromley, Mayfair Games 1982 e 1989): il gioco di
carte della vendetta mafiosa per 2-6 giocatori. Ognuno guida una famiglia di 9 mafiosi; con le carte azione si
mandano i mafiosi degli altri sulla Lista nera, si scatenano le guerre di mafia e si salvano i propri. Vince
l'ultima famiglia con almeno un mafioso vivo.

Si gioca nel browser: <https://tannoiser2.github.io/Family-Business/> (e nella ludoteca).

## Cosa c'è

- **Regole complete dell'edizione 1989** (quella del modulo): 54 mafiosi in 6 famiglie, 56 carte azione con tutte
  le varianti del Contratto, Doppio e Prioritario, Esecuzione, Massacro di San Valentino, Doppio Gioco, Guerra di
  Mafia, Agguato, Vendetta, Latitanza, Protezione della Polizia, Sostituzione, Intrigo, Tregua, Bustarella, Retata
  Federale e le risposte fuori turno (Influenza di Famiglia, Potere Mafioso, Soffiata, Covo Sicuro). Chi risponde
  ripesca e gioca il turno dopo; guerra automatica con 6 in Lista o con 6 o meno mafiosi in gioco; ritmo doppio;
  Tregua che riparte se ci sono ancora le condizioni. Variante per due (guerra a 5) a scelta.
- **Carte originali** dal modulo TTS, con i titoli rifatti in italiano nello stile originale
  (`tools/prepara_carte.py`); i nomi dei mafiosi restano quelli veri.
- **Tavolo 3D rotondo**: il Muro di mattoni, la Lista nera schierata contro il Muro con i numeri, le famiglie con le
  miniature Meshy (un modello per famiglia, basette del colore della famiglia), una lapide al posto di ogni morto nella zona della sua famiglia.
  Quando un mafioso muore arriva il sicario animato (rig Mixamo, animazioni di Ambush ritargettate da posa a T a posa ad A): contro il Muro falcia con il mitra PPSh, per l'Esecuzione spara con la pistola M1911; la vittima sobbalza, cade in avanti e al suo posto sorge la lapide (`tools/converti_sicario.gd`).
  Pezzi fermi con il loro orientamento, luce morbida. **Vista 2D** con le carte della Lista in fila.
  Mouse: trascina, rotella, tasto destro per ruotare/inclinare. iPad: un dito sposta, due dita zoom, rotazione
  nel verso delle dita e inclinazione.
- **Le carte sono i comandi**: si tocca la carta della mano, poi la famiglia o il mafioso bersaglio.
- **Computer** in tre livelli: simula l'effetto di ogni carta e delle possibili risposte (probabilità dalle carte
  non ancora viste), tiene da conto le risposte, colpisce il più forte e chi lo ha colpito, gioca le carte rare
  al momento giusto (consigli dei giocatori esperti in rete). Pulsante **Consiglio**.
- **Online** (link) e **TV e telefoni** (QR code): sul telefono la mano segreta, il gioco delle carte con i
  bersagli e le **risposte fuori turno** (il telefono vibra). Firebase: progetto comune della ludoteca, radice
  `familybusiness`, regola comune (stanze con mosse e registro, salvataggi personali).
- **Tutorial passo passo** in 9 lezioni su una partita vera preparata (turno, Contratto, Influenza, Doppio
  Contratto, Potere Mafioso, guerra, Latitanza), **regolamento** completo in 10 pagine con casi particolari e
  strategia, **diario**, **salvataggio** automatico (dispositivo e Firebase) e **replay finale** continuo.

## Struttura

- `scripts/dati.gd` famiglie, mafiosi, carte; `scripts/regole.gd` motore; `scripts/ia.gd` computer
- `scripts/main.gd` interfaccia; `scripts/tavolo3d.gd` e `scripts/tavolo2d.gd` il tavolo; `scripts/guida.gd`
  regolamento e tutorial; `scripts/tocco_mappa.gd` gesti con le dita; `scripts/rete.gd` ponte con la pagina web
- `assets/modelli/*.modello` miniature (GLB alleggeriti, caricati a runtime: niente compressione VRAM, vanno anche su iPad)
- `web/` pagina del gioco, ponte Firebase, pagina dei telefoni
- `tools/prepara_carte.py` carte dal modulo TTS; `tools/converti_modelli.gd` modelli Meshy (FBX) in GLB leggeri;
  `tools/costruisci_web.sh` esportazione web; `tools/controlla_glifi.py` controllo dei caratteri; `tools/foto.sh` screenshot

## Pubblicazione

Il workflow `Pubblica` parte solo a mano (Actions → Pubblica → Run workflow) oppure con un commit che contiene
`[pubblica]` nel messaggio. Alla ludoteca privata su Cloudflare pensa il repository della ludoteca.

## Prove

    godot --headless --path . --script res://tests/regole_test.gd      # regole puntuali
    godot --headless --path . --script res://tests/sim.gd -- 60 -1     # partite IA contro IA (livelli misti)
    godot --headless --path . --script res://tests/interfaccia.gd      # partite complete dall'interfaccia
    godot --headless --path . --script res://tests/lezioni.gd          # il tutorial si può completare
    python3 tools/controlla_glifi.py
