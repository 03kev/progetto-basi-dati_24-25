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
    if ($action === 'create_manager') {
        $nome = trim((string)get_param('nome', ''));
        $email = trim((string)get_param('email', ''));
        $password_plain = (string)get_param('password_plain', '');
        $telefono = trim((string)get_param('telefono', ''));
        $indirizzo = trim((string)get_param('indirizzo', ''));
        $orario = trim((string)get_param('orario', ''));

        if ($nome === '' || $email === '' || $password_plain === '' || $indirizzo === '' || $orario === '') {
            $err = 'Compila tutti i campi obbligatori.';
        } else {
            try {
                db_exec($conn, 'BEGIN', array());

                db_exec(
                    $conn,
                    'CALL catena.sp_crea_manager($1, $2, $3, $4)',
                    array(
                        $nome,
                        $email,
                        $password_plain,
                        $telefono === '' ? null : $telefono
                    )
                );

                $res_new = db_exec(
                    $conn,
                    'SELECT id FROM catena.utente WHERE email = $1',
                    array($email)
                );
                $row_new = pg_fetch_array($res_new, null, PGSQL_ASSOC);
                pg_free_result($res_new);
                if (!$row_new || !isset($row_new['id'])) {
                    throw new Exception('Impossibile recuperare il manager appena creato.');
                }

                db_exec(
                    $conn,
                    'CALL catena.sp_crea_negozio($1, $2, $3)',
                    array($indirizzo, $orario, (int)$row_new['id'])
                );

                db_exec($conn, 'COMMIT', array());
                $msg = 'Manager creato correttamente con negozio associato.';
            } catch (Exception $e) {
                try {
                    db_exec($conn, 'ROLLBACK', array());
                } catch (Exception $ignored) {
                }
                $err = 'Errore: ' . $e->getMessage();
            }
        }
    } else {
        $err = 'Azione non valida.';
    }
}

$res_m = db_exec(
    $conn,
    'SELECT m.id, u.nome, u.email, m.telefono, n.id AS id_negozio
     FROM catena.manager m
     JOIN catena.utente u ON u.id = m.id
     LEFT JOIN catena.negozio n ON n.id_manager = m.id
     ORDER BY m.id',
    array()
);
$managers = db_fetch_all_assoc($res_m);

page_header('Manager - Gestione Managers', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="row g-4">
  <div class="col-lg-5">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Crea nuovo manager</h2>
        <form method="post">
          <input type="hidden" name="action" value="create_manager">
          <input class="form-control mb-2" type="text" name="nome" placeholder="Nome" required>
          <input class="form-control mb-2" type="email" name="email" placeholder="Email" required>
          <input class="form-control mb-2" type="password" name="password_plain" placeholder="Password" required>
          <input class="form-control mb-2" type="text" name="telefono" placeholder="Telefono (opzionale)">
          <input class="form-control mb-2" type="text" name="indirizzo" placeholder="Indirizzo negozio" required>
          <input class="form-control mb-2" type="text" name="orario" placeholder="Orario negozio" required>
          <button class="btn btn-primary" type="submit">Crea manager</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-lg-7">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Elenco manager</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>ID</th><th>Nome</th><th>Email</th><th>Telefono</th><th>ID Negozio</th></tr></thead>
            <tbody>
            <?php foreach ($managers as $m) { ?>
              <tr>
                <td><?php echo h($m['id']); ?></td>
                <td><?php echo h($m['nome']); ?></td>
                <td><?php echo h($m['email']); ?></td>
                <td><?php echo h($m['telefono']); ?></td>
                <td><?php echo h($m['id_negozio'] !== null ? $m['id_negozio'] : '-'); ?></td>
              </tr>
            <?php } ?>
            <?php if (count($managers) === 0) { ?>
              <tr><td colspan="5" class="text-muted">Nessun manager trovato.</td></tr>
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
