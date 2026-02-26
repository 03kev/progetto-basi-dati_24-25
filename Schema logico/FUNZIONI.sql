-- =========================================================
-- FUNZIONI (PostgreSQL / PLpgSQL)
-- Coerenti con:
-- - Schema logico/DDL.txt
-- - docs/05_oggetti_db_trigger_funzioni_viste.md
-- =========================================================

SET search_path TO catena, public;

-- Scelta progettuale condivisa: hashing password nel DB.
-- Richiede pgcrypto per crypt().
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =========================================================
-- 1) Selezione fornitori / supporto rifornimento
-- =========================================================

DROP FUNCTION IF EXISTS fn_fornitori_disponibili(INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION fn_fornitori_disponibili(
  p_id_prodotto INTEGER,
  p_quantita_richiesta INTEGER
)
RETURNS TABLE (
  p_iva VARCHAR(11),
  prezzo_unitario NUMERIC(12,2),
  quantita_disponibile INTEGER
)
AS $$
BEGIN
  IF p_id_prodotto IS NULL OR p_quantita_richiesta IS NULL OR p_quantita_richiesta <= 0 THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT f.p_iva, f.prezzo_unitario, f.quantita_disponibile
  FROM fornisce f
  WHERE f.id_prodotto = p_id_prodotto
    AND f.quantita_disponibile >= p_quantita_richiesta
  ORDER BY f.prezzo_unitario ASC, f.p_iva ASC;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_fornitore_migliore(INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION fn_fornitore_migliore(
  p_id_prodotto INTEGER,
  p_quantita_richiesta INTEGER
)
RETURNS VARCHAR(11)
AS $$
DECLARE
  v_piva VARCHAR(11);
BEGIN
  SELECT fd.p_iva
  INTO v_piva
  FROM fn_fornitori_disponibili(p_id_prodotto, p_quantita_richiesta) fd
  LIMIT 1;

  RETURN v_piva;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_best_supplier(INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION fn_best_supplier(
  p_id_prodotto INTEGER,
  p_quantita_richiesta INTEGER
)
RETURNS VARCHAR(11)
AS $$
BEGIN
  RETURN fn_fornitore_migliore(p_id_prodotto, p_quantita_richiesta);
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_prodotti_non_forniti_da(VARCHAR);
CREATE OR REPLACE FUNCTION fn_prodotti_non_forniti_da(
  p_piva VARCHAR(11)
)
RETURNS TABLE (
  id INTEGER,
  nome VARCHAR(50),
  descrizione TEXT,
  immagine_url TEXT
)
AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.nome, p.descrizione, p.immagine_url
  FROM prodotto p
  WHERE NOT EXISTS (
    SELECT 1
    FROM fornisce f
    WHERE f.p_iva = p_piva
      AND f.id_prodotto = p.id
  )
  ORDER BY p.id;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- 2) Punti / sconti / tessera
-- =========================================================

DROP FUNCTION IF EXISTS fn_sconto_da_punti(INTEGER);
CREATE OR REPLACE FUNCTION fn_sconto_da_punti(
  p_saldo_punti INTEGER
)
RETURNS SMALLINT
AS $$
BEGIN
  IF p_saldo_punti IS NULL OR p_saldo_punti < 100 THEN
    RETURN 0;
  ELSIF p_saldo_punti >= 300 THEN
    RETURN 30;
  ELSIF p_saldo_punti >= 200 THEN
    RETURN 15;
  ELSE
    RETURN 5;
  END IF;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_punti_da_totale(NUMERIC);
CREATE OR REPLACE FUNCTION fn_punti_da_totale(
  p_totale_pagato NUMERIC(12,2)
)
RETURNS INTEGER
AS $$
BEGIN
  IF p_totale_pagato IS NULL OR p_totale_pagato <= 0 THEN
    RETURN 0;
  END IF;

  RETURN floor(p_totale_pagato)::INTEGER;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_cliente_ha_tessera(INTEGER);
CREATE OR REPLACE FUNCTION fn_cliente_ha_tessera(
  p_id_cliente INTEGER
)
RETURNS BOOLEAN
AS $$
BEGIN
  PERFORM 1
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente;

  RETURN FOUND;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_has_tessera_attiva(INTEGER);
CREATE OR REPLACE FUNCTION fn_has_tessera_attiva(
  p_id_cliente INTEGER
)
RETURNS BOOLEAN
AS $$
BEGIN
  RETURN fn_cliente_ha_tessera(p_id_cliente);
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_tessera_cliente(INTEGER);
CREATE OR REPLACE FUNCTION fn_tessera_cliente(
  p_id_cliente INTEGER
)
RETURNS TABLE (
  id_tessera INTEGER,
  id_cliente INTEGER,
  id_negozio INTEGER,
  data_richiesta DATE,
  saldo_punti INTEGER
)
AS $$
BEGIN
  RETURN QUERY
  SELECT t.id, t.id_cliente, t.id_negozio, t.data_richiesta, t.saldo_punti
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_saldo_punti_cliente(INTEGER);
CREATE OR REPLACE FUNCTION fn_saldo_punti_cliente(
  p_id_cliente INTEGER
)
RETURNS INTEGER
AS $$
DECLARE
  v_saldo INTEGER;
BEGIN
  SELECT t.saldo_punti
  INTO v_saldo
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente;

  RETURN COALESCE(v_saldo, 0);
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_sconto_da_cliente(INTEGER);
CREATE OR REPLACE FUNCTION fn_sconto_da_cliente(
  p_id_cliente INTEGER
)
RETURNS SMALLINT
AS $$
DECLARE
  v_saldo INTEGER;
BEGIN
  v_saldo := fn_saldo_punti_cliente(p_id_cliente);
  RETURN fn_sconto_da_punti(v_saldo);
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_sconti_disponibili_cliente(INTEGER);
CREATE OR REPLACE FUNCTION fn_sconti_disponibili_cliente(
  p_id_cliente INTEGER
)
RETURNS TABLE (
  punti_soglia INTEGER,
  sconto_percentuale SMALLINT
)
AS $$
DECLARE
  v_saldo INTEGER;
BEGIN
  v_saldo := fn_saldo_punti_cliente(p_id_cliente);

  RETURN QUERY SELECT 0::INTEGER, 0::SMALLINT;

  IF v_saldo >= 100 THEN
    RETURN QUERY SELECT 100::INTEGER, 5::SMALLINT;
  END IF;

  IF v_saldo >= 200 THEN
    RETURN QUERY SELECT 200::INTEGER, 15::SMALLINT;
  END IF;

  IF v_saldo >= 300 THEN
    RETURN QUERY SELECT 300::INTEGER, 30::SMALLINT;
  END IF;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- 3) Login / autenticazione ruoli
-- =========================================================

DROP FUNCTION IF EXISTS fn_login_utente(VARCHAR, TEXT);
CREATE OR REPLACE FUNCTION fn_login_utente(
  p_email VARCHAR(255),
  p_password_plain TEXT
)
RETURNS INTEGER
AS $$
DECLARE
  v_id INTEGER;
BEGIN
  IF p_email IS NULL OR p_password_plain IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT u.id
  INTO v_id
  FROM utente u
  WHERE lower(u.email) = lower(p_email)
    AND (
      u.password_hash = p_password_plain
      OR u.password_hash = crypt(p_password_plain, u.password_hash)
    )
  ORDER BY u.id
  LIMIT 1;

  RETURN v_id;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_login_cliente(VARCHAR, TEXT);
CREATE OR REPLACE FUNCTION fn_login_cliente(
  p_email VARCHAR(255),
  p_password_plain TEXT
)
RETURNS INTEGER
AS $$
DECLARE
  v_id_utente INTEGER;
BEGIN
  v_id_utente := fn_login_utente(p_email, p_password_plain);

  IF v_id_utente IS NULL THEN
    RETURN NULL;
  END IF;

  PERFORM 1
  FROM cliente c
  WHERE c.id = v_id_utente;

  IF FOUND THEN
    RETURN v_id_utente;
  END IF;

  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_login_manager(VARCHAR, TEXT);
CREATE OR REPLACE FUNCTION fn_login_manager(
  p_email VARCHAR(255),
  p_password_plain TEXT
)
RETURNS INTEGER
AS $$
DECLARE
  v_id_utente INTEGER;
BEGIN
  v_id_utente := fn_login_utente(p_email, p_password_plain);

  IF v_id_utente IS NULL THEN
    RETURN NULL;
  END IF;

  PERFORM 1
  FROM manager m
  WHERE m.id = v_id_utente;

  IF FOUND THEN
    RETURN v_id_utente;
  END IF;

  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- 4) Query di supporto report / area manager-fornitore
