<?php
require_once __DIR__ . '/../shared/config.php';

clear_auth_state();
session_unset();
session_destroy();

header('Location: ' . app_url('auth/index.php'));
exit;
