<?php
require_once __DIR__ . '/../shared/config.php';

function build_tp_riga_ordine_array_literal($text) {
    $lines = preg_split('/\r\n|\r|\n/', (string)$text);
    $elements = array();

    foreach ($lines as $line) {
        $trimmed = trim($line);
        if ($trimmed === '') {
            continue;
        }

        $parts = explode(',', $trimmed);
        if (count($parts) !== 2) {
            throw new Exception('Formato righe non valido. Usa: id_prodotto,quantita');
        }

        $id_prodotto = trim($parts[0]);
        $quantita = trim($parts[1]);

        if (!ctype_digit($id_prodotto) || !ctype_digit($quantita)) {
            throw new Exception('ID prodotto e quantita devono essere interi positivi.');
        }
        if ((int)$quantita <= 0) {
            throw new Exception('Quantita deve essere > 0.');
        }

        $elements[] = '"(' . $id_prodotto . ',' . $quantita . ')"';
    }

    if (count($elements) === 0) {
        throw new Exception('Inserire almeno una riga ordine.');
    }

    return '{' . implode(',', $elements) . '}';
}

$state = current_state();
$conn = db_connect();
$msg = '';
$err = '';
$righe_text = (string)get_param('righe_ordine', '');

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
    page_header('Manager - Ordini Fornitore', $state);
    echo '<div class="alert alert-warning">Nessun negozio associato al manager.</div>';
    page_footer();
    pg_close($conn);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string)get_param('action', '');

    try {
        if ($action === 'crea_ordine') {
            $array_literal = build_tp_riga_ordine_array_literal($righe_text);

            db_exec(
                $conn,
                'CALL catena.sp_crea_ordini_multi_prodotto($1, $2::catena.tp_riga_ordine[])',
                array($store_id, $array_literal)
            );
            $msg = 'Ordini creati con successo (uno o piu ordini, raggruppati per fornitore).';
        } elseif ($action === 'consegna') {
            $id_ordine = get_param('id_ordine');
            db_exec(
                $conn,
                'CALL catena.sp_conferma_consegna_ordine($1)',
                array($id_ordine)
            );
            $msg = 'Ordine confermato come CONSEGNATO.';
        }
    } catch (Exception $e) {
        $err = 'Errore: ' . $e->getMessage();
    }
}

$res_ord = db_exec(
    $conn,
    'SELECT * FROM catena.fn_ordini_negozio($1)',
    array($store_id)
);
$ordini = db_fetch_all_assoc($res_ord);

$res_prod = db_exec(
    $conn,
    'SELECT v.id_prodotto, p.nome AS nome_prodotto, v.prezzo, v.quantita
     FROM catena.vende v
     JOIN catena.prodotto p ON p.id = v.id_prodotto
     WHERE v.id_negozio = $1
     ORDER BY v.id_prodotto',
    array($store_id)
);
$prodotti = db_fetch_all_assoc($res_prod);

$res_forn_prod = db_exec(
    $conn,
    'SELECT f.id_prodotto, p.nome AS nome_prodotto, f.p_iva, fo.nome AS nome_fornitore,
            f.prezzo_unitario, f.quantita_disponibile
     FROM catena.fornisce f
     JOIN catena.fornitore fo ON fo.p_iva = f.p_iva
     JOIN catena.prodotto p ON p.id = f.id_prodotto
     WHERE EXISTS (
       SELECT 1
       FROM catena.vende v
       WHERE v.id_negozio = $1
         AND v.id_prodotto = f.id_prodotto
     )
     ORDER BY f.id_prodotto, f.prezzo_unitario, f.p_iva',
    array($store_id)
);
$fornitori_prodotti = db_fetch_all_assoc($res_forn_prod);

page_header('Manager - Ordini Fornitore', $state);

if ($msg !== '') {
    echo '<div class="alert alert-success">' . h($msg) . '</div>';
}
if ($err !== '') {
    echo '<div class="alert alert-danger">' . h($err) . '</div>';
}
?>

<div class="alert alert-info">Negozio gestito: <strong><?php echo h($store_id); ?></strong></div>

