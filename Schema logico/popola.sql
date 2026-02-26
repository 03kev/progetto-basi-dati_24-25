-- =========================================================
-- POPOLAMENTO DB - CATENA "Aurora Outfit"
-- File ri-eseguibile: pulisce e ricarica dati demo consistenti
-- =========================================================

SET search_path TO catena, public;

BEGIN;

-- Pulizia completa (ordine sicuro con CASCADE)
TRUNCATE TABLE
  contiene,
  ordine_fornitore,
  comprato,
  fattura,
  tessera,
  vende,
  fornisce,
  prodotto,
  fornitore,
  negozio,
  cliente,
  manager,
  utente
RESTART IDENTITY CASCADE;

-- =========================================================
-- UTENTI / RUOLI
-- password_hash viene hashata dal trigger trg_hash_password_utente
-- =========================================================

INSERT INTO utente (id, nome, email, password_hash) VALUES
  (1,   'Luca Bianchi',   'luca.bianchi@auroraoutfit.it',   'manager123'),
  (2,   'Giulia Ferri',   'giulia.ferri@auroraoutfit.it',   'manager123'),
  (3,   'Marco Rinaldi',  'marco.rinaldi@auroraoutfit.it',  'manager123'),
  (4,   'Alessio Moretti','alessio.moretti@auroraoutfit.it','manager123'),
  (101, 'Sara Conti',     'sara.conti@gmail.com',           'cliente123'),
  (102, 'Davide Romano',  'davide.romano@gmail.com',        'cliente123'),
  (103, 'Elena Gallo',    'elena.gallo@gmail.com',          'cliente123'),
  (104, 'Marta Greco',    'marta.greco@gmail.com',          'cliente123'),
  (105, 'Paolo Serra',    'paolo.serra@gmail.com',          'cliente123'),
  (106, 'Chiara Neri',    'chiara.neri@gmail.com',          'cliente123'),
  (107, 'Lorenzo Villa',  'lorenzo.villa@gmail.com',        'cliente123'),
  (108, 'Francesca Riva', 'francesca.riva@gmail.com',       'cliente123'),
  (109, 'Gabriele Costa', 'gabriele.costa@gmail.com',       'cliente123'),
  (110, 'Valentina De Luca', 'valentina.deluca@gmail.com',  'cliente123'),
  (111, 'Simone Parisi',  'simone.parisi@gmail.com',        'cliente123'),
  (112, 'Ilaria Longo',   'ilaria.longo@gmail.com',         'cliente123'),
  (113, 'Federico Fontana', 'federico.fontana@gmail.com',   'cliente123'),
  (114, 'Martina Pellegrini', 'martina.pellegrini@gmail.com','cliente123');

INSERT INTO manager (id, telefono) VALUES
  (1, '+39 333 1000001'),
  (2, '+39 333 1000002'),
  (3, '+39 333 1000003'),
  (4, '+39 333 1000004');

INSERT INTO cliente (id, codice_fiscale) VALUES
  (101, 'CNTSRA90A41F205Z'),
  (102, 'RMNDVD91B12F205Q'),
  (103, 'GLLELN92C53F205W'),
  (104, 'GRCMRT89D44F205V'),
  (105, 'SRRPLA88E15F205K'),
  (106, 'NRECHR93F66F205J'),
  (107, 'VLLLRN95G17F205A'),
  (108, 'RVAFNC94H58F205B'),
  (109, 'CSTGRL93I29F205C'),
  (110, 'DLCVNT92L70F205D'),
  (111, 'PRSSMN91M11F205E'),
  (112, 'LNGILR90N52F205F'),
  (113, 'FNTFRC89P23F205G'),
  (114, 'PLLMRT88R64F205H');

-- =========================================================
-- NEGOZI
-- Ogni manager gestisce un solo negozio (vincolo 1:1)
-- =========================================================

