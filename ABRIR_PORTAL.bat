@echo off
title Portal local de Recetas
start "API Recetas" cmd /k "cd /d C:\Users\Eze\Desktop\recetas\recetas-api && C:\php\php.exe artisan serve --host=0.0.0.0 --port=8000"
timeout /t 2 /nobreak >nul
start "Servidor Portal Recetas" cmd /k "cd /d C:\Users\Eze\Desktop\recetas\recetas-admin && npm run dev"
timeout /t 5 /nobreak >nul
start "" http://localhost:3000
