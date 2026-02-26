--
-- PostgreSQL database dump
--

\restrict iZ9dygHAHPoKsLJEMsUuPZEzskgWlHOL6US53f4hngI1fQUAE9FZRiXrVjPP1RZ

-- Dumped from database version 18.1 (Postgres.app)
-- Dumped by pg_dump version 18.1 (Postgres.app)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: catena; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA catena;


ALTER SCHEMA catena OWNER TO postgres;

--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA catena;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: tp_punti_checkout; Type: TYPE; Schema: catena; Owner: postgres
--

CREATE TYPE catena.tp_punti_checkout AS (
	id_negozio integer,
	punti_da_usare integer
);


ALTER TYPE catena.tp_punti_checkout OWNER TO postgres;

--
-- Name: tp_riga_checkout; Type: TYPE; Schema: catena; Owner: postgres
--

CREATE TYPE catena.tp_riga_checkout AS (
	id_negozio integer,
	id_prodotto integer,
	quantita integer
);


ALTER TYPE catena.tp_riga_checkout OWNER TO postgres;

--
-- Name: tp_riga_ordine; Type: TYPE; Schema: catena; Owner: postgres
--

CREATE TYPE catena.tp_riga_ordine AS (
	id_prodotto integer,
	quantita integer
);


ALTER TYPE catena.tp_riga_ordine OWNER TO postgres;

--
-- Name: tp_riga_ordine_risolta; Type: TYPE; Schema: catena; Owner: postgres
--

CREATE TYPE catena.tp_riga_ordine_risolta AS (
	id_prodotto integer,
	quantita integer,
	p_iva character varying(11),
	prezzo_unitario numeric(12,2)
);


ALTER TYPE catena.tp_riga_ordine_risolta OWNER TO postgres;

