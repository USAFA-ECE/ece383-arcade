<?php
// JSON API for the local kiosk (server/index.html). Loopback-only service.
//   GET  api.php?action=games
//   GET  api.php?action=status[&detect=1]
//   POST api.php?action=load&name=FILE.bit
//   POST api.php?action=cancel          (stops a load in progress)
//   POST api.php?action=update
//   POST api.php?action=power&do=reboot|poweroff
// POSTs must send the header "X-Arcade: 1" so a random web page cannot trigger them.

declare(strict_types=1);

header('Content-Type: application/json');
header('Cache-Control: no-store');

const REPO = __DIR__ . '/..';
const BOARD = 'nexysVideo';

function out(array $data, int $code = 200): never {
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
    exit;
}

/** File whose presence asks a running load to stop (set by action=cancel). */
function cancelFile(): string { return sys_get_temp_dir() . '/arcade-load.cancel'; }

/**
 * Run a command (no shell) with a timeout. Returns [exitCode, combinedOutput, cancelled].
 * With $cancellable, the command is stopped (TERM, then KILL after 2 s) once
 * cancelFile() appears.
 */
function run(array $cmd, int $timeout = 60, bool $cancellable = false): array {
    $p = proc_open($cmd, [1 => ['pipe', 'w'], 2 => ['redirect', 1]], $pipes);
    if (!is_resource($p)) return [-1, 'could not start ' . $cmd[0]];
    stream_set_blocking($pipes[1], false);
    $buf = '';
    $code = -1;
    $start = time();
    $cancelled = false;
    $termAt = 0.0;
    while (true) {
        $buf .= stream_get_contents($pipes[1]);
        $st = proc_get_status($p);
        if (!$st['running']) { $code = $st['exitcode']; break; }
        if ($cancellable && !$cancelled && file_exists(cancelFile())) {
            $cancelled = true; $termAt = microtime(true);
            proc_terminate($p, 15);
            $buf .= "
[cancelled]";
        }
        if ($cancelled && microtime(true) - $termAt > 2) { proc_terminate($p, 9); usleep(200000); break; }
        if (time() - $start > $timeout) {
            proc_terminate($p, 9);
            $buf .= "\n[timed out after {$timeout}s]";
            break;
        }
        usleep(50000);
    }
    $buf .= stream_get_contents($pipes[1]);
    fclose($pipes[1]);
    proc_close($p);
    return [$code, $buf, $cancelled];
}

function clean(string $s): string {
    $s = preg_replace('/(Flash SRAM|Load|Write|Erase)[^\n\r]*?\[[=> ]*\]\s*[\d.]+%/', '', $s) ?? $s;
    $s = preg_replace('/[\r]+/', "\n", $s) ?? $s;
    return trim(preg_replace("/\n{2,}/", "\n", $s) ?? $s);
}

/**
 * Class year from a bitstream name: C26JakeMiller_Game.bit or c26jakemiller_game.bit -> 2026.
 * "C" or "c" and exactly two digits at the start of the name; anything else -> null.
 */
function classYear(string $file): ?int {
    return preg_match('/^c(\d{2})(?!\d)/i', $file, $m) ? 2000 + (int)$m[1] : null;
}

