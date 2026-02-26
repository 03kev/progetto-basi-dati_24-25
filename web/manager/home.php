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

<div class="row g-4">
  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Anagrafica e Account</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-primary" href="profilo.php">Profilo Manager</a>
          <a class="btn btn-outline-primary" href="managers.php">Gestione Managers</a>
          <a class="btn btn-outline-primary" href="clienti.php">Gestione Clienti</a>
          <a class="btn btn-outline-primary" href="negozi.php">Gestione Negozi</a>
        </div>
      </div>
    </div>
  </div>

  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Catalogo e Forniture</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-primary" href="prodotti.php">Gestione Prodotti/Listino</a>
          <a class="btn btn-outline-primary" href="fornitori.php">Gestione Fornitori/Catalogo</a>
          <a class="btn btn-outline-primary" href="ordini.php">Ordini Fornitore</a>
        </div>
      </div>
    </div>
  </div>

  <div class="col-lg-4">
    <div class="card shadow-sm h-100">
      <div class="card-body">
        <h2 class="h6 mb-3">Vendite e Analisi</h2>
        <div class="d-grid gap-2">
          <a class="btn btn-primary" href="customer_orders.php">Ordini Clienti</a>
          <a class="btn btn-outline-primary" href="report.php">Report e Viste</a>
        </div>
      </div>
    </div>
  </div>
</div>

<?php
page_footer();
