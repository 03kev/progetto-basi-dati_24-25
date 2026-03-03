## Progettazione concettuale

La specifica proposta nel progetto è volutamente parziale e potenzialmente ambigua; per questo motivo il lavoro è stato impostato con un processo esplicito di analisi dei requisiti, valutazione di alternative progettuali e motivazione delle scelte adottate, con particolare attenzione alla coerenza tra modello concettuale, schema logico e implementazione.

#### Modello ER iniziale

![ER project_c](/Users/kevinmuka/Desktop/progetto_basi/Modello%20ER/Pre%20ristrutturazione/ER%20project_c.jpg)

Nel modello ER pre-ristrutturazione sono state adottate scelte orientate alla semplicità iniziale del dominio, mantenendo però tracciati i principali vincoli richiesti dalla specifica.

- In primo luogo, ogni fattura è stata vincolata a un solo negozio, poiché prezzo e disponibilità dei prodotti dipendono dal singolo punto vendita. Questa scelta evita incoerenze nei dati di vendita e semplifica la gestione dei totali (A livello logico, in caso di cancellazione fisica anagrafica, il riferimento può essere posto a NULL (policy SET NULL) per preservare il documento storico).

- Le righe di acquisto sono modellate tramite una relazione di dettaglio con attributo quantità, così da evitare duplicazioni e rendere più robusti i calcoli economici. Inoltre, per ogni riga fattura viene memorizzato il prezzo unitario applicato, in modo che lo storico delle fatture resti invariato anche in presenza di futuri cambi di listino e di prezzi.

- Per rispettare il requisito sul mantenimento storico, nel pre-ristrutturazione è stata inserita l’entità StoricoTessera, collegata alla cancellazione del negozio emittente.

- Dal punto di vista utenti, nel modello iniziale è stata adottata un’unica entità Utente con attributo ruolo (manager/cliente), soluzione utile per una prima rappresentazione compatta del dominio.

Altre scelte progettuali che sono state fatte sono:

- I punti/sconti della tessera sono considerati "di catena", quindi utilizzabili anche in negozi diversi da quello emittente.
- Ogni ordine a fornitore è mono-fornitore e l’input multi-prodotto lato UI viene poi gestito da logica DB. Stesso concetto viene applicato per gli acquisti dei clienti.



#### Modello ER post ristrutturazione

Il modello pre-ristrutturazione è utile come base iniziale, ma presenta alcune criticità che motivano il passaggio al modello ristrutturato.

1. Vincoli di ruolo non pienamente esprimibili nel solo ER  
    Con l’entità unica `Utente(ruolo)`, i vincoli "solo manager gestisce negozio" e "solo cliente acquista/possiede tessera" non sono garantiti strutturalmente dal modello concettuale e richiedono controlli aggiuntivi a livello logico/implementativo (le FK verso `Negozio`, `Tessera` o `Fattura` richiedono infatti il controllo del ruolo).
2. Gestione dello storico tessere legata alla cancellazione fisica  
    La presenza di `StoricoTessera` nel pre risponde al requisito, ma introduce duplicazione informativa e una logica legata all’eliminazione del negozio che può essere migliorata con una modellazione più robusta nel post.
3. Eliminazione negozio e rischio di inconsistenza storica  
    La cancellazione fisica del negozio può compromettere la consistenza dei dati storici collegati (in particolare fatture e riferimenti fiscali), che devono rimanere consultabili. Anche mantenendo `StoricoTessera`, il problema non è risolto in modo generale per tutte le entità dipendenti dal negozio.
4. Coerenza temporale delle disponibilità  
    Nel modello pre-ristrutturazione non è esplicitamente separato il momento di emissione dell’ordine dal momento di consegna della merce. Questo può generare incoerenze tra disponibilità presso il fornitore (impegnata all’ordine) e disponibilità effettiva nel negozio (aggiornabile solo alla consegna).

![ER project_c](/Users/kevinmuka/Desktop/progetto_basi/Modello%20ER/Post%20ristrutturazione/ER%20project_c.jpg)

Per superare le criticità del modello iniziale, nel post-ristrutturazione sono state adottate le seguenti scelte:

1. Specializzazione di Utente in Cliente e Manager  
   L’entità `Utente` è stata ristrutturata in una gerarchia con sottotipi `Cliente` e `Manager`, così da separare chiaramente i ruoli applicativi e rendere il modello concettuale più aderente alle responsabilità del dominio.
2. Relazione biunivoca Manager–Negozio  
   La gestione del negozio è modellata con cardinalità 1:1, assumendo che ogni negozio abbia un solo manager responsabile e che ogni manager gestisca un solo negozio.
3. Chiusura logica del negozio  
   Invece della cancellazione fisica, il negozio viene mantenuto nel DB con stato `attivo/non attivo`. Questa scelta preserva la consistenza dei dati storici collegati (fatture, ordini, tessere emesse).
