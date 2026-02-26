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
    page_header('Manager - Dettaglio ordine fornitore', $state);
    echo '<div class="alert alert-warning">Nessun negozio associato al manager.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

$id_ordine = (string)get_param('id_ordine', '');
if (!ctype_digit($id_ordine) || (int)$id_ordine <= 0) {
    page_header('Manager - Dettaglio ordine fornitore', $state);
    echo '<div class="alert alert-danger">ID ordine non valido.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

$res_h = db_exec(
    $conn,
    'SELECT id_ordine, id_negozio, p_iva, data_consegna, stato, totale_importo
     FROM catena.fn_ordini_negozio($1)
     WHERE id_ordine = $2',
    array($store_id, $id_ordine)
);
$header = pg_fetch_array($res_h, null, PGSQL_ASSOC);
pg_free_result($res_h);

if (!$header) {
    page_header('Manager - Dettaglio ordine fornitore', $state);
    echo '<div class="alert alert-danger">Ordine non trovato per il tuo negozio.</div>';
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
     FROM catena.contiene c
     JOIN catena.prodotto p ON p.id = c.id_prodotto
     WHERE c.id_ordine = $1
     ORDER BY c.id_prodotto',
    array($id_ordine)
);
$righe = db_fetch_all_assoc($res_r);

page_header('Manager - Dettaglio Ordine Fornitore', $state);
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <div class="row g-3">
      <div class="col-md-2"><strong>ID ordine:</strong> <?php echo h($header['id_ordine']); ?></div>
      <div class="col-md-2"><strong>Negozio:</strong> <?php echo h($header['id_negozio']); ?></div>
      <div class="col-md-3"><strong>P.IVA:</strong> <?php echo h($header['p_iva']); ?></div>
      <div class="col-md-2"><strong>Consegna:</strong> <?php echo h($header['data_consegna']); ?></div>
      <div class="col-md-2"><strong>Stato:</strong> <?php echo h($header['stato']); ?></div>
      <div class="col-md-3"><strong>Totale:</strong> <?php echo h($header['totale_importo']); ?></div>
      <div class="col-md-3">
        <a class="btn btn-outline-secondary btn-sm" href="ordini.php">Torna a ordini fornitore</a>
      </div>
    </div>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Righe ordine</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr><th>ID prodotto</th><th>Nome prodotto</th><th>Quantita</th><th>Prezzo unitario</th><th>Subtotale</th></tr>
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

