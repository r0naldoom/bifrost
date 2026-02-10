#!/usr/bin/env bash
# Bifrost - Initialize Wine prefix for MuEmu 0.97k
set -euo pipefail

WINEPREFIX="${1:-/var/lib/bifrost/.wine}"
export WINEPREFIX
export WINEARCH=win32  # MuEmu is 32-bit

echo "Initializing Wine prefix at: $WINEPREFIX"

# Create prefix
wineboot --init

# Wait for wineserver to finish
wineserver --wait

echo "Installing Visual C++ 2015 Redistributable..."
winetricks -q vcrun2015

# Install fonts (some MuOnline UI elements need them)
echo "Installing core fonts..."
winetricks -q corefonts

# Configure DLL overrides to use MuEmu's bundled DLLs
echo "Configuring DLL overrides..."
wine reg add 'HKEY_CURRENT_USER\Software\Wine\DllOverrides' /v 'mysqlcppconn-9-vs14' /t REG_SZ /d 'native' /f
wine reg add 'HKEY_CURRENT_USER\Software\Wine\DllOverrides' /v 'libcrypto-1_1' /t REG_SZ /d 'native' /f
wine reg add 'HKEY_CURRENT_USER\Software\Wine\DllOverrides' /v 'libssl-1_1' /t REG_SZ /d 'native' /f

# Wait for registry changes to be written
wineserver --wait

echo "Wine prefix initialized successfully!"
echo "WINEPREFIX: $WINEPREFIX"
