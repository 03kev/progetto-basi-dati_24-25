<?php
require_once __DIR__ . '/../shared/config.php';

function build_tp_riga_ordine_array_literal($text) {
    $lines = preg_split('/\r\n|\r|\n/', (string)$text);
    $elements = array();

    foreach ($lines as $line) {
        $trimmed = trim($line);
        if ($trimmed === '') {
            continue;
        }

        $parts = explode(',', $trimmed);
        if (count($parts) !== 2) {
            throw new Exception('Formato righe non valido. Usa: id_prodotto,quantita');
        }

        $id_prodotto = trim($parts[0]);
        $quantita = trim($parts[1]);

        if (!ctype_digit($id_prodotto) || !ctype_digit($quantita)) {
            throw new Exception('ID prodotto e quantita devono essere interi positivi.');
        }
        if ((int)$quantita <= 0) {
            throw new Exception('Quantita deve essere > 0.');
        }

        $elements[] = '"(' . $id_prodotto . ',' . $quantita . ')"';
    }

    if (count($elements) === 0) {
        throw new Exception('Inserire almeno una riga ordine.');
    }

    return '{' . implode(',', $elements) . '}';
}

$state = current_state();
$conn = db_connect();
$msg = '';
$err = '';

if (!require_manager($conn, $state)) {
    page_header('Accesso negato');
    echo '<div class="alert alert-danger">Accesso manager non valido.</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    pg_close($conn);
    exit;
}

$store_id = get_manager_store_id($conn, $state['uid']);
if ($store_id === null) {
    page_header('Manager - Ordini Fornitore', $state);
    echo '<div class="alert alert-warning">Nessun negozio associato al manager.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');

    try {
        if ($action === 'crea_ordine') {
            $righe_text = (string)get_param('righe_ordine', '');
            $array_literal = build_tp_riga_ordine_array_literal($righe_text);

            db_exec(
                $conn,
                'CALL catena.sp_crea_ordini_multi_prodotto($1, $2::catena.tp_riga_ordine[])',
                array($store_id, $array_literal)
            );
            $msg = 'Ordini creati con successo (uno o piu ordini, raggruppati per fornitore).';
        } elseif ($action === 'consegna') {
            $id_ordine = get_param('id_ordine');
            db_exec(
                $conn,
                'CALL catena.sp_conferma_consegna_ordine($1)',
                array($id_ordine)
            );
            $msg = 'Ordine confermato come CONSEGNATO.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_ord = db_exec(
    $conn,
    'SELECT * FROM catena.fn_ordini_negozio($1)',
    array($store_id)
);
$ordini = db_fetch_all_assoc($res_ord);

page_header('Manager - Ordini Fornitore', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="alert alert-info">Negozio gestito: <strong><?php echo h($store_id); ?></strong></div>

<div class="row g-4">
  <div class="col-lg-5">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Nuovo rifornimento</h2>
        <p class="small text-muted">Una riga per prodotto nel formato: <code>id_prodotto,quantita</code></p>
        <form method="post">
          <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
          <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
          <input type="hidden" name="action" value="crea_ordine">
          <textarea class="form-control mb-2" name="righe_ordine" rows="8" placeholder="1,10&#10;4,5&#10;10,2" required></textarea>
          <button class="btn btn-primary" type="submit">Crea Ordine/i</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-7">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Ordini del negozio</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead>
              <tr>
                <th>ID ordine</th><th>P.IVA</th><th>Consegna</th><th>Stato</th><th>Totale</th><th>Azione</th>
              </tr>
            </thead>
            <tbody>
            <?php foreach ($ordini as $o) { ?>
              <tr>
                <td><?php echo h($o['id_ordine']); ?></td>
                <td><?php echo h($o['p_iva']); ?></td>
                <td><?php echo h($o['data_consegna']); ?></td>
                <td><?php echo h($o['stato']); ?></td>
                <td><?php echo h($o['totale_importo']); ?></td>
                <td>
                  <?php if ($o['stato'] === 'EMESSO') { ?>
                    <form method="post">
                      <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
                      <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
                      <input type="hidden" name="action" value="consegna">
                      <input type="hidden" name="id_ordine" value="<?php echo h($o['id_ordine']); ?>">
                      <button class="btn btn-sm btn-success" type="submit">Conferma Consegna</button>
                    </form>
                  <?php } else { ?>
                    <span class="text-muted">-</span>
                  <?php } ?>
                </td>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();

