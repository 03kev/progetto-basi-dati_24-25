<?php

// In produzione non mostrare warning/errori grezzi a video.
if (getenv('APP_DEBUG') === '1') {
    ini_set('display_errors', '1');
} else {
    ini_set('display_errors', '0');
}
ini_set('log_errors', '1');

if (session_status() !== PHP_SESSION_ACTIVE) {
    $use_secure_cookie = isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off';
    session_set_cookie_params(array(
        'lifetime' => 0,
        'path' => '/',
        'secure' => $use_secure_cookie,
        'httponly' => true,
        'samesite' => 'Lax'
    ));
    session_start();
}

function db_user_error_message($raw_error, $fallback = 'Operazione non completata.') {
    $msg = trim((string)$raw_error);
    if ($msg === '') {
        return $fallback;
    }

    $msg = preg_replace('/^ERROR:\\s*/i', '', $msg);
    $context_pos = stripos($msg, 'CONTEXT:');
    if ($context_pos !== false) {
        $msg = substr($msg, 0, $context_pos);
    }
    $msg = trim($msg);

    if ($msg === '') {
        return $fallback;
    }
    return $msg;
}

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

    $prep = @pg_prepare($conn, $stmt_name, $sql);
    if ($prep === false) {
        $raw_error = pg_last_error($conn);
        error_log('DB prepare error [' . $stmt_name . ']: ' . $raw_error . ' SQL=' . $sql);
        throw new Exception(db_user_error_message($raw_error, 'Errore durante la preparazione della query.'));
    }

    $res = @pg_execute($conn, $stmt_name, $params);
    if ($res === false) {
        $raw_error = pg_last_error($conn);
        error_log('DB execute error [' . $stmt_name . ']: ' . $raw_error . ' SQL=' . $sql);
        throw new Exception(db_user_error_message($raw_error));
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

function empty_auth_state() {
    return array('uid' => '', 'role' => '', 'exp' => '');
}

function issue_auth_state($uid, $role) {
    $state = array(
        'uid' => (string)$uid,
        'role' => strtoupper((string)$role),
        'exp' => (string)(time() + 21600) // 6 ore
    );
    $_SESSION['auth'] = $state;
    session_regenerate_id(true);
    return $state;
}

function clear_auth_state() {
    unset($_SESSION['auth']);
    session_regenerate_id(true);
}

function is_valid_auth_state($state) {
    if (!is_array($state)) {
        return false;
    }

    $uid = isset($state['uid']) ? (string)$state['uid'] : '';
    $role = isset($state['role']) ? strtoupper((string)$state['role']) : '';
    $exp = isset($state['exp']) ? (string)$state['exp'] : '';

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
    return true;
}

function current_state() {
    if (!isset($_SESSION['auth']) || !is_array($_SESSION['auth'])) {
        return empty_auth_state();
    }

    $state = $_SESSION['auth'];
    if (!is_valid_auth_state($state)) {
        clear_auth_state();
        return empty_auth_state();
    }
    // Sliding expiration: rinnova la sessione ad ogni richiesta valida.
    $state['exp'] = (string)(time() + 21600);
    $_SESSION['auth'] = $state;
    return $state;
}

function state_query($state) {
    return '';
}

function state_hidden_inputs($state) {
    return;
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
    $home_href = app_url('auth/index.php');
    if ($state && isset($state['uid']) && isset($state['role']) && $state['uid'] !== '') {
        if ($state['role'] === 'MANAGER') {
            $home_href = app_url('manager/home.php');
        } elseif ($state['role'] === 'CLIENTE') {
            $home_href = app_url('cliente/home.php');
        }
    }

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
    echo '<a class="btn btn-outline-secondary btn-sm me-2" href="' . h($home_href) . '">Home</a>';
    if ($state && isset($state['uid']) && isset($state['role']) && $state['uid'] !== '') {
        if ($state['role'] === 'MANAGER') {
            echo '<a class="btn btn-outline-primary btn-sm me-2" href="' . h(app_url('manager/home.php')) . '">Dashboard Manager</a>';
        }
        if ($state['role'] === 'CLIENTE') {
            echo '<a class="btn btn-outline-primary btn-sm me-2" href="' . h(app_url('cliente/home.php')) . '">Dashboard Cliente</a>';
        }
        echo '<a class="btn btn-outline-danger btn-sm" href="' . h(app_url('auth/logout.php')) . '">Logout</a>';
    }
    echo '</div>';
    echo '</div>';
}

function page_footer() {
    echo '</div>';
    echo '</body>';
    echo '</html>';
}
