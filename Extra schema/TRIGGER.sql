-- =========================================================
-- TRIGGER (PostgreSQL / PLpgSQL)
-- Coerenti con:
-- - Schema logico/DDL.txt
-- - Schema logico/FUNZIONI.sql
-- - docs/05_oggetti_db_trigger_funzioni_viste.md
-- =========================================================

SET search_path TO catena, public;

-- Scelta progettuale: hashing password lato DB.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =========================================================
-- 1) Trigger anagrafica / ruoli
-- =========================================================

-- ---------------------------------------------------------
-- Hash password su INSERT/UPDATE utente
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_hash_password_utente() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_hash_password_utente()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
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
$$;

DROP TRIGGER IF EXISTS trg_hash_password_utente ON utente;
CREATE TRIGGER trg_hash_password_utente
BEFORE INSERT OR UPDATE OF password_hash ON utente
FOR EACH ROW
EXECUTE FUNCTION fn_trg_hash_password_utente();

-- ---------------------------------------------------------
-- Esclusivita ruoli: cliente non puo essere manager
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_cliente_non_manager() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_cliente_non_manager()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_cliente_non_manager ON cliente;
CREATE TRIGGER trg_cliente_non_manager
BEFORE INSERT OR UPDATE OF id ON cliente
FOR EACH ROW
EXECUTE FUNCTION fn_trg_cliente_non_manager();

-- ---------------------------------------------------------
-- Esclusivita ruoli: manager non puo essere cliente
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_manager_non_cliente() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_manager_non_cliente()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_manager_non_cliente ON manager;
CREATE TRIGGER trg_manager_non_cliente
BEFORE INSERT OR UPDATE OF id ON manager
FOR EACH ROW
EXECUTE FUNCTION fn_trg_manager_non_cliente();

-- ---------------------------------------------------------
-- Vincolo 1:1 totale lato manager: ogni manager deve avere
-- un negozio associato (controllo deferred a fine transazione)
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_ck_manager_has_negozio() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_ck_manager_has_negozio()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_manager INTEGER;
BEGIN
  IF TG_TABLE_NAME = 'manager' THEN
    v_id_manager := COALESCE(NEW.id, OLD.id);
  ELSIF TG_TABLE_NAME = 'negozio' THEN
    -- Su negozio controlliamo il manager "precedente":
    -- in caso di riassegnazione, puo restare orfano.
    v_id_manager := COALESCE(OLD.id_manager, NEW.id_manager);
  ELSE
    RETURN NULL;
  END IF;

  IF v_id_manager IS NULL THEN
    RETURN NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM negozio n
    WHERE n.id_manager = v_id_manager
  ) THEN
    RAISE EXCEPTION 'Vincolo 1:1 violato: manager % senza negozio associato', v_id_manager;
  END IF;

  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_ck_manager_has_negozio_on_manager ON manager;
CREATE CONSTRAINT TRIGGER trg_ck_manager_has_negozio_on_manager
AFTER INSERT OR UPDATE OR DELETE ON manager
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION fn_trg_ck_manager_has_negozio();

DROP TRIGGER IF EXISTS trg_ck_manager_has_negozio_on_negozio ON negozio;
CREATE CONSTRAINT TRIGGER trg_ck_manager_has_negozio_on_negozio
AFTER UPDATE OF id_manager OR DELETE ON negozio
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION fn_trg_ck_manager_has_negozio();

-- =========================================================
-- 2) Trigger chiusura logica negozio
-- =========================================================

-- ---------------------------------------------------------
-- Soft delete negozio: intercetta DELETE e imposta attivo=false
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_soft_delete_negozio() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_soft_delete_negozio()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_soft_delete_negozio ON negozio;
CREATE TRIGGER trg_soft_delete_negozio
BEFORE DELETE ON negozio
FOR EACH ROW
EXECUTE FUNCTION fn_trg_soft_delete_negozio();

-- ---------------------------------------------------------
-- Blocca nuove fatture su negozi non attivi
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_blocca_fattura_negozio_chiuso() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_blocca_fattura_negozio_chiuso()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_blocca_operazioni_su_negozio_chiuso_fattura ON fattura;
CREATE TRIGGER trg_blocca_operazioni_su_negozio_chiuso_fattura
BEFORE INSERT OR UPDATE OF id_negozio ON fattura
FOR EACH ROW
EXECUTE FUNCTION fn_trg_blocca_fattura_negozio_chiuso();

-- ---------------------------------------------------------
-- Blocca nuovi ordini fornitore su negozi non attivi
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_blocca_ordine_negozio_chiuso() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_blocca_ordine_negozio_chiuso()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_blocca_operazioni_su_negozio_chiuso_ordine ON ordine_fornitore;
CREATE TRIGGER trg_blocca_operazioni_su_negozio_chiuso_ordine
BEFORE INSERT OR UPDATE OF id_negozio ON ordine_fornitore
FOR EACH ROW
EXECUTE FUNCTION fn_trg_blocca_ordine_negozio_chiuso();