function games(): array {
    $list = [];
    // Explicit console membership keeps student projects in their class years.
    $consoles = json_decode((string)@file_get_contents(__DIR__ . '/consoles.json'), true);
    if (!is_array($consoles)) $consoles = [];
    $fh = @fopen(__DIR__ . '/bitstreams.csv', 'r');
    if (!$fh) return $list;
    fgetcsv($fh, 0, ',', '"', '');           // header
    while (($r = fgetcsv($fh, 0, ',', '"', '')) !== false) {
        if (count($r) < 2 || trim((string)$r[0]) === '') continue;
        $file = basename(trim($r[1]));
        $img  = basename(trim($r[2] ?? ''));
        $list[] = [
            'title'  => trim($r[0]),
            'file'   => $file,
            'image'  => ($img !== '' && is_file(__DIR__ . "/images/$img")) ? "images/$img" : null,
            'desc'   => trim($r[3] ?? ''),
            'exists' => is_file(__DIR__ . "/bitstreams/$file"),
            'year'   => classYear($file),
            'category' => in_array($file, $consoles, true) ? 'consoles' : null,
        ];
    }
    fclose($fh);
    // Also offer any .bit in bitstreams/ that the CSV doesn't mention.
    $known = array_column($list, 'file');
    $extra = glob(__DIR__ . '/bitstreams/*.bit') ?: [];
    sort($extra);
    foreach ($extra as $path) {
        $file = basename($path);
        if (in_array($file, $known, true)) continue;
        $title = trim(preg_replace('/([a-z])([A-Z])/', '$1 $2', str_replace(['_', '-'], ' ', preg_replace('/\.bit$/i', '', $file))) ?? $file);
        $list[] = ['title' => $title, 'file' => $file, 'image' => null, 'desc' => '', 'exists' => true, 'year' => classYear($file),
            'category' => in_array($file, $consoles, true) ? 'consoles' : null];
    }
    return $list;
}

function stateFile(): string { return sys_get_temp_dir() . '/arcade-state.json'; }
function readState(): array {
    $j = @file_get_contents(stateFile());
    $a = $j ? json_decode($j, true) : null;
    return is_array($a) ? $a : [];
}
function writeState(array $s): void { @file_put_contents(stateFile(), json_encode($s)); }

/** Hold the programmer lock while talking to JTAG. Returns handle or null if busy. */
function lockProgrammer(bool $wait = false) {
    $fp = fopen(sys_get_temp_dir() . '/arcade-fpga.lock', 'c');
    if (!$fp) return null;
    if (!flock($fp, $wait ? LOCK_EX : (LOCK_EX | LOCK_NB))) { fclose($fp); return null; }
    return $fp;
}

function usbHas(string $vid, string $pid): bool {
    foreach (glob('/sys/bus/usb/devices/*/idVendor') ?: [] as $f) {
        $d = dirname($f);
        if (trim((string)@file_get_contents($f)) === $vid && trim((string)@file_get_contents("$d/idProduct")) === $pid) return true;
    }
    return false;
}

function git(string ...$args): string {
    [, $o] = run(array_merge(['git', '-C', REPO], $args), 10);
    return trim($o);
}

function version(): array {
    $parts = explode('|', git('log', '-1', '--format=%h|%cs|%s'), 3);
    return ['commit' => $parts[0] ?? '', 'date' => $parts[1] ?? '', 'subject' => $parts[2] ?? ''];
}

function updateStatus(): array {
    $f = dirname(realpath(REPO) ?: REPO) . '/.arcade-update.status';
    $j = @file_get_contents($f);
    $a = $j ? json_decode($j, true) : null;
    return is_array($a) ? $a : [];
}

// ---- guards ---------------------------------------------------------------
$host = strtolower($_SERVER['HTTP_HOST'] ?? '');
if (!preg_match('/^(127\.0\.0\.1|localhost)(:\d+)?$/', $host)) out(['error' => 'bad host'], 403);

$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';
if ($method === 'POST' && ($_SERVER['HTTP_X_ARCADE'] ?? '') !== '1') out(['error' => 'forbidden'], 403);

