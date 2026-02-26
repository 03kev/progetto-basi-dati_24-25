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

$state = current_state();
$conn = db_connect();
$msg = '';
$err = '';
$righe_text = (string)get_param('righe_checkout', '');
$punti_da_usare_text = (string)get_param('punti_da_usare', '0');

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
    try {
        $array_righe = build_tp_riga_checkout_array_literal($righe_text);
        if (!ctype_digit($punti_da_usare_text)) {
            throw new Exception('Punti da usare non validi.');
        }
        $punti_da_usare = (int)$punti_da_usare_text;
        if (!in_array($punti_da_usare, array(0, 100, 200, 300), true)) {
            throw new Exception('Punti da usare non validi. Ammessi: 0,100,200,300.');
        }

        db_exec(
            $conn,
            'CALL catena.sp_checkout_multi_negozio($1, $2::catena.tp_riga_checkout[], $3::integer)',
            array($state['uid'], $array_righe, $punti_da_usare)
        );

        $msg = 'Acquisto completato con successo.';
        $righe_text = '';
        $punti_da_usare_text = '0';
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
$punti_labels = array();
foreach ($sconti as $s) {
    $punti_soglia = (int)$s['punti_soglia'];
    $punti_labels[(string)$punti_soglia] = $punti_soglia . ' punti (' . (int)$s['sconto_percentuale'] . '%)';
}
if (!isset($punti_labels['0'])) {
    $punti_labels['0'] = '0 punti (0%)';
}
$punti_values = array_map('intval', array_keys($punti_labels));
sort($punti_values, SORT_NUMERIC);
$punti_da_usare_selected = ctype_digit($punti_da_usare_text) ? (int)$punti_da_usare_text : 0;
if (!in_array($punti_da_usare_selected, $punti_values, true)) {
    $punti_da_usare_selected = 0;
}

if ($filtro_negozio !== '' && ctype_digit($filtro_negozio) && (int)$filtro_negozio > 0) {
    $res_prod = db_exec(
        $conn,
        'SELECT id_negozio, indirizzo_negozio, id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         WHERE id_negozio = $1
         ORDER BY id_prodotto',
        array($filtro_negozio)
    );
} else {
    $res_prod = db_exec(
        $conn,
        'SELECT id_negozio, indirizzo_negozio, id_prodotto, nome_prodotto, prezzo_vendita, quantita_disponibile
         FROM catena.v_prodotti_disponibili_negozio
         ORDER BY id_negozio, id_prodotto',
        array()
    );
}
$prodotti = db_fetch_all_assoc($res_prod);

page_header('Cliente - Acquista', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <h2 class="h6">Acquista</h2>
    <p class="small text-muted mb-2">
      Seleziona i prodotti dalla tabella in basso con <strong>Aggiungi</strong>, poi regola le quantità nelle righe checkout.
    </p>
    <p class="small text-muted">
      Seleziona i punti da usare una sola volta: lo sconto viene applicato all'intero carrello.
    </p>
    <form method="post" id="checkout-form">
      <textarea name="righe_checkout" id="righe_checkout_hidden" class="d-none" required><?php echo h($righe_text); ?></textarea>
      <input type="hidden" name="punti_da_usare" id="punti_da_usare_hidden" value="<?php echo h($punti_da_usare_selected); ?>">
      <div class="row g-3">
        <div class="col-lg-7">
          <label class="form-label">Righe checkout selezionate</label>
          <div class="table-responsive">
            <table class="table table-striped table-bordered align-middle mb-0" id="tabella-righe-checkout">
              <thead>
                <tr>
                  <th>ID negozio</th>
                  <th>Indirizzo negozio</th>
                  <th>ID prodotto</th>
                  <th>Nome prodotto</th>
                  <th>Prezzo</th>
                  <th>Quantità</th>
                  <th>Azioni</th>
                </tr>
              </thead>
              <tbody>
                <tr id="checkout-empty-row">
                  <td colspan="7" class="text-muted">Nessun prodotto selezionato.</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
        <div class="col-lg-5">
          <label class="form-label">Punti da usare sul carrello (opzionale)</label>
          <select id="punti_carrello_select" class="form-select mb-3">
            <?php foreach ($punti_values as $pv) { ?>
              <option value="<?php echo h($pv); ?>" <?php echo $pv === $punti_da_usare_selected ? 'selected' : ''; ?>><?php echo h($punti_labels[(string)$pv]); ?></option>
            <?php } ?>
          </select>
          <div class="small text-muted">
            Sconti attualmente disponibili sul tuo saldo:
            <?php foreach ($sconti as $i => $s) { ?>
              <?php echo $i > 0 ? ' | ' : ' '; ?>
              <?php echo h($s['punti_soglia']); ?>p (<?php echo h($s['sconto_percentuale']); ?>%)
            <?php } ?>
          </div>
        </div>
      </div>
      <button class="btn btn-success mt-3" type="submit">Conferma acquisto</button>
    </form>
  </div>
</div>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <form method="get" class="row g-2">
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
            <th>ID negozio</th><th>Indirizzo negozio</th><th>ID prodotto</th><th>Nome</th><th>Prezzo</th><th>Disponibilità</th><th>Quantità</th><th>Azione</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($prodotti as $p) { ?>
          <tr
            data-id-negozio="<?php echo h($p['id_negozio']); ?>"
            data-nome-negozio="<?php echo h($p['indirizzo_negozio']); ?>"
            data-id-prodotto="<?php echo h($p['id_prodotto']); ?>"
            data-nome-prodotto="<?php echo h($p['nome_prodotto']); ?>"
            data-prezzo="<?php echo h($p['prezzo_vendita']); ?>"
            data-disponibilita="<?php echo h($p['quantita_disponibile']); ?>"
          >
            <td><?php echo h($p['id_negozio']); ?></td>
            <td><?php echo h($p['indirizzo_negozio']); ?></td>
            <td><?php echo h($p['id_prodotto']); ?></td>
            <td><?php echo h($p['nome_prodotto']); ?></td>
            <td><?php echo h(number_format((float)$p['prezzo_vendita'], 2, '.', '')); ?> €</td>
            <td><?php echo h($p['quantita_disponibile']); ?></td>
            <td style="min-width: 110px;">
              <input type="number" min="1" max="<?php echo h($p['quantita_disponibile']); ?>" value="1" class="form-control form-control-sm js-add-qty">
            </td>
            <td>
              <button type="button" class="btn btn-sm btn-outline-success js-add-item">Aggiungi</button>
            </td>
          </tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<script>
(function () {
  var cart = {};
  var tableBody = document.querySelector('#tabella-righe-checkout tbody');
  var hiddenRighe = document.getElementById('righe_checkout_hidden');
  var hiddenPuntiDaUsare = document.getElementById('punti_da_usare_hidden');
  var form = document.getElementById('checkout-form');
  var emptyRow = document.getElementById('checkout-empty-row');
  var pointsSelect = document.getElementById('punti_carrello_select');
  var allowedPointValues = <?php echo json_encode(array_values($punti_values)); ?>;

  function formatEuro(value) {
    var num = Number(value);
    if (Number.isNaN(num)) {
      return '0.00 €';
    }
    return num.toFixed(2) + ' €';
  }

  function rowKey(idNegozio, idProdotto) {
    return String(idNegozio) + '_' + String(idProdotto);
  }

  function normalizeQty(qty, maxQty) {
    var q = parseInt(qty, 10);
    var max = parseInt(maxQty, 10);
    if (Number.isNaN(q) || q < 1) {
      q = 1;
    }
    if (!Number.isNaN(max) && max > 0 && q > max) {
      q = max;
    }
    return q;
  }

  function normalizePoints(points) {
    var p = parseInt(points, 10);
    if (Number.isNaN(p) || allowedPointValues.indexOf(p) === -1) {
      return 0;
    }
    return p;
  }

  function syncHiddenRigheField() {
    var lines = [];
    Object.keys(cart).forEach(function (key) {
      var item = cart[key];
      lines.push(item.id_negozio + ',' + item.id_prodotto + ',' + item.quantita);
    });
    hiddenRighe.value = lines.join('\n');
  }

  function syncHiddenPuntiField() {
    var selectedPoints = normalizePoints(pointsSelect ? pointsSelect.value : '0');
    hiddenPuntiDaUsare.value = String(selectedPoints);
  }

  function renderCart() {
    var keys = Object.keys(cart);
    tableBody.innerHTML = '';

    if (keys.length === 0) {
      tableBody.appendChild(emptyRow);
      syncHiddenRigheField();
      syncHiddenPuntiField();
      return;
    }

    keys.sort().forEach(function (key) {
      var item = cart[key];
      var tr = document.createElement('tr');

      tr.innerHTML =
        '<td>' + item.id_negozio + '</td>' +
        '<td>' + item.nome_negozio + '</td>' +
        '<td>' + item.id_prodotto + '</td>' +
        '<td>' + item.nome_prodotto + '</td>' +
        '<td>' + formatEuro(item.prezzo) + '</td>' +
        '<td style="min-width: 130px;"><input type="number" class="form-control form-control-sm js-cart-qty" min="1" max="' + item.disponibilita + '" value="' + item.quantita + '" data-key="' + key + '"></td>' +
        '<td><button type="button" class="btn btn-sm btn-outline-danger js-remove-item" data-key="' + key + '">Rimuovi</button></td>';

      tableBody.appendChild(tr);
    });

    syncHiddenRigheField();
    syncHiddenPuntiField();
  }

  function upsertItem(item, qtyToAdd) {
    var key = rowKey(item.id_negozio, item.id_prodotto);
    if (!cart[key]) {
      cart[key] = {
        id_negozio: String(item.id_negozio),
        nome_negozio: String(item.nome_negozio),
        id_prodotto: String(item.id_prodotto),
        nome_prodotto: String(item.nome_prodotto),
        prezzo: String(item.prezzo),
        disponibilita: parseInt(item.disponibilita, 10),
        quantita: 0
      };
    }

    var current = cart[key].quantita;
    var requested = current + normalizeQty(qtyToAdd, cart[key].disponibilita);
    cart[key].quantita = normalizeQty(requested, cart[key].disponibilita);
  }

  document.querySelectorAll('.js-add-item').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var tr = btn.closest('tr');
      var qtyInput = tr.querySelector('.js-add-qty');
      var requestedQty = qtyInput ? qtyInput.value : '1';

      var item = {
        id_negozio: tr.getAttribute('data-id-negozio'),
        nome_negozio: tr.getAttribute('data-nome-negozio') || '',
        id_prodotto: tr.getAttribute('data-id-prodotto'),
        nome_prodotto: tr.getAttribute('data-nome-prodotto') || '',
        prezzo: tr.getAttribute('data-prezzo') || '0',
        disponibilita: tr.getAttribute('data-disponibilita') || '0'
      };

      upsertItem(item, requestedQty);
      renderCart();
    });
  });

  tableBody.addEventListener('click', function (event) {
    var target = event.target;
    if (target.classList.contains('js-remove-item')) {
      var key = target.getAttribute('data-key');
      if (key && cart[key]) {
        delete cart[key];
        renderCart();
      }
    }
  });

  tableBody.addEventListener('change', function (event) {
    var target = event.target;
    if (target.classList.contains('js-cart-qty')) {
      var key = target.getAttribute('data-key');
      if (key && cart[key]) {
        cart[key].quantita = normalizeQty(target.value, cart[key].disponibilita);
        renderCart();
      }
    }
  });

  if (pointsSelect) {
    pointsSelect.addEventListener('change', function () {
      pointsSelect.value = String(normalizePoints(pointsSelect.value));
      syncHiddenPuntiField();
    });
  }

  form.addEventListener('submit', function (event) {
    syncHiddenRigheField();
    syncHiddenPuntiField();
    if (hiddenRighe.value.trim() === '') {
      event.preventDefault();
      alert('Seleziona almeno un prodotto prima di confermare il checkout.');
    }
  });

  var initialRighe = hiddenRighe.value.trim();
  if (initialRighe !== '') {
    initialRighe.split(/\r?\n/).forEach(function (line) {
      var parts = line.split(',');
      if (parts.length !== 3) {
        return;
      }
      var idNegozio = parts[0].trim();
      var idProdotto = parts[1].trim();
      var quantita = parts[2].trim();
      if (!/^\d+$/.test(idNegozio) || !/^\d+$/.test(idProdotto) || !/^\d+$/.test(quantita)) {
        return;
      }

      var selector = 'tr[data-id-negozio="' + idNegozio + '"][data-id-prodotto="' + idProdotto + '"]';
      var tr = document.querySelector(selector);
      if (!tr) {
        return;
      }

      upsertItem({
        id_negozio: tr.getAttribute('data-id-negozio'),
        nome_negozio: tr.getAttribute('data-nome-negozio') || '',
        id_prodotto: tr.getAttribute('data-id-prodotto'),
        nome_prodotto: tr.getAttribute('data-nome-prodotto') || '',
        prezzo: tr.getAttribute('data-prezzo') || '0',
        disponibilita: tr.getAttribute('data-disponibilita') || '0'
      }, quantita);
    });
  }

  var initialPuntiDaUsare = (hiddenPuntiDaUsare ? hiddenPuntiDaUsare.value : '').trim();
  if (initialPuntiDaUsare !== '' && pointsSelect) {
    pointsSelect.value = String(normalizePoints(initialPuntiDaUsare));
  }

  renderCart();
})();
</script>

<?php
pg_close($conn);
page_footer();
