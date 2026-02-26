# Oggetti DB: Trigger, Funzioni, Procedure, Viste

Documento di riferimento per la fase implementativa DB (PostgreSQL + PL/pgSQL), coerente con:
- `03_decisioni_progettuali_condivise.md`
- `04_schema_er_pre_post_ristrutturazione.md`
- relazione tecnica corrente.

## 1) Copertura requisiti (traccia -> oggetti DB)

- Filosofia adottata per fattura: **finalizzazione atomica** (no side-effect economici per-riga su `comprato`).
- Aggiornamento saldo punti: `sp_checkout_multi_negozio` + helper `sp_finalizza_fattura` (atomico).
- Applicazione sconto su scelta cliente (punti usati) con soglie e cap 100 euro: `fn_sconto_da_punti`, `sp_finalizza_fattura`.
- Aggiornamento disponibilita fornitori dopo ordine: `sp_crea_ordini_multi_prodotto` (atomico, DB-first).
- Ordine automatico al fornitore piu economico: `sp_crea_ordini_multi_prodotto` + `fn_fornitore_migliore`.
- Lista tesserati per negozio: vista `v_lista_tesserati_negozio`.
- Storico ordini fornitore: vista `v_storico_ordini_fornitore`.
- Elenco clienti con saldo > 300: vista `v_clienti_saldo_punti_sup_300`.
- Storico tessere nel post: vista `v_tessere_negozi_chiusi` (niente tabella `storico_tessera`).

## 2) Procedure principali

### 2.1 `sp_crea_ordini_multi_prodotto(id_negozio, righe[])`
- Scopo: riceve input UI multi-prodotto (id_prodotto, quantita), sceglie il fornitore migliore per ogni riga, raggruppa per fornitore, crea uno o piu ordini mono-fornitore.
- Regole:
  - criterio di economicita su `fornisce.prezzo_unitario`;
  - disponibilita sufficiente richiesta;
  - tie-break: P.IVA minore (decisione D10);
  - snapshot prezzo in `contiene.prezzo_unitario`.
- Esito transazionale:
  - se una sola riga non e soddisfacibile, rollback completo (D11-R).

### 2.2 `sp_finalizza_fattura(id_fattura, punti_da_usare)`
- Scopo: helper interno di finalizzazione fattura; calcola totali, applica lo sconto scelto dal cliente in base ai punti da usare, aggiorna punti tessera e stock negozio.
- Regole:
  - punti calcolati su `totale_pagato` (D03, D24);
  - `punti_da_usare` ammessi: `{0,100,200,300}`;
  - sconto unico per fattura con mapping `0/100/200/300 -> 0/5/15/30`, cap 100 euro (D04, D05, D06);
  - gestione acquisto anche senza tessera (D07).
- Controlli:
  - fattura non vuota;
  - coerenza importi con righe.
- Nota operativa:
  - non viene invocata direttamente da PHP; il punto di ingresso applicativo e `sp_checkout_multi_negozio(...)`.

### 2.3 `sp_checkout_multi_negozio(id_cliente, righe_con_negozio[], punti_da_usare_per_negozio[])`
- Scopo: procedura primaria di checkout cliente.
- Flusso:
  - riceve carrello unico multi-negozio;
  - raggruppa righe per negozio;
  - crea una fattura per ogni negozio coinvolto;
  - inserisce righe `comprato` con prezzo snapshot;
  - invoca `sp_finalizza_fattura(id_fattura, punti_da_usare)` per ciascuna fattura.
- Proprieta:
  - operazione atomica lato DB (transazione unica);
  - elimina logica di calcolo lato PHP;
  - evita gestione complessa di trigger compensativi su modifica carrello.

### 2.4 `sp_conferma_consegna_ordine(id_ordine)`
- Scopo: conferma consegna ordine e applica aggiornamenti stock lato negozio.
- Regole:
  - stato ammesso: `EMESSO -> CONSEGNATO` (D15-R);
  - incremento `vende.quantita` alla consegna (D14-R).

## 3) Funzioni di supporto

Pacchetto riadattato per la selezione fornitori e il checkout (ispirato ai requisiti funzionali, non dipendente da naming esterno):

