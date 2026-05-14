@echo off
REM Test Script for Enhanced Security Monitoring
REM This script tests the AI Diagnostics implementations

echo ============================================
echo Testing Enhanced Security Monitoring
echo ============================================
echo.

echo [TEST 1] Testing Failed Authentication Tracking
echo ------------------------------------------------
echo Sending 5 failed login attempts to trigger IP blocking...
echo.

FOR /L %%i IN (1,1,5) DO (
    echo Attempt %%i of 5...
    curl -X POST http://localhost:8080/api/auth/login ^
         -H "Content-Type: application/json" ^
         -d "{\"username\":\"testuser\",\"password\":\"wrongpassword\"}" ^
         -w "\nHTTP Status: %%{http_code}\n" ^
         -s -o nul
    timeout /t 2 /nobreak >nul
    echo.
)

echo.
echo [TEST 2] Testing Critical Action Logging (DELETE)
echo --------------------------------------------------
echo Performing DELETE operation to test critical action logging...
echo.

curl -X DELETE http://localhost:8080/api/documents/test123 ^
     -H "Authorization: Bearer dummy_token" ^
     -w "\nHTTP Status: %%{http_code}\n" ^
     -s -o nul

echo.
echo [TEST 3] Testing Unusual Activity Detection (403)
echo --------------------------------------------------
echo Attempting unauthorized access to admin endpoint...
echo.

curl -X GET http://localhost:8080/api/admin/users ^
     -w "\nHTTP Status: %%{http_code}\n" ^
     -s -o nul

echo.
echo [TEST 4] Testing Unusual Activity Detection (404)
echo --------------------------------------------------
echo Accessing non-existent endpoint to trigger 404 logging...
echo.

curl -X GET http://localhost:8080/api/nonexistent/endpoint ^
     -w "\nHTTP Status: %%{http_code}\n" ^
     -s -o nul

echo.
echo ============================================
echo Test Complete!
echo ============================================
echo.
echo Check the application logs for:
echo   - 🚨 FAILED AUTH ATTEMPT messages
echo   - 🛑 SECURITY ALERT: IP BLOCKED message
echo   - 🔒 CRITICAL ACTION DETECTED messages
echo   - ⚠️ DESTRUCTIVE OPERATION messages
echo   - 🚫 UNAUTHORIZED ACCESS ATTEMPT messages
echo   - ⚠️ UNUSUAL ACTIVITY messages (404 patterns)
echo.
echo Also check for automated monitoring logs:
echo   - ✅ Memory usage healthy (every 5 minutes)
echo   - 📊 System Status updates
echo   - 🛡️ Security audit logs (every 10 minutes)
echo.
pause