-- =========================================================
-- 3) Trigger ordini fornitore / stock
-- =========================================================

-- ---------------------------------------------------------
-- Coerenza contiene vs fornisce + disponibilita sufficiente
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_check_contiene_vs_fornisce() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_check_contiene_vs_fornisce()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_check_contiene_vs_fornisce ON contiene;
CREATE TRIGGER trg_check_contiene_vs_fornisce
BEFORE INSERT OR UPDATE ON contiene
FOR EACH ROW
EXECUTE FUNCTION fn_trg_check_contiene_vs_fornisce();

-- ---------------------------------------------------------
-- Decremento disponibilita fornitore all'emissione (insert riga contiene)
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_decrementa_stock_fornitore() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_decrementa_stock_fornitore()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_decrementa_stock_fornitore ON contiene;
CREATE TRIGGER trg_decrementa_stock_fornitore
AFTER INSERT ON contiene
FOR EACH ROW
EXECUTE FUNCTION fn_trg_decrementa_stock_fornitore();

-- ---------------------------------------------------------
-- Transizione di stato ordine: solo EMESSO -> CONSEGNATO
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_check_transizione_stato_ordine() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_check_transizione_stato_ordine()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_check_transizione_stato_ordine ON ordine_fornitore;
CREATE TRIGGER trg_check_transizione_stato_ordine
BEFORE UPDATE OF stato ON ordine_fornitore
FOR EACH ROW
EXECUTE FUNCTION fn_trg_check_transizione_stato_ordine();

-- ---------------------------------------------------------
-- Blocca DELETE ordine in stato EMESSO
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_blocca_delete_ordine_emesso() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_blocca_delete_ordine_emesso()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF OLD.stato = 'EMESSO' THEN
    RAISE EXCEPTION 'Impossibile eliminare ordine % in stato EMESSO', OLD.id;
  END IF;

  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_blocca_delete_ordine_emesso ON ordine_fornitore;
CREATE TRIGGER trg_blocca_delete_ordine_emesso
BEFORE DELETE ON ordine_fornitore
FOR EACH ROW
EXECUTE FUNCTION fn_trg_blocca_delete_ordine_emesso();

-- =========================================================
-- 4) Trigger fattura / righe fattura
-- =========================================================

-- ---------------------------------------------------------
-- Coerenza riga fattura con negozio e disponibilita corrente
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_check_riga_fattura_negozio() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_check_riga_fattura_negozio()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_check_riga_fattura_negozio ON comprato;
CREATE TRIGGER trg_check_riga_fattura_negozio
BEFORE INSERT OR UPDATE ON comprato
FOR EACH ROW
EXECUTE FUNCTION fn_trg_check_riga_fattura_negozio();

-- ---------------------------------------------------------
-- Snapshot prezzo riga fattura dal listino negozio
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_snapshot_prezzo_fattura() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_snapshot_prezzo_fattura()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_snapshot_prezzo_fattura ON comprato;
CREATE TRIGGER trg_snapshot_prezzo_fattura
BEFORE INSERT ON comprato
FOR EACH ROW
EXECUTE FUNCTION fn_trg_snapshot_prezzo_fattura();

-- ---------------------------------------------------------
-- Blocca modifiche listino (insert/cambio prezzo) su negozio chiuso
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_blocca_modifiche_listino_negozio_chiuso() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_blocca_modifiche_listino_negozio_chiuso()
RETURNS TRIGGER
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

DROP TRIGGER IF EXISTS trg_blocca_modifiche_listino_negozio_chiuso ON vende;
CREATE TRIGGER trg_blocca_modifiche_listino_negozio_chiuso
BEFORE INSERT OR UPDATE ON vende
FOR EACH ROW
EXECUTE FUNCTION fn_trg_blocca_modifiche_listino_negozio_chiuso();


-- ---------------------------------------------------------
-- Blocca DELETE da listino se esistono ordini EMESSI
-- che contengono quel prodotto per il negozio
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_blocca_delete_listino_con_ordini_emessi() CASCADE;
CREATE OR REPLACE FUNCTION fn_trg_blocca_delete_listino_con_ordini_emessi()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM ordine_fornitore o
    JOIN contiene c ON c.id_ordine = o.id
    WHERE o.id_negozio = OLD.id_negozio
      AND c.id_prodotto = OLD.id_prodotto
      AND o.stato = 'EMESSO'
  ) THEN
    RAISE EXCEPTION
      'Impossibile rimuovere prodotto % dal listino negozio %: presente in ordini EMESSI',
      OLD.id_prodotto, OLD.id_negozio;
  END IF;

  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_blocca_delete_listino_con_ordini_emessi ON vende;
CREATE TRIGGER trg_blocca_delete_listino_con_ordini_emessi
BEFORE DELETE ON vende
FOR EACH ROW
EXECUTE FUNCTION fn_trg_blocca_delete_listino_con_ordini_emessi();

