<?php
require_once __DIR__ . '/../shared/config.php';

$conn = db_connect();
$msg = '';
$err = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $nome = trim((string)get_param('nome', ''));
    $email = trim((string)get_param('email', ''));
    $password = (string)get_param('password_plain', '');
    $telefono = trim((string)get_param('telefono', ''));

    if ($nome === '' || $email === '' || $password === '') {
        $err = 'Compila tutti i campi obbligatori.';
    } else {
        try {
            db_exec(
                $conn,
                'CALL catena.sp_crea_manager($1, $2, $3, $4)',
                array($nome, $email, $password, $telefono === '' ? null : $telefono)
            );
            $msg = 'Registrazione manager completata. Ora puoi effettuare il login manager.';
        } catch (Exception $e) {
            $err = 'Registrazione fallita: ' . $e->getMessage();
        }
    }
}

page_header('Registrazione Manager');

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="row justify-content-center">
  <div class="col-md-7 col-lg-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h5 mb-3">Crea account manager</h2>
        <form method="post">
          <div class="mb-3">
            <label class="form-label">Nome e cognome</label>
            <input class="form-control" type="text" name="nome" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Password</label>
            <input class="form-control" type="password" name="password_plain" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Telefono (opzionale)</label>
            <input class="form-control" type="text" name="telefono">
          </div>
          <button class="btn btn-primary" type="submit">Registra manager</button>
          <a class="btn btn-outline-secondary ms-2" href="<?php echo h(app_url('auth/index.php')); ?>">Torna al login</a>
        </form>
      </div>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
