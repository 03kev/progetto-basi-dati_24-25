<?php

function db_connect() {
    $host = getenv('PGHOST') ? getenv('PGHOST') : 'localhost';
    $port = getenv('PGPORT') ? getenv('PGPORT') : '5432';
    $dbname = getenv('PGDATABASE') ? getenv('PGDATABASE') : 'progetto_basi';
    $user = getenv('PGUSER') ? getenv('PGUSER') : 'postgres';
    $password = getenv('PGPASSWORD') ? getenv('PGPASSWORD') : 'postgres';

    $conn_string = "host={$host} port={$port} dbname={$dbname} user={$user}";
    if ($password !== '') {
        $conn_string .= " password={$password}";
    }

    $conn = pg_connect($conn_string);
    if (!$conn) {
        die('Errore connessione PostgreSQL.');
    }

    $set_stmt = pg_prepare($conn, 'set_search_path_catena', 'SET search_path TO catena, public');
    if ($set_stmt === false) {
        die('Errore impostazione search_path.');
    }
    $set_res = pg_execute($conn, 'set_search_path_catena', array());
    if ($set_res === false) {
        die('Errore impostazione search_path.');
    }
    pg_free_result($set_res);

    return $conn;
}

function db_exec($conn, $sql, $params = array()) {
    static $stmt_idx = 0;
    $stmt_idx = $stmt_idx + 1;
    $stmt_name = 'stmt_' . $stmt_idx;

    $prep = pg_prepare($conn, $stmt_name, $sql);
    if ($prep === false) {
        throw new Exception(pg_last_error($conn));
    }

    $res = pg_execute($conn, $stmt_name, $params);
    if ($res === false) {
        throw new Exception(pg_last_error($conn));
    }

    return $res;
}

function db_fetch_all_assoc($res) {
    $rows = array();
    while ($row = pg_fetch_array($res, null, PGSQL_ASSOC)) {
        $rows[] = $row;
    }
    pg_free_result($res);
    return $rows;
}

function h($value) {
    return htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8');
}

function app_base_path() {
    $script = isset($_SERVER['SCRIPT_NAME']) ? str_replace('\\', '/', (string)$_SERVER['SCRIPT_NAME']) : '';
    $markers = array('/auth/', '/manager/', '/cliente/', '/shared/');

    foreach ($markers as $marker) {
        $pos = strpos($script, $marker);
        if ($pos !== false) {
            return rtrim(substr($script, 0, $pos), '/');
        }
    }

    $dir = rtrim(str_replace('\\', '/', dirname($script)), '/');
    if ($dir === '.' || $dir === '/') {
        return '';
    }
    return $dir;
}

function app_url($path) {
    $base = app_base_path();
    $clean = ltrim((string)$path, '/');
    if ($base === '') {
        return '/' . $clean;
    }
    return $base . '/' . $clean;
}

function get_param($name, $default = null) {
    if (isset($_POST[$name])) {
        return $_POST[$name];
    }
    if (isset($_GET[$name])) {
        return $_GET[$name];
    }
    return $default;
}

function auth_secret() {
    $secret = getenv('APP_AUTH_SECRET');
    if ($secret === false || $secret === '') {
        $secret = 'aurora-outfit-change-me';
    }
    return $secret;
}

function auth_signature($uid, $role, $exp) {
    $payload = (string)$uid . '|' . (string)$role . '|' . (string)$exp;
    return hash_hmac('sha256', $payload, auth_secret());
}

function issue_auth_state($uid, $role) {
    $exp = time() + 21600; // 6 ore
    $state = array(
        'uid' => (string)$uid,
        'role' => strtoupper((string)$role),
        'exp' => (string)$exp
    );
    $state['sig'] = auth_signature($state['uid'], $state['role'], $state['exp']);
    return $state;
}

function is_valid_auth_state($state) {
    if (!is_array($state)) {
        return false;
    }

    $uid = isset($state['uid']) ? (string)$state['uid'] : '';
    $role = isset($state['role']) ? strtoupper((string)$state['role']) : '';
    $exp = isset($state['exp']) ? (string)$state['exp'] : '';
    $sig = isset($state['sig']) ? (string)$state['sig'] : '';

    if ($uid === '' || !ctype_digit($uid)) {
        return false;
    }
    if ($role !== 'MANAGER' && $role !== 'CLIENTE') {
        return false;
    }
    if ($exp === '' || !ctype_digit($exp)) {
        return false;
    }
    if ((int)$exp < time()) {
        return false;
    }
    if ($sig === '') {
        return false;
    }

    $expected = auth_signature($uid, $role, $exp);
    return hash_equals($expected, $sig);
}