-- =========================================================

DROP FUNCTION IF EXISTS fn_ordini_fornitore(VARCHAR);
CREATE OR REPLACE FUNCTION fn_ordini_fornitore(
  p_piva VARCHAR(11)
)
RETURNS TABLE (
  id_ordine INTEGER,
  id_negozio INTEGER,
  p_iva VARCHAR(11),
  data_consegna DATE,
  stato VARCHAR(12),
  totale_importo NUMERIC(12,2)
)
AS $$
BEGIN
  RETURN QUERY
  SELECT
    o.id,
    o.id_negozio,
    o.p_iva,
    o.data_consegna,
    o.stato,
    COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2) AS totale_importo
  FROM ordine_fornitore o
  LEFT JOIN contiene c ON c.id_ordine = o.id
  WHERE o.p_iva = p_piva
  GROUP BY o.id, o.id_negozio, o.p_iva, o.data_consegna, o.stato
  ORDER BY o.data_consegna DESC, o.id DESC;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_ordini_fornitore_attivi(VARCHAR, DATE);
CREATE OR REPLACE FUNCTION fn_ordini_fornitore_attivi(
  p_piva VARCHAR(11),
  p_data_riferimento DATE DEFAULT CURRENT_DATE
)
RETURNS TABLE (
  id_ordine INTEGER,
  id_negozio INTEGER,
  p_iva VARCHAR(11),
  data_consegna DATE,
  stato VARCHAR(12),
  totale_importo NUMERIC(12,2)
)
AS $$
BEGIN
  RETURN QUERY
  SELECT
    o.id,
    o.id_negozio,
    o.p_iva,
    o.data_consegna,
    o.stato,
    COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2) AS totale_importo
  FROM ordine_fornitore o
  LEFT JOIN contiene c ON c.id_ordine = o.id
  WHERE o.p_iva = p_piva
    AND (o.stato = 'EMESSO' OR o.data_consegna >= p_data_riferimento)
  GROUP BY o.id, o.id_negozio, o.p_iva, o.data_consegna, o.stato
  ORDER BY o.data_consegna ASC, o.id ASC;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_ordini_fornitore_storico(VARCHAR, DATE);
