-- =========================================================
-- VISTE (PostgreSQL)
-- Coerenti con:
-- - traccia progetto (2.2 e 2.3)
-- - Relazione.md
-- - docs/05_oggetti_db_trigger_funzioni_viste.md
-- =========================================================

SET search_path TO catena, public;

-- ---------------------------------------------------------
-- 1) Lista tesserati per negozio
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_lista_tesserati_negozio;
CREATE VIEW v_lista_tesserati_negozio AS
SELECT
  t.id_negozio                                  AS id_negozio,
  n.indirizzo                                   AS indirizzo_negozio,
  t.id                                          AS id_tessera,
  t.id_cliente                                  AS id_cliente,
  u.nome                                        AS nome_cliente,
  u.email                                       AS email_cliente,
  c.codice_fiscale                              AS codice_fiscale,
  t.data_richiesta                              AS data_richiesta,
  t.saldo_punti                                 AS saldo_punti
FROM tessera t
JOIN cliente c ON c.id = t.id_cliente
JOIN utente u  ON u.id = c.id
JOIN negozio n ON n.id = t.id_negozio;

-- ---------------------------------------------------------
-- 2) Storico ordini a fornitori
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_storico_ordini_fornitore;
CREATE VIEW v_storico_ordini_fornitore AS
SELECT
  o.p_iva                                       AS p_iva,
  f.nome                                        AS nome_fornitore,
  o.id                                          AS id_ordine,
  o.id_negozio                                  AS id_negozio,
  o.data_consegna                               AS data_consegna,
  o.stato                                       AS stato,
  COALESCE(SUM(c.quantita), 0)                  AS totale_pezzi,
  COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2)
                                                AS totale_importo
FROM ordine_fornitore o
LEFT JOIN contiene c ON c.id_ordine = o.id
LEFT JOIN fornitore f ON f.p_iva = o.p_iva
GROUP BY o.p_iva, f.nome, o.id, o.id_negozio, o.data_consegna, o.stato;

-- ---------------------------------------------------------
-- 3) Saldi punti > 300 (vista standard aggiornata)
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_clienti_saldo_punti_sup_300;
CREATE VIEW v_clienti_saldo_punti_sup_300 AS
SELECT
  t.id_cliente                                  AS id_cliente,
  u.nome                                        AS nome_cliente,
  u.email                                       AS email_cliente,
  c.codice_fiscale                              AS codice_fiscale,
  t.id                                          AS id_tessera,
  t.id_negozio                                  AS id_negozio_emittente,
  t.saldo_punti                                 AS saldo_punti
FROM tessera t
JOIN cliente c ON c.id = t.id_cliente
JOIN utente u  ON u.id = c.id
WHERE t.saldo_punti > 300;

-- ---------------------------------------------------------
-- 4) Storico tessere negozi chiusi (post-ristrutturazione)
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_tessere_negozi_chiusi;
CREATE VIEW v_tessere_negozi_chiusi AS
SELECT
  t.id                                          AS id_tessera,
  t.id_cliente                                  AS id_cliente,
  u.nome                                        AS nome_cliente,
  u.email                                       AS email_cliente,
  t.id_negozio                                  AS id_negozio_emittente,
  n.indirizzo                                   AS indirizzo_negozio_emittente,
  t.data_richiesta                              AS data_richiesta,
  t.saldo_punti                                 AS saldo_punti
FROM tessera t
JOIN negozio n ON n.id = t.id_negozio
JOIN cliente c ON c.id = t.id_cliente
JOIN utente u  ON u.id = c.id
WHERE n.attivo = FALSE;

-- ---------------------------------------------------------
-- 5) Catalogo prodotti disponibili per negozio attivo (web)
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_prodotti_disponibili_negozio;
CREATE VIEW v_prodotti_disponibili_negozio AS
SELECT
  v.id_negozio                                  AS id_negozio,
  n.indirizzo                                   AS indirizzo_negozio,
  v.id_prodotto                                 AS id_prodotto,
  p.nome                                        AS nome_prodotto,
  p.descrizione                                 AS descrizione,
  p.immagine_url                                AS immagine_url,
  v.prezzo                                      AS prezzo_vendita,
  v.quantita                                    AS quantita_disponibile
FROM vende v
JOIN negozio n  ON n.id = v.id_negozio
JOIN prodotto p ON p.id = v.id_prodotto
WHERE n.attivo = TRUE
  AND v.quantita > 0;
