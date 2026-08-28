@echo off
title App Recetas Android
start "" "C:\Program Files\Android\Android Studio\bin\studio64.exe" "C:\Users\Eze\Desktop\recetas\recetas-mobile"
flutter emulators --launch Pixel_7_API_35
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" kill-server
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" start-server
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" wait-for-device
start "App Recetas" cmd /k "cd /d C:\Users\Eze\Desktop\recetas\recetas-mobile && flutter run -d emulator-5554"
