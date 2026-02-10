# Bifrost Database Initialization Module
# Handles MariaDB schema setup for MuOnline
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.services.bifrost;
  dbCfg = cfg.database;

  # SQL files from MuEmu
  createDbSql = ../blueprint/MuServer/MySQL/DB/CreateDatabase.sql;
  populateDbSql = ../blueprint/MuServer/MySQL/DB/PoblateDatabase.sql;

  initScript = pkgs.writeShellScript "bifrost-db-init" ''
    set -euo pipefail

    DB_NAME="${dbCfg.name}"
    DB_USER="${dbCfg.user}"
    DB_PASS_FILE="${toString dbCfg.passwordFile}"

    # Check if database already has tables
    TABLE_COUNT=$(${pkgs.mariadb}/bin/mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '$DB_NAME';" 2>/dev/null || echo "0")

    if [ "$TABLE_COUNT" -eq "0" ]; then
      echo "Initializing Bifrost database schema..."

      # Create schema
      echo "Running CreateDatabase.sql..."
      ${pkgs.mariadb}/bin/mysql "$DB_NAME" < ${createDbSql}

      # Populate initial data
      echo "Running PoblateDatabase.sql..."
      ${pkgs.mariadb}/bin/mysql "$DB_NAME" < ${populateDbSql}

      # Set user password if file exists
      if [ -f "$DB_PASS_FILE" ]; then
        DB_PASS=$(cat "$DB_PASS_FILE")
        echo "Setting database user password..."
        ${pkgs.mariadb}/bin/mysql -e "ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS'; FLUSH PRIVILEGES;"
      fi

      echo "Database initialization complete!"
    else
      echo "Database already initialized ($TABLE_COUNT tables found), skipping..."
    fi
  '';
in
{
  config = mkIf cfg.enable {
    # Database initialization service
    systemd.services.bifrost-db-init = {
      description = "Initialize Bifrost MuOnline Database";
      after = [ "mysql.service" ];
      requires = [ "mysql.service" ];
      before = [ "bifrost-dataserver.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "root";
        ExecStart = initScript;
      };
    };

    # Ensure DataServer waits for DB init
    systemd.services.bifrost-dataserver = {
      after = [ "bifrost-db-init.service" ];
      requires = [ "bifrost-db-init.service" ];
    };
  };
}
