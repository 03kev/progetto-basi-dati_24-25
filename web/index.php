<?php
require_once __DIR__ . '/shared/config.php';

$state = current_state();
if (isset($state['uid']) && $state['uid'] !== '' && isset($state['role'])) {
    if ($state['role'] === 'MANAGER') {
        header('Location: ' . app_url('manager/home.php'));
        exit;
    }
    if ($state['role'] === 'CLIENTE') {
        header('Location: ' . app_url('cliente/home.php'));
        exit;
    }
}

header('Location: ' . app_url('auth/index.php'));
exit;
