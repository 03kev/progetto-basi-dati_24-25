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
if ($store_id === null) {
    page_header('Manager - Gestione Prodotti', $state);
    echo '<div class="alert alert-warning">Nessun negozio associato al manager.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');
    try {
        if ($action === 'create_prodotto') {
            db_exec(
                $conn,
                'CALL catena.sp_crea_prodotto($1, $2, $3)',
                array(get_param('nome'), get_param('descrizione'), null)
            );
            $msg = 'Prodotto creato.';
        } elseif ($action === 'update_prodotto') {
            $id_prodotto = (int)get_param('id_prodotto');
            $res_url = db_exec(
                $conn,
                'SELECT immagine_url FROM catena.prodotto WHERE id = $1',
                array($id_prodotto)
            );
            $row_url = pg_fetch_array($res_url, null, PGSQL_ASSOC);
            pg_free_result($res_url);
            if (!$row_url) {
                throw new Exception('Prodotto non trovato.');
            }

            db_exec(
                $conn,
                'CALL catena.sp_aggiorna_prodotto($1, $2, $3, $4)',
                array($id_prodotto, get_param('nome'), get_param('descrizione'), $row_url['immagine_url'])
            );
            $msg = 'Prodotto aggiornato.';
        } elseif ($action === 'listino') {
            db_exec(
                $conn,
                'CALL catena.sp_imposta_listino_negozio($1, $2, $3, $4)',
                array($store_id, get_param('id_prodotto'), get_param('prezzo'), get_param('quantita_delta'))
            );
            $msg = 'Listino negozio aggiornato.';
        } elseif ($action === 'remove_listino') {
            $id_prodotto = (int)get_param('id_prodotto');
            $res_q = db_exec(
                $conn,
                'SELECT quantita FROM catena.vende WHERE id_negozio = $1 AND id_prodotto = $2',
                array($store_id, $id_prodotto)
            );
            $row_q = pg_fetch_array($res_q, null, PGSQL_ASSOC);
            pg_free_result($res_q);
            if (!$row_q) {
                throw new Exception('Prodotto non presente nel listino del negozio.');
            }
            if ((int)$row_q['quantita'] !== 0) {
                throw new Exception('Puoi rimuovere dal listino solo prodotti con quantita 0.');
            }

            db_exec(
                $conn,
                'DELETE FROM catena.vende WHERE id_negozio = $1 AND id_prodotto = $2',
                array($store_id, $id_prodotto)
            );
            $msg = 'Prodotto rimosso dal listino del negozio.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_prod = db_exec(
    $conn,
    'SELECT id, nome, descrizione FROM catena.prodotto ORDER BY id',
    array()
);
$prodotti = db_fetch_all_assoc($res_prod);

$res_listino = db_exec(
    $conn,
    'SELECT v.id_prodotto, p.nome, v.prezzo, v.quantita
     FROM catena.vende v
     JOIN catena.prodotto p ON p.id = v.id_prodotto
     WHERE v.id_negozio = $1
     ORDER BY v.id_prodotto',
    array($store_id)
);
$listino = db_fetch_all_assoc($res_listino);

page_header('Manager - Gestione Prodotti e Listino', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="alert alert-info">Negozio gestito: <strong><?php echo h($store_id); ?></strong></div>

<div class="row g-4">
  <div class="col-lg-4">
    <div class="card shadow-sm mb-3">
      <div class="card-body">
        <h2 class="h6">Crea prodotto</h2>
        <form method="post">
          <input type="hidden" name="action" value="create_prodotto">
          <input class="form-control mb-2" type="text" name="nome" placeholder="Nome prodotto" required>
          <textarea class="form-control mb-2" name="descrizione" placeholder="Descrizione"></textarea>
          <button class="btn btn-primary" type="submit">Crea</button>
        </form>
      </div>
    </div>

    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Aggiorna listino negozio</h2>
        <form method="post">
          <input type="hidden" name="action" value="listino">
          <input class="form-control mb-2" type="number" name="id_prodotto" placeholder="ID prodotto" required>
          <input class="form-control mb-2" type="number" step="0.01" name="prezzo" placeholder="Prezzo vendita" required>
          <input class="form-control mb-2" type="number" name="quantita_delta" placeholder="Delta quantita (+/-)" required>
          <button class="btn btn-warning" type="submit">Aggiorna listino</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-8">
    <div class="card shadow-sm mb-3">
      <div class="card-body">
        <h2 class="h6">Prodotti</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>ID</th><th>Nome</th><th>Descrizione</th><th>Salva</th></tr></thead>
            <tbody>
            <?php foreach ($prodotti as $p) { ?>
              <tr>
                <form method="post">
                  <td><?php echo h($p['id']); ?></td>
                  <td><input class="form-control form-control-sm" type="text" name="nome" value="<?php echo h($p['nome']); ?>" required></td>
                  <td><input class="form-control form-control-sm" type="text" name="descrizione" value="<?php echo h($p['descrizione']); ?>"></td>
                  <td>
                    <input type="hidden" name="action" value="update_prodotto">
                    <input type="hidden" name="id_prodotto" value="<?php echo h($p['id']); ?>">
                    <button class="btn btn-sm btn-warning" type="submit">Salva</button>
                  </td>
                </form>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Listino negozio corrente</h2>
        <div class="table-responsive">
          <table class="table table-bordered table-striped">
            <thead><tr><th>ID prodotto</th><th>Nome</th><th>Prezzo</th><th>Quantita</th><th>Azione</th></tr></thead>
            <tbody>
            <?php foreach ($listino as $r) { ?>
              <tr>
                <td><?php echo h($r['id_prodotto']); ?></td>
                <td><?php echo h($r['nome']); ?></td>
                <td><?php echo h($r['prezzo']); ?></td>
                <td><?php echo h($r['quantita']); ?></td>
                <td>
                  <?php if ((int)$r['quantita'] === 0) { ?>
                    <form method="post" class="mb-0">
                      <input type="hidden" name="action" value="remove_listino">
                      <input type="hidden" name="id_prodotto" value="<?php echo h($r['id_prodotto']); ?>">
                      <button class="btn btn-sm btn-outline-danger" type="submit">Rimuovi</button>
                    </form>
                  <?php } else { ?>
                    <button class="btn btn-sm btn-outline-secondary" type="button" disabled>Solo qta 0</button>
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