CREATE OR REPLACE FUNCTION fn_ordini_fornitore_storico(
  p_piva VARCHAR(11),
  p_data_riferimento DATE DEFAULT CURRENT_DATE
)
RETURNS TABLE (
  id_ordine INTEGER,
  id_negozio INTEGER,
  p_iva VARCHAR(11),
  data_consegna DATE,
  stato VARCHAR(12),
  totale_importo NUMERIC(12,2)
)
AS $$
BEGIN
  RETURN QUERY
  SELECT
    o.id,
    o.id_negozio,
    o.p_iva,
    o.data_consegna,
    o.stato,
    COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2) AS totale_importo
  FROM ordine_fornitore o
  LEFT JOIN contiene c ON c.id_ordine = o.id
  WHERE o.p_iva = p_piva
    AND o.stato = 'CONSEGNATO'
    AND o.data_consegna < p_data_riferimento
  GROUP BY o.id, o.id_negozio, o.p_iva, o.data_consegna, o.stato
  ORDER BY o.data_consegna DESC, o.id DESC;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_ordini_negozio(INTEGER);
CREATE OR REPLACE FUNCTION fn_ordini_negozio(
  p_id_negozio INTEGER
)
RETURNS TABLE (
  id_ordine INTEGER,
  id_negozio INTEGER,
  p_iva VARCHAR(11),
  data_consegna DATE,
  stato VARCHAR(12),
  totale_importo NUMERIC(12,2)
)
AS $$
BEGIN
  RETURN QUERY
  SELECT
    o.id,
    o.id_negozio,
    o.p_iva,
    o.data_consegna,
    o.stato,
    COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2) AS totale_importo
  FROM ordine_fornitore o
  LEFT JOIN contiene c ON c.id_ordine = o.id
  WHERE o.id_negozio = p_id_negozio
  GROUP BY o.id, o.id_negozio, o.p_iva, o.data_consegna, o.stato
  ORDER BY o.data_consegna DESC, o.id DESC;
END;
$$ LANGUAGE plpgsql;

DROP FUNCTION IF EXISTS fn_fatture_negozio(INTEGER);
CREATE OR REPLACE FUNCTION fn_fatture_negozio(
  p_id_negozio INTEGER
)
RETURNS TABLE (
  id_fattura INTEGER,
  id_cliente INTEGER,
  id_negozio INTEGER,
  data_emissione DATE,
  sconto_percentuale SMALLINT,
  punti_usati INTEGER,
  totale_lordo NUMERIC(12,2),
  totale_pagato NUMERIC(12,2)
)
AS $$
BEGIN
  RETURN QUERY
  SELECT
    f.id,
    f.id_cliente,
    f.id_negozio,
    f.data_emissione,
    f.sconto_percentuale,
    f.punti_usati,
    f.totale_lordo,
    f.totale_pagato
  FROM fattura f
  WHERE f.id_negozio = p_id_negozio
  ORDER BY f.data_emissione DESC, f.id DESC;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- 5) Procedure di finalizzazione (scelta sconto cliente)
