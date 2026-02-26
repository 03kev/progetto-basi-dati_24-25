<?php
require_once __DIR__ . '/../shared/config.php';

$state = current_state();
$conn = db_connect();

if (!require_manager($conn, $state)) {
    page_header('Accesso negato');
    echo '<div class="alert alert-danger">Accesso manager non valido.</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    pg_close($conn);
    exit;
}

$store_id = get_manager_store_id($conn, $state['uid']);
pg_close($conn);

page_header('Dashboard Manager', $state);
?>

<div class="alert alert-info">
  Manager ID: <strong><?php echo h($state['uid']); ?></strong>
  <?php if ($store_id !== null) { ?>
    | Negozio assegnato: <strong><?php echo h($store_id); ?></strong>
  <?php } ?>
</div>

<div class="row g-3">
  <div class="col-md-4"><a class="btn btn-primary w-100" href="password.php?<?php echo h(state_query($state)); ?>">Cambia Password</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="clienti.php?<?php echo h(state_query($state)); ?>">Gestione Clienti</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="negozi.php?<?php echo h(state_query($state)); ?>">Gestione Negozi</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="prodotti.php?<?php echo h(state_query($state)); ?>">Gestione Prodotti/Listino</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="fornitori.php?<?php echo h(state_query($state)); ?>">Gestione Fornitori/Catalogo</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="ordini.php?<?php echo h(state_query($state)); ?>">Ordini Fornitore</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="customer_orders.php?<?php echo h(state_query($state)); ?>">Ordini Clienti</a></div>
  <div class="col-md-4"><a class="btn btn-primary w-100" href="report.php?<?php echo h(state_query($state)); ?>">Report e Viste</a></div>
</div>

<?php
page_footer();
