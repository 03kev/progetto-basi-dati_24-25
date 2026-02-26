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

$res = db_exec(
    $conn,
    'SELECT
       f.id AS id_fattura,
       f.data_emissione,
       f.id_negozio,
       f.sconto_percentuale,
       f.punti_usati,
       f.totale_lordo,
       f.totale_pagato
     FROM catena.fattura f
     WHERE f.id_cliente = $1
     ORDER BY f.data_emissione DESC, f.id DESC',
    array($state['uid'])
);
$fatture = db_fetch_all_assoc($res);

page_header('Cliente - Storico Ordini', $state);
?>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Fatture emesse a tuo nome</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <th>ID fattura</th><th>Data</th><th>Negozio</th><th>Sconto %</th><th>Punti usati</th><th>Totale lordo</th><th>Totale pagato</th><th>Dettaglio</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($fatture as $f) { ?>
          <tr>
            <td><?php echo h($f['id_fattura']); ?></td>
            <td><?php echo h($f['data_emissione']); ?></td>
            <td><?php echo h($f['id_negozio']); ?></td>
            <td><?php echo h($f['sconto_percentuale']); ?></td>
            <td><?php echo h($f['punti_usati']); ?></td>
            <td><?php echo h($f['totale_lordo']); ?></td>
            <td><?php echo h($f['totale_pagato']); ?></td>
            <td>
              <a class="btn btn-sm btn-outline-primary" href="fattura_dettaglio.php?id_fattura=<?php echo h($f['id_fattura']); ?>&<?php echo h(state_query($state)); ?>">Apri</a>
            </td>
          </tr>
        <?php } ?>
        <?php if (count($fatture) === 0) { ?>
          <tr><td colspan="8" class="text-muted">Nessuna fattura trovata.</td></tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
