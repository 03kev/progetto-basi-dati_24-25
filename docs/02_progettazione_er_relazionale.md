# Progettazione Concettuale e Logica

## 1) Schema Concettuale (ER) - versione operativa

### Entita principali
- `Negozio`(`codice_negozio`, responsabile, orario_apertura, indirizzo)
- `Prodotto`(`codice_prodotto`, nome, descrizione)
- `Fornitore`(`piva`, nome, indirizzo)
- `Cliente`(`cf`, nome)
- `Tessera`(`id_tessera`, data_richiesta, saldo_punti)
- `Utenza`(`login`, password_hash, ruolo)
- `Fattura`(`codice_fattura`, data_acquisto, percentuale_sconto, punti_usati, totale_lordo, sconto_euro, totale_pagato, stato)
- `OrdineFornitore`(`codice_ordine`, data_ordine, data_consegna, quantita, costo_unitario)

### Relazioni principali
- `Negozio` N:M `Prodotto` tramite `NegozioProdotto` (attributi: prezzo_vendita, quantita_disponibile).
- `Fornitore` N:M `Prodotto` tramite `FornitoreProdotto` (attributi: costo_unitario, quantita_disponibile).
- `Cliente` 1:0..1 `Tessera` (vincolo univocita sul cliente).
- `Negozio` 1:N `Tessera` (negozio emittente; cancellazione negozio con storico tessere).
- `Cliente` 1:N `Fattura`.
- `Negozio` 1:N `Fattura` (fattura mono-negozio).
- `Fattura` 1:N `RigaFattura` (righe con quantita e prezzo snapshot).
- `OrdineFornitore` N:1 `Negozio` (destinatario rifornimento).
- `OrdineFornitore` N:1 `Prodotto`.
- `OrdineFornitore` N:1 `Fornitore` (assegnato automaticamente dal DB).
- `StoricoTessera` conserva tessere emesse da negozi eliminati.

### Ristrutturazioni adottate
- Introduzione esplicita di `NegozioProdotto` per modellare prezzo e giacenza per negozio.
- Introduzione esplicita di `FornitoreProdotto` per costo e disponibilita per fornitore.
- Introduzione di `RigaFattura` per granularita corretta (quantita/prezzo per prodotto).
- Introduzione di `Utenza` separata da `Cliente` (autenticazione con ruolo).

## 2) Schema Logico Relazionale

- `negozio(`**`codice_negozio PK`**`, responsabile, orario_apertura, indirizzo)`
- `prodotto(`**`codice_prodotto PK`**`, nome, descrizione)`
- `fornitore(`**`piva PK`**`, nome, indirizzo)`
- `cliente(`**`cf PK`**`, nome)`
- `negozio_prodotto(`**`codice_negozio FK->negozio`**`, `**codice_prodotto FK->prodotto**`, prezzo_vendita, quantita_disponibile, `**PK(codice_negozio,codice_prodotto)**`)`
- `fornitore_prodotto(`**`piva FK->fornitore`**`, `**codice_prodotto FK->prodotto**`, costo_unitario, quantita_disponibile, `**PK(piva,codice_prodotto)**`)`
- `tessera(`**`id_tessera PK`**`, `cf_cliente UNIQUE FK->cliente`, `codice_negozio_emittente FK->negozio ON DELETE SET NULL`, data_richiesta, saldo_punti)`
- `storico_tessera(id_tessera, cf_cliente, codice_negozio_eliminato, data_richiesta, data_eliminazione, `**PK(id_tessera,codice_negozio_eliminato,data_eliminazione)**`)`
- `utenza(`**`login PK`**`, password_hash, ruolo, `cf_cliente UNIQUE FK->cliente`)`
- `fattura(`**`codice_fattura PK`**`, data_acquisto, `codice_negozio FK->negozio`, `cf_cliente FK->cliente`, percentuale_sconto, punti_usati, totale_lordo, sconto_euro, totale_pagato, stato)`
- `riga_fattura(`**`codice_fattura FK->fattura`**`, `**codice_prodotto FK->prodotto**`, quantita, prezzo_unitario_applicato, `**PK(codice_fattura,codice_prodotto)**`)`
- `ordine_fornitore(`**`codice_ordine PK`**`, data_ordine, data_consegna, `codice_negozio FK->negozio`, `codice_prodotto FK->prodotto`, `piva_fornitore FK->fornitore`, quantita, costo_unitario)`

## 3) Vincoli principali (integrita)

- Un cliente puo avere al massimo una tessera (`UNIQUE(cf_cliente)` su `tessera`).
- Una fattura e mono-negozio (`fattura.codice_negozio` obbligatorio).
- Sconti ammessi solo {0,5,15,30}; punti usati solo {0,100,200,300}.
- Tutte le quantita e i prezzi sono non negativi (con `CHECK`).
- Coerenza ruolo utenza:
  - `MANAGER` -> `cf_cliente IS NULL`
  - `CLIENTE` -> `cf_cliente IS NOT NULL`.

## 4) Mappatura R10-R17 -> Oggetti DB

- R10 Aggiornamento saldo punti:
  - Oggetto: funzione `fn_chiudi_fattura(...)`.
  - Evento: chiamata in conferma acquisto.
  - Effetto: accredita punti su euro pagati e aggiorna `tessera.saldo_punti`.

- R11 Applicazione sconto con soglie e cap 100 euro:
  - Oggetto: funzione `fn_chiudi_fattura(...)`.
  - Evento: chiamata in conferma acquisto con percentuale scelta.
  - Effetto: valida soglia punti, calcola `min(sconto_percentuale, 100 euro)`, decurta punti usati.

- R12 Storico tessere su delete negozio:
  - Oggetto: trigger `trg_storico_tessere_negozio` su `negozio`.
  - Evento: `BEFORE DELETE` di un negozio.
  - Effetto: copia in `storico_tessera` le tessere emesse dal negozio eliminato.

- R13 Aggiornamento disponibilita fornitore dopo ordine:
  - Oggetto: trigger `trg_ordine_post_insert` su `ordine_fornitore`.
  - Evento: `AFTER INSERT` ordine.
  - Effetto: decrementa `fornitore_prodotto.quantita_disponibile`.

- R14 Ordine con scelta automatica fornitore economico:
  - Oggetto: trigger `trg_ordine_pre_insert` su `ordine_fornitore` + funzione `fn_crea_ordine(...)`.
  - Evento: `BEFORE INSERT` ordine.
  - Effetto: seleziona fornitore con costo minimo e disponibilita sufficiente (tie-break piva ASC).

- R15 Lista tesserati per negozio:
  - Oggetto: vista `v_lista_tesserati`.
  - Evento: interrogazione vista con filtro `codice_negozio`.

- R16 Storico ordini per fornitore:
  - Oggetto: vista `v_storico_ordini_fornitore`.
  - Evento: interrogazione vista con filtro `piva_fornitore`.

- R17 Elenco clienti con saldo punti > 300:
  - Oggetto: vista `v_clienti_saldo_superiore_300`.
  - Evento: interrogazione vista.

