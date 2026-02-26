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

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');
    try {
        if ($action === 'create') {
            db_exec(
                $conn,
                'CALL catena.sp_crea_fornitore($1, $2, $3)',
                array(get_param('p_iva'), get_param('nome'), get_param('indirizzo'))
            );
            $msg = 'Fornitore creato.';
        } elseif ($action === 'update') {
            db_exec(
                $conn,
                'CALL catena.sp_aggiorna_fornitore($1, $2, $3)',
                array(get_param('p_iva'), get_param('nome'), get_param('indirizzo'))
            );
            $msg = 'Fornitore aggiornato.';
        } elseif ($action === 'delete') {
            db_exec(
                $conn,
                'CALL catena.sp_elimina_fornitore($1)',
                array(get_param('p_iva'))
            );
            $msg = 'Fornitore eliminato.';
        } elseif ($action === 'catalogo') {
            db_exec(
                $conn,
                'CALL catena.sp_imposta_catalogo_fornitore($1, $2, $3, $4)',
                array(get_param('p_iva'), get_param('id_prodotto'), get_param('prezzo_unitario'), get_param('quantita_delta'))
            );
            $msg = 'Catalogo fornitore aggiornato.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_f = db_exec(
    $conn,
    'SELECT p_iva, nome, indirizzo FROM catena.fornitore ORDER BY p_iva',
    array()
);
$fornitori = db_fetch_all_assoc($res_f);

$res_cat = db_exec(
    $conn,
    'SELECT f.p_iva, fr.nome AS nome_fornitore, f.id_prodotto, p.nome AS nome_prodotto, f.prezzo_unitario, f.quantita_disponibile
     FROM catena.fornisce f
     JOIN catena.fornitore fr ON fr.p_iva = f.p_iva
     JOIN catena.prodotto p ON p.id = f.id_prodotto
     ORDER BY f.p_iva, f.id_prodotto',
    array()
);
$catalogo = db_fetch_all_assoc($res_cat);

page_header('Manager - Gestione Fornitori', $state);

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
        <h2 class="h6">Crea fornitore</h2>
        <form method="post">
          <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
          <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
          <input type="hidden" name="action" value="create">
          <input class="form-control mb-2" type="text" name="p_iva" placeholder="P.IVA (11)" required>
          <input class="form-control mb-2" type="text" name="nome" placeholder="Nome fornitore" required>
          <input class="form-control mb-2" type="text" name="indirizzo" placeholder="Indirizzo" required>
          <button class="btn btn-primary" type="submit">Crea</button>
        </form>
      </div>
    </div>

    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Aggiorna catalogo fornitore</h2>
        <form method="post">
          <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
          <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
          <input type="hidden" name="action" value="catalogo">
          <input class="form-control mb-2" type="text" name="p_iva" placeholder="P.IVA" required>
          <input class="form-control mb-2" type="number" name="id_prodotto" placeholder="ID prodotto" required>
          <input class="form-control mb-2" type="number" step="0.01" name="prezzo_unitario" placeholder="Prezzo unitario" required>
          <input class="form-control mb-2" type="number" name="quantita_delta" placeholder="Delta quantita (+/-)" required>
          <button class="btn btn-warning" type="submit">Aggiorna catalogo</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-8">
    <div class="card shadow-sm mb-3">
      <div class="card-body">
        <h2 class="h6">Fornitori</h2>
        <div class="table-responsive">
          <table class="table table-bordered table-striped">
            <thead><tr><th>P.IVA</th><th>Nome</th><th>Indirizzo</th><th>Aggiorna</th><th>Elimina</th></tr></thead>
            <tbody>
            <?php foreach ($fornitori as $f) { ?>
              <tr>
                <form method="post">
                  <td><?php echo h($f['p_iva']); ?></td>
                  <td><input class="form-control form-control-sm" type="text" name="nome" value="<?php echo h($f['nome']); ?>" required></td>
                  <td><input class="form-control form-control-sm" type="text" name="indirizzo" value="<?php echo h($f['indirizzo']); ?>" required></td>
                  <td>
                    <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
                    <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
                    <input type="hidden" name="action" value="update">
                    <input type="hidden" name="p_iva" value="<?php echo h($f['p_iva']); ?>">
                    <button class="btn btn-sm btn-warning" type="submit">Salva</button>
                  </td>
                </form>
                <td>
                  <form method="post">
                    <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
                    <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
                    <input type="hidden" name="action" value="delete">
                    <input type="hidden" name="p_iva" value="<?php echo h($f['p_iva']); ?>">
                    <button class="btn btn-sm btn-danger" type="submit">Elimina</button>
                  </form>
                </td>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Catalogo fornitori</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>P.IVA</th><th>Fornitore</th><th>ID prodotto</th><th>Prodotto</th><th>Prezzo unitario</th><th>Disponibilita</th></tr></thead>
            <tbody>
            <?php foreach ($catalogo as $r) { ?>
              <tr>
                <td><?php echo h($r['p_iva']); ?></td>
                <td><?php echo h($r['nome_fornitore']); ?></td>
                <td><?php echo h($r['id_prodotto']); ?></td>
                <td><?php echo h($r['nome_prodotto']); ?></td>
                <td><?php echo h($r['prezzo_unitario']); ?></td>
                <td><?php echo h($r['quantita_disponibile']); ?></td>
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

