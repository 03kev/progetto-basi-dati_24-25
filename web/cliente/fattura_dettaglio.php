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

$id_fattura = (string)get_param('id_fattura', '');
if (!ctype_digit($id_fattura) || (int)$id_fattura <= 0) {
    page_header('Dettaglio fattura', $state);
    echo '<div class="alert alert-danger">ID fattura non valido.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

$res_h = db_exec(
    $conn,
    'SELECT
       f.id AS id_fattura,
       f.id_cliente,
       f.id_negozio,
       f.data_emissione,
       f.sconto_percentuale,
       f.punti_usati,
       f.totale_lordo,
       f.totale_pagato
     FROM catena.fattura f
     WHERE f.id = $1
       AND f.id_cliente = $2',
    array($id_fattura, $state['uid'])
);
$header = pg_fetch_array($res_h, null, PGSQL_ASSOC);
pg_free_result($res_h);

if (!$header) {
    page_header('Dettaglio fattura', $state);
    echo '<div class="alert alert-danger">Fattura non trovata o non autorizzata.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

$res_r = db_exec(
    $conn,
    'SELECT
       c.id_prodotto,
       p.nome AS nome_prodotto,
       c.quantita,
       c.prezzo_unitario,
       (c.quantita * c.prezzo_unitario)::NUMERIC(12,2) AS subtotale
     FROM catena.comprato c
     JOIN catena.prodotto p ON p.id = c.id_prodotto
     WHERE c.id_fattura = $1
     ORDER BY c.id_prodotto',
    array($id_fattura)
);
$righe = db_fetch_all_assoc($res_r);

$sconto_euro = (float)$header['totale_lordo'] - (float)$header['totale_pagato'];

page_header('Cliente - Dettaglio Fattura', $state);
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <div class="row g-3">
      <div class="col-md-2"><strong>ID:</strong> <?php echo h($header['id_fattura']); ?></div>
      <div class="col-md-3"><strong>Data:</strong> <?php echo h($header['data_emissione']); ?></div>
      <div class="col-md-2"><strong>Negozio:</strong> <?php echo h($header['id_negozio']); ?></div>
      <div class="col-md-2"><strong>Sconto %:</strong> <?php echo h($header['sconto_percentuale']); ?></div>
      <div class="col-md-3"><strong>Punti usati:</strong> <?php echo h($header['punti_usati']); ?></div>
      <div class="col-md-3"><strong>Totale lordo:</strong> <?php echo h($header['totale_lordo']); ?></div>
      <div class="col-md-3"><strong>Sconto euro:</strong> <?php echo h(number_format($sconto_euro, 2, '.', '')); ?></div>
      <div class="col-md-3"><strong>Totale pagato:</strong> <?php echo h($header['totale_pagato']); ?></div>
      <div class="col-md-3">
        <a class="btn btn-outline-secondary btn-sm" href="storico_ordini.php?<?php echo h(state_query($state)); ?>">Torna allo storico</a>
      </div>
    </div>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Righe fattura</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr><th>ID prodotto</th><th>Nome</th><th>Quantita</th><th>Prezzo unitario</th><th>Subtotale</th></tr>
        </thead>
        <tbody>
        <?php foreach ($righe as $r) { ?>
          <tr>
            <td><?php echo h($r['id_prodotto']); ?></td>
            <td><?php echo h($r['nome_prodotto']); ?></td>
            <td><?php echo h($r['quantita']); ?></td>
            <td><?php echo h($r['prezzo_unitario']); ?></td>
            <td><?php echo h($r['subtotale']); ?></td>
          </tr>
        <?php } ?>
        <?php if (count($righe) === 0) { ?>
          <tr><td colspan="5" class="text-muted">Nessuna riga presente.</td></tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();
