<?php
require_once __DIR__ . '/../shared/config.php';

$state = current_state();
$conn = db_connect();
$msg = '';
$err = '';

if (!require_cliente($conn, $state)) {
    page_header('Accesso negato');
    echo '<div class="alert alert-danger">Accesso cliente non valido.</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    pg_close($conn);
    exit;
}

$selected_store = (string)get_param('id_negozio', '');

$res_s = db_exec(
    $conn,
    'SELECT * FROM catena.fn_sconti_disponibili_cliente($1) ORDER BY punti_soglia',
    array($state['uid'])
);
$sconti = db_fetch_all_assoc($res_s);

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $selected_store = (string)get_param('id_negozio', '');
    $punti_da_usare = (string)get_param('punti_da_usare', '0');
    $ids = isset($_POST['id_prodotto']) ? $_POST['id_prodotto'] : array();
    $qtys = isset($_POST['quantita']) ? $_POST['quantita'] : array();

    if (!ctype_digit($selected_store) || (int)$selected_store <= 0) {
        $err = 'ID negozio non valido.';
    } elseif (!in_array((int)$punti_da_usare, array(0, 100, 200, 300), true)) {
        $err = 'Punti da usare non validi.';
    } else {
        $righe = array();
        for ($i = 0; $i < count($ids); $i++) {
            $p = trim((string)$ids[$i]);
            $q = trim((string)$qtys[$i]);
            if ($p === '' && $q === '') {
                continue;
            }
            if (!ctype_digit($p) || !ctype_digit($q) || (int)$q <= 0) {
                $err = 'Righe prodotto non valide.';
                break;
            }
            $righe[] = array('id_prodotto' => (int)$p, 'quantita' => (int)$q);
        }

        if ($err === '' && count($righe) === 0) {
            $err = 'Inserire almeno una riga prodotto.';
        }

        if ($err === '') {
            try {
                db_exec($conn, 'BEGIN', array());

                db_exec(
                    $conn,
                    'INSERT INTO catena.fattura (id_cliente, id_negozio, data_emissione, sconto_percentuale, punti_usati, totale_lordo, totale_pagato)
                     VALUES ($1, $2, CURRENT_DATE, 0, 0, 0, 0)',
                    array($state['uid'], $selected_store)
                );

                $res_id = db_exec(
                    $conn,
                    "SELECT currval(pg_get_serial_sequence('catena.fattura', 'id')) AS id_fattura",
                    array()
                );
                $row_id = pg_fetch_array($res_id, null, PGSQL_ASSOC);
                pg_free_result($res_id);
                $id_fattura = $row_id['id_fattura'];

                foreach ($righe as $r) {
                    db_exec(
                        $conn,
                        'INSERT INTO catena.comprato (id_fattura, id_prodotto, quantita, prezzo_unitario)
                         VALUES ($1, $2, $3, 0)',
                        array($id_fattura, $r['id_prodotto'], $r['quantita'])
                    );
                }

                db_exec(
                    $conn,
                    'CALL catena.sp_finalizza_fattura($1, $2)',
                    array($id_fattura, $punti_da_usare)
                );

                db_exec($conn, 'COMMIT', array());
                $msg = 'Acquisto confermato. Fattura creata con ID ' . $id_fattura . '.';
            } catch (Exception $e) {
                try {
                    db_exec($conn, 'ROLLBACK', array());
                } catch (Exception $ignored) {
                }
                $err = 'Errore checkout: ' . $e->getMessage();
            }
        }
    }
}

if ($selected_store !== '' && ctype_digit($selected_store)) {
    $res_prod = db_exec(
        $conn,
        'SELECT id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         WHERE id_negozio = $1
         ORDER BY id_prodotto',
        array($selected_store)
    );
} else {
    $res_prod = db_exec(
        $conn,
        'SELECT id_negozio, id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         ORDER BY id_negozio, id_prodotto',
        array()
    );
}
$prodotti = db_fetch_all_assoc($res_prod);

page_header('Cliente - Acquisto Prodotti', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Nuovo acquisto (fattura per singolo negozio)</h2>
    <form method="post">
      <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
      <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">

      <div class="row g-2 mb-3">
        <div class="col-md-3">
          <label class="form-label">ID Negozio</label>
          <input class="form-control" type="number" name="id_negozio" value="<?php echo h($selected_store); ?>" required>
        </div>
        <div class="col-md-3">
          <label class="form-label">Punti da usare</label>
          <select class="form-select" name="punti_da_usare">
            <?php foreach ($sconti as $s) { ?>
              <option value="<?php echo h($s['punti_soglia']); ?>">
                <?php echo h($s['punti_soglia']); ?> punti (<?php echo h($s['sconto_percentuale']); ?>%)
              </option>
            <?php } ?>
          </select>
        </div>
      </div>

      <p class="small text-muted">Inserisci fino a 5 righe prodotto/quantita.</p>
      <?php for ($i = 0; $i < 5; $i++) { ?>
        <div class="row g-2 mb-2">
          <div class="col-md-3">
            <input class="form-control" type="number" name="id_prodotto[]" placeholder="ID prodotto">
          </div>
          <div class="col-md-3">
            <input class="form-control" type="number" name="quantita[]" placeholder="Quantita">
          </div>
        </div>
      <?php } ?>

      <button class="btn btn-success" type="submit">Conferma acquisto</button>
    </form>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Prodotti disponibili <?php echo ($selected_store !== '' ? 'nel negozio ' . h($selected_store) : '(tutti i negozi)'); ?></h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <?php if ($selected_store === '') { ?><th>Negozio</th><?php } ?>
            <th>ID prodotto</th><th>Nome</th><th>Prezzo</th><th>Disponibilita</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($prodotti as $p) { ?>
          <tr>
            <?php if ($selected_store === '') { ?><td><?php echo h($p['id_negozio']); ?></td><?php } ?>
            <td><?php echo h($p['id_prodotto']); ?></td>
            <td><?php echo h($p['nome_prodotto']); ?></td>
            <td><?php echo h($p['prezzo_vendita']); ?></td>
            <td><?php echo h($p['quantita_disponibile']); ?></td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
