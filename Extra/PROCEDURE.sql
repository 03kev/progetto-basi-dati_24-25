-- =========================================================
-- PROCEDURE (PostgreSQL / PLpgSQL)
-- Coerenti con:
-- - Schema logico/DDL.txt
-- - docs/05_oggetti_db_trigger_funzioni_viste.md
-- =========================================================

SET search_path TO catena, public;

-- Nota: le procedure che usano crypt()/gen_salt() richiedono pgcrypto.
-- Se non presente nel DB target, abilitarla con:
-- CREATE EXTENSION IF NOT EXISTS pgcrypto;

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

-- =========================================================
-- 7) Tipi compositi per procedure con input array
-- =========================================================

DROP TYPE IF EXISTS tp_riga_checkout CASCADE;
DROP TYPE IF EXISTS tp_punti_checkout CASCADE;
DROP TYPE IF EXISTS tp_riga_ordine CASCADE;
DROP TYPE IF EXISTS tp_riga_ordine_risolta CASCADE;

CREATE TYPE tp_riga_ordine AS (
  id_prodotto INTEGER,
  quantita INTEGER
);

CREATE TYPE tp_riga_ordine_risolta AS (
  id_prodotto INTEGER,
  quantita INTEGER,
  p_iva VARCHAR(11),
  prezzo_unitario NUMERIC(12,2)
);

CREATE TYPE tp_riga_checkout AS (
  id_negozio INTEGER,
  id_prodotto INTEGER,
  quantita INTEGER
);

CREATE TYPE tp_punti_checkout AS (
  id_negozio INTEGER,
  punti_da_usare INTEGER
);

-- =========================================================
-- 8) Procedure core: ordini, checkout, consegna
-- =========================================================