INSERT INTO negozio (id, indirizzo, orario, attivo, id_manager) VALUES
  (1, 'Via Roma 12, Milano',    'Lun-Sab 09:00-20:00', TRUE, 1),
  (2, 'Corso Francia 85, Torino', 'Lun-Sab 09:30-19:30', TRUE, 2),
  (3, 'Via Indipendenza 44, Bologna', 'Lun-Sab 10:00-19:00', TRUE, 3),
  (4, 'Via Toledo 190, Napoli', 'Lun-Sab 10:00-20:00', TRUE, 4);

-- =========================================================
-- FORNITORI
-- =========================================================

INSERT INTO fornitore (p_iva, nome, indirizzo) VALUES
  ('01234567890', 'Tex Wholesale S.r.l.', 'Via Artigiani 4, Prato'),
  ('12345678901', 'FashionHub Italia S.p.A.', 'Via del Commercio 18, Padova'),
  ('23456789012', 'UrbanStock S.r.l.', 'Via delle Industrie 7, Bergamo'),
  ('34567890123', 'Nordic Apparel S.r.l.', 'Via Europa 22, Verona');

-- =========================================================
-- PRODOTTI (URL immagini validi - picsum.photos)
-- =========================================================

INSERT INTO prodotto (id, nome, descrizione, immagine_url) VALUES
  (1,  'T-shirt bianca basic',      'Maglietta in cotone 100%, vestibilita regular.', 'https://picsum.photos/id/1011/800/600'),
  (2,  'T-shirt verde urban',       'T-shirt verde, manica corta, stile street.',     'https://picsum.photos/id/1025/800/600'),
  (3,  'T-shirt nera oversize',     'Maglietta oversize nera, tessuto pesante.',       'https://picsum.photos/id/1062/800/600'),
  (4,  'Jeans slim fit',            'Jeans blu elasticizzati, taglio slim.',           'https://picsum.photos/id/1074/800/600'),
  (5,  'Pantaloni chino beige',     'Pantaloni chino in cotone, colore sabbia.',       'https://picsum.photos/id/1080/800/600'),
  (6,  'Jeans classici uomo',       'Denim blu a gamba dritta, vita media.',           'https://picsum.photos/id/1084/800/600'),
  (7,  'Canotta sportiva',          'Canotta traspirante, ideale per allenamento.',    'https://picsum.photos/id/1081/800/600'),
  (8,  'Felpa zip grigia',          'Felpa con zip e cappuccio, vestibilita comoda.',  'https://picsum.photos/id/1033/800/600'),
  (9,  'Camicia denim',             'Camicia in denim leggero, stile casual.',         'https://picsum.photos/id/1059/800/600'),
  (10, 'Jeans baggy vintage',       'Jeans baggy effetto vintage, fit ampio.',         'https://picsum.photos/id/1060/800/600'),
  (11, 'Giacca denim',              'Giacca in denim con chiusura a bottoni.',         'https://picsum.photos/id/1020/800/600'),
  (12, 'Polo blu navy',             'Polo in piquet blu navy, vestibilita regular.',   'https://picsum.photos/id/1027/800/600'),
  (13, 'Sneakers urban',            'Sneakers lifestyle suola alta, colore bianco.',   'https://picsum.photos/id/1040/800/600'),
  (14, 'Cintura in pelle',          'Cintura in vera pelle, fibbia satinata.',         'https://picsum.photos/id/1067/800/600'),
  (15, 'Zaino minimal',             'Zaino daily con vano laptop 15 pollici.',         'https://picsum.photos/id/1070/800/600'),
  (16, 'Cappello bucket',           'Bucket hat in twill di cotone.',                  'https://picsum.photos/id/1037/800/600'),
  (17, 'Piumino leggero',           'Piumino leggero da mezza stagione.',              'https://picsum.photos/id/1005/800/600'),
  (18, 'Felpa nera oversize',       'Felpa nera oversize con interno garzato.',        'https://picsum.photos/id/1003/800/600');

-- =========================================================
-- CATALOGO FORNITORI (fornisce)
-- =========================================================

