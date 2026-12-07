@echo off
setlocal
cd /d "%~dp0"
if not exist "QuantumX.exe" (
  echo QuantumX.exe was not found in this folder.
  pause
  exit /b 1
)
if not exist "quantumx.json" (
  if not exist "quantumx.json.example" (
    echo quantumx.json.example was not found in this folder.
    pause
    exit /b 1
  )
  copy /Y "quantumx.json.example" "quantumx.json" >nul
  echo Created quantumx.json from quantumx.json.example.
  echo Edit it and replace YOUR_Q512_ADDRESS with your Q512 wallet address, then start again.
  notepad quantumx.json
  pause
  exit /b 0
)
QuantumX.exe -c quantumx.json %*
if errorlevel 1 pause
endlocal
