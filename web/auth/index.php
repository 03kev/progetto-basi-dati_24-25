<?php
require_once __DIR__ . '/../shared/config.php';

$state = current_state();
if (isset($state['uid']) && $state['uid'] !== '' && isset($state['role'])) {
    $conn = db_connect();
    $go_manager = $state['role'] === 'MANAGER' && require_manager($conn, $state);
    $go_cliente = $state['role'] === 'CLIENTE' && require_cliente($conn, $state);
    pg_close($conn);

    if ($go_manager) {
        header('Location: ' . app_url('manager/home.php'));
        exit;
    }
    if ($go_cliente) {
        header('Location: ' . app_url('cliente/home.php'));
        exit;
    }

    clear_auth_state();
}

page_header('Aurora Outfit - Accesso');
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <p class="mb-1 text-muted">Portale gestionale catena negozi</p>
    <p class="mb-0">Accedi con il tuo profilo per gestire negozi, fornitori, ordini e acquisti clienti.</p>
  </div>
</div>

<div class="row g-4">
  <div class="col-md-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h5">Login Manager</h2>
        <form method="post" action="login.php">
          <input type="hidden" name="role" value="MANAGER">
          <div class="mb-3">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Password</label>
            <input class="form-control" type="password" name="password" required>
          </div>
          <button class="btn btn-primary" type="submit">Accedi come Manager</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-md-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h5">Login Cliente</h2>
        <form method="post" action="login.php">
          <input type="hidden" name="role" value="CLIENTE">
          <div class="mb-3">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Password</label>
            <input class="form-control" type="password" name="password" required>
          </div>
          <button class="btn btn-success" type="submit">Accedi come Cliente</button>
        </form>
      </div>
    </div>
  </div>
</div>

<div class="mt-4 text-center">
  <p class="mb-2">Non hai ancora un account?</p>
  <a class="btn btn-outline-success me-2" href="register.php">Registrati come Cliente</a>
  <a class="btn btn-outline-primary" href="register_manager.php">Registra Manager</a>
</div>

<?php
page_footer();
