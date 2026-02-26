# Decisioni Progettuali Condivise

Questo file raccoglie solo le scelte concordate insieme, passo per passo.

## Nota metodo
- Prima produrremo lo schema ER iniziale.
- Poi produrremo lo schema ER post-ristrutturazione (coerente con requisiti operativi e implementazione).

## D01 - Granularita fattura rispetto ai negozi
- Scelta: ogni fattura e legata a un solo negozio (mono-negozio).
- Motivazione:
  - Ha senso per coerenza dei dati, perche prezzo e disponibilita dei prodotti dipendono dal singolo negozio.
  - E comodo in implementazione: semplifica regole su righe fattura, aggiornamento giacenze e logica punti/sconti.

## D02 - Modellazione righe fattura
- Scelta: riga fattura con campo `quantita` (Opzione A).
- Motivazione:
  - Evita duplicati inutili (una riga per prodotto per fattura).
  - Semplifica i calcoli di totale, sconto e punti.

## D03 - Base di calcolo punti fedelta
- Scelta: i punti si calcolano sul totale pagato (dopo eventuale sconto).
- Motivazione:
  - E aderente al requisito "per ogni Euro speso".
  - Evita di accreditare punti su importo non effettivamente pagato.

## D04 - Regola consumo punti per sconto
- Scelta: punti fissi per soglia (Opzione A).
- Mappatura:
  - 5% -> 100 punti
  - 15% -> 200 punti
  - 30% -> 300 punti
- Motivazione:
  - Rispecchia direttamente la traccia con soglie discrete.
  - Mantiene semplice e verificabile la logica DB.

## D05 - Numero sconti applicabili a una fattura
- Scelta: al massimo uno sconto per fattura.
- Motivazione:
  - La traccia parla di "eventuale sconto percentuale" al singolare.
  - Evita combinazioni complesse e riduce il rischio di incoerenze.

## D06 - Applicazione cap massimo sconto
- Scelta: prima si calcola lo sconto percentuale, poi si applica il cap a 100 euro.
- Regola: `sconto_euro = min(totale_lordo * percentuale / 100, 100)`.
- Assunzione modellistica (post-ristrutturazione): `sconto_euro` e un valore derivato, quindi non viene salvato come attributo persistente di `Fattura`.
- Motivazione:
  - Il cap richiesto e monetario, non percentuale.
  - La regola e semplice e direttamente verificabile.

## D07 - Acquisto senza tessera fedelta
- Scelta: consentito (Opzione A).
- Motivazione:
  - La traccia non impone la tessera come requisito obbligatorio di acquisto.
  - In assenza di tessera non si applicano sconti a punti e non si aggiorna saldo punti.

## D08 - Gestione eliminazione/chiusura negozio
- ER iniziale (scelta aderente alla traccia): consentire cancellazione negozio e copiare le tessere emesse in `storico_tessera`.
- ER post-ristrutturazione (scelta implementativa): usare chiusura logica del negozio, lasciando il record nel DB.
- Implementazione semplificata concordata (post): stato negozio rappresentato dal solo attributo booleano `attivo`.
- Motivazione:
  - Un negozio reale ha storici collegati (fatture, ordini, clienti) che non devono essere persi.
  - La chiusura logica protegge integrita referenziale e conservazione dati storici/fiscali.

## D09 - Momento aggiornamento disponibilita fornitore
- Scelta: decremento immediato all'inserimento ordine (Opzione A).
- Motivazione:
  - E coerente con il requisito "in seguito ad un ordine".
  - Mantiene sempre allineata la disponibilita residua lato fornitore.

## D10 - Tie-break tra fornitori con stesso costo minimo
- Scelta: in caso di parita si seleziona la P.IVA minore (Opzione A).
- Motivazione:
  - La scelta e deterministica e ripetibile.
  - Semplifica test e debugging della logica automatica di selezione.

## D11 - Ordine multi-prodotto e fornitore (ER iniziale)
- Scelta: in ER iniziale l'ordine e multi-prodotto con fornitore unico in testata.
- Motivazione:
  - Modello iniziale piu diretto e facile da leggere.
  - Utile come base per mostrare i limiti funzionali prima della ristrutturazione.

## D11-R - Ordine multi-prodotto e fornitore (post-ristrutturazione)
- Scelta: eliminare la `RichiestaOrdine` come entita di modello e mantenere `OrdineFornitore` vincolato a un solo fornitore (`PRESSO` N:1).
- Operazione multi-prodotto implementata via procedura DB:
  - la UI invia un elenco di righe (prodotto, quantita);
  - la procedura PL/pgSQL sceglie per ogni riga il fornitore piu economico con disponibilita sufficiente;
  - le righe vengono raggruppate per fornitore selezionato;
  - il DB crea uno o piu `OrdineFornitore` (uno per fornitore coinvolto) e inserisce le righe in `Contiene` con `costo_unitario_applicato` snapshot.