### 3.1 `fn_fornitore_migliore(id_prodotto, quantita_richiesta)`
- Restituisce il fornitore ottimale per una singola riga prodotto/quantita.
- Criterio: prezzo unitario minimo con disponibilita sufficiente; tie-break su `p_iva`.
- Equivalente concettuale di una `get_best_supplier`.

### 3.2 `fn_sconto_da_punti(saldo_punti)`
- Mappa soglie punti -> percentuale sconto:
  - 0/100/200/300 -> 0/5/15/30.
- Equivalente concettuale di una `get_discount_from_points`.

### 3.3 `fn_punti_da_totale(totale_pagato)`
- Restituisce punti da accreditare (`floor(totale_pagato)`, D23).

### 3.4 `fn_login_utente(email, password_plain)`
- Verifica credenziali lato DB con password hash (`pgcrypto`, D21).

### 3.5 `fn_fornitori_disponibili(id_prodotto, quantita_richiesta)`
- Restituisce i fornitori che possono coprire la quantita richiesta per un prodotto.
- Ordinamento consigliato: `prezzo_unitario ASC, p_iva ASC` (coerente con D10).
- Equivalente concettuale di una `get_available_supplier`.

### 3.6 `fn_cliente_ha_tessera(id_cliente)`
- Restituisce boolean: cliente con tessera disponibile/attiva oppure no.
- Equivalente concettuale di una `check_card`.

### 3.7 `fn_tessera_cliente(id_cliente)`
- Restituisce record della tessera del cliente (id, saldo, negozio_emittente, data_richiesta).

### 3.8 `fn_sconto_da_cliente(id_cliente)`
- Shortcut lato applicazione: ottiene saldo cliente e restituisce percentuale sconto massima.
- Internamente usa `fn_sconto_da_punti`.

### 3.9 `fn_prodotti_non_forniti_da(p_iva)`
- Restituisce i prodotti ancora non presenti nel catalogo di un fornitore.

### 3.10 `fn_ordini_fornitore(p_iva)`
- Restituisce tutti gli ordini ricevuti da un fornitore.

### 3.11 `fn_ordini_fornitore_attivi(p_iva, data_riferimento)`
- Restituisce ordini non ancora consegnati (o con consegna futura) del fornitore.

### 3.12 `fn_ordini_fornitore_storico(p_iva, data_riferimento)`
- Restituisce ordini consegnati/storici del fornitore.

### 3.13 `fn_ordini_negozio(id_negozio)`
- Restituisce ordini effettuati da un negozio (utile area manager).

### 3.14 `fn_fatture_negozio(id_negozio)`
- Restituisce fatture emesse da un negozio (utile area manager/report).

### 3.15 Compatibilita naming (facoltativa)
- Se vuoi mantenere leggibilita lato PHP/legacy, puoi creare wrapper sottili:
  - `fn_best_supplier(...)` -> chiama `fn_fornitore_migliore(...)`
  - `fn_has_tessera_attiva(...)` -> alias di `fn_cliente_ha_tessera(...)`
- In DB interno conviene usare i nomi canonici sopra per coerenza con la relazione.

## 4) Trigger

### 4.1 Trigger anagrafica/ruoli

#### `trg_hash_password_utente`
- Evento: `BEFORE INSERT OR UPDATE` su `utente`.
- Scopo: hash password lato DB.

#### `trg_cliente_non_manager`
- Evento: `BEFORE INSERT OR UPDATE` su `cliente`.
- Scopo: impedire che lo stesso `id_utente` sia anche in `manager`.

#### `trg_manager_non_cliente`
- Evento: `BEFORE INSERT OR UPDATE` su `manager`.
- Scopo: impedire che lo stesso `id_utente` sia anche in `cliente`.

### 4.2 Trigger chiusura logica negozio

#### `trg_soft_delete_negozio`
- Evento: `BEFORE DELETE` su `negozio`.
- Scopo: trasformare la delete fisica in chiusura logica (`attivo=false`), preservando storico.

#### `trg_blocca_operazioni_su_negozio_chiuso_fattura`
- Evento: `BEFORE INSERT OR UPDATE` su `fattura`.
- Scopo: impedire nuove fatture su negozi non attivi.