DROP PROCEDURE IF EXISTS sp_crea_ordini_multi_prodotto(INTEGER, tp_riga_ordine[]);
CREATE OR REPLACE PROCEDURE sp_crea_ordini_multi_prodotto(
  p_id_negozio INTEGER,
  p_righe tp_riga_ordine[]
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_riga tp_riga_ordine;
  v_riga_risolta tp_riga_ordine_risolta;
  v_righe_compatte tp_riga_ordine[] := ARRAY[]::tp_riga_ordine[];
  v_righe_risolte tp_riga_ordine_risolta[] := ARRAY[]::tp_riga_ordine_risolta[];
  v_lista_fornitori VARCHAR(11)[] := ARRAY[]::VARCHAR(11)[];
  v_piva VARCHAR(11);
  v_prezzo NUMERIC(12,2);
  v_id_ordine INTEGER;
  v_idx INTEGER;
  v_trovata BOOLEAN;
  v_attivo BOOLEAN;
BEGIN
  IF p_id_negozio IS NULL THEN
    RAISE EXCEPTION 'id_negozio obbligatorio';
  END IF;

  SELECT n.attivo
  INTO v_attivo
  FROM negozio n
  WHERE n.id = p_id_negozio
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', p_id_negozio;
  END IF;

  IF v_attivo = FALSE THEN
    RAISE EXCEPTION 'Negozio % non attivo: impossibile creare ordini', p_id_negozio;
  END IF;

  IF p_righe IS NULL OR array_length(p_righe, 1) IS NULL THEN
    RAISE EXCEPTION 'Elenco prodotti vuoto';
  END IF;

  FOREACH v_riga IN ARRAY p_righe LOOP
    IF v_riga.id_prodotto IS NULL OR v_riga.quantita IS NULL OR v_riga.quantita <= 0 THEN
      RAISE EXCEPTION 'Riga ordine non valida (id_prodotto %, quantita %)', v_riga.id_prodotto, v_riga.quantita;
    END IF;

    v_trovata := FALSE;
    IF array_length(v_righe_compatte, 1) IS NOT NULL THEN
      FOR v_idx IN 1 .. array_length(v_righe_compatte, 1) LOOP
        IF v_righe_compatte[v_idx].id_prodotto = v_riga.id_prodotto THEN
          v_righe_compatte[v_idx].quantita := v_righe_compatte[v_idx].quantita + v_riga.quantita;
          v_trovata := TRUE;
          EXIT;
        END IF;
      END LOOP;
    END IF;

    IF NOT v_trovata THEN
      v_righe_compatte := array_append(v_righe_compatte, ROW(v_riga.id_prodotto, v_riga.quantita)::tp_riga_ordine);
    END IF;
  END LOOP;

  FOREACH v_riga IN ARRAY v_righe_compatte LOOP
    v_piva := fn_fornitore_migliore(v_riga.id_prodotto, v_riga.quantita);
    IF v_piva IS NULL THEN
      RAISE EXCEPTION 'Nessun fornitore disponibile per prodotto % (quantita %)',
        v_riga.id_prodotto, v_riga.quantita;
    END IF;

    SELECT f.prezzo_unitario
    INTO v_prezzo
    FROM fornisce f
    WHERE f.p_iva = v_piva
      AND f.id_prodotto = v_riga.id_prodotto;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Prezzo non trovato per fornitore % e prodotto %', v_piva, v_riga.id_prodotto;
    END IF;

    v_righe_risolte := array_append(
      v_righe_risolte,
      ROW(v_riga.id_prodotto, v_riga.quantita, v_piva, v_prezzo)::tp_riga_ordine_risolta
    );

    IF array_position(v_lista_fornitori, v_piva) IS NULL THEN
      v_lista_fornitori := array_append(v_lista_fornitori, v_piva);
    END IF;
  END LOOP;

  IF array_length(v_lista_fornitori, 1) IS NULL THEN
    RAISE EXCEPTION 'Nessuna riga ordine valida da processare';
  END IF;

  FOREACH v_piva IN ARRAY v_lista_fornitori LOOP
    INSERT INTO ordine_fornitore(id_negozio, p_iva, data_consegna, stato)
    VALUES (p_id_negozio, v_piva, CURRENT_DATE + 7, 'EMESSO');

    SELECT currval(pg_get_serial_sequence('ordine_fornitore', 'id'))::INTEGER
    INTO v_id_ordine;

    FOR v_idx IN 1 .. array_length(v_righe_risolte, 1) LOOP
      v_riga_risolta := v_righe_risolte[v_idx];
      IF v_riga_risolta.p_iva = v_piva THEN
        INSERT INTO contiene(id_ordine, id_prodotto, quantita, prezzo_unitario)
        VALUES (
          v_id_ordine,
          v_riga_risolta.id_prodotto,
          v_riga_risolta.quantita,
          v_riga_risolta.prezzo_unitario
        );
      END IF;
    END LOOP;

    PERFORM 1
    FROM contiene c
    WHERE c.id_ordine = v_id_ordine;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Ordine % senza righe (errore di coerenza)', v_id_ordine;
    END IF;
  END LOOP;
END;
$$;

DROP PROCEDURE IF EXISTS sp_checkout_multi_negozio(INTEGER, tp_riga_checkout[], tp_punti_checkout[]);
DROP PROCEDURE IF EXISTS sp_checkout_multi_negozio(INTEGER, tp_riga_checkout[], INTEGER);
CREATE OR REPLACE PROCEDURE sp_checkout_multi_negozio(
  p_id_cliente INTEGER,
  p_righe_con_negozio tp_riga_checkout[],
  p_punti_da_usare INTEGER DEFAULT 0
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_riga tp_riga_checkout;
  v_negozi INTEGER[] := ARRAY[]::INTEGER[];
  v_id_negozio INTEGER;
  v_id_fattura INTEGER;
  v_prezzo NUMERIC(12,2);
  v_stock INTEGER;
  v_quantita_gia INTEGER;
  v_attivo BOOLEAN;
  v_punti_da_usare_globale INTEGER := 0;
  v_id_fatture INTEGER[] := ARRAY[]::INTEGER[];
  v_idx INTEGER;
  v_totale_lordo_globale NUMERIC(12,2) := 0;
  v_totale_pagato_globale NUMERIC(12,2) := 0;
  v_sconto_percentuale SMALLINT := 0;
  v_sconto_euro_globale NUMERIC(12,2) := 0;
  v_sconto_residuo NUMERIC(12,2) := 0;
  v_fattura_lordo NUMERIC(12,2) := 0;
  v_fattura_sconto NUMERIC(12,2) := 0;
  v_fattura_pagato NUMERIC(12,2) := 0;
  v_saldo_corrente INTEGER;
  v_punti_maturati INTEGER;
BEGIN
  IF p_id_cliente IS NULL THEN
    RAISE EXCEPTION 'id_cliente obbligatorio';
  END IF;

  PERFORM 1
  FROM cliente c
  WHERE c.id = p_id_cliente;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cliente % inesistente', p_id_cliente;
  END IF;

  IF p_righe_con_negozio IS NULL OR array_length(p_righe_con_negozio, 1) IS NULL THEN
    RAISE EXCEPTION 'Carrello vuoto';
  END IF;

  FOREACH v_riga IN ARRAY p_righe_con_negozio LOOP
    IF v_riga.id_negozio IS NULL OR v_riga.id_prodotto IS NULL OR v_riga.quantita IS NULL OR v_riga.quantita <= 0 THEN
      RAISE EXCEPTION 'Riga checkout non valida (negozio %, prodotto %, quantita %)',
        v_riga.id_negozio, v_riga.id_prodotto, v_riga.quantita;
    END IF;

    IF array_position(v_negozi, v_riga.id_negozio) IS NULL THEN
      v_negozi := array_append(v_negozi, v_riga.id_negozio);
    END IF;
  END LOOP;

  v_punti_da_usare_globale := COALESCE(p_punti_da_usare, 0);
  IF v_punti_da_usare_globale NOT IN (0, 100, 200, 300) THEN
    RAISE EXCEPTION 'Punti da usare non validi: %, ammessi {0,100,200,300}', v_punti_da_usare_globale;
  END IF;

  IF v_punti_da_usare_globale > 0 THEN
    SELECT t.saldo_punti
    INTO v_saldo_corrente
    FROM tessera t
    WHERE t.id_cliente = p_id_cliente
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Cliente % senza tessera: non posso usare punti', p_id_cliente;
    END IF;

    IF v_saldo_corrente < v_punti_da_usare_globale THEN
      RAISE EXCEPTION 'Punti insufficienti: saldo %, richiesti %', v_saldo_corrente, v_punti_da_usare_globale;
    END IF;
  END IF;

  FOREACH v_id_negozio IN ARRAY v_negozi LOOP
    SELECT n.attivo
    INTO v_attivo
    FROM negozio n
    WHERE n.id = v_id_negozio
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Negozio % inesistente', v_id_negozio;
    END IF;

    IF v_attivo = FALSE THEN
      RAISE EXCEPTION 'Negozio % non attivo: checkout bloccato', v_id_negozio;
    END IF;

    INSERT INTO fattura(
      id_cliente,
      id_negozio,
      data_emissione,
      sconto_percentuale,
      punti_usati,
      totale_lordo,
      totale_pagato
    )
    VALUES (
      p_id_cliente,
      v_id_negozio,
      CURRENT_DATE,
      0,
      0,
      0,
      0
    )
    RETURNING id INTO v_id_fattura;

    v_id_fatture := array_append(v_id_fatture, v_id_fattura);

    FOREACH v_riga IN ARRAY p_righe_con_negozio LOOP
      IF v_riga.id_negozio = v_id_negozio THEN
        SELECT
          v.prezzo,
          v.quantita,
          COALESCE(c.quantita, 0)
        INTO v_prezzo, v_stock, v_quantita_gia
        FROM vende v
        LEFT JOIN comprato c
          ON c.id_fattura = v_id_fattura
         AND c.id_prodotto = v.id_prodotto
        WHERE v.id_negozio = v_id_negozio
          AND v.id_prodotto = v_riga.id_prodotto
        FOR UPDATE OF v;

        IF NOT FOUND THEN
          RAISE EXCEPTION 'Prodotto % non in vendita nel negozio %',
            v_riga.id_prodotto, v_id_negozio;
        END IF;

        IF v_stock < (v_quantita_gia + v_riga.quantita) THEN
          RAISE EXCEPTION 'Stock insufficiente nel negozio % per prodotto % (disp %, richiesta %)',
            v_id_negozio, v_riga.id_prodotto, v_stock, (v_quantita_gia + v_riga.quantita);
        END IF;

        IF v_quantita_gia = 0 THEN
          INSERT INTO comprato(id_fattura, id_prodotto, quantita, prezzo_unitario)
          VALUES (v_id_fattura, v_riga.id_prodotto, v_riga.quantita, v_prezzo);
        ELSE
          UPDATE comprato c
          SET quantita = c.quantita + v_riga.quantita
          WHERE c.id_fattura = v_id_fattura
            AND c.id_prodotto = v_riga.id_prodotto;
        END IF;
      END IF;
    END LOOP;
  END LOOP;

  IF array_length(v_id_fatture, 1) IS NULL THEN
    RAISE EXCEPTION 'Carrello vuoto';
  END IF;

  SELECT COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2)
  INTO v_totale_lordo_globale
  FROM comprato c
  WHERE c.id_fattura = ANY(v_id_fatture);

  v_sconto_percentuale := fn_sconto_da_punti(v_punti_da_usare_globale);
  v_sconto_euro_globale := ROUND(v_totale_lordo_globale * (v_sconto_percentuale::NUMERIC / 100.0), 2);

  IF v_sconto_euro_globale > 100.00 THEN
    v_sconto_euro_globale := 100.00;
  END IF;

  IF v_sconto_euro_globale > v_totale_lordo_globale THEN
    v_sconto_euro_globale := v_totale_lordo_globale;
  END IF;

  v_totale_pagato_globale := v_totale_lordo_globale - v_sconto_euro_globale;
  v_sconto_residuo := v_sconto_euro_globale;

  FOR v_idx IN array_lower(v_id_fatture, 1)..array_upper(v_id_fatture, 1) LOOP
    SELECT COALESCE(SUM(c.quantita * c.prezzo_unitario), 0)::NUMERIC(12,2)
    INTO v_fattura_lordo
    FROM comprato c
    WHERE c.id_fattura = v_id_fatture[v_idx];

    IF v_totale_lordo_globale > 0 THEN
      IF v_idx = array_upper(v_id_fatture, 1) THEN
        v_fattura_sconto := v_sconto_residuo;
      ELSE
        v_fattura_sconto := ROUND(v_sconto_euro_globale * (v_fattura_lordo / v_totale_lordo_globale), 2);
        IF v_fattura_sconto > v_sconto_residuo THEN
          v_fattura_sconto := v_sconto_residuo;
        END IF;
      END IF;
    ELSE
      v_fattura_sconto := 0;
    END IF;

    IF v_fattura_sconto > v_fattura_lordo THEN
      v_fattura_sconto := v_fattura_lordo;
    END IF;

    v_fattura_pagato := v_fattura_lordo - v_fattura_sconto;
    v_sconto_residuo := v_sconto_residuo - v_fattura_sconto;

    UPDATE fattura f
    SET sconto_percentuale = v_sconto_percentuale,
        punti_usati = CASE
          WHEN v_idx = array_lower(v_id_fatture, 1) THEN v_punti_da_usare_globale
          ELSE 0
        END,
        totale_lordo = v_fattura_lordo,
        totale_pagato = v_fattura_pagato
    WHERE f.id = v_id_fatture[v_idx];

    FOR v_riga IN
      SELECT f.id_negozio, c.id_prodotto, c.quantita
      FROM fattura f
      JOIN comprato c ON c.id_fattura = f.id
      WHERE f.id = v_id_fatture[v_idx]
    LOOP
      UPDATE vende v
      SET quantita = v.quantita - v_riga.quantita
      WHERE v.id_negozio = v_riga.id_negozio
        AND v.id_prodotto = v_riga.id_prodotto
        AND v.quantita >= v_riga.quantita;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'Stock insufficiente per negozio %, prodotto %',
          v_riga.id_negozio, v_riga.id_prodotto;
      END IF;
    END LOOP;
  END LOOP;

  SELECT t.saldo_punti
  INTO v_saldo_corrente
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente
  FOR UPDATE;

  IF FOUND THEN
    v_punti_maturati := fn_punti_da_totale(v_totale_pagato_globale);
    UPDATE tessera t
    SET saldo_punti = t.saldo_punti - v_punti_da_usare_globale + v_punti_maturati
    WHERE t.id_cliente = p_id_cliente;
  END IF;
END;
$$;

DROP PROCEDURE IF EXISTS sp_conferma_consegna_ordine(INTEGER);
CREATE OR REPLACE PROCEDURE sp_conferma_consegna_ordine(
  p_id_ordine INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_negozio INTEGER;
  v_stato VARCHAR(12);
  v_riga RECORD;
  v_ha_righe BOOLEAN := FALSE;
BEGIN
  IF p_id_ordine IS NULL THEN
    RAISE EXCEPTION 'id_ordine obbligatorio';
  END IF;

  SELECT o.id_negozio, o.stato
  INTO v_id_negozio, v_stato
  FROM ordine_fornitore o
  WHERE o.id = p_id_ordine
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Ordine % inesistente', p_id_ordine;
  END IF;

  IF v_stato <> 'EMESSO' THEN
    RAISE EXCEPTION 'Transizione non valida per ordine % (stato attuale: %)', p_id_ordine, v_stato;
  END IF;

  IF v_id_negozio IS NULL THEN
    RAISE EXCEPTION 'Ordine % senza negozio associato', p_id_ordine;
  END IF;

  UPDATE ordine_fornitore o
  SET stato = 'CONSEGNATO'
  WHERE o.id = p_id_ordine;

  FOR v_riga IN
    SELECT c.id_prodotto, c.quantita
    FROM contiene c
    WHERE c.id_ordine = p_id_ordine
  LOOP
    v_ha_righe := TRUE;

    UPDATE vende v
    SET quantita = v.quantita + v_riga.quantita
    WHERE v.id_negozio = v_id_negozio
      AND v.id_prodotto = v_riga.id_prodotto;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Prodotto % non presente nel listino del negozio %',
        v_riga.id_prodotto, v_id_negozio;
    END IF;
  END LOOP;

  IF NOT v_ha_righe THEN
    RAISE EXCEPTION 'Ordine % senza righe in contiene', p_id_ordine;
  END IF;
END;
$$;

-- =========================================================
-- 9) Procedure area account e dominio applicativo
-- =========================================================

DROP PROCEDURE IF EXISTS sp_cambia_password_utente(INTEGER, TEXT, TEXT);
CREATE OR REPLACE PROCEDURE sp_cambia_password_utente(
  p_id_utente INTEGER,
  p_password_attuale TEXT,
  p_password_nuova TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_hash TEXT;
BEGIN
  IF p_id_utente IS NULL OR p_password_attuale IS NULL OR p_password_nuova IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  SELECT u.password_hash
  INTO v_hash
  FROM utente u
  WHERE u.id = p_id_utente
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Utente % inesistente', p_id_utente;
  END IF;

  IF NOT (
    v_hash = p_password_attuale
    OR v_hash = crypt(p_password_attuale, v_hash)
  ) THEN
    RAISE EXCEPTION 'Password attuale errata';
  END IF;

  UPDATE utente u
  SET password_hash = crypt(p_password_nuova, gen_salt('md5'))
  WHERE u.id = p_id_utente;
END;
$$;

DROP PROCEDURE IF EXISTS sp_crea_cliente(VARCHAR, VARCHAR, TEXT, VARCHAR);
CREATE OR REPLACE PROCEDURE sp_crea_cliente(
  p_nome VARCHAR(50),
  p_email VARCHAR(255),
  p_password_plain TEXT,
  p_codice_fiscale VARCHAR(16)
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_utente INTEGER;
BEGIN
  IF p_nome IS NULL OR p_email IS NULL OR p_password_plain IS NULL OR p_codice_fiscale IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  INSERT INTO utente(nome, email, password_hash)
  VALUES (p_nome, p_email, crypt(p_password_plain, gen_salt('md5')));

  SELECT currval(pg_get_serial_sequence('utente', 'id'))::INTEGER
  INTO v_id_utente;

  INSERT INTO cliente(id, codice_fiscale)
  VALUES (v_id_utente, p_codice_fiscale);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Cliente non creato: email o codice fiscale gia presenti';
END;
$$;

DROP PROCEDURE IF EXISTS sp_aggiorna_cliente(INTEGER, VARCHAR, VARCHAR, VARCHAR);
CREATE OR REPLACE PROCEDURE sp_aggiorna_cliente(
  p_id_cliente INTEGER,
  p_nome VARCHAR(50),
  p_email VARCHAR(255),
  p_codice_fiscale VARCHAR(16)
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_cliente IS NULL OR p_nome IS NULL OR p_email IS NULL OR p_codice_fiscale IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  PERFORM 1
  FROM cliente c
  WHERE c.id = p_id_cliente;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cliente % inesistente', p_id_cliente;
  END IF;

  UPDATE utente u
  SET nome = p_nome,
      email = p_email
  WHERE u.id = p_id_cliente;

  UPDATE cliente c
  SET codice_fiscale = p_codice_fiscale
  WHERE c.id = p_id_cliente;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Aggiornamento cliente fallito: email o codice fiscale gia presenti';
END;
$$;

DROP PROCEDURE IF EXISTS sp_elimina_cliente(INTEGER);
CREATE OR REPLACE PROCEDURE sp_elimina_cliente(
  p_id_cliente INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_cliente IS NULL THEN
    RAISE EXCEPTION 'id_cliente obbligatorio';
  END IF;

  PERFORM 1
  FROM cliente c
  WHERE c.id = p_id_cliente;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cliente % inesistente', p_id_cliente;
  END IF;

  DELETE FROM utente u
  WHERE u.id = p_id_cliente;
END;
$$;

DROP PROCEDURE IF EXISTS sp_crea_manager(VARCHAR, VARCHAR, TEXT, VARCHAR);
CREATE OR REPLACE PROCEDURE sp_crea_manager(
  p_nome VARCHAR(50),
  p_email VARCHAR(255),
  p_password_plain TEXT,
  p_telefono VARCHAR(20)
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_utente INTEGER;
BEGIN
  IF p_nome IS NULL OR p_email IS NULL OR p_password_plain IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  INSERT INTO utente(nome, email, password_hash)
  VALUES (p_nome, p_email, crypt(p_password_plain, gen_salt('md5')));

  SELECT currval(pg_get_serial_sequence('utente', 'id'))::INTEGER
  INTO v_id_utente;

  INSERT INTO manager(id, telefono)
  VALUES (v_id_utente, p_telefono);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Manager non creato: email gia presente';
END;
$$;

DROP PROCEDURE IF EXISTS sp_aggiorna_manager(INTEGER, VARCHAR, VARCHAR, VARCHAR);
CREATE OR REPLACE PROCEDURE sp_aggiorna_manager(
  p_id_manager INTEGER,
  p_nome VARCHAR(50),
  p_email VARCHAR(255),
  p_telefono VARCHAR(20)
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_manager IS NULL OR p_nome IS NULL OR p_email IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  PERFORM 1
  FROM manager m
  WHERE m.id = p_id_manager;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manager % inesistente', p_id_manager;
  END IF;

  UPDATE utente u
  SET nome = p_nome,
      email = p_email
  WHERE u.id = p_id_manager;

  UPDATE manager m
  SET telefono = p_telefono
  WHERE m.id = p_id_manager;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Aggiornamento manager fallito: email gia presente';
END;
$$;

DROP PROCEDURE IF EXISTS sp_crea_negozio(TEXT, TEXT, INTEGER);
CREATE OR REPLACE PROCEDURE sp_crea_negozio(
  p_indirizzo TEXT,
  p_orario TEXT,
  p_id_manager INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_indirizzo IS NULL OR p_id_manager IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  PERFORM 1
  FROM manager m
  WHERE m.id = p_id_manager;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manager % inesistente', p_id_manager;
  END IF;

  INSERT INTO negozio(indirizzo, orario, attivo, id_manager)
  VALUES (p_indirizzo, p_orario, TRUE, p_id_manager);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Manager % gia assegnato a un negozio', p_id_manager;
END;
$$;

DROP PROCEDURE IF EXISTS sp_aggiorna_negozio(INTEGER, TEXT, TEXT);
CREATE OR REPLACE PROCEDURE sp_aggiorna_negozio(
  p_id_negozio INTEGER,
  p_indirizzo TEXT,
  p_orario TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_negozio IS NULL OR p_indirizzo IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  UPDATE negozio n
  SET indirizzo = p_indirizzo,
      orario = p_orario
  WHERE n.id = p_id_negozio;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', p_id_negozio;
  END IF;
END;
$$;

DROP PROCEDURE IF EXISTS sp_imposta_stato_negozio(INTEGER, BOOLEAN);
CREATE OR REPLACE PROCEDURE sp_imposta_stato_negozio(
  p_id_negozio INTEGER,
  p_attivo BOOLEAN
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_negozio IS NULL OR p_attivo IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  UPDATE negozio n
  SET attivo = p_attivo
  WHERE n.id = p_id_negozio;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', p_id_negozio;
  END IF;
END;
$$;

DROP PROCEDURE IF EXISTS sp_crea_prodotto(VARCHAR, TEXT, TEXT);
CREATE OR REPLACE PROCEDURE sp_crea_prodotto(
  p_nome VARCHAR(50),
  p_descrizione TEXT,
  p_immagine_url TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_nome IS NULL THEN
    RAISE EXCEPTION 'nome prodotto obbligatorio';
  END IF;

  INSERT INTO prodotto(nome, descrizione, immagine_url)
  VALUES (p_nome, p_descrizione, p_immagine_url);
END;
$$;

DROP PROCEDURE IF EXISTS sp_aggiorna_prodotto(INTEGER, VARCHAR, TEXT, TEXT);
CREATE OR REPLACE PROCEDURE sp_aggiorna_prodotto(
  p_id_prodotto INTEGER,
  p_nome VARCHAR(50),
  p_descrizione TEXT,
  p_immagine_url TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_id_prodotto IS NULL OR p_nome IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  UPDATE prodotto p
  SET nome = p_nome,
      descrizione = p_descrizione,
      immagine_url = p_immagine_url
  WHERE p.id = p_id_prodotto;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Prodotto % inesistente', p_id_prodotto;
  END IF;
END;
$$;

DROP PROCEDURE IF EXISTS sp_imposta_listino_negozio(INTEGER, INTEGER, NUMERIC, INTEGER);
CREATE OR REPLACE PROCEDURE sp_imposta_listino_negozio(
  p_id_negozio INTEGER,
  p_id_prodotto INTEGER,
  p_prezzo NUMERIC(12,2),
  p_quantita_delta INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_attivo BOOLEAN;
BEGIN
  IF p_id_negozio IS NULL OR p_id_prodotto IS NULL OR p_prezzo IS NULL OR p_quantita_delta IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  IF p_prezzo < 0 THEN
    RAISE EXCEPTION 'Prezzo non valido: %', p_prezzo;
  END IF;

  SELECT n.attivo
  INTO v_attivo
  FROM negozio n
  WHERE n.id = p_id_negozio
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', p_id_negozio;
  END IF;

  IF v_attivo = FALSE THEN
    RAISE EXCEPTION 'Negozio % non attivo: listino non modificabile', p_id_negozio;
  END IF;

  PERFORM 1
  FROM prodotto p
  WHERE p.id = p_id_prodotto;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Prodotto % inesistente', p_id_prodotto;
  END IF;

  UPDATE vende v
  SET prezzo = p_prezzo,
      quantita = v.quantita + p_quantita_delta
  WHERE v.id_negozio = p_id_negozio
    AND v.id_prodotto = p_id_prodotto
    AND (v.quantita + p_quantita_delta) >= 0;

  IF FOUND THEN
    RETURN;
  END IF;

  PERFORM 1
  FROM vende v
  WHERE v.id_negozio = p_id_negozio
    AND v.id_prodotto = p_id_prodotto;

  IF FOUND THEN
    RAISE EXCEPTION 'Operazione non valida: stock finale negativo per negozio %, prodotto %',
      p_id_negozio, p_id_prodotto;
  END IF;

  IF p_quantita_delta < 0 THEN
    RAISE EXCEPTION 'Impossibile creare listino con quantita iniziale negativa (%).', p_quantita_delta;
  END IF;

  INSERT INTO vende(id_negozio, id_prodotto, prezzo, quantita)
  VALUES (p_id_negozio, p_id_prodotto, p_prezzo, p_quantita_delta);
END;
$$;

DROP PROCEDURE IF EXISTS sp_crea_fornitore(VARCHAR, VARCHAR, TEXT);
CREATE OR REPLACE PROCEDURE sp_crea_fornitore(
  p_piva VARCHAR(11),
  p_nome VARCHAR(50),
  p_indirizzo TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_piva IS NULL OR p_nome IS NULL OR p_indirizzo IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  INSERT INTO fornitore(p_iva, nome, indirizzo)
  VALUES (p_piva, p_nome, p_indirizzo);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Fornitore con P.IVA % gia presente', p_piva;
END;
$$;

DROP PROCEDURE IF EXISTS sp_aggiorna_fornitore(VARCHAR, VARCHAR, TEXT);
CREATE OR REPLACE PROCEDURE sp_aggiorna_fornitore(
  p_piva VARCHAR(11),
  p_nome VARCHAR(50),
  p_indirizzo TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_piva IS NULL OR p_nome IS NULL OR p_indirizzo IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  UPDATE fornitore f
  SET nome = p_nome,
      indirizzo = p_indirizzo
  WHERE f.p_iva = p_piva;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fornitore % inesistente', p_piva;
  END IF;
END;
$$;

DROP PROCEDURE IF EXISTS sp_imposta_catalogo_fornitore(VARCHAR, INTEGER, NUMERIC, INTEGER);
CREATE OR REPLACE PROCEDURE sp_imposta_catalogo_fornitore(
  p_piva VARCHAR(11),
  p_id_prodotto INTEGER,
  p_prezzo_unitario NUMERIC(12,2),
  p_quantita_delta INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_piva IS NULL OR p_id_prodotto IS NULL OR p_prezzo_unitario IS NULL OR p_quantita_delta IS NULL THEN
    RAISE EXCEPTION 'Parametri obbligatori mancanti';
  END IF;

  IF p_prezzo_unitario < 0 THEN
    RAISE EXCEPTION 'Prezzo unitario non valido: %', p_prezzo_unitario;
  END IF;

  PERFORM 1
  FROM fornitore f
  WHERE f.p_iva = p_piva
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fornitore % inesistente', p_piva;
  END IF;

  PERFORM 1
  FROM prodotto p
  WHERE p.id = p_id_prodotto;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Prodotto % inesistente', p_id_prodotto;
  END IF;

  UPDATE fornisce f
  SET prezzo_unitario = p_prezzo_unitario,
      quantita_disponibile = f.quantita_disponibile + p_quantita_delta
  WHERE f.p_iva = p_piva
    AND f.id_prodotto = p_id_prodotto
    AND (f.quantita_disponibile + p_quantita_delta) >= 0;

  IF FOUND THEN
    RETURN;
  END IF;

  PERFORM 1
  FROM fornisce f
  WHERE f.p_iva = p_piva
    AND f.id_prodotto = p_id_prodotto;

  IF FOUND THEN
    RAISE EXCEPTION 'Operazione non valida: disponibilita finale negativa per fornitore %, prodotto %',
      p_piva, p_id_prodotto;
  END IF;

  IF p_quantita_delta < 0 THEN
    RAISE EXCEPTION 'Impossibile creare catalogo con quantita iniziale negativa (%).', p_quantita_delta;
  END IF;

  INSERT INTO fornisce(p_iva, id_prodotto, prezzo_unitario, quantita_disponibile)
  VALUES (p_piva, p_id_prodotto, p_prezzo_unitario, p_quantita_delta);
END;
$$;

DROP PROCEDURE IF EXISTS sp_elimina_fornitore(VARCHAR);
CREATE OR REPLACE PROCEDURE sp_elimina_fornitore(
  p_piva VARCHAR(11)
)
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_piva IS NULL THEN
    RAISE EXCEPTION 'p_iva obbligatoria';
  END IF;

  PERFORM 1
  FROM fornitore f
  WHERE f.p_iva = p_piva;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fornitore % inesistente', p_piva;
  END IF;

  PERFORM 1
  FROM ordine_fornitore o
  WHERE o.p_iva = p_piva
    AND o.stato = 'EMESSO';

  IF FOUND THEN
    RAISE EXCEPTION 'Impossibile eliminare fornitore %: ordini EMESSI ancora aperti', p_piva;
  END IF;

  DELETE FROM fornisce f
  WHERE f.p_iva = p_piva;

  DELETE FROM fornitore f
  WHERE f.p_iva = p_piva;
END;
$$;