INSERT INTO fornisce (p_iva, id_prodotto, prezzo_unitario, quantita_disponibile) VALUES
  ('01234567890', 1, 11.50, 200),
  ('01234567890', 4, 14.90, 160),
  ('01234567890', 7,  9.20, 140),
  ('01234567890', 10, 24.50, 100),

  ('12345678901', 2, 20.40, 180),
  ('12345678901', 5, 31.00, 120),
  ('12345678901', 6, 10.90, 170),
  ('12345678901', 9, 16.80, 130),

  ('23456789012', 3, 26.80, 150),
  ('23456789012', 8, 28.40, 110),
  ('23456789012', 9, 17.40,  90),
  ('23456789012', 1, 12.10, 150),
  ('23456789012', 2, 21.20, 160),

  ('01234567890', 11, 52.00, 120),
  ('01234567890', 14, 12.00, 200),
  ('01234567890', 16,  8.50, 180),

  ('12345678901', 12, 19.20, 160),
  ('12345678901', 13, 68.00, 100),
  ('12345678901', 15, 41.00, 130),

  ('23456789012', 17, 72.00,  90),
  ('23456789012', 18, 34.00, 140),
  ('23456789012', 11, 54.00, 100),

  ('34567890123', 13, 70.00, 180),
  ('34567890123', 15, 39.50, 170),
  ('34567890123', 18, 33.50, 160),
  ('34567890123', 12, 20.10, 140);

-- =========================================================
-- LISTINO/SCORTE NEGOZIO (vende)
-- =========================================================

INSERT INTO vende (id_negozio, id_prodotto, prezzo, quantita) VALUES
  (1, 1, 19.90, 40),
  (1, 3, 39.90, 30),
  (1, 4, 24.90, 25),
  (1, 5, 59.90, 18),
  (1, 10, 79.90, 16),

  (2, 2, 31.90, 32),
  (2, 6, 18.90, 34),
  (2, 8, 44.90, 20),
  (2, 9, 27.90, 22),
  (2, 4, 26.90, 15),
  (2, 13, 99.90, 18),
  (2, 14, 29.90, 28),
  (2, 15, 59.90, 16),
  (2, 17, 119.90, 10),

  (3, 1, 20.90, 10),
  (3, 7, 15.90, 14),
  (3, 11, 94.90, 8),
  (3, 12, 36.90, 12),

  (4, 1, 21.90, 24),
  (4, 2, 33.90, 20),
  (4, 11, 92.90, 14),
  (4, 13, 104.90, 12),
  (4, 15, 62.90, 18),
  (4, 18, 57.90, 16);

-- =========================================================
-- TESSERE FEDELTA
-- =========================================================

INSERT INTO tessera (id, id_cliente, id_negozio, data_richiesta, saldo_punti) VALUES
  (1, 101, 1, DATE '2025-10-10', 420),
  (2, 102, 2, DATE '2025-11-03', 210),
  (3, 103, 1, DATE '2025-12-01', 330),
  (4, 104, 2, DATE '2026-01-15',  80),
  (5, 105, 3, DATE '2025-09-20', 150),
  (6, 107, 4, DATE '2025-10-30', 360),
  (7, 108, 1, DATE '2025-11-12',  95),
  (8, 109, 2, DATE '2025-12-20', 180),
  (9, 110, 3, DATE '2026-01-02',  40),
  (10, 111, 4, DATE '2026-01-25', 260),
  (11, 112, 2, DATE '2026-02-01', 120),
  (12, 113, 1, DATE '2026-02-05', 305);

-- =========================================================
-- FATTURE + RIGHE
-- Nota: prezzo_unitario in comprato viene sovrascritto dal trigger snapshot
-- =========================================================

INSERT INTO fattura (id, id_cliente, id_negozio, data_emissione, sconto_percentuale, punti_usati, totale_lordo, totale_pagato) VALUES
  (1, 101, 1, DATE '2026-02-10',  0,   0,  64.70,  64.70),
  (2, 102, 2, DATE '2026-02-11',  5, 100,  69.70,  66.21),
  (3, 103, 1, DATE '2026-02-12', 15, 200,  99.80,  84.83),
  (4, 104, 2, DATE '2026-02-14',  0,   0, 117.70, 117.70),
  (5, 107, 4, DATE '2026-02-16', 30, 300, 126.80,  88.76),
  (6, 108, 1, DATE '2026-02-17',  0,   0,  94.70,  94.70),
  (7, 109, 2, DATE '2026-02-18',  5, 100, 119.70, 113.71),
  (8, 110, 3, DATE '2026-02-19',  0,   0, 110.80, 110.80),
  (9, 111, 4, DATE '2026-02-20', 15, 200, 125.70, 106.84),
  (10, 112, 2, DATE '2026-02-21', 0,   0, 119.90, 119.90);

