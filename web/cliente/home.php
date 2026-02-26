<?php
require_once __DIR__ . '/../shared/config.php';

$state = current_state();
$conn = db_connect();

if (!require_cliente($conn, $state)) {
    page_header('Accesso negato');
    echo '<div class="alert alert-danger">Accesso cliente non valido.</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    pg_close($conn);
    exit;
}

pg_close($conn);

page_header('Dashboard Cliente', $state);
?>

<div class="alert alert-info">
  Cliente ID: <strong><?php echo h($state['uid']); ?></strong>
</div>

<div class="row g-4">
  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Acquisti</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-success" href="catalogo.php">Visualizza Prodotti Disponibili</a>
          <a class="btn btn-outline-success" href="checkout.php">Acquista</a>
        </div>
      </div>
    </div>
  </div>

  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Storico e Fedeltà</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-success" href="storico_ordini.php">Storico Ordini</a>
          <a class="btn btn-outline-success" href="tessera.php">Saldo Punti Tessera</a>
        </div>
      </div>
    </div>
  </div>

  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Account</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-success" href="password.php">Cambia Password</a>
        </div>
      </div>
    </div>
  </div>
</div>

<?php
page_footer();
