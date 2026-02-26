<?php
require_once __DIR__ . '/../shared/config.php';

$role = strtoupper((string)get_param('role', ''));
$email = (string)get_param('email', '');
$password = (string)get_param('password', '');

$error = '';
$uid = null;

if ($role !== 'MANAGER' && $role !== 'CLIENTE') {
    $error = 'Ruolo non valido.';
}
if ($email === '' || $password === '') {
    $error = 'Inserire email e password.';
}

if ($error === '') {
    $conn = db_connect();

    try {
        if ($role === 'MANAGER') {
            $res = db_exec(
                $conn,
                'SELECT catena.fn_login_manager($1, $2) AS id',
                array($email, $password)
            );
        } else {
            $res = db_exec(
                $conn,
                'SELECT catena.fn_login_cliente($1, $2) AS id',
                array($email, $password)
            );
        }

        $row = pg_fetch_array($res, null, PGSQL_ASSOC);
        pg_free_result($res);
        pg_close($conn);

        if ($row && $row['id'] !== null) {
            $uid = $row['id'];
        } else {
            $error = 'Credenziali non valide.';
        }
    } catch (Exception $e) {
        $error = 'Errore DB: ' . $e->getMessage();
        pg_close($conn);
    }
}

if ($error !== '') {
    page_header('Esito Login');
    echo '<div class="alert alert-danger">' . h($error) . '</div>';
    echo '<a class="btn btn-secondary" href="' . h(app_url('auth/index.php')) . '">Torna al login</a>';
    page_footer();
    exit;
}

issue_auth_state($uid, $role);
if ($role === 'MANAGER') {
    $next = app_url('manager/home.php');
} else {
    $next = app_url('cliente/home.php');
}

header('Location: ' . $next);
exit;
