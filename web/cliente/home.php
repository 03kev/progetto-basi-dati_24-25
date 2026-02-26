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

<div class="row g-3">
  <div class="col-md-6"><a class="btn btn-success w-100" href="catalogo.php">Visualizza Prodotti Disponibili</a></div>
  <div class="col-md-6"><a class="btn btn-success w-100" href="checkout.php">Checkout Multi-Negozio</a></div>
  <div class="col-md-6"><a class="btn btn-success w-100" href="storico_ordini.php">Storico Ordini</a></div>
  <div class="col-md-6"><a class="btn btn-success w-100" href="tessera.php">Saldo Punti Tessera</a></div>
  <div class="col-md-6"><a class="btn btn-success w-100" href="password.php">Cambia Password</a></div>
</div>

<?php
page_footer();
