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
    $old_pwd = (string)get_param('password_attuale', '');
    $new_pwd = (string)get_param('password_nuova', '');

    if ($old_pwd === '' || $new_pwd === '') {
        $err = 'Compilare tutti i campi password.';
    } else {
        try {
            db_exec(
                $conn,
                'CALL catena.sp_cambia_password_utente($1, $2, $3)',
                array($state['uid'], $old_pwd, $new_pwd)
            );
            $msg = 'Password aggiornata correttamente.';
        } catch (Exception $e) {
            $err = 'Errore: ' . $e->getMessage();
        }
    }
}

page_header('Manager - Cambio Password', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="card shadow-sm">
  <div class="card-body">
    <form method="post">
      <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
      <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
      <div class="mb-3">
        <label class="form-label">Password attuale</label>
        <input class="form-control" type="password" name="password_attuale" required>
      </div>
      <div class="mb-3">
        <label class="form-label">Nuova password</label>
        <input class="form-control" type="password" name="password_nuova" required>
      </div>
      <button class="btn btn-primary" type="submit">Aggiorna Password</button>
    </form>
  </div>
</div>

<?php
pg_close($conn);
page_footer();

