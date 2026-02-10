# Bifrost

**Declarative MuOnline 0.97k Server on Linux**

Run MuOnline private servers without Windows. Configure once, deploy anywhere.

## Why Bifrost?

| Traditional Setup | Bifrost |
|-------------------|---------|
| Windows Server license | Linux (free) |
| Edit .ini files manually | `services.bifrost.rates.exp = 200;` |
| Manual backups | `git push` (everything is code) |
| "Works on my machine" | Same config = same server |
| Reinstall everything on crash | `podman-compose up -d` |

## Features

- **Zero Windows** - Runs via Wine on Linux
- **Declarative** - NixOS module configures everything
- **Reproducible** - Same flake = identical server anywhere
- **Isolated** - Podman container, clean system
- **Versioned** - Git tracks all configuration

## Quick Start

### Option 1: Podman (Recommended)

```bash
git clone https://github.com/your-user/bifrost
cd bifrost/containers

# Configure
cp .env.example .env
vim .env  # Set your passwords

# Add your MuServer files
cp -r /path/to/MuServer ../blueprint/

# Run
podman-compose up -d
```

### Option 2: NixOS Module

```nix
# flake.nix
{
  inputs.bifrost.url = "github:your-user/bifrost";

  outputs = { nixpkgs, bifrost, ... }: {
    nixosConfigurations.my-server = nixpkgs.lib.nixosSystem {
      modules = [
        bifrost.nixosModules.default
        {
          services.bifrost = {
            enable = true;
            serverFiles = ./MuServer;
            database.passwordFile = "/run/secrets/db-pass";

            rates = {
              experience = 100;
              drop = 50;
              zen = 100;
            };

            ports = {
              connectServer = 44405;
              gameServer = 55901;
            };
          };
        }
      ];
    };
  };
}
```

Then deploy:

```bash
nixos-rebuild switch --flake .#my-server
```

## What Gets Configured

When you enable Bifrost, NixOS automatically sets up:

- **Firewall** - Opens required ports (44405, 55901, 55990, 55980, 55601/udp)
- **MariaDB** - Database with MuOnline schema
- **System User** - Dedicated `bifrost` user
- **Wine Prefix** - Configured with vcrun2015 and required DLLs
- **Systemd Services** - All 4 servers with proper startup order

```
MariaDB → DataServer → JoinServer → ConnectServer → GameServer
```

## Configuration Options

```nix
services.bifrost = {
  enable = true;

  # Server files location
  serverFiles = ./MuServer;

  # Server identity
  serverName = "My Server";

  # Game rates
  rates = {
    experience = 100;  # 1x
    drop = 50;
    zen = 100;
  };

  # Network
  network.bindAddress = "0.0.0.0";
  ports = {
    connectServer = 44405;
    connectServerUdp = 55601;
    joinServer = 55990;
    dataServer = 55980;
    gameServer = 55901;
  };

  # Database
  database = {
    host = "127.0.0.1";
    port = 3306;
    name = "MuOnline97";
    user = "muonline";
    passwordFile = "/run/secrets/db-password";
  };
};
```

## Ports

| Service | Port | Protocol | Description |
|---------|------|----------|-------------|
| ConnectServer | 44405 | TCP | Client connection |
| ConnectServer | 55601 | UDP | Inter-server |
| JoinServer | 55990 | TCP | Authentication |
| DataServer | 55980 | TCP | Database proxy |
| GameServer | 55901 | TCP | Game logic |

## Project Structure

```
bifrost/
├── flake.nix              # Entry point
├── modules/
│   ├── bifrost.nix        # Main NixOS module
│   └── database.nix       # MariaDB initialization
├── configs/templates/     # .ini templates
├── scripts/
│   └── init-wineprefix.sh # Wine setup
├── containers/
│   ├── compose.yml        # Podman compose
│   └── Containerfile      # NixOS container
└── blueprint/             # MuServer files (gitignored)
```

## Requirements

- **MuEmu 0.97k files** - Server executables (not included)
- **NixOS** or **Podman** - For deployment
- **x86_64 Linux** - Wine requirement

## Development

```bash
# Enter dev shell
nix develop

# Initialize Wine
./scripts/init-wineprefix.sh $PWD/.wine

# Test servers manually
cd blueprint/MuServer/ConnectServer
wine ConnectServer.exe
```

## Based On

- [MuEmu 0.97k (kayito fork)](https://github.com/kayito/MuEmu-0.97k) - Server emulator
- Wine - Windows compatibility layer
- NixOS - Declarative Linux distribution

## Contributing

Contributions welcome! This is a community project.

1. Fork the repository
2. Create your feature branch
3. Submit a pull request

## License

MIT

---

**Bifrost** - *The bridge between Windows servers and Linux freedom*