INSERT INTO comprato (id_fattura, id_prodotto, quantita, prezzo_unitario) VALUES
  (1, 1, 2, 0),
  (1, 4, 1, 0),
  (2, 2, 1, 0),
  (2, 6, 2, 0),
  (3, 3, 1, 0),
  (3, 5, 1, 0),
  (4, 8, 2, 0),
  (4, 9, 1, 0),
  (5, 1, 1, 0),
  (5, 13, 1, 0),
  (6, 12, 2, 0),
  (6, 16, 1, 0),
  (7, 15, 1, 0),
  (7, 14, 2, 0),
  (8, 11, 1, 0),
  (8, 7, 1, 0),
  (9, 18, 1, 0),
  (9, 2, 2, 0),
  (10, 17, 1, 0);

-- =========================================================
-- ORDINI FORNITORE + RIGHE
-- contiene decrementa automaticamente stock fornitore tramite trigger
-- =========================================================

INSERT INTO ordine_fornitore (id, id_negozio, p_iva, data_consegna, stato) VALUES
  (1, 1, '01234567890', DATE '2026-03-05', 'EMESSO'),
  (2, 2, '12345678901', DATE '2026-03-06', 'EMESSO'),
  (3, 1, '23456789012', DATE '2026-03-08', 'EMESSO'),
  (4, 4, '34567890123', DATE '2026-03-10', 'EMESSO'),
  (5, 1, '01234567890', DATE '2026-03-12', 'EMESSO'),
  (6, 2, '23456789012', DATE '2026-03-14', 'EMESSO'),
  (7, 4, '12345678901', DATE '2026-03-15', 'EMESSO');

INSERT INTO contiene (id_ordine, id_prodotto, quantita, prezzo_unitario) VALUES
  (1, 1, 20, 11.50),
  (1, 4, 15, 14.90),
  (2, 2, 25, 20.40),
  (2, 6, 20, 10.90),
  (3, 8, 10, 28.40),
  (3, 9, 12, 17.40),
  (4, 13, 14, 70.00),
  (4, 15, 10, 39.50),
  (5, 11, 8, 52.00),
  (6, 17, 6, 72.00),
  (6, 18, 5, 34.00),
  (7, 12, 20, 19.20);

-- Esempio ordine consegnato (transizione valida EMESSO -> CONSEGNATO)
UPDATE ordine_fornitore
SET stato = 'CONSEGNATO'
WHERE id = 2;

UPDATE ordine_fornitore
SET stato = 'CONSEGNATO'
WHERE id = 6;

-- Chiusura logica di un negozio (utile per vista v_tessere_negozi_chiusi)
UPDATE negozio
SET attivo = FALSE
WHERE id = 3;

-- Allineamento sequenze dopo inserimento con ID espliciti
SELECT setval(pg_get_serial_sequence('utente', 'id'), (SELECT MAX(id) FROM utente), true);
SELECT setval(pg_get_serial_sequence('negozio', 'id'), (SELECT MAX(id) FROM negozio), true);
SELECT setval(pg_get_serial_sequence('prodotto', 'id'), (SELECT MAX(id) FROM prodotto), true);
SELECT setval(pg_get_serial_sequence('tessera', 'id'), (SELECT MAX(id) FROM tessera), true);
SELECT setval(pg_get_serial_sequence('fattura', 'id'), (SELECT MAX(id) FROM fattura), true);
SELECT setval(pg_get_serial_sequence('ordine_fornitore', 'id'), (SELECT MAX(id) FROM ordine_fornitore), true);

COMMIT;
