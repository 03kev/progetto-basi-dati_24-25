# Kickoff Progetto Basi (Step 1-3)

Questo documento fissa il primo blocco operativo richiesto:
1) checklist requisiti atomica,
2) A0 Ambiguity Resolution,
3) Compliance Summary.

## 1) Checklist Requisiti Atomica

### 1.1 Dominio dati (strutturali)
- R01. Gestire `negozio` con: codice, responsabile, orari apertura, indirizzo.
- R02. Gestire `prodotto` con: codice univoco, nome, descrizione.
- R03. Gestire disponibilita prodotto in ciascun negozio, con prezzo specifico per negozio.
- R04. Gestire `fornitore` con: partita IVA, indirizzo.
- R05. Modellare relazione fornitore-prodotto con costo e disponibilita (pezzi disponibili).
- R06. Gestire `ordine` verso fornitore con identificativo e data consegna.
- R07. Gestire `cliente` con: CF, nome.
- R08. Gestire opzionalmente una `tessera fedelta` per cliente (max una per cliente), con data richiesta e negozio emittente.
- R09. Gestire `fattura` con: codice univoco, data acquisto, prodotti acquistati con prezzo, eventuale sconto percentuale, totale pagato.

### 1.2 Requisiti da strutture interne DB (obbligatori DB-side)
- R10. Aggiornare continuamente saldo punti tessera: +1 punto per ogni euro speso.
- R11. Applicare sconto su scelta cliente con soglie:
  - 100 punti -> 5%
  - 200 punti -> 15%
  - 300 punti -> 30%
  - cap massimo sconto: 100 euro
  - dopo applicazione, decurtare i punti usati.
- R12. Mantenere storico tessere quando viene eliminato un negozio (tessere emesse da quel negozio + data emissione).
- R13. Aggiornare disponibilita fornitore-prodotto dopo ordine.
- R14. Scelta automatica fornitore per ordine secondo economicita:
  - disponibilita sufficiente
  - costo minore.
- R15. Lista tesserati dato un negozio.
- R16. Storico ordini dato un fornitore.
- R17. Elenco aggiornato clienti con saldo punti > 300.

### 1.3 Requisiti Web
- R18. Login manager + cambio password manager.
- R19. Manager crea e gestisce utenze cliente.
- R20. Manager inserisce/gestisce prodotti, negozi, clienti, fornitori.
- R21. Manager inserisce ordini a fornitori (coerenti con R13-R14).
- R22. Login cliente + cambio password cliente.
- R23. Cliente visualizza prodotti disponibili.
- R24. Cliente seleziona prodotti da acquistare.
- R25. Cliente puo selezionare sconto disponibile e confermare acquisto.
- R26. Cliente visualizza saldo punti tessera.

### 1.4 Vincoli tecnologici/implementativi da rispettare
- R27. DBMS PostgreSQL + SQL del corso.
- R28. Funzioni/trigger/viste in DB per requisiti R10-R17.
- R29. PHP <-> PostgreSQL con `pg_connect`, `pg_prepare`, `pg_execute`, `pg_fetch_array`, `pg_num_rows`, `pg_affected_rows`, `pg_free_result`, `pg_close`.
- R30. Vietato `pg_query`.
- R31. Web con PHP/HTML/CSS/Bootstrap (classi viste).
- R32. No costrutti SQL avanzati fuori programma (CTE, window, MERGE, UPSERT, JSON, ecc.).

## 2) A0 Ambiguity Resolution

### A0.1 Fattura legata a un negozio o multi-negozio?
- Opzioni:
  - O1: una fattura puo contenere prodotti di negozi diversi.
  - O2: una fattura e riferita a un solo negozio.
- Scelta: O2.
- Motivazione: prezzi e disponibilita sono per negozio; O2 evita incoerenze e semplifica trigger punti/sconti e giacenze.
- Assunzione adottata: ogni fattura ha FK al negozio; tutte le righe fattura devono appartenere a quel negozio.

### A0.2 Quantita nelle righe fattura
- Opzioni:
  - O1: una riga per prodotto senza quantita (ripetizioni multiple).
  - O2: una riga per prodotto con quantita.
- Scelta: O2.
- Motivazione: evita duplicati, facilita calcolo totale e punti.
- Assunzione adottata: riga fattura con `quantita > 0`, prezzo unitario snapshot.

### A0.3 Prezzo in fattura: live o snapshot
- Opzioni:
  - O1: prezzo preso dinamicamente dal listino negozio.
  - O2: prezzo salvato in fattura al momento dell'acquisto.