<div class="row g-4">
  <div class="col-12">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Nuovo rifornimento</h2>
        <p class="small text-muted mb-2">Seleziona i prodotti dal listino qui sotto con <strong>Aggiungi</strong>, poi regola le quantità.</p>
        <form method="post" id="ordine-form">
          <input type="hidden" name="action" value="crea_ordine">
          <textarea class="d-none" id="righe_ordine_hidden" name="righe_ordine" required><?php echo h($righe_text); ?></textarea>
          <div class="table-responsive mb-2">
            <table class="table table-striped table-bordered align-middle mb-0" id="tabella-righe-ordine">
              <thead>
                <tr>
                  <th>ID prodotto</th>
                  <th>Nome prodotto</th>
                  <th>Quantità da ordinare</th>
                  <th>Azione</th>
                </tr>
              </thead>
              <tbody>
                <tr id="ordine-empty-row">
                  <td colspan="4" class="text-muted">Nessun prodotto selezionato.</td>
                </tr>
              </tbody>
            </table>
          </div>
          <h3 class="h6 mt-3">Fornitori per prodotti selezionati</h3>
          <div class="table-responsive mb-2">
            <table class="table table-striped table-bordered align-middle mb-0" id="tabella-fornitori-selezionati">
              <thead>
                <tr>
                  <th>ID prodotto</th>
                  <th>Nome prodotto</th>
                  <th>P.IVA</th>
                  <th>Fornitore</th>
                  <th>Prezzo unitario</th>
                  <th>Disponibilità fornitore</th>
                </tr>
              </thead>
              <tbody>
                <tr id="fornitori-empty-row">
                  <td colspan="6" class="text-muted">Seleziona almeno un prodotto per vedere i fornitori disponibili.</td>
                </tr>
              </tbody>
            </table>
          </div>
          <button class="btn btn-primary" type="submit">Crea Ordine/i</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-12">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h6">Ordini del negozio</h2>
        <div class="table-responsive">
          <table class="table table-striped table-bordered">
            <thead>
              <tr>
                <th>ID ordine</th><th>P.IVA</th><th>Consegna</th><th>Stato</th><th>Totale</th><th>Azione</th>
              </tr>
            </thead>
            <tbody>
            <?php foreach ($ordini as $o) { ?>
              <tr>
                <td><?php echo h($o['id_ordine']); ?></td>
                <td><?php echo h($o['p_iva']); ?></td>
                <td><?php echo h($o['data_consegna']); ?></td>
                <td><?php echo h($o['stato']); ?></td>
                <td><?php echo h($o['totale_importo']); ?></td>
                <td>
                  <a class="btn btn-sm btn-outline-primary mb-1" href="ordine_dettaglio.php?id_ordine=<?php echo h($o['id_ordine']); ?>">Dettaglio</a>
                  <?php if ($o['stato'] === 'EMESSO') { ?>
                    <form method="post">
                      <input type="hidden" name="action" value="consegna">
                      <input type="hidden" name="id_ordine" value="<?php echo h($o['id_ordine']); ?>">
                      <button class="btn btn-sm btn-success" type="submit">Conferma Consegna</button>
                    </form>
                  <?php } else { ?>
                    <span class="text-muted">-</span>
                  <?php } ?>
                </td>
              </tr>
            <?php } ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  </div>
</div>

<div class="card shadow-sm mt-4">
  <div class="card-body">
    <h2 class="h6">Prodotti in listino del negozio</h2>
    <div class="table-responsive">
      <table class="table table-striped table-bordered">
        <thead>
          <tr>
            <th>ID prodotto</th>
            <th>Nome</th>
            <th>Prezzo attuale</th>
            <th>Disponibilità negozio</th>
            <th>Quantità ordine</th>
            <th>Azione</th>
          </tr>
        </thead>
        <tbody>
        <?php foreach ($prodotti as $p) { ?>
          <tr
            data-id-prodotto="<?php echo h($p['id_prodotto']); ?>"
            data-nome-prodotto="<?php echo h($p['nome_prodotto']); ?>"
          >
            <td><?php echo h($p['id_prodotto']); ?></td>
            <td><?php echo h($p['nome_prodotto']); ?></td>
            <td><?php echo h(number_format((float)$p['prezzo'], 2, '.', '')); ?> €</td>
            <td><?php echo h($p['quantita']); ?></td>
            <td style="min-width: 120px;">
              <input type="number" min="1" value="1" class="form-control form-control-sm js-add-qty">
            </td>
            <td>
              <button type="button" class="btn btn-sm btn-outline-success js-add-item">Aggiungi</button>
            </td>
          </tr>
        <?php } ?>
        <?php if (count($prodotti) === 0) { ?>
          <tr><td colspan="6" class="text-muted">Nessun prodotto in listino per questo negozio.</td></tr>
        <?php } ?>
        </tbody>
      </table>
    </div>
  </div>
</div>

