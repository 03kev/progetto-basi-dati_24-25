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
$piva_filter = (string)get_param('p_iva', '');

$res_t = db_exec(
    $conn,
    'SELECT * FROM catena.v_lista_tesserati_negozio WHERE id_negozio = $1 ORDER BY id_tessera',
    array($store_id)
);
$tesserati = db_fetch_all_assoc($res_t);

$res_p = db_exec(
    $conn,
    'SELECT * FROM catena.v_clienti_saldo_punti_sup_300 ORDER BY saldo_punti DESC',
    array()
);
$punti_300 = db_fetch_all_assoc($res_p);

if ($piva_filter !== '') {
    $res_o = db_exec(
        $conn,
        'SELECT * FROM catena.v_storico_ordini_fornitore WHERE p_iva = $1 ORDER BY id_ordine DESC',
        array($piva_filter)
    );
} else {
    $res_o = db_exec(
        $conn,
        'SELECT * FROM catena.v_storico_ordini_fornitore ORDER BY id_ordine DESC',
        array()
    );
}
$storico_ordini = db_fetch_all_assoc($res_o);

$res_ch = db_exec(
    $conn,
    'SELECT * FROM catena.v_tessere_negozi_chiusi ORDER BY id_tessera',
    array()
);
$tessere_negozi_chiusi = db_fetch_all_assoc($res_ch);

page_header('Manager - Report e Viste', $state);
?>

<div class="alert alert-info">Negozio gestito: <strong><?php echo h($store_id); ?></strong></div>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Lista tesserati del mio negozio</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead><tr><th>ID Tessera</th><th>ID Cliente</th><th>Nome</th><th>Email</th><th>Saldo punti</th></tr></thead>
        <tbody>
        <?php foreach ($tesserati as $r) { ?>
          <tr>
            <td><?php echo h($r['id_tessera']); ?></td>
            <td><?php echo h($r['id_cliente']); ?></td>
            <td><?php echo h($r['nome_cliente']); ?></td>
            <td><?php echo h($r['email_cliente']); ?></td>
            <td><?php echo h($r['saldo_punti']); ?></td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Clienti con saldo punti &gt; 300</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead><tr><th>ID Cliente</th><th>Nome</th><th>Email</th><th>Saldo punti</th></tr></thead>
        <tbody>
        <?php foreach ($punti_300 as $r) { ?>
          <tr>
            <td><?php echo h($r['id_cliente']); ?></td>
            <td><?php echo h($r['nome_cliente']); ?></td>
            <td><?php echo h($r['email_cliente']); ?></td>
            <td><?php echo h($r['saldo_punti']); ?></td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Storico ordini a fornitore</h2>
    <form method="get" class="row g-2 mb-3">
      <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
      <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
      <div class="col-md-4">
        <input class="form-control" type="text" name="p_iva" placeholder="Filtro P.IVA (opzionale)" value="<?php echo h($piva_filter); ?>">
      </div>
      <div class="col-md-2">
        <button class="btn btn-primary w-100" type="submit">Filtra</button>
      </div>
    </form>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead><tr><th>ID Ordine</th><th>P.IVA</th><th>Fornitore</th><th>ID Negozio</th><th>Data</th><th>Stato</th><th>Totale</th></tr></thead>
        <tbody>
        <?php foreach ($storico_ordini as $r) { ?>
          <tr>
            <td><?php echo h($r['id_ordine']); ?></td>
            <td><?php echo h($r['p_iva']); ?></td>
            <td><?php echo h($r['nome_fornitore']); ?></td>
            <td><?php echo h($r['id_negozio']); ?></td>
            <td><?php echo h($r['data_consegna']); ?></td>
            <td><?php echo h($r['stato']); ?></td>
            <td><?php echo h($r['totale_importo']); ?></td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Tessere emesse da negozi chiusi</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead><tr><th>ID Tessera</th><th>ID Negozio</th><th>Nome cliente</th><th>Saldo punti</th></tr></thead>
        <tbody>
        <?php foreach ($tessere_negozi_chiusi as $r) { ?>
          <tr>
            <td><?php echo h($r['id_tessera']); ?></td>
            <td><?php echo h($r['id_negozio_emittente']); ?></td>
            <td><?php echo h($r['nome_cliente']); ?></td>
            <td><?php echo h($r['saldo_punti']); ?></td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<?php
pg_close($conn);
page_footer();

