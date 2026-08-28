<?php

$configCache = dirname(__DIR__).'/bootstrap/cache/config.php';
if (is_file($configCache)) {
    unlink($configCache);
}

putenv('APP_ENV=testing');
putenv('DB_CONNECTION=sqlite');
putenv('DB_DATABASE=:memory:');
$_ENV['APP_ENV'] = $_SERVER['APP_ENV'] = 'testing';
$_ENV['DB_CONNECTION'] = $_SERVER['DB_CONNECTION'] = 'sqlite';
$_ENV['DB_DATABASE'] = $_SERVER['DB_DATABASE'] = ':memory:';

require dirname(__DIR__).'/vendor/autoload.php';