- Regola transazionale:
  - esecuzione atomica in un'unica transazione;
  - se anche una sola riga non e soddisfacibile, l'intera operazione fallisce e non viene creato alcun ordine.
- Motivazione:
  - Mantiene il modello ER/logico semplice (ordine sempre mono-fornitore) senza perdere il caso d'uso UI multi-prodotto.
  - Aderisce meglio al criterio di economicita per singolo prodotto/quantita.
  - Centralizza la business logic nel DB; il PHP invoca la procedura e mostra l'esito.

## D12 - Data di consegna ordine
- Scelta: obbligatoria al momento dell'inserimento ordine.
- Motivazione:
  - La traccia richiede di tenere traccia della data di consegna per ogni ordine.
  - Rendendola obbligatoria evitiamo ordini incompleti e semplifichiamo controlli/report.

## D13 - Prezzo in fattura: snapshot vs live
- Scelta: snapshot del prezzo al momento dell'acquisto.
- Motivazione:
  - Il manager deve poter aggiornare il prezzo di listino nel tempo.
  - Per mantenere corretto lo storico fatture, ogni riga deve conservare il prezzo applicato al checkout.
- Regola: `riga_fattura` include `prezzo_unitario_applicato`.

## D14-R - Rifornimento e disponibilita negozio (post-ristrutturazione)
- Scelta: l'ordine non incrementa subito la disponibilita del negozio; l'incremento avviene solo alla consegna.
- Motivazione:
  - Evita vendite su merce non ancora arrivata.
  - Mantiene coerenza temporale tra ordine emesso e stock realmente disponibile.

## D15-R - Stato ordine fornitore (post-ristrutturazione)
- Scelta: introdurre stato ordine (`EMESSO`, `CONSEGNATO`) e conferma di ricezione da manager.
- Regola operativa:
  - In inserimento ordine (anche quando generato dalla procedura multi-prodotto): stato `EMESSO`, impegno disponibilita fornitore.
  - In conferma consegna: passaggio a `CONSEGNATO` e incremento stock negozio.
  - Assunzione di semplicita concordata: consegne sempre puntuali, quindi usiamo un'unica `data_consegna` (senza distinzione prevista/effettiva).
- Motivazione:
  - Modello semplice ma robusto per gestire il ciclo reale dell'ordine.

## D16 - Utenti e responsabilita (ER iniziale)
- Scelta: entita unica `Utente` con attributo `ruolo`.
- Motivazione:
  - Modello iniziale piu semplice da leggere.
  - Permette di avviare rapidamente i flussi login/cambio password.
- Limite noto:
  - Le FK da negozio/fattura/tessera verso `Utente` richiedono controlli extra sul ruolo.

## D16-R - Utenti e responsabilita (post-ristrutturazione)
- Scelta: gerarchia concettuale `Utente` -> `Manager`, `Cliente`, poi mappata in relazionale con tabelle separate collegate.
- Regola:
  - `Manager` gestisce `Negozio` con cardinalita 1:1 e partecipazione totale su entrambi i lati.
  - `Fattura` e `Tessera` riferiscono `Cliente`.
- Motivazione:
  - Separa chiaramente responsabilita di dominio.
  - Evita controlli ripetuti sul ruolo ad ogni inserimento.

## D16-R.1 - Come evitiamo il problema nel relazionale
- Obiettivo: evitare controlli extra ad ogni inserimento per verificare il ruolo corretto della FK.
- Mappatura relazionale adottata:
  - `utente(id_utente PK, username, password_hash, ...)`
  - `manager(id_utente PK/FK -> utente.id_utente, ...)`
  - `cliente(id_utente PK/FK -> utente.id_utente, cf UNIQUE, ...)`
  - `negozio(..., id_manager UNIQUE NOT NULL FK -> manager.id_utente)`
  - `fattura(..., id_cliente FK -> cliente.id_utente)`
  - `tessera(..., id_cliente FK -> cliente.id_utente)`
- Effetto:
  - Un negozio puo referenziare solo manager validi e ogni manager puo essere associato ad al massimo un negozio.
  - Fattura e tessera possono referenziare solo clienti validi.
  - Il controllo del "tipo utente" e incorporato nella struttura delle FK, non demandato a trigger ripetuti su tutte le tabelle applicative.

## D16-R.2 - Perche non tabella unica e perche non due entita totalmente separate
- Perche non tabella unica `utente(..., ruolo)`:
  - Le FK applicative (`negozio`, `fattura`, `tessera`) punterebbero tutte a `utente`, quindi servirebbero controlli aggiuntivi sul ruolo in inserimento/aggiornamento.
  - Aumenta il rischio di errori logici (es. negozio associato a un utente non manager).
