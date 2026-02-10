# Bifrost NixOS Module
# MuOnline 0.97k Server via Wine
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.services.bifrost;

  # Generate config files from templates
  dataServerIni = pkgs.substituteAll {
    src = ../configs/templates/DataServer.ini.template;
    dbHost = cfg.database.host;
    dbPort = toString cfg.database.port;
    dbUser = cfg.database.user;
    dbPass = "__DB_PASS__";  # Replaced at runtime
    dbName = cfg.database.name;
    dsPort = toString cfg.ports.dataServer;
  };

  joinServerIni = pkgs.substituteAll {
    src = ../configs/templates/JoinServer.ini.template;
    dbHost = cfg.database.host;
    dbPort = toString cfg.database.port;
    dbUser = cfg.database.user;
    dbPass = "__DB_PASS__";  # Replaced at runtime
    dbName = cfg.database.name;
    jsPort = toString cfg.ports.joinServer;
    csAddress = cfg.network.bindAddress;
    csUdpPort = toString cfg.ports.connectServerUdp;
    globalPassword = cfg.security.globalPassword;
  };

  connectServerIni = pkgs.substituteAll {
    src = ../configs/templates/ConnectServer.ini.template;
    csTcpPort = toString cfg.ports.connectServer;
    csUdpPort = toString cfg.ports.connectServerUdp;
    maxIpConnection = toString cfg.network.maxIpConnection;
  };

  # Common Wine environment
  wineEnv = {
    WINEPREFIX = "${cfg.dataDir}/.wine";
    WINEARCH = "win32";
    WINEDEBUG = "-all";
    DISPLAY = ":99";  # Virtual display for headless
  };

  # Script to prepare config with runtime secrets
  prepareConfig = name: template: pkgs.writeShellScript "prepare-${name}" ''
    if [ -f "${cfg.database.passwordFile}" ]; then
      DB_PASS=$(cat "${cfg.database.passwordFile}")
    else
      DB_PASS="changeme"
      echo "Warning: No password file found, using default password"
    fi
    ${pkgs.gnused}/bin/sed "s/__DB_PASS__/$DB_PASS/g" "${template}" > "${name}"
  '';
