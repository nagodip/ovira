Write-Host "===== PYTHON 3.10 ====="
py -3.10 -c "import sys; print(sys.executable); print(sys.version)"

Write-Host "`n===== PYTHON 3.11 ====="
py -3.11 -c "import sys; print(sys.executable); print(sys.version)"

Write-Host "`n===== NODE TEST ====="
node -e "console.log('Node.js is working!')"

Write-Host "`n===== NPM TEST ====="
npm exec --yes cowsay -- "Node is working!"