- Perche non solo `manager` e `cliente` separate senza supertipo `utente`:
  - Si duplicano credenziali e logica di autenticazione (username/password/email/telefono e cambio password in due tabelle).
  - Diventa piu complesso garantire username univoco globale tra ruoli.
- Scelta di compromesso (adottata):
  - `utente` come supertipo per autenticazione comune.
  - `manager` e `cliente` come sottotipi per responsabilita di dominio e FK tipizzate.

## D16-R.3 - Chiave primaria di UTENTE: id tecnico vs email
- Opzioni:
  - O1: usare `email` come PK naturale.
  - O2: usare `id_utente` come PK tecnica e `email` come `UNIQUE`.
- Scelta: O2.
- Motivazione:
  - L'email e un dato applicativo che puo cambiare nel tempo, mentre la PK deve restare stabile.
  - Con `id_utente` evitiamo aggiornamenti a cascata su molte FK quando cambia email.
  - Manteniamo comunque unicita dell'email tramite vincolo `UNIQUE`.

## D17 - Vista clienti con saldo punti superiore a 300
- Scelta: vista standard (`CREATE VIEW`), non materializzata.
- Motivazione:
  - Il requisito chiede un elenco aggiornato dei clienti sopra soglia.
  - La vista standard e piu semplice da mantenere e non richiede refresh espliciti.
- Nota:
  - Questa scelta riguarda il livello logico/implementativo DB (query/report), non introduce nuove entita nello schema ER.

## D18 - Storico tessere nel post-ristrutturazione
- Scelta: nel post-ristrutturazione non introduciamo una tabella `StoricoTessera`.
- Motivazione:
  - Con chiusura logica del negozio, le tessere restano nel DB e lo storico e ricostruibile.
  - Evitiamo ridondanza e mantenimento di dati duplicati.
- Implementazione prevista:
  - Vista o funzione (DB-side) che restituisce la lista tessere per negozio chiuso filtrando su `Negozio.attivo=false`.

## D19 - Tessera di cliente quando chiude il negozio emittente
- Scelta: la tessera resta valida anche se il negozio emittente viene chiuso logicamente.
- Motivazione:
  - Coerente con l'idea di tessera fedelta della catena (beneficio al cliente indipendente dalla chiusura di un singolo negozio).
  - Mantiene lo storico: il negozio emittente resta memorizzato e consultabile anche se chiuso.
- Alternative scartate:
  - Migrazione automatica a un altro negozio: richiede una regola extra (quale negozio scegliere) e altera il dato storico dell'emittente.
  - Disattivazione tessera: introduce nuove regole non richieste dalla traccia e peggiora l'usabilita per il cliente.

## D20 - Stato login Web senza sessioni
- Scelta: gestione stato via `GET/POST`, senza `$_SESSION`.
- Regole pratiche:
  - Il client non invia mai il ruolo: il ruolo viene sempre letto dal DB a partire dal login.
  - Le operazioni che modificano dati richiedono riautenticazione: si inviano `login` e `password` via `POST` e il DB valida le credenziali prima di eseguire (DB-first).
- Motivazione:
  - Rispetta il vincolo "no sessioni" e mantiene una separazione chiara tra UI e regole DB.
  - Riduce il rischio di manomissione di parametri (senza un segreto server-side, l'unico modo e richiedere la password per le operazioni sensibili).

## D21 - Password hashing
- Scelta desiderata: hashing nel DB usando `pgcrypto`.
- Nota perimetro:
  - `pgcrypto` richiede `CREATE EXTENSION`, quindi e una estensione PostgreSQL.
- Decisione: **ECCEZIONE UNICA** al vincolo "no estensioni":
  - autorizzato solo `CREATE EXTENSION pgcrypto` per hashing password.
  - nessun'altra estensione verra usata nel progetto.
- Fallback (se necessario): hashing DB con `md5(...)`.

## D22 - Punti fedelta: catena vs negozio emittente
- Scelta: punti e sconti sono di catena (usabili indipendentemente dal negozio emittente).
- Motivazione:
  - La traccia parla di tessera fedelta del cliente nella catena, non vincola l'uso al solo negozio emittente.
  - Decisione importante perche influenza: applicazione sconti, aggiornamento punti e gestione chiusura negozi.

## D23 - Arrotondamenti importi e punti
- Scelta:
  - importi monetari a 2 cifre decimali.
  - punti accreditati come `floor(totale_pagato)` (euro interi effettivamente spesi).

## D24 - Momento aggiornamento saldo punti
- Scelta: Opzione A, aggiornare punti solo alla chiusura/conferma della fattura (quando il cliente paga).
- Motivazione:
  - "Per ogni Euro speso" implica pagamento effettivo, non variazioni di un carrello/fattura aperta.
  - Evita doppi conteggi e riallineamenti complessi su modifiche delle righe prima della conferma.
