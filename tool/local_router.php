<?php
// Local-dev router (lives OUTSIDE the web repo): serves /storage/* straight from
// storage/app/public (what `artisan storage:link` would expose) and sends everything
// else to Laravel exactly like artisan serve's server.php does.
$publicPath = getcwd();
$uri = urldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH));

// E2E tests only: the latest OTP, which this local setup writes to laravel.log.
// This router is never deployed.
if ($uri === '/__e2e/otp' && ($_SERVER['REMOTE_ADDR'] ?? '') === '127.0.0.1') {
    $h = fopen($publicPath . '/../storage/logs/laravel.log', 'r');
    // Logged mails carry large embedded images, so look well back.
    fseek($h, -min(fstat($h)['size'], 4000000), SEEK_END);
    $tail = stream_get_contents($h);
    // Either the big code in the logged HTML mail, or the trace of a failed send.
    preg_match_all("/(?:letter-spacing:8px[^>]*>\\s*|sendMail\\(Object\\(App[^']{0,40}User\\), ')([0-9]{6})/", $tail, $m);
    header('Content-Type: application/json');
    echo json_encode(['otp' => $m[1] ? end($m[1]) : null]);
    return true;
}

if (strpos($uri, '/storage/') === 0) {
    $root = realpath($publicPath . '/../storage/app/public');
    $file = realpath($root . '/' . substr($uri, 9));
    if ($file && strpos($file, $root) === 0 && is_file($file)) {
        $types = ['jpg' => 'image/jpeg', 'jpeg' => 'image/jpeg', 'png' => 'image/png', 'webp' => 'image/webp',
            'gif' => 'image/gif', 'pdf' => 'application/pdf', 'svg' => 'image/svg+xml'];
        $ext = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        header('Content-Type: ' . ($types[$ext] ?? 'application/octet-stream'));
        header('Content-Length: ' . filesize($file));
        header('Cache-Control: public, max-age=3600');
        readfile($file);
        return true;
    }
    http_response_code(404);
    return true;
}

if ($uri !== '/' && file_exists($publicPath . $uri)) {
    return false;
}

require_once $publicPath . '/index.php';