function current_state() {
    $uid = get_param('uid', '');
    $role = get_param('role', '');
    $exp = get_param('exp', '');
    $sig = get_param('sig', '');

    $state = array(
        'uid' => $uid,
        'role' => strtoupper($role),
        'exp' => $exp,
        'sig' => $sig
    );

    if (!is_valid_auth_state($state)) {
        return array('uid' => '', 'role' => '', 'exp' => '', 'sig' => '');
    }
    return $state;
}

function state_query($state) {
    $uid = isset($state['uid']) ? $state['uid'] : '';
    $role = isset($state['role']) ? $state['role'] : '';
    $exp = isset($state['exp']) ? $state['exp'] : '';
    $sig = isset($state['sig']) ? $state['sig'] : '';
    return
        'uid=' . urlencode($uid) .
        '&role=' . urlencode($role) .
        '&exp=' . urlencode($exp) .
        '&sig=' . urlencode($sig);
}

function state_hidden_inputs($state) {
    if (!isset($state['uid']) || $state['uid'] === '') {
        return;
    }
    echo '<input type="hidden" name="uid" value="' . h($state['uid']) . '">';
    echo '<input type="hidden" name="role" value="' . h($state['role']) . '">';
    echo '<input type="hidden" name="exp" value="' . h(isset($state['exp']) ? $state['exp'] : '') . '">';
    echo '<input type="hidden" name="sig" value="' . h(isset($state['sig']) ? $state['sig'] : '') . '">';
}

function require_manager($conn, $state) {
    if (!isset($state['role']) || $state['role'] !== 'MANAGER') {
        return false;
    }
    if (!isset($state['uid']) || $state['uid'] === '') {
        return false;
    }

    $res = db_exec(
        $conn,
        'SELECT 1 FROM catena.manager WHERE id = $1',
        array($state['uid'])
    );
    $ok = pg_num_rows($res) > 0;
    pg_free_result($res);
    return $ok;
}

function require_cliente($conn, $state) {
    if (!isset($state['role']) || $state['role'] !== 'CLIENTE') {
        return false;
    }
    if (!isset($state['uid']) || $state['uid'] === '') {
        return false;
    }

    $res = db_exec(
        $conn,
        'SELECT 1 FROM catena.cliente WHERE id = $1',
        array($state['uid'])
    );
    $ok = pg_num_rows($res) > 0;
    pg_free_result($res);
    return $ok;
}

function get_manager_store_id($conn, $id_manager) {
    $res = db_exec(
        $conn,
        'SELECT id FROM catena.negozio WHERE id_manager = $1',
        array($id_manager)
    );
    $row = pg_fetch_array($res, null, PGSQL_ASSOC);
    pg_free_result($res);
    if (!$row) {
        return null;
    }
    return $row['id'];
}

function page_header($title, $state = null) {
    echo '<!doctype html>';
    echo '<html lang="it">';
    echo '<head>';
    echo '<meta charset="utf-8">';
    echo '<meta name="viewport" content="width=device-width, initial-scale=1">';
    echo '<title>' . h($title) . '</title>';
    echo '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css">';
    echo '<link rel="preconnect" href="https://fonts.googleapis.com">';
    echo '<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>';
    echo '<link href="https://fonts.googleapis.com/css2?family=Manrope:wght@400;500;600;700&display=swap" rel="stylesheet">';
    echo '<link rel="stylesheet" href="' . h(app_url('shared/style.css')) . '">';
    echo '</head>';
    echo '<body class="app-body">';
    echo '<div class="container py-4 app-shell">';
    echo '<div class="d-flex justify-content-between align-items-center mb-4 app-topbar">';
    echo '<div>';
    echo '<div class="small text-uppercase text-muted fw-semibold">Aurora Outfit</div>';
    echo '<h1 class="h3 mb-0">' . h($title) . '</h1>';
    echo '</div>';
    echo '<div class="app-nav-links">';
    echo '<a class="btn btn-outline-secondary btn-sm me-2" href="' . h(app_url('auth/index.php')) . '">Home</a>';
    if ($state && isset($state['uid']) && isset($state['role']) && $state['uid'] !== '') {
        if ($state['role'] === 'MANAGER') {
            echo '<a class="btn btn-outline-primary btn-sm me-2" href="' . h(app_url('manager/home.php')) . '?' . h(state_query($state)) . '">Dashboard Manager</a>';
        }
        if ($state['role'] === 'CLIENTE') {
            echo '<a class="btn btn-outline-primary btn-sm me-2" href="' . h(app_url('cliente/home.php')) . '?' . h(state_query($state)) . '">Dashboard Cliente</a>';
        }
        echo '<a class="btn btn-outline-danger btn-sm" href="' . h(app_url('auth/index.php')) . '">Logout</a>';
    }
    echo '</div>';
    echo '</div>';
}

function page_footer() {
    echo '</div>';
    echo '</body>';
    echo '</html>';
}
