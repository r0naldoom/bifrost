#!/bin/bash
set -e

echo "=== Bifrost MuOnline Server ==="

# Default values
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-MuOnline97}"
DB_USER="${DB_USER:-muonline}"
DB_PASSWORD="${DB_PASSWORD:-changeme}"
GLOBAL_PASSWORD="${GLOBAL_PASSWORD:-BifrostSecure2024}"
BIND_ADDRESS="${BIND_ADDRESS:-0.0.0.0}"

# Directories
MUSERVER="/opt/muserver"
DATADIR="/var/lib/bifrost"

# Copy server files if not present
setup_server_files() {
    echo "[*] Setting up server files..."

    for dir in "MySQL/DataServer" "MySQL/JoinServer" "ConnectServer" "GameServer"; do
        if [ ! -d "$DATADIR/$dir" ]; then
            mkdir -p "$DATADIR/$dir"
            cp -r "$MUSERVER/$dir/"* "$DATADIR/$dir/" 2>/dev/null || true
        fi
    done

    # Copy Data directory
    if [ ! -d "$DATADIR/Data" ]; then
        cp -r "$MUSERVER/Data" "$DATADIR/" 2>/dev/null || true
    fi
}

# Generate config files
generate_configs() {
    echo "[*] Generating configuration files..."

    # DataServer.ini
    cat > "$DATADIR/MySQL/DataServer/DataServer.ini" <<EOF
[DataBaseInfo]
DataBaseHost=tcp://${DB_HOST}
DataBasePort=${DB_PORT}
DataBaseUser=${DB_USER}
DataBasePass=${DB_PASSWORD}
DataBaseName=${DB_NAME}

[DataServerInfo]
DS_TCP_Port=55980

[Syntax]
EnableSpecialCharacters=1

[Log]
LOG=1
LOG_QUERY=0
EOF

    # JoinServer.ini
    cat > "$DATADIR/MySQL/JoinServer/JoinServer.ini" <<EOF
[DataBaseInfo]
DataBaseHost=tcp://${DB_HOST}
DataBasePort=${DB_PORT}
DataBaseUser=${DB_USER}
DataBasePass=${DB_PASSWORD}
DataBaseName=${DB_NAME}

[JoinServerInfo]
JS_TCP_Port=55990

ConnectServerAddress=${BIND_ADDRESS}
ConnectServerUDPPort=55601

[AccountInfo]
CaseSensitive=1
MD5Encryption=0
GlobalPassword=${GLOBAL_PASSWORD}

[Log]
LOG=1
LOG_ACCOUNT=1
LOG_QUERY=0
EOF

    # ConnectServer.ini
    cat > "$DATADIR/ConnectServer/ConnectServer.ini" <<EOF
[ConnectServerInfo]
ConnectServerPortTCP=44405
ConnectServerPortUDP=55601
MaxIpConnection=10

[Log]
LOG=1
EOF
}

# Wait for database
wait_for_db() {
    echo "[*] Waiting for database..."
    for i in $(seq 1 30); do
        if nc -z "$DB_HOST" "$DB_PORT" 2>/dev/null; then
            echo "[+] Database is ready!"
            return 0
        fi
        echo "    Attempt $i/30..."
        sleep 2
    done
    echo "[!] Database not available after 60 seconds"
    exit 1
}

# Start virtual display
start_xvfb() {
    echo "[*] Starting virtual display..."
    Xvfb :99 -screen 0 1024x768x24 &
    export DISPLAY=:99
    sleep 2
}

# Start servers
start_servers() {
    echo "[*] Starting servers..."

    cd "$DATADIR/MySQL/DataServer"
    echo "    Starting DataServer..."
    wine DataServer.exe &
    sleep 5

    cd "$DATADIR/MySQL/JoinServer"
    echo "    Starting JoinServer..."
    wine JoinServer.exe &
    sleep 3

    cd "$DATADIR/ConnectServer"
    echo "    Starting ConnectServer..."
    wine ConnectServer.exe &
    sleep 3

    cd "$DATADIR/GameServer"
    echo "    Starting GameServer..."
    wine GameServer.exe &

    echo "[+] All servers started!"
}

# Main
main() {
    setup_server_files
    generate_configs
    wait_for_db
    start_xvfb
    start_servers

    echo ""
    echo "=== Bifrost is running ==="
    echo "  ConnectServer: 44405 (TCP), 55601 (UDP)"
    echo "  JoinServer:    55990"
    echo "  DataServer:    55980"
    echo "  GameServer:    55901"
    echo ""

    # Keep container running
    wait
}

main "$@"
