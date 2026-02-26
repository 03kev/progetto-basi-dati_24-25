<?php
require_once __DIR__ . '/../shared/config.php';

$conn = db_connect();
$msg = '';
$err = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $nome = trim((string)get_param('nome', ''));
    $email = trim((string)get_param('email', ''));
    $password = (string)get_param('password_plain', '');
    $codice_fiscale = strtoupper(trim((string)get_param('codice_fiscale', '')));

    if ($nome === '' || $email === '' || $password === '' || $codice_fiscale === '') {
        $err = 'Compila tutti i campi obbligatori.';
    } elseif (strlen($codice_fiscale) !== 16) {
        $err = 'Il codice fiscale deve avere 16 caratteri.';
    } else {
        try {
            db_exec(
                $conn,
                'CALL catena.sp_crea_cliente($1, $2, $3, $4)',
                array($nome, $email, $password, $codice_fiscale)
            );
            $msg = 'Registrazione completata. Ora puoi effettuare il login cliente.';
        } catch (Exception $e) {
            $err = 'Registrazione fallita: ' . $e->getMessage();
        }
    }
}

page_header('Registrazione Cliente');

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
        <h2 class="h5 mb-3">Crea account cliente</h2>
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
            <label class="form-label">Codice fiscale</label>
            <input class="form-control" type="text" name="codice_fiscale" maxlength="16" required>
          </div>
          <button class="btn btn-success" type="submit">Registrati</button>
          <a class="btn btn-outline-secondary ms-2" href="<?php echo h(app_url('auth/index.php')); ?>">Torna al login</a>
        </form>
      </div>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();

