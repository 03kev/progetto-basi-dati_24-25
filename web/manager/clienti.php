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
                'CALL catena.sp_crea_cliente($1, $2, $3, $4)',
                array(
                    get_param('nome'),
                    get_param('email'),
                    get_param('password_plain'),
                    get_param('codice_fiscale')
                )
            );
            $msg = 'Cliente creato.';
        } elseif ($action === 'update') {
            db_exec(
                $conn,
                'CALL catena.sp_aggiorna_cliente($1, $2, $3, $4)',
                array(
                    get_param('id_cliente'),
                    get_param('nome'),
                    get_param('email'),
                    get_param('codice_fiscale')
                )
            );
            $msg = 'Cliente aggiornato.';
        } elseif ($action === 'delete') {
            db_exec(
                $conn,
                'CALL catena.sp_elimina_cliente($1)',
                array(get_param('id_cliente'))
            );
            $msg = 'Cliente eliminato.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res = db_exec(
    $conn,
    'SELECT c.id, u.nome, u.email, c.codice_fiscale
     FROM catena.cliente c
     JOIN catena.utente u ON u.id = c.id
     ORDER BY c.id',
    array()
);
$clienti = db_fetch_all_assoc($res);

page_header('Manager - Gestione Clienti', $state);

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
        <h2 class="h6">Crea cliente</h2>
        <form method="post">
          <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
          <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
          <input type="hidden" name="action" value="create">
          <input class="form-control mb-2" type="text" name="nome" placeholder="Nome" required>
          <input class="form-control mb-2" type="email" name="email" placeholder="Email" required>
          <input class="form-control mb-2" type="password" name="password_plain" placeholder="Password" required>
          <input class="form-control mb-2" type="text" name="codice_fiscale" placeholder="Codice fiscale (16)" required>
          <button class="btn btn-primary" type="submit">Crea</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-7">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Elenco clienti</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead>
              <tr>
                <th>ID</th><th>Nome</th><th>Email</th><th>CF</th><th>Aggiorna</th><th>Elimina</th>
              </tr>
            </thead>
            <tbody>
            <?php foreach ($clienti as $c) { ?>
              <tr>
                <form method="post">
                  <td><?php echo h($c['id']); ?></td>
                  <td><input class="form-control form-control-sm" type="text" name="nome" value="<?php echo h($c['nome']); ?>" required></td>
                  <td><input class="form-control form-control-sm" type="email" name="email" value="<?php echo h($c['email']); ?>" required></td>
                  <td><input class="form-control form-control-sm" type="text" name="codice_fiscale" value="<?php echo h($c['codice_fiscale']); ?>" required></td>
                  <td>
                    <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
                    <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
                    <input type="hidden" name="action" value="update">
                    <input type="hidden" name="id_cliente" value="<?php echo h($c['id']); ?>">
                    <button class="btn btn-sm btn-warning" type="submit">Salva</button>
                  </td>
                </form>
                <td>
                  <form method="post">
                    <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
                    <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
                    <input type="hidden" name="action" value="delete">
                    <input type="hidden" name="id_cliente" value="<?php echo h($c['id']); ?>">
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
  </div>
</div>

<?php
pg_close($conn);
page_footer();