#### `trg_blocca_operazioni_su_negozio_chiuso_ordine`
- Evento: `BEFORE INSERT OR UPDATE` su `ordine_fornitore`.
- Scopo: impedire nuovi ordini da negozi non attivi.

### 4.3 Trigger ordine fornitore / stock

#### `trg_check_contiene_vs_fornisce`
- Evento: `BEFORE INSERT OR UPDATE` su `contiene`.
- Scopo: garantire che il prodotto sia realmente fornito dal fornitore dell'ordine.
- Rete di sicurezza aggiunta: controllo `fornisce.quantita_disponibile >= quantita richiesta` prima dell'inserimento/aggiornamento riga, con eccezione se insufficiente.

#### `trg_decrementa_stock_fornitore` (opzionale)
- Evento: `AFTER INSERT` su `contiene`.
- Scopo: decrementare `fornisce.quantita_disponibile` quando l'ordine viene emesso (D09).
- Nota: se il decremento e gia gestito in `sp_crea_ordini_multi_prodotto`, il trigger puo essere omesso per evitare duplicazione logica.

#### `trg_check_transizione_stato_ordine`
- Evento: `BEFORE UPDATE` su `ordine_fornitore`.
- Scopo: consentire solo passaggio `EMESSO -> CONSEGNATO`.

#### `trg_incrementa_stock_negozio_a_consegna`
- Evento: `AFTER UPDATE OF stato` su `ordine_fornitore`.
- Scopo: su `CONSEGNATO`, incrementare `vende.quantita_disponibile` in base alle righe `contiene`.
- Nota: se usi `sp_conferma_consegna_ordine(...)` con incremento stock interno, questo trigger va omesso per evitare doppio incremento.

### 4.4 Trigger fattura / stock / punti

#### `trg_check_riga_fattura_negozio`
- Evento: `BEFORE INSERT OR UPDATE` su `comprato`.
- Scopo: prodotto acquistabile nel negozio della fattura; no stock negativo.

#### `trg_snapshot_prezzo_fattura`
- Evento: `BEFORE INSERT` su `comprato`.
- Scopo: valorizzare prezzo unitario applicato da `vende.prezzo`.

#### Trigger per-riga con side-effect su stock/punti: **non adottati**
- Non usiamo trigger tipo `trg_decrementa_stock_negozio_su_riga_fattura`.
- Motivazione: con carrello modificabile (insert/update/delete righe) servirebbero trigger compensativi e aumenta il rischio di incoerenze.
- Scelta definitiva: stock negozio e punti tessera si aggiornano solo in `sp_finalizza_fattura` (invocata da `sp_checkout_multi_negozio`), in un'unica transazione atomica.

#### `trg_guard_fattura_non_vuota`
- Evento: controllo in `sp_finalizza_fattura` (primario), opzionalmente constraint trigger differito.
- Scopo: impedire fatture senza righe.

#### `trg_guard_ordine_non_vuoto`
- Evento: controllo in `sp_crea_ordini_multi_prodotto` (primario), opzionalmente constraint trigger differito.
- Scopo: impedire ordini senza righe.

## 5) Viste

### 5.1 `v_lista_tesserati_negozio`
- Descrive i clienti con tessera emessa da uno specifico negozio.

### 5.2 `v_storico_ordini_fornitore`
- Elenca ordini effettuati presso un fornitore.

### 5.3 `v_clienti_saldo_punti_sup_300`
- Elenco aggiornato clienti con saldo punti maggiore di 300 (D17).

### 5.4 `v_tessere_negozi_chiusi`
- Ricostruisce lo storico tessere dei negozi chiusi (`negozio.attivo=false`) senza tabella dedicata (D18).

## 6) Nota pratica implementativa

L'ordine consigliato di implementazione e:
1. funzioni di supporto (`fn_*`);
2. procedure principali (`sp_*`);
3. trigger;
4. viste;
5. test end-to-end con dati bootstrap.

## 7) Gap da coprire per funzionalita Web (traccia 2.3)

La traccia Web richiede gestione accessi e operazioni manager/cliente. Oltre agli oggetti gia elencati, conviene aggiungere i seguenti.

