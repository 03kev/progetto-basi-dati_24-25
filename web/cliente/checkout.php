<?php
require_once __DIR__ . '/../shared/config.php';

function build_tp_riga_checkout_array_literal($text) {
    $lines = preg_split('/\r\n|\r|\n/', (string)$text);
    $elements = array();

    foreach ($lines as $line) {
        $trimmed = trim($line);
        if ($trimmed === '') {
            continue;
        }

        $parts = explode(',', $trimmed);
        if (count($parts) !== 3) {
            throw new Exception('Formato righe non valido. Usa: id_negozio,id_prodotto,quantita');
        }

        $id_negozio = trim($parts[0]);
        $id_prodotto = trim($parts[1]);
        $quantita = trim($parts[2]);

        if (!ctype_digit($id_negozio) || !ctype_digit($id_prodotto) || !ctype_digit($quantita)) {
            throw new Exception('ID negozio, ID prodotto e quantita devono essere interi positivi.');
        }
        if ((int)$id_negozio <= 0 || (int)$id_prodotto <= 0 || (int)$quantita <= 0) {
            throw new Exception('Valori numerici non validi nelle righe checkout.');
        }

        $elements[] = '"(' . $id_negozio . ',' . $id_prodotto . ',' . $quantita . ')"';
    }

    if (count($elements) === 0) {
        throw new Exception('Inserire almeno una riga checkout.');
    }

    return '{' . implode(',', $elements) . '}';
}

function build_tp_punti_checkout_array_literal($text) {
    $trimmed_all = trim((string)$text);
    if ($trimmed_all === '') {
        return null;
    }

    $lines = preg_split('/\r\n|\r|\n/', $trimmed_all);
    $elements = array();
    $seen = array();

    foreach ($lines as $line) {
        $trimmed = trim($line);
        if ($trimmed === '') {
            continue;
        }

        $parts = explode(',', $trimmed);
        if (count($parts) !== 2) {
            throw new Exception('Formato punti non valido. Usa: id_negozio,punti_da_usare');
        }

        $id_negozio = trim($parts[0]);
        $punti = trim($parts[1]);

        if (!ctype_digit($id_negozio) || !ctype_digit($punti)) {
            throw new Exception('ID negozio e punti devono essere numerici.');
        }

        $id_negozio_i = (int)$id_negozio;
        $punti_i = (int)$punti;

        if ($id_negozio_i <= 0) {
            throw new Exception('ID negozio non valido nella configurazione punti.');
        }
        if (!in_array($punti_i, array(0, 100, 200, 300), true)) {
            throw new Exception('Punti da usare non validi. Ammessi: 0,100,200,300.');
        }
        if (isset($seen[$id_negozio_i])) {
            throw new Exception('Configurazione punti duplicata per negozio ' . $id_negozio_i . '.');
        }
        $seen[$id_negozio_i] = true;

        $elements[] = '"(' . $id_negozio_i . ',' . $punti_i . ')"';
    }

    if (count($elements) === 0) {
        return null;
    }

    return '{' . implode(',', $elements) . '}';
}

$state = current_state();
$conn = db_connect();
$msg = '';
$err = '';

if (!require_cliente($conn, $state)) {
    page_header('Accesso negato');
    echo '<div class="alert alert-danger">Accesso cliente non valido.</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    pg_close($conn);
    exit;
}

$filtro_negozio = (string)get_param('filtro_negozio', '');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $righe_text = (string)get_param('righe_checkout', '');
    $punti_text = (string)get_param('punti_per_negozio', '');

    try {
        $array_righe = build_tp_riga_checkout_array_literal($righe_text);
        $array_punti = build_tp_punti_checkout_array_literal($punti_text);

        db_exec(
            $conn,
            'CALL catena.sp_checkout_multi_negozio($1, $2::catena.tp_riga_checkout[], $3::catena.tp_punti_checkout[])',
            array($state['uid'], $array_righe, $array_punti)
        );

        $msg = 'Checkout multi-negozio completato con successo.';
    } catch (Exception $e) {
        $err = 'Errore checkout: ' . $e->getMessage();
    }
}

$res_s = db_exec(
    $conn,
    'SELECT * FROM catena.fn_sconti_disponibili_cliente($1) ORDER BY punti_soglia',
    array($state['uid'])
);
$sconti = db_fetch_all_assoc($res_s);

if ($filtro_negozio !== '' && ctype_digit($filtro_negozio) && (int)$filtro_negozio > 0) {
    $res_prod = db_exec(
        $conn,
        'SELECT id_negozio, id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         WHERE id_negozio = $1
         ORDER BY id_prodotto',
        array($filtro_negozio)
    );
} else {
    $res_prod = db_exec(
        $conn,
        'SELECT id_negozio, id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         ORDER BY id_negozio, id_prodotto',
        array()
    );
}
$prodotti = db_fetch_all_assoc($res_prod);

page_header('Cliente - Checkout Multi-Negozio', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Nuovo acquisto (multi-negozio)</h2>
    <p class="small text-muted mb-2">
      Righe prodotto: una per riga nel formato <code>id_negozio,id_prodotto,quantita</code>.
    </p>
    <p class="small text-muted">
      Punti (opzionale): una per riga nel formato <code>id_negozio,punti</code> con punti in {0,100,200,300}.
    </p>
    <form method="post">
      <?php state_hidden_inputs($state); ?>
      <div class="row g-3">
        <div class="col-lg-7">
          <label class="form-label">Righe checkout</label>
          <textarea class="form-control" name="righe_checkout" rows="8" placeholder="1,10,2&#10;1,5,1&#10;2,3,4" required></textarea>
        </div>
        <div class="col-lg-5">
          <label class="form-label">Punti per negozio (opzionale)</label>
          <textarea class="form-control mb-3" name="punti_per_negozio" rows="5" placeholder="1,100&#10;2,0"></textarea>
          <div class="small text-muted">
            Sconti attualmente disponibili sul tuo saldo:
            <?php foreach ($sconti as $i => $s) { ?>
              <?php echo $i > 0 ? ' | ' : ' '; ?>
              <?php echo h($s['punti_soglia']); ?>p (<?php echo h($s['sconto_percentuale']); ?>%)
            <?php } ?>
          </div>
        </div>
      </div>
      <button class="btn btn-success mt-3" type="submit">Conferma checkout</button>
    </form>
  </div>
</div>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <form method="get" class="row g-2">
      <?php state_hidden_inputs($state); ?>
      <div class="col-md-4">
        <input class="form-control" type="number" name="filtro_negozio" placeholder="Filtra per negozio (opzionale)" value="<?php echo h($filtro_negozio); ?>">
      </div>
      <div class="col-md-2">
        <button class="btn btn-primary w-100" type="submit">Filtra</button>
      </div>
    </form>
  </div>
</div>

<div class="card shadow-sm">
  <div class="card-body">
    <h2 class="h6">Prodotti disponibili <?php echo ($filtro_negozio !== '' ? 'nel negozio ' . h($filtro_negozio) : '(tutti i negozi)'); ?></h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <th>ID negozio</th><th>ID prodotto</th><th>Nome</th><th>Prezzo</th><th>Disponibilita</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($prodotti as $p) { ?>
          <tr>
            <td><?php echo h($p['id_negozio']); ?></td>
            <td><?php echo h($p['id_prodotto']); ?></td>
            <td><?php echo h($p['nome_prodotto']); ?></td>
            <td><?php echo h($p['prezzo_vendita']); ?></td>
            <td><?php echo h($p['quantita_disponibile']); ?></td>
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
