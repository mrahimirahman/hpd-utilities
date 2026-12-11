@echo off
rem Dipanggil oleh START-HPD.bat (JAVA_EXE dan APP dah diset). Jangan run terus.
setlocal
cd /d "%APP%"

rem Load config DB dll. dari .env sebagai environment variable (Spring Boot baca SPRING_DATASOURCE_URL dsb.)
for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%APP%\hpd-utilities-backend.env") do set "%%A=%%B"

rem Backend dengar localhost sahaja; trafik luar masuk ikut nginx port 8081
set "SERVER_ADDRESS=127.0.0.1"
set "SERVER_PORT=8080"

"%JAVA_EXE%" -Dfile.encoding=UTF-8 ^
  --add-opens java.base/java.lang=ALL-UNNAMED ^
  --add-opens java.base/java.util=ALL-UNNAMED ^
  --add-opens java.base/java.io=ALL-UNNAMED ^
  -jar "%APP%\app.jar" >> "%APP%\logs\backend.log" 2>&1
