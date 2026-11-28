<?php

use App\Http\Controllers\BookController;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::redirect('/', '/books');
Route::resource('books', BookController::class);

// Endpoint kiểm tra sức khỏe Cụm HA & Database (Đồ án Cuối Kỳ - Proxmox 2026)
Route::get('/health', function () {
    $dbStatus = 'disconnected';
    try {
        DB::connection()->getPdo();
        $dbStatus = 'connected (' . config('database.default') . ')';
    } catch (\Throwable $e) {
        $dbStatus = 'error: ' . $e->getMessage();
    }

    return response()->json([
        'status'    => str_starts_with($dbStatus, 'connected') ? 'healthy' : 'degraded',
        'project'   => 'Bookstore Private Cloud HA (Proxmox 2026)',
        'web_node'  => gethostname(),
        'database'  => $dbStatus,
        'php'       => PHP_VERSION,
        'timestamp' => now()->toIso8601String(),
    ], str_starts_with($dbStatus, 'connected') ? 200 : 503);
});
