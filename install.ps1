# Installation script for ziginit (Windows PowerShell)
# This script installs the ziginit tool to $HOME\.local\bin (or a custom location)

param(
    [string]$Prefix = "$env:USERPROFILE\.local\bin",
    [switch]$Help
)

if ($Help) {
    Write-Host "Usage: .\install.ps1 [-Prefix DIR] [-Help]"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -Prefix DIR    Install to DIR instead of $env:USERPROFILE\.local\bin"
    Write-Host "  -Help          Show this help message"
    exit 0
}

# Error handling
$ErrorActionPreference = "Stop"

Write-Host "Building ziginit..."
zig build

if ($LASTEXITCODE -ne 0) {
    Write-Host "Build failed!" -ForegroundColor Red
    exit 1
}

Write-Host "Installing to $Prefix..."

# Create installation directory if it doesn't exist
if (-not (Test-Path $Prefix)) {
    New-Item -ItemType Directory -Path $Prefix -Force | Out-Null
}

# Copy the executable
Copy-Item "zig-out\bin\ziginit.exe" "$Prefix\" -Force

# Copy templates.json and templates directory
Copy-Item "templates.json" "$Prefix\" -Force
Copy-Item "templates" "$Prefix\" -Recurse -Force

Write-Host ""
Write-Host "✓ Installation complete!" -ForegroundColor Green
Write-Host ""
Write-Host "ziginit has been installed to: $Prefix\ziginit.exe"
Write-Host ""

# Check if install dir is in PATH
$currentPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($currentPath -like "*$Prefix*") {
    Write-Host "You can now run: ziginit --dir myproject --name myapp"
} else {
    Write-Host "NOTE: $Prefix is not in your PATH." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "To add it to your PATH, run this command in an elevated PowerShell:"
    Write-Host ""
    Write-Host "    [Environment]::SetEnvironmentVariable('Path', `"$Prefix;`$([Environment]::GetEnvironmentVariable('Path', 'User'))`", 'User')" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Then restart your terminal."
    Write-Host ""
    Write-Host "Or run directly: $Prefix\ziginit.exe --dir myproject --name myapp"
}
