<?php
require_once __DIR__ . '/../shared/config.php';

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
$store_attivo = null;
if ($store_id !== null) {
    $res_s = db_exec(
        $conn,
        'SELECT attivo FROM catena.negozio WHERE id = $1',
        array($store_id)
    );
    $row_s = pg_fetch_array($res_s, null, PGSQL_ASSOC);
    pg_free_result($res_s);
    if ($row_s) {
        $store_attivo = $row_s['attivo'];
    }
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');
    if ($action !== 'set_stato') {
        $err = 'Azione non consentita.';
    } elseif ($store_id === null) {
        $err = 'Nessun negozio associato al manager.';
    } else {
        try {
            $attivo_param = (string)get_param('attivo', '');
            if ($attivo_param !== '1' && $attivo_param !== '0') {
                throw new Exception('Stato non valido.');
            }

            $attivo = $attivo_param === '1' ? 't' : 'f';
            db_exec(
                $conn,
                'CALL catena.sp_imposta_stato_negozio($1, $2)',
                array($store_id, $attivo)
            );
            $msg = 'Stato negozio aggiornato.';
            $store_attivo = $attivo;
        } catch (Exception $e) {
            $err = 'Errore: ' . $e->getMessage();
        }
    }
}

$res_n = db_exec(
    $conn,
    'SELECT id, indirizzo, orario, attivo, id_manager FROM catena.negozio ORDER BY id',
    array()
);
$negozi = db_fetch_all_assoc($res_n);

page_header('Manager - Gestione Negozi', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="row g-4">
  <div class="col-lg-4">
    <div class="card shadow-sm mb-3">
      <div class="card-body">
        <h2 class="h6">Mio negozio</h2>
        <?php if ($store_id === null) { ?>
          <p class="text-muted">Nessun negozio associato.</p>
        <?php } else { ?>
          <form method="post">
            <input type="hidden" name="action" value="set_stato">
            <p>ID negozio: <strong><?php echo h($store_id); ?></strong></p>
            <p>Stato attuale: <strong><?php echo h($store_attivo === 't' ? 'Attivo' : 'Non attivo'); ?></strong></p>
            <select class="form-select mb-2" name="attivo">
              <option value="1" <?php echo $store_attivo === 't' ? 'selected' : ''; ?>>Attivo</option>
              <option value="0" <?php echo $store_attivo === 'f' ? 'selected' : ''; ?>>Non attivo</option>
            </select>
            <button class="btn btn-warning" type="submit">Aggiorna stato</button>
          </form>
        <?php } ?>
      </div>
    </div>
  </div>

  <div class="col-lg-8">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Negozi registrati</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>ID</th><th>Indirizzo</th><th>Orario</th><th>Attivo</th><th>ID Manager</th></tr></thead>
            <tbody>
            <?php foreach ($negozi as $n) { ?>
              <tr>
                <td><?php echo h($n['id']); ?></td>
                <td><?php echo h($n['indirizzo']); ?></td>
                <td><?php echo h($n['orario']); ?></td>
                <td><?php echo h($n['attivo'] === 't' ? 'Attivo' : 'Non attivo'); ?></td>
                <td><?php echo h($n['id_manager']); ?></td>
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
