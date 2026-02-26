<?php
require_once __DIR__ . '/shared/config.php';

$state = current_state();

if (isset($state['uid']) && $state['uid'] !== '' && isset($state['role'])) {
    $conn = db_connect();
    $go_manager = $state['role'] === 'MANAGER' && require_manager($conn, $state);
    $go_cliente = $state['role'] === 'CLIENTE' && require_cliente($conn, $state);
    pg_close($conn);

    if ($go_manager) {
        header('Location: ' . app_url('manager/home.php'));
        exit;
    }
    if ($go_cliente) {
        header('Location: ' . app_url('cliente/home.php'));
        exit;
    }

    clear_auth_state();
}

header('Location: ' . app_url('auth/index.php'));
exit;
