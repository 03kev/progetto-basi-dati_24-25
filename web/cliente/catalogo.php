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

$id_negozio = (string)get_param('id_negozio', '');

if ($id_negozio !== '') {
    $res = db_exec(
        $conn,
        'SELECT *
         FROM catena.v_prodotti_disponibili_negozio
         WHERE id_negozio = $1
         ORDER BY id_prodotto',
        array($id_negozio)
    );
} else {
    $res = db_exec(
        $conn,
        'SELECT * FROM catena.v_prodotti_disponibili_negozio ORDER BY id_negozio, id_prodotto',
        array()
    );
}
$rows = db_fetch_all_assoc($res);

page_header('Cliente - Prodotti Disponibili', $state);
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <form method="get" class="row g-2">
      <input type="hidden" name="uid" value="<?php echo h($state['uid']); ?>">
      <input type="hidden" name="role" value="<?php echo h($state['role']); ?>">
      <div class="col-md-4">
        <input class="form-control" type="number" name="id_negozio" placeholder="Filtra per negozio (opzionale)" value="<?php echo h($id_negozio); ?>">
      </div>
      <div class="col-md-2">
        <button class="btn btn-success w-100" type="submit">Filtra</button>
      </div>
    </form>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <th>Negozio</th><th>ID prodotto</th><th>Nome</th><th>Prezzo</th><th>Disponibilita</th><th>Immagine</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($rows as $r) { ?>
          <tr>
            <td><?php echo h($r['id_negozio']); ?></td>
            <td><?php echo h($r['id_prodotto']); ?></td>
            <td><?php echo h($r['nome_prodotto']); ?></td>
            <td><?php echo h($r['prezzo_vendita']); ?></td>
            <td><?php echo h($r['quantita_disponibile']); ?></td>
            <td>
              <?php if ($r['immagine_url'] !== null && $r['immagine_url'] !== '') { ?>
                <a target="_blank" href="<?php echo h($r['immagine_url']); ?>">Apri</a>
              <?php } else { ?>
                -
              <?php } ?>
            </td>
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

