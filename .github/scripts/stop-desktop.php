<?php
$tokenFile = getenv('STOP_TOKEN_FILE');
$requestFile = getenv('STOP_REQUEST_FILE');

if (!$tokenFile || !$requestFile || !is_readable($tokenFile)) {
    http_response_code(500);
    echo "Stop endpoint is not configured.\n";
    exit;
}

$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
if ($path === '/health') {
    header('Content-Type: text/plain; charset=utf-8');
    echo "ok\n";
    exit;
}

$token = trim(file_get_contents($tokenFile));
if (!is_string($path) || !hash_equals('/stop/' . $token, $path)) {
    http_response_code(404);
    echo "Not found.\n";
    exit;
}

if (file_put_contents($requestFile, "stop\n", LOCK_EX) === false) {
    http_response_code(500);
    echo "Could not request a graceful stop.\n";
    exit;
}

http_response_code(202);
header('Content-Type: text/plain; charset=utf-8');
echo "Stop requested. The session will finish saving and shut down.\n";
