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
  email VARCHAR(255) NOT NULL,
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



## Funzioni

