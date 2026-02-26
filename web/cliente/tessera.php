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

$res_t = db_exec(
    $conn,
    'SELECT * FROM catena.fn_tessera_cliente($1)',
    array($state['uid'])
);
$tessere = db_fetch_all_assoc($res_t);

$res_s = db_exec(
    $conn,
    'SELECT catena.fn_saldo_punti_cliente($1) AS saldo',
    array($state['uid'])
);
$saldo_row = pg_fetch_array($res_s, null, PGSQL_ASSOC);
pg_free_result($res_s);
$saldo = $saldo_row ? $saldo_row['saldo'] : '0';

$res_d = db_exec(
    $conn,
    'SELECT * FROM catena.fn_sconti_disponibili_cliente($1) ORDER BY punti_soglia',
    array($state['uid'])
);
$sconti = db_fetch_all_assoc($res_d);

page_header('Cliente - Tessera Fedelta', $state);
?>

<div class="alert alert-info">
  Saldo punti corrente: <strong><?php echo h($saldo); ?></strong>
</div>

<div class="row g-4">
  <div class="col-lg-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Dettaglio tessera</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>ID Tessera</th><th>ID Negozio Emittente</th><th>Data Richiesta</th><th>Saldo</th></tr></thead>
            <tbody>
            <?php foreach ($tessere as $t) { ?>
              <tr>
                <td><?php echo h($t['id_tessera']); ?></td>
                <td><?php echo h($t['id_negozio']); ?></td>
                <td><?php echo h($t['data_richiesta']); ?></td>
                <td><?php echo h($t['saldo_punti']); ?></td>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  </div>

  <div class="col-lg-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Sconti disponibili</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead><tr><th>Punti da usare</th><th>Sconto %</th></tr></thead>
            <tbody>
            <?php foreach ($sconti as $s) { ?>
              <tr>
                <td><?php echo h($s['punti_soglia']); ?></td>
                <td><?php echo h($s['sconto_percentuale']); ?></td>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();