--
-- Name: fn_cliente_ha_tessera(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_cliente_ha_tessera(p_id_cliente integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM 1
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente;

  RETURN FOUND;
END;
$$;


ALTER FUNCTION catena.fn_cliente_ha_tessera(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_fatture_cliente(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_fatture_cliente(p_id_cliente integer) RETURNS TABLE(id_fattura integer, id_cliente integer, id_negozio integer, data_emissione date, sconto_percentuale smallint, punti_usati integer, totale_lordo numeric, totale_pagato numeric)
    LANGUAGE plpgsql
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
  WHERE f.id_cliente = p_id_cliente
  ORDER BY f.data_emissione DESC, f.id DESC;
END;
$$;


ALTER FUNCTION catena.fn_fatture_cliente(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_fatture_negozio(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_fatture_negozio(p_id_negozio integer) RETURNS TABLE(id_fattura integer, id_cliente integer, id_negozio integer, data_emissione date, sconto_percentuale smallint, punti_usati integer, totale_lordo numeric, totale_pagato numeric)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_fatture_negozio(p_id_negozio integer) OWNER TO postgres;

--
-- Name: fn_fornitore_migliore(integer, integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_fornitore_migliore(p_id_prodotto integer, p_quantita_richiesta integer) RETURNS character varying
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_fornitore_migliore(p_id_prodotto integer, p_quantita_richiesta integer) OWNER TO postgres;

--
-- Name: fn_fornitori_disponibili(integer, integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_fornitori_disponibili(p_id_prodotto integer, p_quantita_richiesta integer) RETURNS TABLE(p_iva character varying, prezzo_unitario numeric, quantita_disponibile integer)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_fornitori_disponibili(p_id_prodotto integer, p_quantita_richiesta integer) OWNER TO postgres;

--
-- Name: fn_login_cliente(character varying, text); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_login_cliente(p_email character varying, p_password_plain text) RETURNS integer
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_login_cliente(p_email character varying, p_password_plain text) OWNER TO postgres;

--
-- Name: fn_login_manager(character varying, text); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_login_manager(p_email character varying, p_password_plain text) RETURNS integer
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_login_manager(p_email character varying, p_password_plain text) OWNER TO postgres;

--
-- Name: fn_login_utente(character varying, text); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_login_utente(p_email character varying, p_password_plain text) RETURNS integer
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_login_utente(p_email character varying, p_password_plain text) OWNER TO postgres;

--
-- Name: fn_ordini_fornitore(character varying); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_ordini_fornitore(p_piva character varying) RETURNS TABLE(id_ordine integer, id_negozio integer, p_iva character varying, data_consegna date, stato character varying, totale_importo numeric)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_ordini_fornitore(p_piva character varying) OWNER TO postgres;

--
-- Name: fn_ordini_fornitore_attivi(character varying, date); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_ordini_fornitore_attivi(p_piva character varying, p_data_riferimento date DEFAULT CURRENT_DATE) RETURNS TABLE(id_ordine integer, id_negozio integer, p_iva character varying, data_consegna date, stato character varying, totale_importo numeric)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_ordini_fornitore_attivi(p_piva character varying, p_data_riferimento date) OWNER TO postgres;

--
-- Name: fn_ordini_fornitore_storico(character varying, date); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_ordini_fornitore_storico(p_piva character varying, p_data_riferimento date DEFAULT CURRENT_DATE) RETURNS TABLE(id_ordine integer, id_negozio integer, p_iva character varying, data_consegna date, stato character varying, totale_importo numeric)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_ordini_fornitore_storico(p_piva character varying, p_data_riferimento date) OWNER TO postgres;

--
-- Name: fn_ordini_negozio(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_ordini_negozio(p_id_negozio integer) RETURNS TABLE(id_ordine integer, id_negozio integer, p_iva character varying, data_consegna date, stato character varying, totale_importo numeric)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_ordini_negozio(p_id_negozio integer) OWNER TO postgres;

--
-- Name: fn_prodotti_non_forniti_da(character varying); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_prodotti_non_forniti_da(p_piva character varying) RETURNS TABLE(id integer, nome character varying, descrizione text, immagine_url text)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_prodotti_non_forniti_da(p_piva character varying) OWNER TO postgres;

--
-- Name: fn_punti_da_totale(numeric); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_punti_da_totale(p_totale_pagato numeric) RETURNS integer
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF p_totale_pagato IS NULL OR p_totale_pagato <= 0 THEN
    RETURN 0;
  END IF;

  RETURN floor(p_totale_pagato)::INTEGER;
END;
$$;


ALTER FUNCTION catena.fn_punti_da_totale(p_totale_pagato numeric) OWNER TO postgres;

--
-- Name: fn_righe_fattura(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_righe_fattura(p_id_fattura integer) RETURNS TABLE(id_fattura integer, id_prodotto integer, nome_prodotto character varying, quantita integer, prezzo_unitario numeric, subtotale numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    c.id_fattura,
    c.id_prodotto,
    p.nome,
    c.quantita,
    c.prezzo_unitario,
    (c.quantita * c.prezzo_unitario)::NUMERIC(12,2) AS subtotale
  FROM comprato c
  JOIN prodotto p ON p.id = c.id_prodotto
  WHERE c.id_fattura = p_id_fattura
  ORDER BY c.id_prodotto;
END;
$$;


ALTER FUNCTION catena.fn_righe_fattura(p_id_fattura integer) OWNER TO postgres;

--
-- Name: fn_saldo_punti_cliente(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_saldo_punti_cliente(p_id_cliente integer) RETURNS integer
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_saldo_punti_cliente(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_sconti_disponibili_cliente(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_sconti_disponibili_cliente(p_id_cliente integer) RETURNS TABLE(punti_soglia integer, sconto_percentuale smallint)
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_sconti_disponibili_cliente(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_sconto_da_cliente(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_sconto_da_cliente(p_id_cliente integer) RETURNS smallint
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_saldo INTEGER;
BEGIN
  v_saldo := fn_saldo_punti_cliente(p_id_cliente);
  RETURN fn_sconto_da_punti(v_saldo);
END;
$$;


ALTER FUNCTION catena.fn_sconto_da_cliente(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_sconto_da_punti(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_sconto_da_punti(p_saldo_punti integer) RETURNS smallint
    LANGUAGE plpgsql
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
$$;


ALTER FUNCTION catena.fn_sconto_da_punti(p_saldo_punti integer) OWNER TO postgres;

--
-- Name: fn_tessera_cliente(integer); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_tessera_cliente(p_id_cliente integer) RETURNS TABLE(id_tessera integer, id_cliente integer, id_negozio integer, data_richiesta date, saldo_punti integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  SELECT t.id, t.id_cliente, t.id_negozio, t.data_richiesta, t.saldo_punti
  FROM tessera t
  WHERE t.id_cliente = p_id_cliente;
END;
$$;


ALTER FUNCTION catena.fn_tessera_cliente(p_id_cliente integer) OWNER TO postgres;

--
-- Name: fn_trg_blocca_fattura_negozio_chiuso(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_blocca_fattura_negozio_chiuso() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_attivo BOOLEAN;
BEGIN
  -- Consentito NULL solo per policy storica ON DELETE SET NULL
  IF NEW.id_negozio IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT n.attivo
  INTO v_attivo
  FROM negozio n
  WHERE n.id = NEW.id_negozio;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', NEW.id_negozio;
  END IF;

  IF v_attivo = FALSE THEN
    RAISE EXCEPTION 'Negozio % non attivo: impossibile emettere fatture', NEW.id_negozio;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_blocca_fattura_negozio_chiuso() OWNER TO postgres;

--
-- Name: fn_trg_blocca_modifiche_listino_negozio_chiuso(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_blocca_modifiche_listino_negozio_chiuso() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_attivo BOOLEAN;
BEGIN
  SELECT n.attivo
  INTO v_attivo
  FROM negozio n
  WHERE n.id = NEW.id_negozio;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', NEW.id_negozio;
  END IF;

  -- Blocca inserimento nuovi articoli a listino su negozio chiuso.
  IF TG_OP = 'INSERT' AND v_attivo = FALSE THEN
    RAISE EXCEPTION 'Negozio % non attivo: inserimento listino non consentito', NEW.id_negozio;
  END IF;

  -- Blocca variazioni prezzo su negozio chiuso.
  IF TG_OP = 'UPDATE'
     AND v_attivo = FALSE
     AND NEW.prezzo IS DISTINCT FROM OLD.prezzo THEN
    RAISE EXCEPTION 'Negozio % non attivo: modifica prezzo non consentita', NEW.id_negozio;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_blocca_modifiche_listino_negozio_chiuso() OWNER TO postgres;

--
-- Name: fn_trg_blocca_ordine_negozio_chiuso(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_blocca_ordine_negozio_chiuso() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_attivo BOOLEAN;
BEGIN
  -- Consentito NULL solo per policy storica ON DELETE SET NULL
  IF NEW.id_negozio IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT n.attivo
  INTO v_attivo
  FROM negozio n
  WHERE n.id = NEW.id_negozio;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Negozio % inesistente', NEW.id_negozio;
  END IF;

  IF v_attivo = FALSE THEN
    RAISE EXCEPTION 'Negozio % non attivo: impossibile creare ordini fornitore', NEW.id_negozio;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_blocca_ordine_negozio_chiuso() OWNER TO postgres;

--
-- Name: fn_trg_check_contiene_vs_fornisce(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_check_contiene_vs_fornisce() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_piva VARCHAR(11);
  v_stato VARCHAR(12);
  v_disponibile INTEGER;
  v_delta INTEGER;
BEGIN
  SELECT o.p_iva, o.stato
  INTO v_piva, v_stato
  FROM ordine_fornitore o
  WHERE o.id = NEW.id_ordine;

  IF NOT FOUND OR v_piva IS NULL THEN
    RAISE EXCEPTION 'Ordine % senza fornitore associato', NEW.id_ordine;
  END IF;

  IF v_stato <> 'EMESSO' THEN
    RAISE EXCEPTION 'Ordine % in stato %: non modificabile', NEW.id_ordine, v_stato;
  END IF;

  IF NEW.quantita <= 0 THEN
    RAISE EXCEPTION 'Quantita non valida in contiene: %', NEW.quantita;
  END IF;

  SELECT f.quantita_disponibile
  INTO v_disponibile
  FROM fornisce f
  WHERE f.p_iva = v_piva
    AND f.id_prodotto = NEW.id_prodotto
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Prodotto % non fornito dal fornitore % (ordine %)',
      NEW.id_prodotto, v_piva, NEW.id_ordine;
  END IF;

  IF TG_OP = 'INSERT' THEN
    v_delta := NEW.quantita;
  ELSE
    IF NEW.id_ordine = OLD.id_ordine AND NEW.id_prodotto = OLD.id_prodotto THEN
      v_delta := NEW.quantita - OLD.quantita;
    ELSE
      v_delta := NEW.quantita;
    END IF;
  END IF;

  IF v_delta > 0 AND v_disponibile < v_delta THEN
    RAISE EXCEPTION 'Disponibilita insufficiente fornitore % prodotto %: disp %, richiesto %',
      v_piva, NEW.id_prodotto, v_disponibile, v_delta;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_check_contiene_vs_fornisce() OWNER TO postgres;

--
-- Name: fn_trg_check_riga_fattura_negozio(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_check_riga_fattura_negozio() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_id_negozio INTEGER;
  v_stock INTEGER;
BEGIN
  IF NEW.quantita IS NULL OR NEW.quantita <= 0 THEN
    RAISE EXCEPTION 'Quantita riga fattura non valida: %', NEW.quantita;
  END IF;

  SELECT f.id_negozio
  INTO v_id_negozio
  FROM fattura f
  WHERE f.id = NEW.id_fattura;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fattura % inesistente', NEW.id_fattura;
  END IF;

  IF v_id_negozio IS NULL THEN
    RAISE EXCEPTION 'Fattura % senza negozio associato: impossibile inserire righe', NEW.id_fattura;
  END IF;

  SELECT v.quantita
  INTO v_stock
  FROM vende v
  WHERE v.id_negozio = v_id_negozio
    AND v.id_prodotto = NEW.id_prodotto
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Prodotto % non venduto nel negozio %', NEW.id_prodotto, v_id_negozio;
  END IF;

  IF v_stock < NEW.quantita THEN
    RAISE EXCEPTION 'Stock insufficiente nel negozio % per prodotto %: disp %, richiesto %',
      v_id_negozio, NEW.id_prodotto, v_stock, NEW.quantita;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_check_riga_fattura_negozio() OWNER TO postgres;

--
-- Name: fn_trg_check_transizione_stato_ordine(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_check_transizione_stato_ordine() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.stato = OLD.stato THEN
    RETURN NEW;
  END IF;

  IF OLD.stato = 'EMESSO' AND NEW.stato = 'CONSEGNATO' THEN
    PERFORM 1
    FROM contiene c
    WHERE c.id_ordine = OLD.id;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Ordine % senza righe: transizione a CONSEGNATO non consentita', OLD.id;
    END IF;

    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'Transizione stato ordine non valida: % -> % (ordine %)',
    OLD.stato, NEW.stato, OLD.id;
END;
$$;


ALTER FUNCTION catena.fn_trg_check_transizione_stato_ordine() OWNER TO postgres;

--
-- Name: fn_trg_cliente_non_manager(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_cliente_non_manager() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM manager m
    WHERE m.id = NEW.id
  ) THEN
    RAISE EXCEPTION 'Utente % gia presente come manager: ruoli sovrapposti non ammessi', NEW.id;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_cliente_non_manager() OWNER TO postgres;

--
-- Name: fn_trg_decrementa_stock_fornitore(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_decrementa_stock_fornitore() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_piva VARCHAR(11);
BEGIN
  SELECT o.p_iva
  INTO v_piva
  FROM ordine_fornitore o
  WHERE o.id = NEW.id_ordine;

  IF NOT FOUND OR v_piva IS NULL THEN
    RAISE EXCEPTION 'Ordine % senza fornitore associato', NEW.id_ordine;
  END IF;

  UPDATE fornisce f
  SET quantita_disponibile = f.quantita_disponibile - NEW.quantita
  WHERE f.p_iva = v_piva
    AND f.id_prodotto = NEW.id_prodotto;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Impossibile decrementare stock fornitore %, prodotto %',
      v_piva, NEW.id_prodotto;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_decrementa_stock_fornitore() OWNER TO postgres;

--
-- Name: fn_trg_hash_password_utente(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_hash_password_utente() RETURNS trigger
    LANGUAGE plpgsql
    AS $_$
BEGIN
  IF NEW.password_hash IS NULL OR btrim(NEW.password_hash) = '' THEN
    RAISE EXCEPTION 'password_hash obbligatoria';
  END IF;

  -- Hash solo se la password non e gia in formato hash md5-crypt ($1$...)
  IF TG_OP = 'INSERT' OR NEW.password_hash IS DISTINCT FROM OLD.password_hash THEN
    IF NEW.password_hash !~ '^\$1\$' THEN
      NEW.password_hash := crypt(NEW.password_hash, gen_salt('md5'));
    END IF;
  END IF;

  RETURN NEW;
END;
$_$;


ALTER FUNCTION catena.fn_trg_hash_password_utente() OWNER TO postgres;

--
-- Name: fn_trg_manager_non_cliente(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_manager_non_cliente() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM cliente c
    WHERE c.id = NEW.id
  ) THEN
    RAISE EXCEPTION 'Utente % gia presente come cliente: ruoli sovrapposti non ammessi', NEW.id;
  END IF;

  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_manager_non_cliente() OWNER TO postgres;

--
-- Name: fn_trg_snapshot_prezzo_fattura(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_snapshot_prezzo_fattura() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_id_negozio INTEGER;
  v_prezzo NUMERIC(12,2);
BEGIN
  SELECT f.id_negozio
  INTO v_id_negozio
  FROM fattura f
  WHERE f.id = NEW.id_fattura;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fattura % inesistente', NEW.id_fattura;
  END IF;

  IF v_id_negozio IS NULL THEN
    RAISE EXCEPTION 'Fattura % senza negozio associato: impossibile determinare prezzo snapshot', NEW.id_fattura;
  END IF;

  SELECT v.prezzo
  INTO v_prezzo
  FROM vende v
  WHERE v.id_negozio = v_id_negozio
    AND v.id_prodotto = NEW.id_prodotto;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Listino assente per negozio % e prodotto %', v_id_negozio, NEW.id_prodotto;
  END IF;

  NEW.prezzo_unitario := v_prezzo;
  RETURN NEW;
END;
$$;


ALTER FUNCTION catena.fn_trg_snapshot_prezzo_fattura() OWNER TO postgres;

--
-- Name: fn_trg_soft_delete_negozio(); Type: FUNCTION; Schema: catena; Owner: postgres
--

CREATE FUNCTION catena.fn_trg_soft_delete_negozio() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE negozio n
  SET attivo = FALSE
  WHERE n.id = OLD.id;

  -- Annulla la cancellazione fisica
  RETURN NULL;
END;
$$;


ALTER FUNCTION catena.fn_trg_soft_delete_negozio() OWNER TO postgres;

--
-- Name: sp_aggiorna_cliente(integer, character varying, character varying, character varying); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_aggiorna_cliente(IN p_id_cliente integer, IN p_nome character varying, IN p_email character varying, IN p_codice_fiscale character varying)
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


ALTER PROCEDURE catena.sp_aggiorna_cliente(IN p_id_cliente integer, IN p_nome character varying, IN p_email character varying, IN p_codice_fiscale character varying) OWNER TO postgres;

--
-- Name: sp_aggiorna_fornitore(character varying, character varying, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_aggiorna_fornitore(IN p_piva character varying, IN p_nome character varying, IN p_indirizzo text)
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


ALTER PROCEDURE catena.sp_aggiorna_fornitore(IN p_piva character varying, IN p_nome character varying, IN p_indirizzo text) OWNER TO postgres;

--
-- Name: sp_aggiorna_manager(integer, character varying, character varying, character varying); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_aggiorna_manager(IN p_id_manager integer, IN p_nome character varying, IN p_email character varying, IN p_telefono character varying)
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


ALTER PROCEDURE catena.sp_aggiorna_manager(IN p_id_manager integer, IN p_nome character varying, IN p_email character varying, IN p_telefono character varying) OWNER TO postgres;

--
-- Name: sp_aggiorna_negozio(integer, text, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_aggiorna_negozio(IN p_id_negozio integer, IN p_indirizzo text, IN p_orario text)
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


ALTER PROCEDURE catena.sp_aggiorna_negozio(IN p_id_negozio integer, IN p_indirizzo text, IN p_orario text) OWNER TO postgres;

--
-- Name: sp_aggiorna_prodotto(integer, character varying, text, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_aggiorna_prodotto(IN p_id_prodotto integer, IN p_nome character varying, IN p_descrizione text, IN p_immagine_url text)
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


ALTER PROCEDURE catena.sp_aggiorna_prodotto(IN p_id_prodotto integer, IN p_nome character varying, IN p_descrizione text, IN p_immagine_url text) OWNER TO postgres;

--
-- Name: sp_cambia_password_utente(integer, text, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_cambia_password_utente(IN p_id_utente integer, IN p_password_attuale text, IN p_password_nuova text)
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


ALTER PROCEDURE catena.sp_cambia_password_utente(IN p_id_utente integer, IN p_password_attuale text, IN p_password_nuova text) OWNER TO postgres;

--
-- Name: sp_checkout_multi_negozio(integer, catena.tp_riga_checkout[], catena.tp_punti_checkout[]); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_checkout_multi_negozio(IN p_id_cliente integer, IN p_righe_con_negozio catena.tp_riga_checkout[], IN p_punti_da_usare_per_negozio catena.tp_punti_checkout[] DEFAULT NULL::catena.tp_punti_checkout[])
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_riga tp_riga_checkout;
  v_punti_cfg tp_punti_checkout;
  v_negozi INTEGER[] := ARRAY[]::INTEGER[];
  v_id_negozio INTEGER;
  v_count_punti INTEGER;
  v_punti_da_usare INTEGER;
  v_id_fattura INTEGER;
  v_prezzo NUMERIC(12,2);
  v_stock INTEGER;
  v_quantita_gia INTEGER;
  v_attivo BOOLEAN;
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

    v_punti_da_usare := 0;
    v_count_punti := 0;
    IF p_punti_da_usare_per_negozio IS NOT NULL AND array_length(p_punti_da_usare_per_negozio, 1) IS NOT NULL THEN
      FOREACH v_punti_cfg IN ARRAY p_punti_da_usare_per_negozio LOOP
        IF v_punti_cfg.id_negozio = v_id_negozio THEN
          v_count_punti := v_count_punti + 1;
          v_punti_da_usare := COALESCE(v_punti_cfg.punti_da_usare, 0);
        END IF;
      END LOOP;
    END IF;

    IF v_count_punti > 1 THEN
      RAISE EXCEPTION 'Configurazione punti duplicata per negozio %', v_id_negozio;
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
    );

    SELECT currval(pg_get_serial_sequence('fattura', 'id'))::INTEGER
    INTO v_id_fattura;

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

    CALL sp_finalizza_fattura(v_id_fattura, v_punti_da_usare);
  END LOOP;
END;
$$;


ALTER PROCEDURE catena.sp_checkout_multi_negozio(IN p_id_cliente integer, IN p_righe_con_negozio catena.tp_riga_checkout[], IN p_punti_da_usare_per_negozio catena.tp_punti_checkout[]) OWNER TO postgres;

--
-- Name: sp_conferma_consegna_ordine(integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_conferma_consegna_ordine(IN p_id_ordine integer)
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


ALTER PROCEDURE catena.sp_conferma_consegna_ordine(IN p_id_ordine integer) OWNER TO postgres;

--
-- Name: sp_crea_cliente(character varying, character varying, text, character varying); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_cliente(IN p_nome character varying, IN p_email character varying, IN p_password_plain text, IN p_codice_fiscale character varying)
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


ALTER PROCEDURE catena.sp_crea_cliente(IN p_nome character varying, IN p_email character varying, IN p_password_plain text, IN p_codice_fiscale character varying) OWNER TO postgres;

--
-- Name: sp_crea_fornitore(character varying, character varying, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_fornitore(IN p_piva character varying, IN p_nome character varying, IN p_indirizzo text)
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


ALTER PROCEDURE catena.sp_crea_fornitore(IN p_piva character varying, IN p_nome character varying, IN p_indirizzo text) OWNER TO postgres;

--
-- Name: sp_crea_manager(character varying, character varying, text, character varying); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_manager(IN p_nome character varying, IN p_email character varying, IN p_password_plain text, IN p_telefono character varying)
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


ALTER PROCEDURE catena.sp_crea_manager(IN p_nome character varying, IN p_email character varying, IN p_password_plain text, IN p_telefono character varying) OWNER TO postgres;

--
-- Name: sp_crea_negozio(text, text, integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_negozio(IN p_indirizzo text, IN p_orario text, IN p_id_manager integer)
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


ALTER PROCEDURE catena.sp_crea_negozio(IN p_indirizzo text, IN p_orario text, IN p_id_manager integer) OWNER TO postgres;

--
-- Name: sp_crea_ordini_multi_prodotto(integer, catena.tp_riga_ordine[]); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_ordini_multi_prodotto(IN p_id_negozio integer, IN p_righe catena.tp_riga_ordine[])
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


ALTER PROCEDURE catena.sp_crea_ordini_multi_prodotto(IN p_id_negozio integer, IN p_righe catena.tp_riga_ordine[]) OWNER TO postgres;

--
-- Name: sp_crea_prodotto(character varying, text, text); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_crea_prodotto(IN p_nome character varying, IN p_descrizione text, IN p_immagine_url text)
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


ALTER PROCEDURE catena.sp_crea_prodotto(IN p_nome character varying, IN p_descrizione text, IN p_immagine_url text) OWNER TO postgres;

--
-- Name: sp_elimina_cliente(integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_elimina_cliente(IN p_id_cliente integer)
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


ALTER PROCEDURE catena.sp_elimina_cliente(IN p_id_cliente integer) OWNER TO postgres;

--
-- Name: sp_elimina_fornitore(character varying); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_elimina_fornitore(IN p_piva character varying)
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


ALTER PROCEDURE catena.sp_elimina_fornitore(IN p_piva character varying) OWNER TO postgres;

--
-- Name: sp_finalizza_fattura(integer, integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_finalizza_fattura(IN p_id_fattura integer, IN p_punti_da_usare integer)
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


ALTER PROCEDURE catena.sp_finalizza_fattura(IN p_id_fattura integer, IN p_punti_da_usare integer) OWNER TO postgres;

--
-- Name: sp_imposta_catalogo_fornitore(character varying, integer, numeric, integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_imposta_catalogo_fornitore(IN p_piva character varying, IN p_id_prodotto integer, IN p_prezzo_unitario numeric, IN p_quantita_delta integer)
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


ALTER PROCEDURE catena.sp_imposta_catalogo_fornitore(IN p_piva character varying, IN p_id_prodotto integer, IN p_prezzo_unitario numeric, IN p_quantita_delta integer) OWNER TO postgres;

--
-- Name: sp_imposta_listino_negozio(integer, integer, numeric, integer); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_imposta_listino_negozio(IN p_id_negozio integer, IN p_id_prodotto integer, IN p_prezzo numeric, IN p_quantita_delta integer)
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


ALTER PROCEDURE catena.sp_imposta_listino_negozio(IN p_id_negozio integer, IN p_id_prodotto integer, IN p_prezzo numeric, IN p_quantita_delta integer) OWNER TO postgres;

--
-- Name: sp_imposta_stato_negozio(integer, boolean); Type: PROCEDURE; Schema: catena; Owner: postgres
--

CREATE PROCEDURE catena.sp_imposta_stato_negozio(IN p_id_negozio integer, IN p_attivo boolean)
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


ALTER PROCEDURE catena.sp_imposta_stato_negozio(IN p_id_negozio integer, IN p_attivo boolean) OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: cliente; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.cliente (
    id integer NOT NULL,
    codice_fiscale character varying(16) NOT NULL,
    CONSTRAINT cliente_codice_fiscale_check CHECK ((char_length((codice_fiscale)::text) = 16))
);


ALTER TABLE catena.cliente OWNER TO postgres;

--
-- Name: comprato; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.comprato (
    id_fattura integer NOT NULL,
    id_prodotto integer NOT NULL,
    quantita integer NOT NULL,
    prezzo_unitario numeric(12,2) NOT NULL,
    CONSTRAINT comprato_prezzo_unitario_check CHECK ((prezzo_unitario >= (0)::numeric)),
    CONSTRAINT comprato_quantita_check CHECK ((quantita > 0))
);


ALTER TABLE catena.comprato OWNER TO postgres;

--
-- Name: contiene; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.contiene (
    id_ordine integer NOT NULL,
    id_prodotto integer NOT NULL,
    quantita integer NOT NULL,
    prezzo_unitario numeric(12,2) NOT NULL,
    CONSTRAINT contiene_prezzo_unitario_check CHECK ((prezzo_unitario >= (0)::numeric)),
    CONSTRAINT contiene_quantita_check CHECK ((quantita > 0))
);


ALTER TABLE catena.contiene OWNER TO postgres;

--
-- Name: fattura; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.fattura (
    id integer NOT NULL,
    id_cliente integer,
    id_negozio integer,
    data_emissione date NOT NULL,
    sconto_percentuale smallint DEFAULT 0 NOT NULL,
    punti_usati integer DEFAULT 0 NOT NULL,
    totale_lordo numeric(12,2) NOT NULL,
    totale_pagato numeric(12,2) NOT NULL,
    CONSTRAINT fattura_check CHECK ((totale_pagato <= totale_lordo)),
    CONSTRAINT fattura_check1 CHECK (((totale_lordo - totale_pagato) <= 100.00)),
    CONSTRAINT fattura_sconto_percentuale_check CHECK ((sconto_percentuale = ANY (ARRAY[0, 5, 15, 30]))),
    CONSTRAINT fattura_totale_lordo_check CHECK ((totale_lordo >= (0)::numeric)),
    CONSTRAINT fattura_totale_pagato_check CHECK ((totale_pagato >= (0)::numeric))
);


ALTER TABLE catena.fattura OWNER TO postgres;

--
-- Name: fattura_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.fattura_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.fattura_id_seq OWNER TO postgres;

--
-- Name: fattura_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.fattura_id_seq OWNED BY catena.fattura.id;


--
-- Name: fornisce; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.fornisce (
    p_iva character varying(11) NOT NULL,
    id_prodotto integer NOT NULL,
    prezzo_unitario numeric(12,2) NOT NULL,
    quantita_disponibile integer DEFAULT 0 NOT NULL,
    CONSTRAINT fornisce_prezzo_unitario_check CHECK ((prezzo_unitario >= (0)::numeric)),
    CONSTRAINT fornisce_quantita_disponibile_check CHECK ((quantita_disponibile >= 0))
);


ALTER TABLE catena.fornisce OWNER TO postgres;

--
-- Name: fornitore; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.fornitore (
    p_iva character varying(11) NOT NULL,
    nome character varying(50) NOT NULL,
    indirizzo text NOT NULL,
    CONSTRAINT fornitore_p_iva_check CHECK ((char_length((p_iva)::text) = 11))
);


ALTER TABLE catena.fornitore OWNER TO postgres;

--
-- Name: manager; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.manager (
    id integer NOT NULL,
    telefono character varying(20)
);


ALTER TABLE catena.manager OWNER TO postgres;

--
-- Name: negozio; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.negozio (
    id integer NOT NULL,
    indirizzo text NOT NULL,
    orario text,
    attivo boolean DEFAULT true NOT NULL,
    id_manager integer NOT NULL
);


ALTER TABLE catena.negozio OWNER TO postgres;

--
-- Name: negozio_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.negozio_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.negozio_id_seq OWNER TO postgres;

--
-- Name: negozio_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.negozio_id_seq OWNED BY catena.negozio.id;


--
-- Name: ordine_fornitore; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.ordine_fornitore (
    id integer NOT NULL,
    id_negozio integer,
    p_iva character varying(11),
    data_consegna date NOT NULL,
    stato character varying(12) DEFAULT 'EMESSO'::character varying NOT NULL,
    CONSTRAINT ordine_fornitore_stato_check CHECK (((stato)::text = ANY ((ARRAY['EMESSO'::character varying, 'CONSEGNATO'::character varying])::text[])))
);


ALTER TABLE catena.ordine_fornitore OWNER TO postgres;

--
-- Name: ordine_fornitore_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.ordine_fornitore_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.ordine_fornitore_id_seq OWNER TO postgres;

--
-- Name: ordine_fornitore_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.ordine_fornitore_id_seq OWNED BY catena.ordine_fornitore.id;


--
-- Name: prodotto; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.prodotto (
    id integer NOT NULL,
    nome character varying(50) NOT NULL,
    descrizione text,
    immagine_url text
);


ALTER TABLE catena.prodotto OWNER TO postgres;

--
-- Name: prodotto_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.prodotto_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.prodotto_id_seq OWNER TO postgres;

--
-- Name: prodotto_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.prodotto_id_seq OWNED BY catena.prodotto.id;


--
-- Name: tessera; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.tessera (
    id integer NOT NULL,
    id_cliente integer NOT NULL,
    id_negozio integer NOT NULL,
    data_richiesta date NOT NULL,
    saldo_punti integer DEFAULT 0 NOT NULL,
    CONSTRAINT tessera_data_richiesta_check CHECK ((data_richiesta <= CURRENT_DATE)),
    CONSTRAINT tessera_saldo_punti_check CHECK ((saldo_punti >= 0))
);


ALTER TABLE catena.tessera OWNER TO postgres;

--
-- Name: tessera_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.tessera_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.tessera_id_seq OWNER TO postgres;

--
-- Name: tessera_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.tessera_id_seq OWNED BY catena.tessera.id;


--
-- Name: utente; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.utente (
    id integer NOT NULL,
    nome character varying(50) NOT NULL,
    email character varying(255) NOT NULL,
    password_hash text NOT NULL
);


ALTER TABLE catena.utente OWNER TO postgres;

--
-- Name: utente_id_seq; Type: SEQUENCE; Schema: catena; Owner: postgres
--

CREATE SEQUENCE catena.utente_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE catena.utente_id_seq OWNER TO postgres;

--
-- Name: utente_id_seq; Type: SEQUENCE OWNED BY; Schema: catena; Owner: postgres
--

ALTER SEQUENCE catena.utente_id_seq OWNED BY catena.utente.id;


--
-- Name: v_clienti_saldo_punti_sup_300; Type: VIEW; Schema: catena; Owner: postgres
--

CREATE VIEW catena.v_clienti_saldo_punti_sup_300 AS
 SELECT t.id_cliente,
    u.nome AS nome_cliente,
    u.email AS email_cliente,
    c.codice_fiscale,
    t.id AS id_tessera,
    t.id_negozio AS id_negozio_emittente,
    t.saldo_punti
   FROM ((catena.tessera t
     JOIN catena.cliente c ON ((c.id = t.id_cliente)))
     JOIN catena.utente u ON ((u.id = c.id)))
  WHERE (t.saldo_punti > 300);


ALTER VIEW catena.v_clienti_saldo_punti_sup_300 OWNER TO postgres;

--
-- Name: v_lista_tesserati_negozio; Type: VIEW; Schema: catena; Owner: postgres
--

CREATE VIEW catena.v_lista_tesserati_negozio AS
 SELECT t.id_negozio,
    n.indirizzo AS indirizzo_negozio,
    t.id AS id_tessera,
    t.id_cliente,
    u.nome AS nome_cliente,
    u.email AS email_cliente,
    c.codice_fiscale,
    t.data_richiesta,
    t.saldo_punti
   FROM (((catena.tessera t
     JOIN catena.cliente c ON ((c.id = t.id_cliente)))
     JOIN catena.utente u ON ((u.id = c.id)))
     JOIN catena.negozio n ON ((n.id = t.id_negozio)));


ALTER VIEW catena.v_lista_tesserati_negozio OWNER TO postgres;

--
-- Name: vende; Type: TABLE; Schema: catena; Owner: postgres
--

CREATE TABLE catena.vende (
    id_negozio integer NOT NULL,
    id_prodotto integer NOT NULL,
    prezzo numeric(12,2) NOT NULL,
    quantita integer DEFAULT 0 NOT NULL,
    CONSTRAINT vende_prezzo_check CHECK ((prezzo >= (0)::numeric)),
    CONSTRAINT vende_quantita_check CHECK ((quantita >= 0))
);


ALTER TABLE catena.vende OWNER TO postgres;

--
-- Name: v_prodotti_disponibili_negozio; Type: VIEW; Schema: catena; Owner: postgres
--

CREATE VIEW catena.v_prodotti_disponibili_negozio AS
 SELECT v.id_negozio,
    n.indirizzo AS indirizzo_negozio,
    v.id_prodotto,
    p.nome AS nome_prodotto,
    p.descrizione,
    p.immagine_url,
    v.prezzo AS prezzo_vendita,
    v.quantita AS quantita_disponibile
   FROM ((catena.vende v
     JOIN catena.negozio n ON ((n.id = v.id_negozio)))
     JOIN catena.prodotto p ON ((p.id = v.id_prodotto)))
  WHERE ((n.attivo = true) AND (v.quantita > 0));


ALTER VIEW catena.v_prodotti_disponibili_negozio OWNER TO postgres;

--
-- Name: v_storico_ordini_fornitore; Type: VIEW; Schema: catena; Owner: postgres
--

CREATE VIEW catena.v_storico_ordini_fornitore AS
 SELECT o.p_iva,
    f.nome AS nome_fornitore,
    o.id AS id_ordine,
    o.id_negozio,
    o.data_consegna,
    o.stato,
    COALESCE(sum(c.quantita), (0)::bigint) AS totale_pezzi,
    (COALESCE(sum(((c.quantita)::numeric * c.prezzo_unitario)), (0)::numeric))::numeric(12,2) AS totale_importo
   FROM ((catena.ordine_fornitore o
     LEFT JOIN catena.contiene c ON ((c.id_ordine = o.id)))
     LEFT JOIN catena.fornitore f ON (((f.p_iva)::text = (o.p_iva)::text)))
  GROUP BY o.p_iva, f.nome, o.id, o.id_negozio, o.data_consegna, o.stato;


ALTER VIEW catena.v_storico_ordini_fornitore OWNER TO postgres;

--
-- Name: v_tessere_negozi_chiusi; Type: VIEW; Schema: catena; Owner: postgres
--

CREATE VIEW catena.v_tessere_negozi_chiusi AS
 SELECT t.id AS id_tessera,
    t.id_cliente,
    u.nome AS nome_cliente,
    u.email AS email_cliente,
    t.id_negozio AS id_negozio_emittente,
    n.indirizzo AS indirizzo_negozio_emittente,
    t.data_richiesta,
    t.saldo_punti
   FROM (((catena.tessera t
     JOIN catena.negozio n ON ((n.id = t.id_negozio)))
     JOIN catena.cliente c ON ((c.id = t.id_cliente)))
     JOIN catena.utente u ON ((u.id = c.id)))
  WHERE (n.attivo = false);


ALTER VIEW catena.v_tessere_negozi_chiusi OWNER TO postgres;

--
-- Name: fattura id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fattura ALTER COLUMN id SET DEFAULT nextval('catena.fattura_id_seq'::regclass);


--
-- Name: negozio id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.negozio ALTER COLUMN id SET DEFAULT nextval('catena.negozio_id_seq'::regclass);


--
-- Name: ordine_fornitore id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.ordine_fornitore ALTER COLUMN id SET DEFAULT nextval('catena.ordine_fornitore_id_seq'::regclass);


--
-- Name: prodotto id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.prodotto ALTER COLUMN id SET DEFAULT nextval('catena.prodotto_id_seq'::regclass);


--
-- Name: tessera id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.tessera ALTER COLUMN id SET DEFAULT nextval('catena.tessera_id_seq'::regclass);


--
-- Name: utente id; Type: DEFAULT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.utente ALTER COLUMN id SET DEFAULT nextval('catena.utente_id_seq'::regclass);


--
-- Data for Name: cliente; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.cliente (id, codice_fiscale) FROM stdin;
101	CNTSRA90A41F205Z
102	RMNDVD91B12F205Q
103	GLLELN92C53F205W
104	GRCMRT89D44F205V
105	SRRPLA88E15F205K
106	NRECHR93F66F205J
107	VLLLRN95G17F205A
108	RVAFNC94H58F205B
109	CSTGRL93I29F205C
110	DLCVNT92L70F205D
111	PRSSMN91M11F205E
112	LNGILR90N52F205F
113	FNTFRC89P23F205G
114	PLLMRT88R64F205H
\.


--
-- Data for Name: comprato; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.comprato (id_fattura, id_prodotto, quantita, prezzo_unitario) FROM stdin;
1	1	2	19.90
1	4	1	24.90
2	2	1	31.90
2	6	2	18.90
3	3	1	39.90
3	5	1	59.90
4	8	2	44.90
4	9	1	27.90
5	1	1	21.90
5	13	1	104.90
6	10	1	79.90
6	1	1	19.90
7	15	1	59.90
7	14	2	29.90
8	11	1	94.90
8	7	1	15.90
9	18	1	57.90
9	2	2	33.90
10	17	1	119.90
\.


--
-- Data for Name: contiene; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.contiene (id_ordine, id_prodotto, quantita, prezzo_unitario) FROM stdin;
1	1	20	11.50
1	4	15	14.90
2	2	25	20.40
2	6	20	10.90
3	8	10	28.40
3	9	12	17.40
4	13	14	70.00
4	15	10	39.50
5	11	8	52.00
6	17	6	72.00
6	18	5	34.00
7	12	20	19.20
\.


--
-- Data for Name: fattura; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.fattura (id, id_cliente, id_negozio, data_emissione, sconto_percentuale, punti_usati, totale_lordo, totale_pagato) FROM stdin;
1	101	1	2026-02-10	0	0	64.70	64.70
2	102	2	2026-02-11	5	100	69.70	66.21
3	103	1	2026-02-12	15	200	99.80	84.83
4	104	2	2026-02-14	0	0	117.70	117.70
5	107	4	2026-02-16	30	300	126.80	88.76
6	108	1	2026-02-17	0	0	94.70	94.70
7	109	2	2026-02-18	5	100	119.70	113.71
8	110	3	2026-02-19	0	0	110.80	110.80
9	111	4	2026-02-20	15	200	125.70	106.84
10	112	2	2026-02-21	0	0	119.90	119.90
\.


--
-- Data for Name: fornisce; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.fornisce (p_iva, id_prodotto, prezzo_unitario, quantita_disponibile) FROM stdin;
01234567890	7	9.20	140
01234567890	10	24.50	100
12345678901	5	31.00	120
12345678901	9	16.80	130
23456789012	3	26.80	150
23456789012	1	12.10	150
23456789012	2	21.20	160
01234567890	14	12.00	200
01234567890	16	8.50	180
12345678901	13	68.00	100
12345678901	15	41.00	130
23456789012	11	54.00	100
34567890123	18	33.50	160
34567890123	12	20.10	140
01234567890	1	11.50	180
01234567890	4	14.90	145
12345678901	2	20.40	155
12345678901	6	10.90	150
23456789012	8	28.40	100
23456789012	9	17.40	78
34567890123	13	70.00	166
34567890123	15	39.50	160
01234567890	11	52.00	112
23456789012	17	72.00	84
23456789012	18	34.00	135
12345678901	12	19.20	140
\.


--
-- Data for Name: fornitore; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.fornitore (p_iva, nome, indirizzo) FROM stdin;
01234567890	Tex Wholesale S.r.l.	Via Artigiani 4, Prato
12345678901	FashionHub Italia S.p.A.	Via del Commercio 18, Padova
23456789012	UrbanStock S.r.l.	Via delle Industrie 7, Bergamo
34567890123	Nordic Apparel S.r.l.	Via Europa 22, Verona
\.


--
-- Data for Name: manager; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.manager (id, telefono) FROM stdin;
1	+39 333 1000001
2	+39 333 1000002
3	+39 333 1000003
4	+39 333 1000004
\.


--
-- Data for Name: negozio; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.negozio (id, indirizzo, orario, attivo, id_manager) FROM stdin;
1	Via Roma 12, Milano	Lun-Sab 09:00-20:00	t	1
2	Corso Francia 85, Torino	Lun-Sab 09:30-19:30	t	2
4	Via Toledo 190, Napoli	Lun-Sab 10:00-20:00	t	4
3	Via Indipendenza 44, Bologna	Lun-Sab 10:00-19:00	f	3
\.


--
-- Data for Name: ordine_fornitore; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.ordine_fornitore (id, id_negozio, p_iva, data_consegna, stato) FROM stdin;
1	1	01234567890	2026-03-05	EMESSO
3	1	23456789012	2026-03-08	EMESSO
4	4	34567890123	2026-03-10	EMESSO
5	1	01234567890	2026-03-12	EMESSO
7	4	12345678901	2026-03-15	EMESSO
2	2	12345678901	2026-03-06	CONSEGNATO
6	2	23456789012	2026-03-14	CONSEGNATO
\.


--
-- Data for Name: prodotto; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.prodotto (id, nome, descrizione, immagine_url) FROM stdin;
1	T-shirt bianca basic	Maglietta in cotone 100%, vestibilita regular.	https://picsum.photos/id/1011/800/600
2	T-shirt verde urban	T-shirt verde, manica corta, stile street.	https://picsum.photos/id/1025/800/600
3	T-shirt nera oversize	Maglietta oversize nera, tessuto pesante.	https://picsum.photos/id/1062/800/600
4	Jeans slim fit	Jeans blu elasticizzati, taglio slim.	https://picsum.photos/id/1074/800/600
5	Pantaloni chino beige	Pantaloni chino in cotone, colore sabbia.	https://picsum.photos/id/1080/800/600
6	Jeans classici uomo	Denim blu a gamba dritta, vita media.	https://picsum.photos/id/1084/800/600
7	Canotta sportiva	Canotta traspirante, ideale per allenamento.	https://picsum.photos/id/1081/800/600
8	Felpa zip grigia	Felpa con zip e cappuccio, vestibilita comoda.	https://picsum.photos/id/1033/800/600
9	Camicia denim	Camicia in denim leggero, stile casual.	https://picsum.photos/id/1059/800/600
10	Jeans baggy vintage	Jeans baggy effetto vintage, fit ampio.	https://picsum.photos/id/1060/800/600
11	Giacca denim	Giacca in denim con chiusura a bottoni.	https://picsum.photos/id/1020/800/600
12	Polo blu navy	Polo in piquet blu navy, vestibilita regular.	https://picsum.photos/id/1027/800/600
13	Sneakers urban	Sneakers lifestyle suola alta, colore bianco.	https://picsum.photos/id/1040/800/600
14	Cintura in pelle	Cintura in vera pelle, fibbia satinata.	https://picsum.photos/id/1067/800/600
15	Zaino minimal	Zaino daily con vano laptop 15 pollici.	https://picsum.photos/id/1070/800/600
16	Cappello bucket	Bucket hat in twill di cotone.	https://picsum.photos/id/1037/800/600
17	Piumino leggero	Piumino leggero da mezza stagione.	https://picsum.photos/id/1005/800/600
18	Felpa nera oversize	Felpa nera oversize con interno garzato.	https://picsum.photos/id/1003/800/600
\.


--
-- Data for Name: tessera; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.tessera (id, id_cliente, id_negozio, data_richiesta, saldo_punti) FROM stdin;
1	101	1	2025-10-10	420
2	102	2	2025-11-03	210
3	103	1	2025-12-01	330
4	104	2	2026-01-15	80
5	105	3	2025-09-20	150
6	107	4	2025-10-30	360
7	108	1	2025-11-12	95
8	109	2	2025-12-20	180
9	110	3	2026-01-02	40
10	111	4	2026-01-25	260
11	112	2	2026-02-01	120
12	113	1	2026-02-05	305
\.


--
-- Data for Name: utente; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.utente (id, nome, email, password_hash) FROM stdin;
1	Luca Bianchi	luca.bianchi@auroraoutfit.it	$1$WrlQfuwW$yrXKjB5Ub/zdxME7GCb0N0
2	Giulia Ferri	giulia.ferri@auroraoutfit.it	$1$oq8N2D6I$wv1PATwXncolbo..6j098/
3	Marco Rinaldi	marco.rinaldi@auroraoutfit.it	$1$9WnP8rie$zcZLuR8zx82F3FObr/7k41
4	Alessio Moretti	alessio.moretti@auroraoutfit.it	$1$de9T9fsV$aptFXtQPxNTPomF/A5Ivc.
101	Sara Conti	sara.conti@gmail.com	$1$4qKAzLk8$5fhY5aCbPu42trn1/wBCZ.
102	Davide Romano	davide.romano@gmail.com	$1$.x5iPRbS$aFx/DwCe5pFQqpfuOmRJm.
103	Elena Gallo	elena.gallo@gmail.com	$1$ZDYyrEDS$zk9fdeATc1/e/h.EgRxVk1
104	Marta Greco	marta.greco@gmail.com	$1$oAB4KnDj$pbGRAcHm7jMUMaCfjbn18/
105	Paolo Serra	paolo.serra@gmail.com	$1$rb/CmNG7$Cl/.SgZeOWTabkVhX5avH/
106	Chiara Neri	chiara.neri@gmail.com	$1$apvpa3Pu$b6BH/a5o0aTHzTec/zxLn/
107	Lorenzo Villa	lorenzo.villa@gmail.com	$1$po92Yfym$Mohwoj2EV4TbYu0J8y7mx1
108	Francesca Riva	francesca.riva@gmail.com	$1$rZSomRBC$gZcvlEuelFnEzgwlaQ.BW/
109	Gabriele Costa	gabriele.costa@gmail.com	$1$T5FVutEZ$QZPMh6VXyfIXAz..Lwywl.
110	Valentina De Luca	valentina.deluca@gmail.com	$1$JAjj1bZy$ji0CI7dPNM4TMiYoxYXN51
111	Simone Parisi	simone.parisi@gmail.com	$1$OxTAgsa8$rJX3nV3ld0ZnkpEQHDdPZ/
112	Ilaria Longo	ilaria.longo@gmail.com	$1$qpqfTMn9$U6karDbqYmx00MG4vhUqm.
113	Federico Fontana	federico.fontana@gmail.com	$1$9lKuv.pb$gbww32E4vxrqng.mna8hB/
114	Martina Pellegrini	martina.pellegrini@gmail.com	$1$G56oYC9B$U6Wxx8PkWzOojsu42IfY/0
\.


--
-- Data for Name: vende; Type: TABLE DATA; Schema: catena; Owner: postgres
--

COPY catena.vende (id_negozio, id_prodotto, prezzo, quantita) FROM stdin;
1	1	19.90	40
1	3	39.90	30
1	4	24.90	25
1	5	59.90	18
1	10	79.90	16
2	2	31.90	32
2	6	18.90	34
2	8	44.90	20
2	9	27.90	22
2	4	26.90	15
2	13	99.90	18
2	14	29.90	28
2	15	59.90	16
2	17	119.90	10
3	1	20.90	10
3	7	15.90	14
3	11	94.90	8
3	12	36.90	12
4	1	21.90	24
4	2	33.90	20
4	11	92.90	14
4	13	104.90	12
4	15	62.90	18
4	18	57.90	16
\.


--
-- Name: fattura_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.fattura_id_seq', 11, true);


--
-- Name: negozio_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.negozio_id_seq', 4, true);


--
-- Name: ordine_fornitore_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.ordine_fornitore_id_seq', 7, true);


--
-- Name: prodotto_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.prodotto_id_seq', 18, true);


--
-- Name: tessera_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.tessera_id_seq', 12, true);


--
-- Name: utente_id_seq; Type: SEQUENCE SET; Schema: catena; Owner: postgres
--

SELECT pg_catalog.setval('catena.utente_id_seq', 115, true);


--
-- Name: cliente cliente_codice_fiscale_key; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.cliente
    ADD CONSTRAINT cliente_codice_fiscale_key UNIQUE (codice_fiscale);


--
-- Name: cliente cliente_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.cliente
    ADD CONSTRAINT cliente_pkey PRIMARY KEY (id);


--
-- Name: comprato comprato_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.comprato
    ADD CONSTRAINT comprato_pkey PRIMARY KEY (id_fattura, id_prodotto);


--
-- Name: contiene contiene_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.contiene
    ADD CONSTRAINT contiene_pkey PRIMARY KEY (id_ordine, id_prodotto);


--
-- Name: fattura fattura_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fattura
    ADD CONSTRAINT fattura_pkey PRIMARY KEY (id);


--
-- Name: fornisce fornisce_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fornisce
    ADD CONSTRAINT fornisce_pkey PRIMARY KEY (p_iva, id_prodotto);


--
-- Name: fornitore fornitore_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fornitore
    ADD CONSTRAINT fornitore_pkey PRIMARY KEY (p_iva);


--
-- Name: manager manager_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.manager
    ADD CONSTRAINT manager_pkey PRIMARY KEY (id);


--
-- Name: negozio negozio_id_manager_key; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.negozio
    ADD CONSTRAINT negozio_id_manager_key UNIQUE (id_manager);


--
-- Name: negozio negozio_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.negozio
    ADD CONSTRAINT negozio_pkey PRIMARY KEY (id);


--
-- Name: ordine_fornitore ordine_fornitore_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.ordine_fornitore
    ADD CONSTRAINT ordine_fornitore_pkey PRIMARY KEY (id);


--
-- Name: prodotto prodotto_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.prodotto
    ADD CONSTRAINT prodotto_pkey PRIMARY KEY (id);


--
-- Name: tessera tessera_id_cliente_key; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.tessera
    ADD CONSTRAINT tessera_id_cliente_key UNIQUE (id_cliente);


--
-- Name: tessera tessera_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.tessera
    ADD CONSTRAINT tessera_pkey PRIMARY KEY (id);


--
-- Name: utente uq_utente_email; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.utente
    ADD CONSTRAINT uq_utente_email UNIQUE (email);


--
-- Name: utente utente_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.utente
    ADD CONSTRAINT utente_pkey PRIMARY KEY (id);


--
-- Name: vende vende_pkey; Type: CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.vende
    ADD CONSTRAINT vende_pkey PRIMARY KEY (id_negozio, id_prodotto);


--
-- Name: vende trg_blocca_modifiche_listino_negozio_chiuso; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_blocca_modifiche_listino_negozio_chiuso BEFORE INSERT OR UPDATE ON catena.vende FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_blocca_modifiche_listino_negozio_chiuso();


--
-- Name: fattura trg_blocca_operazioni_su_negozio_chiuso_fattura; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_blocca_operazioni_su_negozio_chiuso_fattura BEFORE INSERT OR UPDATE OF id_negozio ON catena.fattura FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_blocca_fattura_negozio_chiuso();


--
-- Name: ordine_fornitore trg_blocca_operazioni_su_negozio_chiuso_ordine; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_blocca_operazioni_su_negozio_chiuso_ordine BEFORE INSERT OR UPDATE OF id_negozio ON catena.ordine_fornitore FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_blocca_ordine_negozio_chiuso();


--
-- Name: contiene trg_check_contiene_vs_fornisce; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_check_contiene_vs_fornisce BEFORE INSERT OR UPDATE ON catena.contiene FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_check_contiene_vs_fornisce();


--
-- Name: comprato trg_check_riga_fattura_negozio; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_check_riga_fattura_negozio BEFORE INSERT OR UPDATE ON catena.comprato FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_check_riga_fattura_negozio();


--
-- Name: ordine_fornitore trg_check_transizione_stato_ordine; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_check_transizione_stato_ordine BEFORE UPDATE OF stato ON catena.ordine_fornitore FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_check_transizione_stato_ordine();


--
-- Name: cliente trg_cliente_non_manager; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_cliente_non_manager BEFORE INSERT OR UPDATE OF id ON catena.cliente FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_cliente_non_manager();


--
-- Name: contiene trg_decrementa_stock_fornitore; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_decrementa_stock_fornitore AFTER INSERT ON catena.contiene FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_decrementa_stock_fornitore();


--
-- Name: utente trg_hash_password_utente; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_hash_password_utente BEFORE INSERT OR UPDATE OF password_hash ON catena.utente FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_hash_password_utente();


--
-- Name: manager trg_manager_non_cliente; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_manager_non_cliente BEFORE INSERT OR UPDATE OF id ON catena.manager FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_manager_non_cliente();


--
-- Name: comprato trg_snapshot_prezzo_fattura; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_snapshot_prezzo_fattura BEFORE INSERT ON catena.comprato FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_snapshot_prezzo_fattura();


--
-- Name: negozio trg_soft_delete_negozio; Type: TRIGGER; Schema: catena; Owner: postgres
--

CREATE TRIGGER trg_soft_delete_negozio BEFORE DELETE ON catena.negozio FOR EACH ROW EXECUTE FUNCTION catena.fn_trg_soft_delete_negozio();


--
-- Name: cliente cliente_id_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.cliente
    ADD CONSTRAINT cliente_id_fkey FOREIGN KEY (id) REFERENCES catena.utente(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: comprato comprato_id_fattura_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.comprato
    ADD CONSTRAINT comprato_id_fattura_fkey FOREIGN KEY (id_fattura) REFERENCES catena.fattura(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: comprato comprato_id_prodotto_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.comprato
    ADD CONSTRAINT comprato_id_prodotto_fkey FOREIGN KEY (id_prodotto) REFERENCES catena.prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: contiene contiene_id_ordine_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.contiene
    ADD CONSTRAINT contiene_id_ordine_fkey FOREIGN KEY (id_ordine) REFERENCES catena.ordine_fornitore(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: contiene contiene_id_prodotto_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.contiene
    ADD CONSTRAINT contiene_id_prodotto_fkey FOREIGN KEY (id_prodotto) REFERENCES catena.prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: fattura fattura_id_cliente_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fattura
    ADD CONSTRAINT fattura_id_cliente_fkey FOREIGN KEY (id_cliente) REFERENCES catena.cliente(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: fattura fattura_id_negozio_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fattura
    ADD CONSTRAINT fattura_id_negozio_fkey FOREIGN KEY (id_negozio) REFERENCES catena.negozio(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: fornisce fornisce_id_prodotto_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fornisce
    ADD CONSTRAINT fornisce_id_prodotto_fkey FOREIGN KEY (id_prodotto) REFERENCES catena.prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: fornisce fornisce_p_iva_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.fornisce
    ADD CONSTRAINT fornisce_p_iva_fkey FOREIGN KEY (p_iva) REFERENCES catena.fornitore(p_iva) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: manager manager_id_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.manager
    ADD CONSTRAINT manager_id_fkey FOREIGN KEY (id) REFERENCES catena.utente(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: negozio negozio_id_manager_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.negozio
    ADD CONSTRAINT negozio_id_manager_fkey FOREIGN KEY (id_manager) REFERENCES catena.manager(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: ordine_fornitore ordine_fornitore_id_negozio_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.ordine_fornitore
    ADD CONSTRAINT ordine_fornitore_id_negozio_fkey FOREIGN KEY (id_negozio) REFERENCES catena.negozio(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: ordine_fornitore ordine_fornitore_p_iva_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.ordine_fornitore
    ADD CONSTRAINT ordine_fornitore_p_iva_fkey FOREIGN KEY (p_iva) REFERENCES catena.fornitore(p_iva) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: tessera tessera_id_cliente_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.tessera
    ADD CONSTRAINT tessera_id_cliente_fkey FOREIGN KEY (id_cliente) REFERENCES catena.cliente(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: tessera tessera_id_negozio_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.tessera
    ADD CONSTRAINT tessera_id_negozio_fkey FOREIGN KEY (id_negozio) REFERENCES catena.negozio(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: vende vende_id_negozio_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.vende
    ADD CONSTRAINT vende_id_negozio_fkey FOREIGN KEY (id_negozio) REFERENCES catena.negozio(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: vende vende_id_prodotto_fkey; Type: FK CONSTRAINT; Schema: catena; Owner: postgres
--

ALTER TABLE ONLY catena.vende
    ADD CONSTRAINT vende_id_prodotto_fkey FOREIGN KEY (id_prodotto) REFERENCES catena.prodotto(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- PostgreSQL database dump complete
--

\unrestrict iZ9dygHAHPoKsLJEMsUuPZEzskgWlHOL6US53f4hngI1fQUAE9FZRiXrVjPP1RZ

