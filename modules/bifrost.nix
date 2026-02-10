# Bifrost NixOS Module
# MuOnline 0.97k Server via Wine
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.services.bifrost;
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
    ports = {
      connectServer = mkOption {
        type = types.port;
        default = 44405;
        description = "ConnectServer port";
      };

      gameServer = mkOption {
        type = types.port;
        default = 55901;
        description = "GameServer port";
      };

      joinServer = mkOption {
        type = types.port;
        default = 55970;
        description = "JoinServer port";
      };

      dataServer = mkOption {
        type = types.port;
        default = 55960;
        description = "DataServer port";
      };
    };

    # Database
    database = {
      host = mkOption {
        type = types.str;
        default = "localhost";
      };

      name = mkOption {
        type = types.str;
        default = "muonline";
      };

      user = mkOption {
        type = types.str;
        default = "muonline";
      };

      passwordFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "Path to file containing database password";
      };
    };
  };

  config = mkIf cfg.enable {
    # Install Wine
    environment.systemPackages = with pkgs; [
      wineWowPackages.stable
      winetricks
    ];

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
    networking.firewall.allowedTCPPorts = with cfg.ports; [
      connectServer
      gameServer
      joinServer
      dataServer
    ];

    # Data directory
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0755 root root -"
    ];

    # TODO: Systemd services for each server component
    # systemd.services.bifrost-connect = { ... };
    # systemd.services.bifrost-game = { ... };
    # systemd.services.bifrost-join = { ... };
    # systemd.services.bifrost-data = { ... };
  };
}