<script>
(function () {
  var orderRows = {};
  var tableBody = document.querySelector('#tabella-righe-ordine tbody');
  var supplierTableBody = document.querySelector('#tabella-fornitori-selezionati tbody');
  var hiddenRighe = document.getElementById('righe_ordine_hidden');
  var form = document.getElementById('ordine-form');
  var emptyRow = document.getElementById('ordine-empty-row');
  var supplierEmptyRow = document.getElementById('fornitori-empty-row');
  var supplierRows = <?php echo json_encode($fornitori_prodotti, JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT); ?>;

  function normalizeQty(qty) {
    var q = parseInt(qty, 10);
    if (Number.isNaN(q) || q < 1) {
      q = 1;
    }
    return q;
  }

  function syncHiddenRigheField() {
    var lines = [];
    Object.keys(orderRows).forEach(function (key) {
      var item = orderRows[key];
      lines.push(item.id_prodotto + ',' + item.quantita);
    });
    hiddenRighe.value = lines.join('\n');
  }

  function renderOrderRows() {
    var keys = Object.keys(orderRows);
    tableBody.innerHTML = '';

    if (keys.length === 0) {
      tableBody.appendChild(emptyRow);
      syncHiddenRigheField();
      return;
    }

    keys.sort(function (a, b) {
      return parseInt(a, 10) - parseInt(b, 10);
    }).forEach(function (key) {
      var item = orderRows[key];
      var tr = document.createElement('tr');
      tr.innerHTML =
        '<td>' + item.id_prodotto + '</td>' +
        '<td>' + item.nome_prodotto + '</td>' +
        '<td style="min-width: 170px;"><input type="number" class="form-control form-control-sm js-order-qty" min="1" value="' + item.quantita + '" data-key="' + key + '"></td>' +
        '<td><button type="button" class="btn btn-sm btn-outline-danger js-remove-item" data-key="' + key + '">Rimuovi</button></td>';
      tableBody.appendChild(tr);
    });

    syncHiddenRigheField();
    renderSupplierRows();
  }

  function renderSupplierRows() {
    var selectedKeys = Object.keys(orderRows);
    supplierTableBody.innerHTML = '';

    if (selectedKeys.length === 0) {
      supplierTableBody.appendChild(supplierEmptyRow);
      return;
    }

    var filtered = supplierRows.filter(function (row) {
      return selectedKeys.indexOf(String(row.id_prodotto)) !== -1;
    });

    if (filtered.length === 0) {
      supplierTableBody.appendChild(supplierEmptyRow);
      return;
    }

    filtered.forEach(function (row) {
      var tr = document.createElement('tr');
      tr.innerHTML =
        '<td>' + row.id_prodotto + '</td>' +
        '<td>' + (row.nome_prodotto || '') + '</td>' +
        '<td>' + row.p_iva + '</td>' +
        '<td>' + (row.nome_fornitore || '') + '</td>' +
        '<td>' + Number(row.prezzo_unitario).toFixed(2) + ' €</td>' +
        '<td>' + row.quantita_disponibile + '</td>';
      supplierTableBody.appendChild(tr);
    });
  }

  function upsertItem(item, qtyToAdd) {
    var key = String(item.id_prodotto);
    if (!orderRows[key]) {
      orderRows[key] = {
        id_prodotto: String(item.id_prodotto),
        nome_prodotto: String(item.nome_prodotto),
        quantita: 0
      };
    }
    orderRows[key].quantita = normalizeQty(orderRows[key].quantita + normalizeQty(qtyToAdd));
  }

  document.querySelectorAll('.js-add-item').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var tr = btn.closest('tr');
      var qtyInput = tr.querySelector('.js-add-qty');
      var requestedQty = qtyInput ? qtyInput.value : '1';

      upsertItem({
        id_prodotto: tr.getAttribute('data-id-prodotto'),
        nome_prodotto: tr.getAttribute('data-nome-prodotto') || ''
      }, requestedQty);

      renderOrderRows();
    });
  });

  tableBody.addEventListener('click', function (event) {
    var target = event.target;
    if (target.classList.contains('js-remove-item')) {
      var key = target.getAttribute('data-key');
      if (key && orderRows[key]) {
        delete orderRows[key];
        renderOrderRows();
      }
    }
  });

  tableBody.addEventListener('change', function (event) {
    var target = event.target;
    if (target.classList.contains('js-order-qty')) {
      var key = target.getAttribute('data-key');
      if (key && orderRows[key]) {
        orderRows[key].quantita = normalizeQty(target.value);
        renderOrderRows();
      }
    }
  });

  form.addEventListener('submit', function (event) {
    syncHiddenRigheField();
    if (hiddenRighe.value.trim() === '') {
      event.preventDefault();
      alert('Seleziona almeno un prodotto prima di creare il rifornimento.');
    }
  });

  var initialRighe = hiddenRighe.value.trim();
  if (initialRighe !== '') {
    initialRighe.split(/\r?\n/).forEach(function (line) {
      var parts = line.split(',');
      if (parts.length !== 2) {
        return;
      }
      var idProdotto = parts[0].trim();
      var quantita = parts[1].trim();
      if (!/^\d+$/.test(idProdotto) || !/^\d+$/.test(quantita)) {
        return;
      }

      var tr = document.querySelector('tr[data-id-prodotto="' + idProdotto + '"]');
      if (!tr) {
        return;
      }

      upsertItem({
        id_prodotto: tr.getAttribute('data-id-prodotto'),
        nome_prodotto: tr.getAttribute('data-nome-prodotto') || ''
      }, quantita);
    });
  }

  renderOrderRows();
})();
</script>

<?php
pg_close($conn);
page_footer();