4. Eliminazione di StoricoTessera nel post  
   Con la chiusura logica, la tabella di storico separata non è più necessaria: le informazioni restano interrogabili direttamente sui dati correnti, evitando duplicazione informativa. Inoltre, è stata adottata la scelta di mantenere le tessere emesse da negozi chiusi ancora attive.
5. Coerenza temporale delle disponibilità  
   È introdotto lo stato dell’ordine (`EMESSO`/`CONSEGNATO`) per distinguere il momento di impegno della disponibilità del fornitore dal momento di effettivo arrivo merce nel negozio, evitando incoerenze sullo stock vendibile.

###### Gerarchia

In CLIENTE e MANAGER la chiave è utente_id (PK e FK verso [UTENTE.id](app://-/index.html?hostId=local#)); i due sottotipi sono disgiunti, quindi lo stesso UTENTE non può appartenere a entrambi contemporaneamente.

<img src="/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226235527140.png" alt="image-20260226235527140" style="zoom:50%;" />

> È stata valutata anche l’alternativa con due entità totalmente separate (`Manager` e `Cliente`), ma è stata scartata perché avrebbe duplicato attributi e logica comuni (soprattutto autenticazione e gestione credenziali), aumentando il rischio di incoerenze.
> Per questo è stato adottato un supertipo Utente con sottotipi Manager e Cliente, che mantiene separati i ruoli senza duplicare i dati condivisi.
>
> Nel modello ristrutturato abbiamo scelto `id_utente` come PK perché è una chiave stabile e non dipende da dati modificabili. L’email può cambiare; se fosse PK, ogni modifica richiederebbe aggiornamenti a cascata su tutte le FK collegate, aumentando complessità e rischio di incoerenze.

###### Richiesta ordine

<img src="/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226114303463.png" alt="image-20260226114303463" style="zoom:15%;" />

Nel post-ristrutturazione è stata valutata una soluzione con entità `RICHIESTA_ORDINE` (con `RIGA_RICHIESTA`) che, dopo l’inserimento multi-prodotto, generava uno o più `ORDINE_FORNITORE` (mono-fornitore tramite `PRESSO`).

La soluzione è stata poi scartata perché aggiunge complessità non necessaria: più entità, più vincoli, logica duplicata tra richiesta e ordine effettivo, e gestione più pesante di coerenza/stati.

È stata quindi adottata una soluzione più semplice: mantenere solo `ORDINE_FORNITORE` mono-fornitore (come prima) e gestire il caso multi-prodotto con una procedura PL/pgSQL che seleziona il fornitore migliore per ogni riga, raggruppa per fornitore e crea automaticamente gli ordini.



****

## Progettazione logica

A partire dallo schema ER post-ristrutturazione, è stata effettuata la traduzione nel modello relazionale con l’obiettivo di preservare cardinalità, vincoli di integrità e scelte progettuali concordate nella fase concettuale.

In questa fase sono state definite:
- le relazioni (tabelle) con rispettive chiavi primarie;
- le chiavi esterne per rappresentare le associazioni tra entità;
- i vincoli di dominio e di coerenza (unicità, obbligatorietà, controlli sui valori);
- le assunzioni implementative necessarie per i vincoli non esprimibili completamente nel solo ER.

Particolare attenzione è stata dedicata ai punti critici emersi nella fase concettuale: separazione dei ruoli utente (`Utente`/`Cliente`/`Manager`), gestione biunivoca manager-negozio, ordine fornitore mono-fornitore, coerenza delle disponibilità e conservazione dello storico tramite chiusura logica del negozio.

```sql
CREATE TABLE utente (
  id SERIAL PRIMARY KEY,
  nome VARCHAR(50) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash TEXT NOT NULL
);

CREATE TABLE cliente (
  id INTEGER PRIMARY KEY
     REFERENCES utente(id) ON UPDATE CASCADE ON DELETE CASCADE,
  codice_fiscale VARCHAR(16) NOT NULL UNIQUE,
  CHECK (char_length(codice_fiscale) = 16)
);

CREATE TABLE manager (
  id INTEGER PRIMARY KEY
     REFERENCES utente(id) ON UPDATE CASCADE ON DELETE CASCADE,
  telefono VARCHAR(20)
);

CREATE TABLE negozio (
  id SERIAL PRIMARY KEY,
  indirizzo TEXT NOT NULL,
  orario TEXT,
  attivo BOOLEAN NOT NULL DEFAULT TRUE,
  id_manager INTEGER NOT NULL UNIQUE
            REFERENCES manager(id) ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE prodotto (
  id SERIAL PRIMARY KEY,
  nome VARCHAR(50) NOT NULL,
  descrizione TEXT,
  immagine_url TEXT
);

CREATE TABLE fornitore (
  p_iva VARCHAR(11) PRIMARY KEY,
  nome VARCHAR(50) NOT NULL,
  indirizzo TEXT NOT NULL,
  CHECK (char_length(p_iva) = 11)
);
```

****

```sql
CREATE TABLE tessera (
  id SERIAL PRIMARY KEY,
  id_cliente INTEGER NOT NULL UNIQUE
            REFERENCES cliente(id) ON UPDATE CASCADE ON DELETE CASCADE,
  id_negozio INTEGER NOT NULL
            REFERENCES negozio(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  data_richiesta DATE NOT NULL CHECK (data_richiesta <= CURRENT_DATE),
  saldo_punti INTEGER NOT NULL DEFAULT 0 CHECK (saldo_punti >= 0)
);

CREATE TABLE vende (
  id_negozio INTEGER NOT NULL
            REFERENCES negozio(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  id_prodotto INTEGER NOT NULL
            REFERENCES prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  prezzo NUMERIC(12,2) NOT NULL CHECK (prezzo >= 0),
  quantita INTEGER NOT NULL DEFAULT 0 CHECK (quantita >= 0),
  PRIMARY KEY (id_negozio, id_prodotto)
);

CREATE TABLE fornisce (
  p_iva VARCHAR(11) NOT NULL
       REFERENCES fornitore(p_iva) ON UPDATE CASCADE ON DELETE RESTRICT,
  id_prodotto INTEGER NOT NULL
       REFERENCES prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  prezzo_unitario NUMERIC(12,2) NOT NULL CHECK (prezzo_unitario >= 0),
  quantita_disponibile INTEGER NOT NULL DEFAULT 0 CHECK (quantita_disponibile >= 0),
  PRIMARY KEY (p_iva, id_prodotto)
);

CREATE TABLE fattura (
  id SERIAL PRIMARY KEY,
  id_cliente INTEGER
            REFERENCES cliente(id) ON UPDATE CASCADE ON DELETE SET NULL,
  id_negozio INTEGER
            REFERENCES negozio(id) ON UPDATE CASCADE ON DELETE SET NULL,

  data_emissione DATE NOT NULL,

  sconto_percentuale SMALLINT NOT NULL DEFAULT 0
                    CHECK (sconto_percentuale IN (0,5,15,30)),
  punti_usati INTEGER NOT NULL DEFAULT 0,

  totale_lordo NUMERIC(12,2) NOT NULL CHECK (totale_lordo >= 0),
  totale_pagato NUMERIC(12,2) NOT NULL CHECK (totale_pagato >= 0),

  CHECK (totale_pagato <= totale_lordo),
  CHECK (totale_lordo - totale_pagato <= 100.00)
);

CREATE TABLE comprato (
  id_fattura INTEGER NOT NULL
            REFERENCES fattura(id) ON UPDATE CASCADE ON DELETE CASCADE,
  id_prodotto INTEGER NOT NULL
            REFERENCES prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT,

  quantita INTEGER NOT NULL CHECK (quantita > 0),
  prezzo_unitario NUMERIC(12,2) NOT NULL CHECK (prezzo_unitario >= 0),

  PRIMARY KEY (id_fattura, id_prodotto)
);
```

****

```sql
CREATE TABLE ordine_fornitore (
  id SERIAL PRIMARY KEY,
  id_negozio INTEGER
            REFERENCES negozio(id) ON UPDATE CASCADE ON DELETE SET NULL,
  p_iva VARCHAR(11)
       REFERENCES fornitore(p_iva) ON UPDATE CASCADE ON DELETE SET NULL,

  data_consegna DATE NOT NULL,
  stato VARCHAR(12) NOT NULL DEFAULT 'EMESSO'
       CHECK (stato IN ('EMESSO','CONSEGNATO'))
);

CREATE TABLE contiene (
  id_ordine INTEGER NOT NULL
           REFERENCES ordine_fornitore(id) ON UPDATE CASCADE ON DELETE CASCADE,
  id_prodotto INTEGER NOT NULL
           REFERENCES prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT,

  quantita INTEGER NOT NULL CHECK (quantita > 0),
  prezzo_unitario NUMERIC(12,2) NOT NULL CHECK (prezzo_unitario >= 0),

  PRIMARY KEY (id_ordine, id_prodotto)
);
```



Nella progettazione logica sono stati introdotti vincoli di integrità che distinguono tra

- vincoli esprimibili direttamente in DDL (PK, FK, UNIQUE, CHECK)
- vincoli che, per natura, richiedono logica procedurale nel DB (trigger e funzioni PL/pgSQL), perché coinvolgono più tabelle o dipendono da eventi (inserimento/modifica/cambio stato).

##### Vincoli dichiarativi (DDL)

 La gerarchia `UTENTE–CLIENTE/MANAGER` è modellata con PK condivisa: le tabelle `CLIENTE` e `MANAGER` hanno come chiave primaria la stessa chiave di `UTENTE` e la referenziano tramite FK, garantendo la corrispondenza 1:1 tra sottotipo e supertipo. La relazione `GESTISCE` è resa 1:1 imponendo in `NEGOZIO` un riferimento a `MANAGER` con vincolo `UNIQUE`, così un manager non può essere associato a più negozi e ogni negozio ha al più un manager. Per `TESSERA` si impone “al più una tessera per cliente” con UNIQUE su `id_cliente`. Le relazioni many-to-many con attributi (`VENDE` e `FORNISCE`) sono realizzate con PK composta sulle coppie `(negozio, prodotto)` e `(fornitore, prodotto)` per evitare duplicazioni e garantire un’unica riga per coppia. Inoltre, tramite `CHECK` si impongono vincoli di dominio su quantità non negative, percentuali di sconto ammesse e vincolo sul cap massimo di 100€ sullo sconto in valore assoluto.

###### Politiche ON UPDATE / ON DELETE

La progettazione logica adotta una regola: `CASCADE` solo per componenti prive di significato autonomo (righe di documento); `SET NULL` solo sui riferimenti di intestazione dei documenti per consentire la cancellazione di anagrafiche/account senza perdere i documenti; `RESTRICT` su legami che devono restare stabili (tessera e tabelle di associazione), evitando orfani sulle righe e preservando la semantica dei vincoli.

- È usato `ON DELETE CASCADE` sulle tabelle riga (`COMPRATO → FATTURA`, `CONTIENE → ORDINE_FORNITORE`) perché le righe non hanno senso senza il documento padre.
- È usato `ON DELETE SET NULL` sui riferimenti di intestazione dei documenti (`FATTURA → CLIENTE/NEGOZIO`, `ORDINE_FORNITORE → NEGOZIO/FORNITORE`): la cancellazione dell’anagrafica mantiene il documento storico, ma rende nullo il riferimento (“`cliente/negozio/fornitore` eliminato”).
- È usato `ON DELETE RESTRICT` su vincoli che non devono essere spezzati: in particolare su `TESSERA → NEGOZIO` (negozio emittente) e sulle tabelle di associazione (`VENDE`, `FORNISCE`), così da non introdurre associazioni o disponibilità incoerenti tramite cancellazioni a cascata.
- Per `TESSERA → CLIENTE` è usato `ON DELETE CASCADE`: eliminando un cliente si elimina anche l’eventuale tessera, che non ha significato senza il titolare.
- La “chiusura logica” del negozio tramite attributo attivo resta il meccanismo operativo preferito; tuttavia, nel caso di cancellazioni fisiche, la politica sopra garantisce la preservazione dei documenti e la coerenza delle componenti strutturali (righe e associazioni).

In particolare, non adottiamo `ON DELETE CASCADE` sulle tabelle di associazione `VENDE` e `FORNISCE` (negozio-prodotto, fornitore-prodotto): un cascade su queste tabelle renderebbe la cancellazione di un `negozio/prodotto/fornitore` un’operazione distruttiva, perché eliminerebbe automaticamente anche prezzi, disponibilità e cataloghi collegati, con perdita di informazioni utili e potenziali incoerenze rispetto al modello di chiusura logica (negozio disattivato e non cancellato). Per questo imponiamo `ON DELETE RESTRICT` sulle associazioni, così le anagrafiche non possono essere eliminate “trascinandosi dietro” stock e listini.

##### Vincoli non esprimibili in DDL e gestiti con trigger/funzioni

- Alcuni vincoli richiedono logica nel DB perché coinvolgono più tabelle o perché dipendono da eventi (INSERT/UPDATE/cambio stato). In particolare:

    

    - Documenti non vuoti: ogni `FATTURA` deve avere almeno una riga in `COMPRATO` e ogni `ORDINE_FORNITORE` almeno una riga in `CONTIENE` (verifica in fase di finalizzazione/chiusura del documento).
    - Totali e sconto: `totale_lordo` e `totale_pagato` devono essere coerenti con le righe `COMPRATO`, con `sconto_percentuale` e con il vincolo di cap massimo a 100€ sullo sconto in valore assoluto.
    - Punti tessera: maturazione punti (1 punto per Euro speso) alla chiusura della fattura, aggiornamento atomico del `saldo_punti` e decurtazione dei punti utilizzati in caso di applicazione dello sconto.
    - Coerenza ordine-catalogo: ogni riga `CONTIENE` deve essere compatibile con il catalogo del fornitore associato all’ordine (`FORNISCE`), e `prezzo_unitario` in `CONTIENE` è uno snapshot del costo applicato al momento dell’ordine.
    - Stati e disponibilità: la transizione di stato è unidirezionale` EMESSO → CONSEGNATO`; all’emissione si decrementa la disponibilità del fornitore (`FORNISCE`), mentre solo alla consegna si incrementa la disponibilità.



## Extra schema

### Funzioni

###### Selezione fornitori e rifornimenti

- `fn_fornitori_disponibili(id_prodotto INT, quantita INT) RETURNS TABLE(...)`

    Elenca i fornitori che possono soddisfare la quantità richiesta per il prodotto (filtra per disponibilità), includendo prezzo unitario e disponibilità.

- `fn_fornitore_migliore(id_prodotto INT, quantita INT) RETURNS VARCHAR(11)`

    Seleziona il fornitore ottimale (prezzo minimo tra quelli con disponibilità sufficiente; tie-break deterministico su P.IVA).

- `fn_prodotti_non_forniti_da(piva VARCHAR(11)) RETURNS TABLE(...)`

    Restituisce i prodotti che non sono ancora presenti nel catalogo (fornisce) del fornitore indicato.

###### Sconti e punti fedeltà

- `fn_sconto_da_punti(saldo_punti INT) RETURNS SMALLINT`

    Converte il saldo punti in percentuale di sconto ammessa (0/5/15/30) secondo le soglie del progetto.

- `fn_punti_da_totale(totale_pagato NUMERIC) RETURNS INT`

    Calcola i punti maturati a partire dall’importo pagato (1 punto per ogni Euro speso, con arrotondamento per difetto).

- `fn_sconto_da_cliente(id_cliente INT) RETURNS SMALLINT`

    Determina lo sconto ottenibile dal cliente leggendo il saldo punti e applicando `fn_sconto_da_punti.`

- `fn_sconti_disponibili_cliente(id_cliente INT) RETURNS TABLE(...)`

    Elenca le opzioni di sconto effettivamente selezionabili dal cliente (es. 0, 100→5, 200→15, 300→30 in base al saldo).

###### Tessera fedeltà

- `fn_cliente_ha_tessera(id_cliente INT) RETURNS BOOLEAN`

    Verifica se il cliente possiede una tessera (esistenza del record in tessera).

- `fn_tessera_cliente(id_cliente INT) RETURNS TABLE(...)`

    Restituisce i dati della tessera del cliente (id tessera, negozio emittente, data richiesta, saldo punti).

- `fn_saldo_punti_cliente(id_cliente INT) RETURNS INT`

    Restituisce il saldo punti del cliente (0 se non ha tessera).

###### Autenticazione

- `fn_login_utente(email VARCHAR, password TEXT) RETURNS INT`

    Verifica le credenziali e ritorna l’id dell’utente se valide (altrimenti NULL/nessun record).

- `fn_login_cliente(email VARCHAR, password TEXT) RETURNS INT`

    Login come cliente: verifica credenziali e appartenenza al sottotipo cliente, ritorna l’id cliente.

- `fn_login_manager(email VARCHAR, password TEXT) RETURNS INT`

    Login come manager: verifica credenziali e appartenenza al sottotipo manager, ritorna l’id manager.

###### Report e consultazione (ordini/fatture)

- `fn_ordini_fornitore(piva VARCHAR(11)) RETURNS TABLE(...)`

    Restituisce l’elenco degli ordini effettuati presso un fornitore, includendo stato e totale (calcolato dalle righe).

- `fn_ordini_fornitore_attivi(piva VARCHAR(11), data_rif DATE) RETURNS TABLE(...)`

    Restituisce gli ordini “attivi” del fornitore rispetto a una data di riferimento (tipicamente non consegnati / non scaduti).

- `fn_ordini_fornitore_storico(piva VARCHAR(11), data_rif DATE) RETURNS TABLE(...)`

    Restituisce gli ordini “storici” del fornitore rispetto a una data di riferimento (tipicamente consegnati / antecedenti).

- `fn_ordini_negozio(id_negozio INT) RETURNS TABLE(...)`

    Elenca gli ordini emessi da un negozio verso i fornitori, con stato e totale.

- `fn_fatture_negozio(id_negozio INT) RETURNS TABLE(...)`

    Elenca le fatture emesse da un negozio, includendo dati principali e importi.
    
- `fn_fatture_cliente(id_cliente INT) RETURNS TABLE(...)`

    Restituisce l’elenco delle fatture associate a un cliente, ordinate dalla più recente (data e id decrescente), includendo sconto, punti usati e importi.
    
- `fn_righe_fattura(id_fattura INT) RETURNS TABLE(...)`

    Restituisce le righe di dettaglio di una fattura (prodotti acquistati), includendo nome prodotto, quantità, prezzo unitario e subtotale calcolato per riga.



### Procedure

###### Checkout, fatture, punti

- `sp_checkout_multi_negozio(id_cliente INT, righe tp_riga_checkout[], punti_da_usare INT DEFAULT 0)`

    Checkout DB-first: spezza un carrello multi-negozio in più fatture (una per negozio), inserisce le righe e finalizza ogni fattura applicando (se fornito) lo sconto scelto tramite punti.

- `sp_finalizza_fattura(id_fattura INT, punti_da_usare INT)`

    Finalizza la fattura: controlla non-vuota, calcola totali, applica sconto coerente con i punti scelti (cap 100€), aggiorna saldo punti tessera e scala lo stock in vende.

###### Ordini a fornitori e rifornimenti

- `sp_crea_ordini_multi_prodotto(id_negozio INT, righe tp_riga_ordine[])`

    Rifornimento DB-first: seleziona il fornitore più economico con disponibilità sufficiente per ciascun prodotto, raggruppa per fornitore e crea uno o più ordini mono-fornitore con righe contiene (atomica).

- `sp_conferma_consegna_ordine(id_ordine INT)`

    Consegna ordine: transizione a CONSEGNATO e applicazione degli effetti di consegna (incremento stock in vende), prevenendo doppie consegne.

###### Autenticazione / credenziali

- `sp_cambia_password_utente(id_utente INT, password_attuale TEXT, password_nuova TEXT)`

    Cambio password con verifica della credenziale attuale e aggiornamento dell’hash.

###### Gestione utenti (cliente/manager)

- `sp_crea_cliente(nome TEXT, email VARCHAR, password_plain TEXT, codice_fiscale VARCHAR(16))`

    Crea un utente e il sottotipo cliente.

- `sp_aggiorna_cliente(id_cliente INT, nome TEXT, email VARCHAR, codice_fiscale VARCHAR(16))`

    Aggiorna i dati del cliente.

- `sp_elimina_cliente(id_cliente INT)`

    Elimina il cliente (tessera in cascata; documenti preservati con intestazioni SET NULL secondo policy).

- `sp_crea_manager(nome TEXT, email VARCHAR, password_plain TEXT, telefono VARCHAR)`

    Crea un utente e il sottotipo manager.

- `sp_aggiorna_manager(id_manager INT, nome TEXT, email VARCHAR, telefono VARCHAR)`

    Aggiorna i dati del manager.

###### Gestione negozi

- `sp_crea_negozio(indirizzo TEXT, orario TEXT, id_manager INT)`

    Crea un negozio assegnandolo a un manager (rispetta vincolo 1:1).

- `sp_imposta_stato_negozio(id_negozio INT, attivo BOOLEAN)`

    Attiva/disattiva un negozio (chiusura logica).

- `sp_aggiorna_negozio(id_negozio INT, indirizzo TEXT, orario TEXT)`

    Aggiorna i dati anagrafici di un negozio (indirizzo e orario). Valida la presenza dei parametri obbligatori e solleva eccezione se il negozio non esiste.

###### Cataloghi e disponibilità

- `sp_crea_prodotto(nome TEXT, descrizione TEXT, immagine_url TEXT)`

    Inserisce un nuovo prodotto.

- `sp_aggiorna_prodotto(id_prodotto INT, nome TEXT, descrizione TEXT, immagine_url TEXT)`

    Aggiorna un prodotto.

- `sp_imposta_listino_negozio(id_negozio INT, id_prodotto INT, prezzo NUMERIC, quantita_delta INT)`

    Inserisce/aggiorna vende: imposta prezzo di vendita e varia la quantità disponibile nel negozio.

- `sp_crea_fornitore(piva VARCHAR(11), nome TEXT, indirizzo TEXT)`

    Inserisce un nuovo fornitore.

- `sp_aggiorna_fornitore(piva VARCHAR(11), nome TEXT, indirizzo TEXT)`

    Aggiorna i dati del fornitore.

- `sp_imposta_catalogo_fornitore(piva VARCHAR(11), id_prodotto INT, prezzo_unitario NUMERIC, quantita_delta INT)`

    Inserisce/aggiorna fornisce: imposta costo unitario e varia la disponibilità presso il fornitore.

- `sp_elimina_fornitore(piva VARCHAR(11))`

    Elimina un fornitore secondo le regole del progetto, preservando lo storico ordini (intestazioni con SET NULL).



### Trigger

###### Trigger: autenticazione e ruoli

- `trg_hash_password_utente — su utente — BEFORE INSERT OR UPDATE OF password_hash`

    Hash della password lato DB (solo se non è già in formato md5-crypt), e validazione che password_hash non sia vuota.

- `trg_cliente_non_manager — su cliente — BEFORE INSERT OR UPDATE OF id`

    Impone esclusività dei ruoli: impedisce che lo stesso id sia contemporaneamente presente anche in manager.

- `trg_manager_non_cliente — su manager — BEFORE INSERT OR UPDATE OF id`

    Complementare al precedente: impedisce che lo stesso id sia contemporaneamente presente anche in cliente.
    
- `trg_ck_manager_has_negozio_on_manager — su manager — CONSTRAINT TRIGGER AFTER INSERT OR UPDATE OR DELETE (DEFERRABLE INITIALLY DEFERRED)`

    Verifica a fine transazione che ogni manager abbia un negozio associato (esiste almeno un record negozio con id_manager = manager.id); se no, solleva eccezione e annulla la transazione.
    
- `fn_trg_ck_manager_has_negozio() RETURNS TRIGGER`

    Constraint-trigger function che verifica il vincolo “ogni manager deve avere un negozio associato”: controlla che esista almeno un record negozio con id_manager = (NEW.id o OLD.id) e solleva eccezione se il manager risulta “orfano”. 

###### Trigger: negozio (chiusura logica + blocchi operativi)

- `trg_soft_delete_negozio — su negozio — BEFORE DELETE`

    Intercetta il DELETE e lo sostituisce con una chiusura logica (attivo = FALSE), annullando la cancellazione fisica (RETURN NULL).

- `trg_blocca_operazioni_su_negozio_chiuso_fattura — su fattura — BEFORE INSERT OR UPDATE OF id_negozio`

    Impedisce di emettere (o riassegnare) fatture su negozi non attivi. Se id_negozio è NULL lo accetta (coerente con la policy storica ON DELETE SET NULL sulle intestazioni).

- `trg_blocca_operazioni_su_negozio_chiuso_ordine — su ordine_fornitore — BEFORE INSERT OR UPDATE OF id_negozio`

    Stessa logica per gli ordini a fornitore: blocca creazione/assegnazione su negozi chiusi, accetta id_negozio = NULL per i casi storici.

- `trg_blocca_modifiche_listino_negozio_chiuso — BEFORE INSERT OR UPDATE ON vende FOR EACH ROW`

    Iimpedisce modifiche al listino di negozi non attivi (inserimento a listino e cambio prezzo).

###### Trigger: ordini fornitore e stock lato fornitore

- `trg_check_contiene_vs_fornisce — su contiene — BEFORE INSERT OR UPDATE`

    Vincola le righe ordine: il prodotto deve essere nel catalogo del fornitore dell’ordine (fornisce), l’ordine deve essere in stato EMESSO, e deve esserci disponibilità sufficiente (con controllo del delta in caso di UPDATE).

- `trg_decrementa_stock_fornitore — su contiene — AFTER INSERT`

    Decrementa fornisce.quantita_disponibile del fornitore (impegno stock) quando si inserisce una riga contiene.

- `trg_check_transizione_stato_ordine — su ordine_fornitore — BEFORE UPDATE OF stato`

    Impone la transizione unidirezionale EMESSO -> CONSEGNATO. Inoltre, prima di consentire CONSEGNATO, verifica che l’ordine abbia almeno una riga in contiene.
    
- `trg_blocca_delete_listino_con_ordini_emessi — su vende — BEFORE DELETE`

    Impedisce la rimozione di un prodotto dal listino del negozio se esiste almeno un ordine fornitore in stato EMESSO che contiene quel prodotto per lo stesso negozio.
    
- `trg_blocca_delete_ordine_emesso — su ordine_fornitore — BEFORE DELETE`

    Impedisce l’eliminazione fisica di un ordine fornitore quando è ancora in stato EMESSO.
    In questo modo si evita la perdita di un ordine “aperto” (non ancora consegnato) e si preserva la coerenza operativa del flusso ordini/consegna.

###### Trigger: righe fattura (coerenza e snapshot)

- `trg_check_riga_fattura_negozio — su comprato — BEFORE INSERT OR UPDATE`

    Verifica coerenza della riga: la fattura deve avere un negozio non NULL, il prodotto deve essere venduto dal negozio (vende), e la quantità richiesta non deve superare lo stock corrente (con lock FOR UPDATE su vende).

- `trg_snapshot_prezzo_fattura — su comprato — BEFORE INSERT`

    Imposta comprato.prezzo_unitario come snapshot del prezzo corrente in vende per il negozio della fattura.



### Viste

###### Requisiti espliciti di traccia / reporting

- `v_lista_tesserati_negozio`

    Lista dei clienti tesserati per negozio (con dati tessera, cliente e negozio).

- `v_storico_ordini_fornitore`

    Storico ordini per fornitore con totale pezzi e totale importo (aggregazione sulle righe).

- `v_clienti_saldo_punti_sup_300`

    Elenco clienti con tessera e saldo punti > 300 (vista aggiornata).

- `v_tessere_negozi_chiusi`

    Tessere emesse da negozi non attivi (supporto consultazione post-chiusura logica).

###### Supporto web (catalogo disponibile)

- `v_prodotti_disponibili_negozio`

    Catalogo prodotti disponibili per negozio attivo (solo quantità > 0), con prezzo e metadati prodotto.



### Considerazioni

###### Gestione rifornimento multi-prodotto e multi-fornitore (DB-first)

L’operazione di rifornimento esposta al manager consente di selezionare più prodotti in un’unica azione. A livello di DB, tale operazione è gestita da una procedura che riceve in input un elenco di righe (prodotto, quantità) e, per ciascuna riga, seleziona automaticamente il fornitore più economico tra quelli con disponibilità sufficiente (tie-break deterministico su P.IVA). Le righe vengono quindi raggruppate per fornitore selezionato e il DB genera uno o più ordini `ORDINE_FORNITORE` (uno per ciascun fornitore coinvolto), inserendo le corrispondenti righe in `CONTIENE` con quantità e prezzo unitario. L’intera operazione è atomica: se anche una sola riga non è soddisfacibile, nessun ordine viene creato.

###### Coerenza temporale delle disponibilità (impegno vs consegna)

Per mantenere coerente la disponibilità nel tempo, distinguiamo tra “impegno” dello stock presso il fornitore e “arrivo” dello stock nel negozio. Alla creazione delle righe di un ordine in stato `EMESSO`, il DB decrementa la disponibilità del fornitore nella relazione FORNISCE (impegno dello stock). Solo alla conferma della consegna (transizione `EMESSO → CONSEGNATO`) lo stock viene incrementato nel negozio tramite `VENDE`. Questa separazione evita che lo stock risulti disponibile nel negozio prima della consegna e rende chiaro l’effetto di ogni evento sul magazzino.

###### Policy SET NULL sulle intestazioni dei documenti

Per preservare lo storico dei documenti anche in caso di rimozione di anagrafiche/account, adottiamo `ON DELETE SET NULL` solo sui riferimenti di intestazione di `FATTURA` e `ORDINE_FORNITORE` (cliente, negozio, fornitore). In questo modo fatture e ordini restano consultabili e consistenti nelle loro righe, mentre l’intestazione può risultare `NULL` e viene interpretata come “anagrafica eliminata”. Al contrario, su righe documento e tabelle di associazione non adottiamo `SET NUL`L, evitando record orfani o privi di significato.



## Prove funzionamento

Pagina principale

![image-20260226232537798](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232537798.png)

Registrazione cliente (analogo al manager). Non ci si può registrare con una mail già in uso.

![image-20260226232601889](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232601889.png)

### Manager

Dashboard manager

![image-20260226232654749](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232654749.png)

Statistiche

![image-20260226232737764](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232737764.png)

Possibilità di gestire e creare clienti

![image-20260226232818852](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232818852.png)

#### Gestione fornitori

Il manager può aggiungere nuovi fornitori, e segnarsi le nuove disponibilità.

![image-20260226232848812](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232848812.png)

#### Ordini fornitori

Ordini fornitori, con la possibilità di confermare le consegne. Tramite un utilizzo della procedura `sp_crea_ordini_multi_prodotto`, è possibile fare un ordine di tanti prodotti provenienti anche da fornitori diversi. La procedura procederà a dividerli per gruppi, dove ogni gruppo corrisponde a un fornitore specifico.

![image-20260226232915980](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232915980.png)

Aggiungendo i rifornimenti da ordinare, si mostrano i fornitori che vendono quei prodotti, con le relative quantità e prezzi.

![image-20260226232957792](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226232957792.png)

Sempre negli ordini dei fornitori, si possono vedere i dettagli degli ordini effettuati dal negozio.

![image-20260226233106225](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233106225.png)

#### Gestione listino

Il manager può creare nuovi prodotti, modificarne nome e descrizione.

![image-20260226233325564](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233325564.png)

Può inoltre vedere il listino corrente, e togliere i prodotti finiti.

![image-20260226233349668](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233349668.png)

Non può rimuovere prodotti di cui sono previste le consegne.

![image-20260226233423958](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233423958.png)

#### Gestione negozio e managers

Il manager può vedere tutti i negozi della catena, e può decidere di chiudere il proprio negozio.

![image-20260226233527952](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233527952.png)

Il manager può vedere tutti gli altri manager della catena, e crearne uno nuovo. Durante la creazione di un nuovo manager (così come anche durante la registrazione), bisogna immettere anche i dettagli del negozio, in quanto a un manager corrisponde un negozio e viceversa. Qualora non si facesse questo, si solleverebbe il trigger `fn_trg_ck_manager_has_negozio()`.

![image-20260226233610363](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233610363.png)

Il manager può vedere tutti gli ordini ricevuti del suo negozio:

![image-20260226233919952](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226233919952.png)



### Cliente

Dashboard cliente + possibilità di cambiare password (è un form, non allego lo screen)

![image-20260226234017392](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226234017392.png)

Storico ordini con possibilità di aprirne i dettagli, come il manager

![image-20260226234048780](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226234048780.png)

Saldo punti tessera

![image-20260226234102053](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226234102053.png)

Tramite un utilizzo della procedura `sp_checkout_multi_negozio`, è possibile fare un ordine di tanti prodotti provenienti anche da negozi diversi (utile nel caso l'ordine venisse fatto online, per esempio). La procedura procederà a dividerli per gruppi, dove ogni gruppo corrisponde a un negozio. Si avranno quindi dietro le quinte tante fatture quanti i negozi coinvolti. Si può selezionare il saldo. Le opzioni spariscono se non si hanno abbastanza punti.

![image-20260226234143179](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226234143179.png)

Visualizzazione prodotti disponibili

![image-20260226234624250](/Users/kevinmuka/Library/Application%20Support/typora-user-images/image-20260226234624250.png)
