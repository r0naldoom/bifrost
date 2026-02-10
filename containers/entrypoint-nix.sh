#!/usr/bin/env bash
set -e

echo "=== Bifrost MuOnline Server (NixOS) ==="

# Environment
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-MuOnline97}"
DB_USER="${DB_USER:-muonline}"
DB_PASSWORD="${DB_PASSWORD:-changeme}"

MUSERVER="${MUSERVER:-/opt/muserver}"
DATADIR="/var/lib/bifrost"

# Enter nix environment
exec nix develop --command bash -c '
set -e

echo "[*] Setting up server files..."
for dir in "MySQL/DataServer" "MySQL/JoinServer" "ConnectServer" "GameServer"; do
    if [ ! -d "'$DATADIR'/$dir" ]; then
        mkdir -p "'$DATADIR'/$dir"
        cp -r "'$MUSERVER'/$dir/"* "'$DATADIR'/$dir/" 2>/dev/null || true
    fi
done

[ ! -d "'$DATADIR'/Data" ] && cp -r "'$MUSERVER'/Data" "'$DATADIR'/" 2>/dev/null || true

echo "[*] Generating configs..."
cat > "'$DATADIR'/MySQL/DataServer/DataServer.ini" <<EOF
[DataBaseInfo]
DataBaseHost=tcp://'$DB_HOST'
DataBasePort='$DB_PORT'
DataBaseUser='$DB_USER'
DataBasePass='$DB_PASSWORD'
DataBaseName='$DB_NAME'

[DataServerInfo]
DS_TCP_Port=55980

[Syntax]
EnableSpecialCharacters=1

[Log]
LOG=1
LOG_QUERY=0
EOF

cat > "'$DATADIR'/MySQL/JoinServer/JoinServer.ini" <<EOF
[DataBaseInfo]
DataBaseHost=tcp://'$DB_HOST'
DataBasePort='$DB_PORT'
DataBaseUser='$DB_USER'
DataBasePass='$DB_PASSWORD'
DataBaseName='$DB_NAME'

[JoinServerInfo]
JS_TCP_Port=55990
ConnectServerAddress=0.0.0.0
ConnectServerUDPPort=55601

[AccountInfo]
CaseSensitive=1
MD5Encryption=0
GlobalPassword=BifrostSecure

[Log]
LOG=1
LOG_ACCOUNT=1
LOG_QUERY=0
EOF

cat > "'$DATADIR'/ConnectServer/ConnectServer.ini" <<EOF
[ConnectServerInfo]
ConnectServerPortTCP=44405
ConnectServerPortUDP=55601
MaxIpConnection=10

[Log]
LOG=1
EOF

echo "[*] Initializing Wine prefix..."
export WINEPREFIX="'$DATADIR'/.wine"
export WINEARCH=win32
export WINEDEBUG=-all

if [ ! -d "$WINEPREFIX" ]; then
    ./scripts/init-wineprefix.sh "$WINEPREFIX"
fi

echo "[*] Starting Xvfb..."
Xvfb :99 -screen 0 1024x768x24 &
export DISPLAY=:99
sleep 2

echo "[*] Waiting for database..."
for i in $(seq 1 30); do
    nc -z "'$DB_HOST'" "'$DB_PORT'" 2>/dev/null && break
    echo "    Attempt $i/30..."
    sleep 2
done

echo "[*] Starting servers..."
cd "'$DATADIR'/MySQL/DataServer" && wine DataServer.exe &
sleep 5
cd "'$DATADIR'/MySQL/JoinServer" && wine JoinServer.exe &
sleep 3
cd "'$DATADIR'/ConnectServer" && wine ConnectServer.exe &
sleep 3
cd "'$DATADIR'/GameServer" && wine GameServer.exe &

echo ""
echo "=== Bifrost running ==="
echo "  ConnectServer: 44405/tcp, 55601/udp"
echo "  JoinServer:    55990/tcp"
echo "  DataServer:    55980/tcp"
echo "  GameServer:    55901/tcp"
echo ""

wait
'