- Scelta: O2.
- Motivazione: una fattura storica non deve cambiare se cambia il listino.
- Assunzione adottata: ogni riga fattura salva `prezzo_unitario_applicato`.

### A0.4 Accumulo punti: su totale lordo o netto sconto
- Opzioni:
  - O1: punti su totale lordo pre-sconto.
  - O2: punti su totale netto pagato.
- Scelta: O2.
- Motivazione: il testo dice "per ogni Euro speso"; euro speso = pagato.
- Assunzione adottata: punti caricati su importo finale pagato (arrotondato per difetto all'intero euro).

### A0.5 Uso punti per sconto: quale costo punti?
- Opzioni:
  - O1: uso esatto delle soglie (100/200/300 punti) per ottenere 5/15/30%.
  - O2: sconto determinato dalla soglia raggiunta ma senza consumare punti.
  - O3: consumo variabile libero deciso dal cliente.
- Scelta: O1.
- Motivazione: il testo richiede decurtazione del numero di punti usati e definisce soglie discrete.
- Assunzione adottata: se cliente seleziona sconto X%, vengono scalati esattamente i punti soglia corrispondenti.

### A0.6 Sconti multipli sulla stessa fattura
- Opzioni:
  - O1: consentire combinazione di piu sconti.
  - O2: consentire al massimo uno sconto per fattura.
- Scelta: O2.
- Motivazione: il testo parla di "l'eventuale sconto percentuale applicato" (singolare).
- Assunzione adottata: una fattura ha zero o uno sconto.

### A0.7 Cap 100 euro: quando applicarlo
- Opzioni:
  - O1: prima si limita la percentuale.
  - O2: si calcola sconto percentuale e poi si applica `min(sconto_calcolato, 100)`.
- Scelta: O2.
- Motivazione: il testo limita il valore monetario dello sconto, non la percentuale.
- Assunzione adottata: `sconto_euro = min(tot_lordo * perc / 100, 100)`.

### A0.8 Gestione assenza tessera in acquisto
- Opzioni:
  - O1: acquisto consentito anche senza tessera (nessun punto/sconto).
  - O2: acquisto consentito solo con tessera.
- Scelta: O1.
- Motivazione: il testo non impone tessera obbligatoria per comprare.
- Assunzione adottata: fattura puo esistere senza tessera; in quel caso sconto=0 e nessun aggiornamento punti.

### A0.9 Eliminazione negozio e storico tessere
- Opzioni:
  - O1: bloccare delete se esistono tessere emesse.
  - O2: consentire delete e spostare in storico le tessere collegate.
- Scelta: O2.
- Motivazione: requisito esplicito di mantenimento storico quando negozio viene eliminato.
- Assunzione adottata: trigger `BEFORE/AFTER DELETE` su negozio che popola tabella storico tessere.

### A0.10 Aggiornamento disponibilita fornitore: ordine inserito o consegnato
- Opzioni:
  - O1: decremento disponibilita fornitore quando ordine viene inserito.
  - O2: decremento solo alla consegna.
- Scelta: O1.
- Motivazione: requisito dice "in seguito ad un ordine ... mantenere aggiornata disponibilita".
- Assunzione adottata: al `INSERT` ordine si verifica disponibilita sufficiente e si decrementa subito.

### A0.11 Scelta fornitore con stesso costo minimo
- Opzioni:
  - O1: scegliere fornitore con costo minimo e, a parita, P.IVA minore.
  - O2: scelta non deterministica.
- Scelta: O1.
- Motivazione: comportamento stabile e testabile.
- Assunzione adottata: criterio totale = (costo ASC, piva ASC).

### A0.12 Rifornimento: aumenta solo disponibilita fornitore o anche negozio?
- Opzioni:
  - O1: ordine influisce solo su tabella fornitore-prodotto.
  - O2: ordine rappresenta rifornimento di un negozio e incrementa disponibilita negozio-prodotto.
- Scelta: O2.
- Motivazione: i manager inseriscono ordini "per aumentare disponibilita di prodotti" nel contesto negozi.
- Assunzione adottata: ordine include negozio destinatario; trigger:
  - decrementa disponibilita fornitore-prodotto;
  - incrementa disponibilita negozio-prodotto.

### A0.13 Data consegna ordine obbligatoria o no
- Opzioni:
  - O1: obbligatoria alla creazione ordine.
  - O2: opzionale in creazione e valorizzabile in update.
- Scelta: O2.
- Motivazione: realisticamente puo non essere nota subito; serve comunque storicizzare ordini.
- Assunzione adottata: `data_consegna` nullable; inserimento ordine consentito senza data consegna.

### A0.14 Utenti applicativi e credenziali
- Opzioni:
  - O1: credenziali separate in tabelle manager/cliente.
  - O2: tabella unica utenze con ruolo.
- Scelta: O2.
- Motivazione: riduce duplicazione e semplifica login/cambio password.
- Assunzione adottata: tabella `utenza(login, password, ruolo, cf_cliente nullable)`, con ruolo `MANAGER|CLIENTE`.

### A0.15 Gestione sessione Web (perimetro PHP)
- Opzioni:
  - O1: stato via `$_SESSION` (richiede funzioni PHP di sessione).
  - O2: stato minimo via parametri GET/POST/cookie semplice.
- Scelta: O2 (conservativa).
- Motivazione: vincolo di non introdurre funzioni PHP non coperte.
- Assunzione adottata: flussi minimi con propagazione identificativo utente su GET/POST.
- Nota: se in materiale corso e confermato uso sessioni PHP, possiamo migrare a `$_SESSION`.

### A0.16 Password hashing
- Opzioni:
  - O1: hashing robusto lato PHP/DB.
  - O2: password in chiaro (solo contesto didattico).
- Scelta: O1 (versione minima).
- Motivazione: richiesto hashing password, evitando estensioni PostgreSQL.
- Assunzione adottata: hash lato DB con funzione nativa `md5(...)` in `INSERT/UPDATE` e confronto in login su hash.
- Nota: `md5` e meglio del chiaro ma non e considerato robusto per produzione; nel perimetro del corso evitiamo `pgcrypto`.

### A0.17 Vista "saldi punti > 300": materializzata o standard
- Opzioni:
  - O1: vista standard aggiornata logicamente ad ogni query.
  - O2: vista materializzata con refresh.
- Scelta: O1.
- Motivazione: requisito chiede elenco aggiornato, con perimetro semplice e senza refresh.
- Assunzione adottata: `CREATE VIEW` standard filtrata su saldo punti > 300.

## 3) Compliance Summary (regole operative)

- DB DDL: uso tabelle relazionali con PK/FK, `CHECK`, `NOT NULL`, `UNIQUE`, default.
- Estensioni PostgreSQL: **vietate**, con **unica eccezione** concordata: `pgcrypto` per hashing password.
- SQL query: solo costrutti del corso (join standard, subquery, aggregazioni, GROUP BY/HAVING, set operations). Niente CTE/window/UPSERT/MERGE/JSON/LATERAL.
- PL/pgSQL: funzioni `CREATE FUNCTION ... LANGUAGE plpgsql`; trigger function `RETURNS TRIGGER` con `NEW/OLD`, `RETURN NEW|OLD|NULL`.
- Trigger: solo `BEFORE|AFTER` su `INSERT/UPDATE/DELETE`, `FOR EACH ROW/STATEMENT` secondo necessita.
- Error handling DB: uso `RAISE` e blocchi `EXCEPTION WHEN` solo per eccezioni base utili (`unique_violation`, `foreign_key_violation`, `not_null_violation`).
- Requisiti core (punti, sconti, cap, scelta fornitore, storico tessere, disponibilita, viste report) implementati DB-first con trigger/funzioni/viste.
- PHP <-> PostgreSQL: solo `pg_connect/pg_prepare/pg_execute/pg_fetch_array/pg_num_rows/pg_affected_rows/pg_free_result/pg_close`.
- Sicurezza SQL injection: query sempre parametrizzate con placeholder `$1, $2, ...`; `pg_query` vietato.
- Web PHP: input da superglobal consentite (`$_GET`, `$_POST`, `$_REQUEST`, `$_SERVER`, `$_COOKIE`, `$_SESSION`, `$_FILES`, `$_ENV`, `$GLOBALS`), ma senza introdurre funzioni extra non confermate.
- Stato applicativo: approccio conservativo iniziale con propagazione GET/POST; eventuale uso sessioni solo se allineato alle slide.
- Frontend: HTML/CSS + Bootstrap (grid, tabelle, bottoni), senza framework aggiuntivi.
- Test: casi limite obbligatori su soglie punti, cap 100 euro, disponibilita insufficiente, tie-break fornitore, delete negozio con storico tessere.

## Decisioni confermate

- D01. Stato login: approccio A conservativo, solo propagazione via `GET/POST`.
- D02. Password: usare hash (soluzione minima `md5(...)` lato PostgreSQL, senza estensioni).