### 7.1 Accesso e sicurezza credenziali

#### `fn_login_cliente(email, password_plain)`
- Verifica credenziali cliente (ritorna id_cliente/ok).

#### `fn_login_manager(email, password_plain)`
- Verifica credenziali manager (ritorna id_manager/ok).

#### `sp_cambia_password_utente(id_utente, password_attuale, password_nuova)`
- Cambio password lato DB con verifica password corrente e hash della nuova.

### 7.2 Gestione account (manager)

#### `sp_crea_cliente(nome, email, password_plain, codice_fiscale)`
- Crea utente + sottotipo cliente in modo atomico.

#### `sp_aggiorna_cliente(id_cliente, nome, email, codice_fiscale)`
- Aggiorna dati anagrafici cliente.

#### `sp_elimina_cliente(id_cliente)`
- Gestione eliminazione account cliente secondo policy DDL correnti.
- Nota: va esplicitato in relazione se hard delete o disattivazione logica.

#### `sp_crea_manager(nome, email, password_plain, telefono)`
- Crea utente + sottotipo manager.

#### `sp_aggiorna_manager(id_manager, nome, email, telefono)`
- Aggiorna dati manager.

### 7.3 Gestione dominio (manager)

#### `sp_crea_negozio(indirizzo, orario, id_manager)`
- Inserimento negozio con manager assegnato.

#### `sp_imposta_stato_negozio(id_negozio, attivo)`
- Chiusura/riapertura logica negozio (`attivo`).

#### `sp_crea_prodotto(nome, descrizione, immagine_url)`
- Inserimento prodotto.

#### `sp_aggiorna_prodotto(id_prodotto, nome, descrizione, immagine_url)`
- Aggiornamento prodotto.

#### `sp_imposta_listino_negozio(id_negozio, id_prodotto, prezzo, quantita_delta)`
- Gestione relazione `vende` (prezzo e disponibilita).

#### `sp_crea_fornitore(p_iva, nome, indirizzo)`
- Inserimento fornitore.

#### `sp_aggiorna_fornitore(p_iva, nome, indirizzo)`
- Aggiornamento fornitore.

#### `sp_imposta_catalogo_fornitore(p_iva, id_prodotto, prezzo_unitario, quantita_delta)`
- Gestione relazione `fornisce` (costo e disponibilita).

#### `sp_elimina_fornitore(p_iva)`
- Gestione eliminazione account fornitore secondo policy DDL correnti (eventuali ordini storici mantenuti con riferimenti nullabili, se previsto).

### 7.4 Funzionalita cliente (query/appoggio UI)

#### `sp_checkout_multi_negozio(id_cliente, righe_con_negozio[], punti_da_usare_per_negozio[])`
- Procedura primaria di checkout (da UI).
- Coerenza con il modello: fattura resta mono-negozio, ma la UI invia acquisto multi-negozio in una sola chiamata.
- Pattern condiviso con i rifornimenti manager: input unico multi-riga -> split automatico per entita vincolante.

#### `v_prodotti_disponibili_negozio`
- Catalogo prodotti vendibili con prezzo/quantita per negozio attivo.

#### `fn_saldo_punti_cliente(id_cliente)`
- Restituisce saldo punti corrente della tessera (se presente).

#### `fn_sconti_disponibili_cliente(id_cliente)`
- Restituisce sconti applicabili al cliente in base al saldo punti.

#### `fn_has_tessera_attiva(id_cliente)`
- Controllo rapido lato UI per abilitare/disabilitare opzioni sconto.

#### `fn_tessera_cliente(id_cliente)`
- Dettaglio tessera cliente per pagina profilo/tessera.

### 7.5 Trigger di protezione operativa (consigliati)

#### `trg_blocca_modifiche_listino_negozio_chiuso`
- Evento: `BEFORE INSERT OR UPDATE` su `vende`.
- Scopo: impedire operazioni su negozi non attivi.

#### `trg_blocca_modifiche_catalogo_fornitore_su_ordini_attivi` (opzionale)
- Evento: `BEFORE DELETE OR UPDATE` su `fornisce`.
- Scopo: evitare rimozioni incongruenti su catalogo usato da ordini non consegnati.