-- =========================================================

DROP PROCEDURE IF EXISTS sp_finalizza_fattura(INTEGER, BOOLEAN);
DROP PROCEDURE IF EXISTS sp_finalizza_fattura(INTEGER, INTEGER);
CREATE OR REPLACE PROCEDURE sp_finalizza_fattura(
  p_id_fattura INTEGER,
  p_punti_da_usare INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_cliente INTEGER;
  v_id_negozio INTEGER;
  v_totale_lordo NUMERIC(12,2);
  v_totale_pagato NUMERIC(12,2);
  v_sconto_percentuale SMALLINT;
  v_sconto_euro NUMERIC(12,2);
  v_saldo_corrente INTEGER;
  v_punti_maturati INTEGER;
  v_riga RECORD;
BEGIN
  IF p_id_fattura IS NULL THEN
    RAISE EXCEPTION 'id_fattura obbligatorio';
  END IF;

  IF p_punti_da_usare IS NULL OR p_punti_da_usare NOT IN (0, 100, 200, 300) THEN
    RAISE EXCEPTION 'punti_da_usare non valido: %, ammessi {0,100,200,300}', p_punti_da_usare;
  END IF;

  SELECT f.id_cliente, f.id_negozio
  INTO v_id_cliente, v_id_negozio
  FROM fattura f
  WHERE f.id = p_id_fattura
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fattura % inesistente', p_id_fattura;
  END IF;

  IF v_id_negozio IS NULL THEN
    RAISE EXCEPTION 'Fattura % senza negozio associato (id_negozio NULL)', p_id_fattura;
  END IF;

  PERFORM 1
  FROM comprato c
  WHERE c.id_fattura = p_id_fattura;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fattura % non finalizzabile: nessuna riga in comprato', p_id_fattura;
  END IF;

  SELECT COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2)
  INTO v_totale_lordo
  FROM comprato c
  WHERE c.id_fattura = p_id_fattura;

  IF p_punti_da_usare > 0 THEN
    IF v_id_cliente IS NULL THEN
      RAISE EXCEPTION 'Fattura % senza cliente: non posso usare punti', p_id_fattura;
    END IF;

    SELECT t.saldo_punti
    INTO v_saldo_corrente
    FROM tessera t
    WHERE t.id_cliente = v_id_cliente
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Cliente % senza tessera: non posso usare punti', v_id_cliente;
    END IF;

    IF v_saldo_corrente < p_punti_da_usare THEN
      RAISE EXCEPTION 'Punti insufficienti: saldo %, richiesti %', v_saldo_corrente, p_punti_da_usare;
    END IF;
  END IF;

  v_sconto_percentuale := fn_sconto_da_punti(p_punti_da_usare);
  v_sconto_euro := ROUND(v_totale_lordo * (v_sconto_percentuale::NUMERIC / 100.0), 2);

  IF v_sconto_euro > 100.00 THEN
    v_sconto_euro := 100.00;
  END IF;

  IF v_sconto_euro > v_totale_lordo THEN
    v_sconto_euro := v_totale_lordo;
  END IF;

  v_totale_pagato := v_totale_lordo - v_sconto_euro;

  UPDATE fattura f
  SET sconto_percentuale = v_sconto_percentuale,
      punti_usati = p_punti_da_usare,
      totale_lordo = v_totale_lordo,
      totale_pagato = v_totale_pagato
  WHERE f.id = p_id_fattura;

  FOR v_riga IN
    SELECT c.id_prodotto, c.quantita
    FROM comprato c
    WHERE c.id_fattura = p_id_fattura
  LOOP
    UPDATE vende v
    SET quantita = v.quantita - v_riga.quantita
    WHERE v.id_negozio = v_id_negozio
      AND v.id_prodotto = v_riga.id_prodotto
      AND v.quantita >= v_riga.quantita;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Stock insufficiente per negozio %, prodotto %', v_id_negozio, v_riga.id_prodotto;
    END IF;
  END LOOP;

  IF v_id_cliente IS NOT NULL THEN
    SELECT t.saldo_punti
    INTO v_saldo_corrente
    FROM tessera t
    WHERE t.id_cliente = v_id_cliente
    FOR UPDATE;

    IF FOUND THEN
      v_punti_maturati := fn_punti_da_totale(v_totale_pagato);

      UPDATE tessera t
      SET saldo_punti = t.saldo_punti - p_punti_da_usare + v_punti_maturati
      WHERE t.id_cliente = v_id_cliente;
    END IF;
  END IF;
END;
$$;