in
{
  options.services.bifrost = {
    enable = mkEnableOption "Bifrost MuOnline Server";

    serverName = mkOption {
      type = types.str;
      default = "Bifrost";
      description = "Server name displayed in-game";
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/bifrost";
      description = "Directory for server files";
    };

    serverFiles = mkOption {
      type = types.path;
      description = "Path to MuServer files (MuServer directory from MuEmu)";
    };

    # Rates
    rates = {
      experience = mkOption {
        type = types.int;
        default = 100;
        description = "Experience rate multiplier";
      };

      drop = mkOption {
        type = types.int;
        default = 50;
        description = "Drop rate multiplier";
      };

      zen = mkOption {
        type = types.int;
        default = 100;
        description = "Zen (gold) rate multiplier";
      };
    };

    # Network
    network = {
      bindAddress = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address to bind servers to";
      };

      maxIpConnection = mkOption {
        type = types.int;
        default = 10;
        description = "Maximum connections per IP";
      };
    };

    ports = {
      connectServer = mkOption {
        type = types.port;
        default = 44405;
        description = "ConnectServer TCP port (client connects here)";
      };

      connectServerUdp = mkOption {
        type = types.port;
        default = 55601;
        description = "ConnectServer UDP port (inter-server communication)";
      };

      gameServer = mkOption {
        type = types.port;
        default = 55901;
        description = "GameServer port";
      };

      joinServer = mkOption {
        type = types.port;
        default = 55990;
        description = "JoinServer port";
      };

      dataServer = mkOption {
        type = types.port;
        default = 55980;
        description = "DataServer port";
      };
    };

    # Database
    database = {
      host = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Database host";
      };

      port = mkOption {
        type = types.port;
        default = 3306;
        description = "Database port";
      };

      name = mkOption {
        type = types.str;
        default = "MuOnline97";
        description = "Database name";
      };

      user = mkOption {
        type = types.str;
        default = "muonline";
        description = "Database user";
      };

      passwordFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "Path to file containing database password";
      };
    };

    # Security
    security = {
      globalPassword = mkOption {
        type = types.str;
        default = "BifrostSecure2024";
        description = "Global password for inter-server communication";
      };
    };
  };

  config = mkIf cfg.enable {
    # Assertions
    assertions = [
      {
        assertion = cfg.database.passwordFile != null;
        message = "services.bifrost.database.passwordFile must be set";
      }
    ];

    # Install Wine and tools
    environment.systemPackages = with pkgs; [
      wineWowPackages.stable
      winetricks
      xvfb-run  # For headless Wine
    ];

    # Create bifrost user
    users.users.bifrost = {
      isSystemUser = true;
      group = "bifrost";
      home = cfg.dataDir;
      description = "Bifrost MuOnline Server";
    };
    users.groups.bifrost = {};

    # MariaDB
    services.mysql = {
      enable = true;
      package = pkgs.mariadb;
      ensureDatabases = [ cfg.database.name ];
      ensureUsers = [{
        name = cfg.database.user;
        ensurePermissions = {
          "${cfg.database.name}.*" = "ALL PRIVILEGES";
        };
      }];
    };

    # Firewall
    networking.firewall = {
      allowedTCPPorts = with cfg.ports; [
        connectServer
        gameServer
        joinServer
        dataServer
      ];
      allowedUDPPorts = [ cfg.ports.connectServerUdp ];
    };

    # Directory structure
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/.wine 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/logs 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/MySQL 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/MySQL/DataServer 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/MySQL/JoinServer 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/ConnectServer 0750 bifrost bifrost -"
      "d ${cfg.dataDir}/GameServer 0750 bifrost bifrost -"
    ];

    # Virtual display for headless Wine
    systemd.services.bifrost-xvfb = {
      description = "Virtual display for Bifrost";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "simple";
        User = "bifrost";
        Group = "bifrost";
        ExecStart = "${pkgs.xvfb-run}/bin/Xvfb :99 -screen 0 1024x768x24";
        Restart = "always";
      };
    };

    # DataServer
    systemd.services.bifrost-dataserver = {
      description = "Bifrost MuOnline DataServer";
      after = [ "mysql.service" "bifrost-xvfb.service" "network.target" ];
      requires = [ "mysql.service" "bifrost-xvfb.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "bifrost";
        Group = "bifrost";
        WorkingDirectory = "${cfg.dataDir}/MySQL/DataServer";
        ExecStartPre = [
          # Copy server files if not present
          "+${pkgs.writeShellScript "setup-dataserver" ''
            if [ ! -f "${cfg.dataDir}/MySQL/DataServer/DataServer.exe" ]; then
              cp -r ${cfg.serverFiles}/MySQL/DataServer/* ${cfg.dataDir}/MySQL/DataServer/
              chown -R bifrost:bifrost ${cfg.dataDir}/MySQL/DataServer
            fi
          ''}"
          # Generate config with secrets
          "${prepareConfig "DataServer.ini" dataServerIni}"
        ];
        ExecStart = "${pkgs.wineWowPackages.stable}/bin/wine DataServer.exe";
        Restart = "on-failure";
        RestartSec = "10s";
        PrivateTmp = true;
      };

      environment = wineEnv;
    };

    # JoinServer
    systemd.services.bifrost-joinserver = {
      description = "Bifrost MuOnline JoinServer";
      after = [ "bifrost-dataserver.service" ];
      requires = [ "bifrost-dataserver.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "bifrost";
        Group = "bifrost";
        WorkingDirectory = "${cfg.dataDir}/MySQL/JoinServer";
        ExecStartPre = [
          "+${pkgs.writeShellScript "setup-joinserver" ''
            if [ ! -f "${cfg.dataDir}/MySQL/JoinServer/JoinServer.exe" ]; then
              cp -r ${cfg.serverFiles}/MySQL/JoinServer/* ${cfg.dataDir}/MySQL/JoinServer/
              chown -R bifrost:bifrost ${cfg.dataDir}/MySQL/JoinServer
            fi
          ''}"
          "${prepareConfig "JoinServer.ini" joinServerIni}"
        ];
        ExecStart = "${pkgs.wineWowPackages.stable}/bin/wine JoinServer.exe";
        Restart = "on-failure";
        RestartSec = "10s";
        PrivateTmp = true;
      };

      environment = wineEnv;
    };

    # ConnectServer
    systemd.services.bifrost-connectserver = {
      description = "Bifrost MuOnline ConnectServer";
      after = [ "bifrost-dataserver.service" ];
      requires = [ "bifrost-dataserver.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "bifrost";
        Group = "bifrost";
        WorkingDirectory = "${cfg.dataDir}/ConnectServer";
        ExecStartPre = [
          "+${pkgs.writeShellScript "setup-connectserver" ''
            if [ ! -f "${cfg.dataDir}/ConnectServer/ConnectServer.exe" ]; then
              cp -r ${cfg.serverFiles}/ConnectServer/* ${cfg.dataDir}/ConnectServer/
              chown -R bifrost:bifrost ${cfg.dataDir}/ConnectServer
            fi
          ''}"
          "${pkgs.coreutils}/bin/cp ${connectServerIni} ConnectServer.ini"
        ];
        ExecStart = "${pkgs.wineWowPackages.stable}/bin/wine ConnectServer.exe";
        Restart = "on-failure";
        RestartSec = "10s";
        PrivateTmp = true;
      };

      environment = wineEnv;
    };

    # GameServer
    systemd.services.bifrost-gameserver = {
      description = "Bifrost MuOnline GameServer";
      after = [ "bifrost-joinserver.service" "bifrost-connectserver.service" ];
      requires = [ "bifrost-joinserver.service" "bifrost-connectserver.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "bifrost";
        Group = "bifrost";
        WorkingDirectory = "${cfg.dataDir}/GameServer";
        ExecStartPre = [
          "+${pkgs.writeShellScript "setup-gameserver" ''
            if [ ! -f "${cfg.dataDir}/GameServer/GameServer.exe" ]; then
              cp -r ${cfg.serverFiles}/GameServer/* ${cfg.dataDir}/GameServer/
              cp -r ${cfg.serverFiles}/Data ${cfg.dataDir}/
              chown -R bifrost:bifrost ${cfg.dataDir}/GameServer ${cfg.dataDir}/Data
            fi
          ''}"
        ];
        ExecStart = "${pkgs.wineWowPackages.stable}/bin/wine GameServer.exe";
        Restart = "on-failure";
        RestartSec = "10s";
        PrivateTmp = true;
      };

      environment = wineEnv;
    };

    # Target to manage all services together
    systemd.targets.bifrost = {
      description = "Bifrost MuOnline Server";
      wantedBy = [ "multi-user.target" ];
      wants = [
        "bifrost-xvfb.service"
        "bifrost-dataserver.service"
        "bifrost-joinserver.service"
        "bifrost-connectserver.service"
        "bifrost-gameserver.service"
      ];
    };
  };
}
