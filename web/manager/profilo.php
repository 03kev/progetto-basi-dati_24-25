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
    try {
        db_exec(
            $conn,
            'CALL catena.sp_aggiorna_manager($1, $2, $3, $4)',
            array(
                $state['uid'],
                get_param('nome'),
                get_param('email'),
                get_param('telefono')
            )
        );
        $msg = 'Profilo aggiornato correttamente.';
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_p = db_exec(
    $conn,
    'SELECT m.id, u.nome, u.email, m.telefono
     FROM catena.manager m
     JOIN catena.utente u ON u.id = m.id
     WHERE m.id = $1',
    array($state['uid'])
);
$profilo = pg_fetch_array($res_p, null, PGSQL_ASSOC);
pg_free_result($res_p);

if (!$profilo) {
    page_header('Manager - Profilo', $state);
    echo '<div class="alert alert-danger">Profilo manager non trovato.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

page_header('Manager - Profilo', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="row g-4">
  <div class="col-lg-7">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Dati personali</h2>
        <form method="post">
          <?php state_hidden_inputs($state); ?>
          <div class="mb-2">
            <label class="form-label">ID manager</label>
            <input class="form-control" type="text" value="<?php echo h($profilo['id']); ?>" disabled>
          </div>
          <div class="mb-2">
            <label class="form-label">Nome</label>
            <input class="form-control" type="text" name="nome" value="<?php echo h($profilo['nome']); ?>" required>
          </div>
          <div class="mb-2">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" value="<?php echo h($profilo['email']); ?>" required>
          </div>
          <div class="mb-2">
            <label class="form-label">Telefono</label>
            <input class="form-control" type="text" name="telefono" value="<?php echo h($profilo['telefono']); ?>">
          </div>
          <button class="btn btn-primary" type="submit">Salva modifiche</button>
          <a class="btn btn-outline-secondary ms-2" href="password.php">Cambia password</a>
        </form>
      </div>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
