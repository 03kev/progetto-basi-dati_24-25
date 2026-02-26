# Schema ER Pre e Post Ristrutturazione

Documento pensato per il disegno ER: include entita e associazioni necessarie, separate tra pre-ristrutturazione e post-ristrutturazione.

## 1) ER iniziale (pre-ristrutturazione)

## 1.1 Entita principali
- `Negozio` (codice_negozio, orario_apertura, indirizzo)
- `Prodotto` (codice_prodotto, nome, descrizione)
- `Fornitore` (piva, nome, indirizzo)
- `Utente` (id_utente, username, password_hash, ruolo, cf, nome)
- `Tessera` (id_tessera, data_richiesta, saldo_punti)
- `Fattura` (codice_fattura, data_acquisto, sconto_percentuale, totale_lordo, sconto_euro, totale_pagato)
- `Ordine` (codice_ordine, data_ordine, data_consegna)
- `StoricoTessera` (id_tessera, data_richiesta, data_eliminazione_negozio, codice_negozio)

## 1.2 Associazioni da disegnare (con attributi)
- `DisponibilitaNegozio` tra `Negozio` e `Prodotto` (prezzo_vendita, quantita_disponibile)
- `CatalogoFornitore` tra `Fornitore` e `Prodotto` (costo_unitario, quantita_disponibile)
- `RigaFattura` tra `Fattura` e `Prodotto` (quantita, prezzo_unitario_applicato)
- `RigaOrdine` tra `Ordine` e `Prodotto` (quantita)

## 1.3 Relazioni e cardinalita principali
- `Utente(ruolo=MANAGER)` gestisce `Negozio`: 1:N
- `Utente(ruolo=CLIENTE)` possiede `Tessera`: 1:0..1
- `Negozio` emette `Tessera`: 1:N
- `Utente(ruolo=CLIENTE)` intestatario di `Fattura`: 1:N
- `Negozio` emette `Fattura`: 1:N (fattura mono-negozio)
- `Ordine` riferito a un `Negozio` destinatario: N:1
- `Ordine` riferito a un solo `Fornitore` (fornitore unico in testata): N:1
- `Tessera` storicizzata in `StoricoTessera` su eliminazione negozio: 1:N

## 1.4 Limiti noti del pre (da motivare nella relazione)
- Con `Utente` unico, le FK verso `Negozio`/`Tessera`/`Fattura` richiedono controllo del ruolo.
- Vincoli di ruolo extra-schema da esplicitare:
  - `GESTISCE` deve coinvolgere solo `Utente` con `ruolo=MANAGER`.
  - `ACQUISTA` e `POSSIEDE` devono coinvolgere solo `Utente` con `ruolo=CLIENTE`.
  - Questi controlli non sono inferibili dal solo schema ER con `Utente` unico e vanno quindi dichiarati esplicitamente in progettazione logica/implementazione (vincoli applicativi o trigger/funzioni DB).
- `Ordine` multi-prodotto con fornitore unico complica la scelta economica per singolo prodotto.
- La gestione consegna non distingue bene ordine emesso vs ordine ricevuto.

## 2) ER post-ristrutturazione

## 2.1 Entita principali
- `Utente` (id_utente, username, password_hash, email, telefono)
- `Manager` (id_utente) sottotipo di `Utente`
- `Cliente` (id_utente, cf, nome) sottotipo di `Utente`
- `Negozio` (codice_negozio, orario_apertura, indirizzo, attivo)
- `Prodotto` (codice_prodotto, nome, descrizione)
- `Fornitore` (piva, nome, indirizzo)
- `Tessera` (id_tessera, data_richiesta, saldo_punti)
- `Fattura` (codice_fattura, data_acquisto, sconto_percentuale, punti_usati, totale_lordo, totale_pagato)
- `OrdineFornitore` (id_ordine, data_consegna, stato)

## 2.2 Associazioni da disegnare (con attributi)
- `DisponibilitaNegozio` tra `Negozio` e `Prodotto` (prezzo_vendita, quantita_disponibile)
- `CatalogoFornitore` tra `Fornitore` e `Prodotto` (costo_unitario, quantita_disponibile)
- `RigaFattura` tra `Fattura` e `Prodotto` (quantita, prezzo_unitario_applicato)
- `RigaOrdineFornitore` tra `OrdineFornitore` e `Prodotto` (quantita_ordinata, costo_unitario_applicato)

## 2.3 Relazioni e cardinalita principali
- `Manager` gestisce `Negozio`: 1:1 (partecipazione totale su entrambi i lati)
- `Cliente` possiede `Tessera`: 1:0..1
- `Negozio` emette `Tessera`: 1:N
- `Cliente` intestatario di `Fattura`: 1:N
- `Negozio` emette `Fattura`: 1:N
- `Negozio` effettua `OrdineFornitore`: 1:N
- `OrdineFornitore` verso `Fornitore`: N:1
## 2.3.1 Nota (post): lista tessere negozi chiusi
- Nel post-ristrutturazione non introduciamo una tabella `StoricoTessera`.
- La lista delle tessere emesse da un negozio chiuso si ottiene via query/vista su `Tessera` filtrando per `Negozio.attivo=false`.

## 2.4 Differenze chiave rispetto al pre
- Chiusura logica negozio al posto della cancellazione fisica.
- Gerarchia `Utente` -> `Manager/Cliente` per FK tipizzate senza controlli ruolo ripetuti.
- Relazione `Manager`-`Negozio` resa biunivoca obbligatoria (1:1).
- Nessuna entita `RichiestaOrdine`: il modello resta con `OrdineFornitore` mono-fornitore.
- Caso d'uso UI multi-prodotto gestito da procedura PL/pgSQL che seleziona il fornitore migliore per ogni riga, raggruppa per fornitore e genera uno o piu ordini.
- Procedura eseguita in transazione atomica: se una riga non e soddisfacibile, rollback completo e nessun ordine creato.
- Stato ordine (`EMESSO`/`CONSEGNATO`) e disponibilita negozio incrementata alla consegna.
- Assunzione di semplicita: consegne sempre puntuali, quindi nel post usiamo una sola `data_consegna` (senza separare prevista/effettiva).
- Assunzione di semplicita: `sconto_euro` non e memorizzato in `Fattura` perche valore derivato dalla formula con cap a 100 euro.

## 2.5 Nota (post): tessere e negozi chiusi
- Anche se un negozio e chiuso logicamente, le tessere emesse restano valide e continuano a riferire il negozio emittente (che resta nel DB).

## 3) Checklist copertura per il disegno ER
- Requisiti dominio coperti: negozi, prodotti, fornitori, clienti/manager, tessere, fatture, ordini.
- Requisiti disponibilita/costi coperti: associazioni `DisponibilitaNegozio` e `CatalogoFornitore`.
- Requisiti acquisto coperti: `Fattura` + `RigaFattura` con prezzo snapshot.
- Requisiti rifornimento coperti: ordine multi-prodotto pre; nel post split automatico DB da input multi-riga verso ordini mono-fornitore.
- Requisito storico tessere: pre con `StoricoTessera`; post ottenuto via vista/query su negozi chiusi (senza nuova entita).
- Requisiti "lista tesserati", "storico ordini fornitore", "saldi > 300" sono output di query/viste: non sono nuove entita ER.