switch ($action) {
case 'games':
    out(['games' => games()]);

case 'status':
    $detect = null;
    if (!empty($_GET['detect'])) {
        $lock = lockProgrammer();
        if (!$lock) {
            $detect = ['busy' => true];
        } else {
            [$code, $o] = run(['openFPGALoader', '-b', BOARD, '--detect'], 20);
            flock($lock, LOCK_UN); fclose($lock);
            $ok = $code === 0 && stripos($o, 'idcode') !== false;
            $detect = [
                'ok'     => $ok,
                'idcode' => preg_match('/idcode\s+(\S+)/', $o, $m) ? $m[1] : null,
                'model'  => preg_match('/model\s+(\S+)/', $o, $m) ? $m[1] : null,
                'family' => preg_match('/family\s+(.+)/', $o, $m) ? trim($m[1]) : null,
                'log'    => $ok ? null : clean($o),
            ];
        }
    }
    $up = (float)explode(' ', (string)@file_get_contents('/proc/uptime'))[0];
    $temp = @file_get_contents('/sys/class/thermal/thermal_zone0/temp');
    $ips = preg_split('/\s+/', trim(run(['hostname', '-I'], 3)[1])) ?: [];
    out([
        'host'      => gethostname(),
        'ips'       => array_values(array_filter($ips)),
        'uptime'    => (int)$up,
        'tempC'     => $temp !== false ? round((int)$temp / 1000, 1) : null,
        'loader'    => (function () { foreach (explode(':', getenv('PATH') ?: '/usr/bin:/bin') as $d) if (is_executable("$d/openFPGALoader")) return "$d/openFPGALoader"; return null; })(),
        'cable'     => usbHas('0403', '6010'),   // Nexys Video USB-JTAG (FTDI FT2232)
        'due'       => usbHas('2341', '003e'),   // Arduino Due
        'busy'      => (function () { $l = lockProgrammer(); if ($l) { fclose($l); return false; } return true; })(),
        'detect'    => $detect,
        'loaded'    => readState()['loaded'] ?? null,
        'version'   => version(),
        'update'    => updateStatus(),
    ]);

case 'load':
    if ($method !== 'POST') out(['error' => 'POST required'], 405);
    $name = (string)($_GET['name'] ?? '');
    $game = null;
    foreach (games() as $g) if ($g['file'] === $name && $g['exists']) $game = $g;
    if (!$game) out(['ok' => false, 'error' => 'Unknown or missing bitstream'], 404);
    $lock = lockProgrammer();
    if (!$lock) out(['ok' => false, 'error' => 'The programmer is busy. Try again in a moment.'], 409);
    @unlink(cancelFile());   // a stale request must not stop this new load
    $t0 = microtime(true);
    [$code, $o, $cancelled] = run(['openFPGALoader', '-b', BOARD, __DIR__ . '/bitstreams/' . $game['file']], 90, true);
    @unlink(cancelFile());
    flock($lock, LOCK_UN); fclose($lock);
    $ok = $code === 0 && !$cancelled;
    $s = readState();
    if ($ok) $s['loaded'] = ['title' => $game['title'], 'file' => $game['file'], 'at' => time()];
    else $s['loaded'] = null;   // FPGA is now blank or partly programmed
    writeState($s);
    out(['ok' => $ok, 'cancelled' => $cancelled, 'title' => $game['title'], 'seconds' => round(microtime(true) - $t0, 1), 'log' => clean($o)]);

case 'cancel':
    if ($method !== 'POST') out(['error' => 'POST required'], 405);
    // Only meaningful while a load holds the programmer lock.
    $lock = lockProgrammer();
    if ($lock) { flock($lock, LOCK_UN); fclose($lock); out(['ok' => false, 'error' => 'Nothing is loading']); }
    @touch(cancelFile());
    out(['ok' => true]);

case 'update':
    if ($method !== 'POST') out(['error' => 'POST required'], 405);
    [$code, $o] = run([REPO . '/tools/arcade-update.sh'], 120);
    out(['ok' => $code === 0, 'log' => clean($o), 'version' => version(), 'update' => updateStatus()]);

case 'power':
    if ($method !== 'POST') out(['error' => 'POST required'], 405);
    $do = (string)($_GET['do'] ?? '');
    if (!in_array($do, ['reboot', 'poweroff'], true)) out(['error' => 'bad action'], 400);
    shell_exec("(sleep 2; sudo -n systemctl $do) >/dev/null 2>&1 &");
    out(['ok' => true]);

default:
    out(['error' => 'unknown action'], 404);
}
