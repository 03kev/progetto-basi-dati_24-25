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
if ($store_id === null) {
    page_header('Manager - Ordini Clienti', $state);
    echo '<div class="alert alert-warning">Nessun negozio associato al manager.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

$res = db_exec(
    $conn,
    "SELECT
       f.id AS id_fattura,
       f.data_emissione,
       f.id_cliente,
       COALESCE(u.nome, '[cliente eliminato]') AS nome_cliente,
       COALESCE(u.email, '-') AS email_cliente,
       f.sconto_percentuale,
       f.punti_usati,
       f.totale_lordo,
       f.totale_pagato
     FROM catena.fattura f
     LEFT JOIN catena.cliente c ON c.id = f.id_cliente
     LEFT JOIN catena.utente u ON u.id = c.id
     WHERE f.id_negozio = $1
     ORDER BY f.data_emissione DESC, f.id DESC",
    array($store_id)
);
$fatture = db_fetch_all_assoc($res);

page_header('Manager - Ordini Clienti', $state);
?>

<div class="alert alert-info">Negozio gestito: <strong><?php echo h($store_id); ?></strong></div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Fatture clienti del negozio</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <th>ID fattura</th><th>Data</th><th>ID cliente</th><th>Nome cliente</th><th>Email</th><th>Sconto %</th><th>Punti usati</th><th>Totale lordo</th><th>Totale pagato</th><th>Dettaglio</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($fatture as $f) { ?>
          <tr>
            <td><?php echo h($f['id_fattura']); ?></td>
            <td><?php echo h($f['data_emissione']); ?></td>
            <td><?php echo h($f['id_cliente']); ?></td>
            <td><?php echo h($f['nome_cliente']); ?></td>
            <td><?php echo h($f['email_cliente']); ?></td>
            <td><?php echo h($f['sconto_percentuale']); ?></td>
            <td><?php echo h($f['punti_usati']); ?></td>
            <td><?php echo h($f['totale_lordo']); ?></td>
            <td><?php echo h($f['totale_pagato']); ?></td>
            <td>
              <a class="btn btn-sm btn-outline-primary" href="customer_order_detail.php?id_fattura=<?php echo h($f['id_fattura']); ?>&<?php echo h(state_query($state)); ?>">Apri</a>
            </td>
          </tr>
        <?php } ?>
        <?php if (count($fatture) === 0) { ?>
          <tr><td colspan="10" class="text-muted">Nessun ordine cliente trovato.</td></tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
