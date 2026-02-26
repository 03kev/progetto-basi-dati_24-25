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

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');
    try {
        if ($action === 'set_stato' && $store_id !== null) {
            $attivo = get_param('attivo', '1') === '1' ? 't' : 'f';
            db_exec(
                $conn,
                'CALL catena.sp_imposta_stato_negozio($1, $2)',
                array($store_id, $attivo)
            );
            $msg = 'Stato negozio aggiornato.';
        } elseif ($action === 'update') {
            db_exec(
                $conn,
                'CALL catena.sp_aggiorna_negozio($1, $2, $3)',
                array(get_param('id_negozio'), get_param('indirizzo'), get_param('orario'))
            );
            $msg = 'Negozio aggiornato.';
        } elseif ($action === 'create') {
            db_exec(
                $conn,
                'CALL catena.sp_crea_negozio($1, $2, $3)',
                array(get_param('indirizzo'), get_param('orario'), get_param('id_manager'))
            );
            $msg = 'Negozio creato.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_n = db_exec(
    $conn,
    'SELECT id, indirizzo, orario, attivo, id_manager FROM catena.negozio ORDER BY id',
    array()
);
$negozi = db_fetch_all_assoc($res_n);

$res_m = db_exec(
    $conn,
    'SELECT m.id, u.nome
     FROM catena.manager m
     JOIN catena.utente u ON u.id = m.id
     ORDER BY m.id',
    array()
);
$managers = db_fetch_all_assoc($res_m);

page_header('Manager - Gestione Negozi', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="row g-4">
  <div class="col-lg-5">
    <div class="card shadow-sm mb-3">
      <div class="card-body">
        <h2 class="h6">Mio negozio</h2>
        <?php if ($store_id === null) { ?>
          <p class="text-muted">Nessun negozio associato.</p>
        <?php } else { ?>
          <form method="post">
          <?php state_hidden_inputs($state); ?>
            <input type="hidden" name="action" value="set_stato">
            <p>ID negozio: <strong><?php echo h($store_id); ?></strong></p>
            <select class="form-select mb-2" name="attivo">
              <option value="1">Attivo</option>
              <option value="0">Non attivo</option>
            </select>
            <button class="btn btn-warning" type="submit">Aggiorna stato</button>
          </form>
        <?php } ?>
      </div>
    </div>

    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Crea nuovo negozio</h2>
        <form method="post">
          <?php state_hidden_inputs($state); ?>
          <input type="hidden" name="action" value="create">
          <input class="form-control mb-2" type="text" name="indirizzo" placeholder="Indirizzo" required>
          <input class="form-control mb-2" type="text" name="orario" placeholder="Orario" required>
          <select class="form-select mb-2" name="id_manager" required>
            <option value="">Seleziona manager</option>
            <?php foreach ($managers as $m) { ?>
              <option value="<?php echo h($m['id']); ?>"><?php echo h($m['id'] . ' - ' . $m['nome']); ?></option>
            <?php } ?>
          </select>
          <button class="btn btn-primary" type="submit">Crea negozio</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-7">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Negozi registrati</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>ID</th><th>Indirizzo</th><th>Orario</th><th>Attivo</th><th>ID Manager</th></tr></thead>
            <tbody>
            <?php foreach ($negozi as $n) { ?>
              <tr>
                <form method="post">
                  <td>
                    <?php echo h($n['id']); ?>
                    <input type="hidden" name="action" value="update">
                    <input type="hidden" name="id_negozio" value="<?php echo h($n['id']); ?>">
                    <?php state_hidden_inputs($state); ?>
                  </td>
                  <td><input class="form-control form-control-sm" type="text" name="indirizzo" value="<?php echo h($n['indirizzo']); ?>" required></td>
                  <td><input class="form-control form-control-sm" type="text" name="orario" value="<?php echo h($n['orario']); ?>"></td>
                  <td><?php echo h($n['attivo']); ?></td>
                  <td>
                    <?php echo h($n['id_manager']); ?>
                    <button class="btn btn-sm btn-warning ms-2" type="submit">Salva</button>
                  </td>
                </form>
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
