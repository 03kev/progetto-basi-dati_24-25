-- =========================================================
-- Trigger ordini fornitore / contiene
-- Coerente con DDL.txt e docs/05
-- =========================================================

SET search_path TO catena, public;

-- ---------------------------------------------------------
-- BEFORE: coerenza contiene vs fornisce + disponibilita
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_check_contiene_vs_fornisce();
CREATE OR REPLACE FUNCTION fn_trg_check_contiene_vs_fornisce()
RETURNS TRIGGER
AS $$
DECLARE
  v_piva VARCHAR(11);
  v_disponibile INTEGER;
  v_delta INTEGER;
BEGIN
  SELECT o.p_iva
  INTO v_piva
  FROM ordine_fornitore o
  WHERE o.id = NEW.id_ordine;

  IF NOT FOUND OR v_piva IS NULL THEN
    RAISE EXCEPTION 'Ordine % senza fornitore associato', NEW.id_ordine;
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
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_check_contiene_vs_fornisce ON contiene;
CREATE TRIGGER trg_check_contiene_vs_fornisce
BEFORE INSERT OR UPDATE ON contiene
FOR EACH ROW
EXECUTE PROCEDURE fn_trg_check_contiene_vs_fornisce();

-- ---------------------------------------------------------
-- AFTER INSERT: decremento disponibilita fornitore
-- ---------------------------------------------------------
DROP FUNCTION IF EXISTS fn_trg_decrementa_stock_fornitore();
CREATE OR REPLACE FUNCTION fn_trg_decrementa_stock_fornitore()
RETURNS TRIGGER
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
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_decrementa_stock_fornitore ON contiene;
CREATE TRIGGER trg_decrementa_stock_fornitore
AFTER INSERT ON contiene
FOR EACH ROW
EXECUTE PROCEDURE fn_trg_decrementa_stock_fornitore();
