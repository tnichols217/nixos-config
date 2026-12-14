{ pkgs, inputs, addresses, ... }:
let
  # Kept stable so the bind-mounted data directory always has the same owner.
  minecraftUid = 980;
  minecraftGid = 980;
in
{
  containers.minecraft = {
    autoStart = true;
    privateNetwork = true;
    hostAddress = "10.233.0.1";
    localAddress = "10.233.0.2";

    bindMounts."/var/lib/minecraft" = {
      hostPath = "/var/lib/minecraft";
      isReadOnly = false;
    };

    config =
      { pkgs, ... }:
      let
        viaVersion = pkgs.fetchurl {
          name = "ViaVersion.jar";
          url = "https://cdn.modrinth.com/data/P1OZGk5p/versions/MBRBVfoZ/ViaVersion-5.12.3.jar";
          hash = "sha256-jexrYsfsTzVeWRdfyOrrglcZro0whyNhcJfcqrcHNTE=";
        };
        viaBackwards = pkgs.fetchurl {
          name = "ViaBackwards.jar";
          url = "https://cdn.modrinth.com/data/NpvuJQoq/versions/Z5xofDU6/ViaBackwards-5.12.3.jar";
          hash = "sha256-gaHvSVZ/drpK1D90iQgLxYDj/PPZYBt+hSgg7Uts7Mc=";
        };
        geyser = pkgs.fetchurl {
          name = "Geyser-Velocity.jar";
          url = "https://download.geysermc.org/v2/projects/geyser/versions/2.12.2/builds/1332/downloads/velocity";
          hash = "sha256-0KIMOMy4HMMCJJ57/OVh1XcbaFJ3DTDb1pi+iGsyWoA=";
        };

        ambassador = pkgs.fetchurl {
          name = "Ambassador.jar";
          url = "https://cdn.modrinth.com/data/cOj6YqJM/versions/YeQbhgna/Ambassador-Velocity-1.4.5-all.jar";
          hash = "sha256-fFemScOUhnLL7zWjuqj3OwRqxQnqj/pu4wCIkNNvLBc=";
        };

        simpleReconnect = pkgs.fetchurl {
          name = "SimpleReconnect.jar";
          url = "https://cdn.modrinth.com/data/6ctLGR4Q/versions/qcFMObz9/SimpleReconnect-1.1.0.jar";
          hash = "sha256-lpGfiPBRwuQ0tufgLJBeykWhe3vcXIzueOA4vtkD3Zk=";
        };

        velocityRcon = pkgs.fetchurl {
          name = "velocity-rcon.jar";
          url = "https://cdn.modrinth.com/data/dNEoLOyo/versions/k4qGGd7e/velocity-rcon4.0.0.jar";
          hash = "sha256-dXcExg30HKaY92aL5RP8qjygW/Xn3Ukzuy2R5QLM7/I=";
        };

        vanillaTweaks = import ./minecraft/vanilla-tweaks.nix { inherit pkgs; };

        jvmOpts = "-Xms2G -Xmx4G -XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:+AlwaysPreTouch";

        # Base configuration carried over from the old nix-minecraft-server
        # repo. Spigot generates the remaining defaults on first start.
        baseServerProperties = {
          "enable-jmx-monitoring" = false;
          "rcon.port" = 25575;
          "level-seed" = 420;
          "gamemode" = "survival";
          "enable-command-block" = false;
          "enable-query" = false;
          "generator-settings" = "{}";
          "enforce-secure-profile" = false;
          "level-name" = "world";
          "motd" = "Deez";
          "query.port" = 25565;
          "pvp" = true;
          "generate-structures" = true;
          "max-chained-neighbor-updates" = 1000000;
          "difficulty" = "hard";
          "network-compression-threshold" = 256;
          "max-tick-time" = 60000;
          "require-resource-pack" = false;
          "use-native-transport" = true;
          "max-players" = 20;
          "online-mode" = false;
          "enable-status" = true;
          "allow-flight" = false;
          "initial-disabled-packs" = "";
          "broadcast-rcon-to-ops" = true;
          "view-distance" = 10;
          "server-ip" = "127.0.0.1";
          "resource-pack-prompt" = "";
          "allow-nether" = true;
          "server-port" = 25565;
          "enable-rcon" = true;
          "rcon.password" = "@rconPassword@";
          "sync-chunk-writes" = true;
          "op-permission-level" = 4;
          "prevent-proxy-connections" = false;
          "hide-online-players" = false;
          "resource-pack" = "";
          "entity-broadcast-range-percentage" = 100;
          "simulation-distance" = 10;
          "player-idle-timeout" = 0;
          "debug" = false;
          "force-gamemode" = false;
          "rate-limit" = 0;
          "hardcore" = false;
          "white-list" = false;
          "broadcast-console-to-ops" = true;
          "spawn-npcs" = true;
          "spawn-animals" = true;
          "function-permission-level" = 2;
          "initial-enabled-packs" = "vanilla";
          "level-type" = "minecraft\\:normal";
          "text-filtering-config" = "";
          "spawn-monsters" = true;
          "enforce-whitelist" = false;
          "spawn-protection" = 16;
          "resource-pack-sha1" = "";
          "max-world-size" = 29999984;
        };

        baseBukkit = {
          settings = {
            allow-end = true;
            warn-on-overload = true;
            permissions-file = "permissions.yml";
            update-folder = "update";
            plugin-profiling = "false";
            connection-throttle = -1;
            query-plugins = true;
            deprecated-verbose = "default";
            shutdown-message = "Server closed";
            minimum-api = "none";
            use-map-color-cache = true;
          };
          spawn-limits = {
            monsters = 70;
            animals = 10;
            water-animals = 5;
            water-ambient = 20;
            water-underground-creature = 5;
            axolotls = 5;
            ambient = 15;
          };
          chunk-gc.period-in-ticks = 600;
          ticks-per = {
            animal-spawns = 400;
            monster-spawns = 1;
            water-spawns = 1;
            water-ambient-spawns = 1;
            water-underground-creature-spawns = 1;
            axolotl-spawns = 1;
            ambient-spawns = 1;
            autosave = 6000;
          };
          aliases = "now-in-commands.yml";
        };

        baseSpigot = {
          settings = {
            debug = false;
            sample-count = 12;
            bungeecord = true;
            player-shuffle = 0;
            user-cache-size = 1000;
            save-user-cache-on-stop-only = false;
            moved-wrongly-threshold = 0.0625;
            moved-too-quickly-multiplier = 10.0;
            timeout-time = 60;
            restart-on-crash = false;
            netty-threads = 4;
            attribute = {
              maxHealth.max = 2048.0;
              movementSpeed.max = 2048.0;
              attackDamage.max = 2048.0;
            };
            log-villager-deaths = true;
            log-named-deaths = true;
          };
          messages = {
            whitelist = "You are not whitelisted on this server!";
            unknown-command = ''Unknown command. Type "/help" for help.'';
            server-full = "The server is full!";
            outdated-client = "Outdated client! Please use {0}";
            outdated-server = "Outdated server! I'm still on {0}";
            restart = "Server is restarting";
          };
          commands = {
            replace-commands = [
              "setblock"
              "summon"
              "testforblock"
              "tellraw"
            ];
            spam-exclusions = [ "/skill" ];
            silent-commandblock-console = false;
            log = true;
            tab-complete = 0;
            send-namespaced = true;
          };
          world-settings.default = {
            below-zero-generation-in-existing-chunks = true;
            verbose = true;
            growth = {
              cactus-modifier = 100;
              cane-modifier = 100;
              melon-modifier = 100;
              mushroom-modifier = 100;
              pumpkin-modifier = 100;
              sapling-modifier = 100;
              beetroot-modifier = 100;
              carrot-modifier = 100;
              potato-modifier = 100;
              wheat-modifier = 100;
              netherwart-modifier = 100;
              vine-modifier = 100;
              cocoa-modifier = 100;
              bamboo-modifier = 100;
              sweetberry-modifier = 100;
              kelp-modifier = 100;
              twistingvines-modifier = 100;
              weepingvines-modifier = 100;
              cavevines-modifier = 100;
            };
            entity-activation-range = {
              animals = 32;
              monsters = 32;
              raiders = 48;
              misc = 16;
              tick-inactive-villagers = true;
              ignore-spectators = false;
            };
            entity-tracking-range = {
              players = 48;
              animals = 48;
              monsters = 48;
              misc = 32;
              display = 128;
              other = 64;
            };
            ticks-per = {
              hopper-transfer = 8;
              hopper-check = 1;
            };
            hopper-amount = 1;
            hopper-can-load-chunks = false;
            merge-radius = {
              exp = 3.0;
              item = 2.5;
            };
            mob-spawn-range = 6;
            dragon-death-sound-radius = 0;
            seed-village = 10387312;
            seed-desert = 14357617;
            seed-igloo = 14357618;
            seed-jungle = 14357619;
            seed-swamp = 14357620;
            seed-monument = 10387313;
            seed-shipwreck = 165745295;
            seed-ocean = 14357621;
            seed-outpost = 165745296;
            seed-endcity = 10387313;
            seed-slime = 987234911;
            seed-nether = 30084232;
            seed-mansion = 10387319;
            seed-fossil = 14357921;
            seed-portal = 34222645;
            hunger = {
              jump-walk-exhaustion = 0.05;
              jump-sprint-exhaustion = 0.2;
              combat-exhaustion = 0.1;
              regen-exhaustion = 6.0;
              swim-multiplier = 0.01;
              sprint-multiplier = 0.1;
              other-multiplier = 0.0;
            };
            max-tnt-per-tick = 100;
            max-tick-time = {
              tile = 50;
              entity = 50;
            };
            item-despawn-rate = 6000;
            view-distance = "default";
            simulation-distance = "default";
            thunder-chance = 100000;
            enable-zombie-pigmen-portal-spawns = true;
            arrow-despawn-rate = 1200;
            trident-despawn-rate = 1200;
            wither-spawn-sound-radius = 0;
            end-portal-sound-radius = 0;
            hanging-tick-frequency = 100;
            zombie-aggressive-towards-villager = true;
            nerf-spawner-mobs = false;
          };
          advancements = {
            disable-saving = false;
            disabled = [ "minecraft:story/disabled" ];
          };
          players.disable-saving = false;
          config-version = 12;
          stats = {
            disable-saving = false;
            forced-stats = {};
          };
        };

        baseCommands = {
          command-block-overrides = [];
          ignore-vanilla-permissions = false;
          aliases.icanhasbukkit = [ "version $1-" ];
        };

        mkServer =
          {
            port,
            rconPort,
            gamemode,
            seed,
            motd,
            animals ? 10,
          }:
          {
            enable = true;
            package = import ./minecraft/spigot.nix { inherit pkgs; };
            jvmOpts = jvmOpts;

            serverProperties = baseServerProperties // {
              "server-port" = port;
              "rcon.port" = rconPort;
              "gamemode" = gamemode;
              "level-seed" = seed;
              "motd" = motd;
            };

            files = {
              "bukkit.yml".value = baseBukkit // {
                spawn-limits = baseBukkit.spawn-limits // { animals = animals; };
              };
              "spigot.yml".value = baseSpigot;
              "commands.yml".value = baseCommands;
            };

            symlinks = {
              "plugins/ViaVersion.jar" = viaVersion;
              "plugins/ViaBackwards.jar" = viaBackwards;
              "world/datapacks" = vanillaTweaks;
            };
          };
      in
      {
        imports = [
          inputs.nix-minecraft.nixosModules.minecraft-servers
          ./minecraft/vaulthunters.nix
        ];

        nixpkgs.overlays = [ inputs.nix-minecraft.overlay ];
        nixpkgs.config.allowUnfree = true;

        system.stateVersion = "24.05";

        networking = {
          useDHCP = false;
          resolvconf.enable = false;
          firewall.enable = false;
        };

        # The nspawn init script copies the host's resolv.conf, which points at
        # the host's systemd-resolved stub (127.0.0.53). That address is the
        # container's own loopback, so write a resolver that points at the
        # host-side dnsmasq on the veth gateway instead.
        systemd.services.container-resolvconf = {
          description = "Write resolv.conf pointing at the host's dnsmasq";
          wantedBy = [ "multi-user.target" ];
          before = [ "network-online.target" ];
          serviceConfig.Type = "oneshot";
          script = ''
            rm -f /etc/resolv.conf
            printf 'nameserver 10.233.0.1\noptions edns0\n' > /etc/resolv.conf
          '';
        };

        # Match the host-side bind mount owner.
        users.users.minecraft.uid = minecraftUid;
        users.groups.minecraft.gid = minecraftGid;

        services.minecraft-servers = {
          enable = true;
          eula = true;
          dataDir = "/var/lib/minecraft";
          environmentFile = "/var/lib/minecraft/env";
          openFirewall = false;

          servers = {
            proxy = {
              enable = true;
              package = pkgs.velocityServers.velocity.override {
                jre_headless = pkgs.jdk25_headless;
              };
              jvmOpts = "-Xms512M -Xmx1G -XX:+UseG1GC -Dvelocity.max-known-packs=320 -Dvelocity.max-plugin-message-payload-size=4194304";

              # Geyser's NetherNet native library links against libcrypto and
              # libstdc++; expose them to the proxy's JVM.
              environment.LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath [
                pkgs.openssl
                pkgs.stdenv.cc.cc.lib
              ];

              files = {
                "velocity.toml".value = {
                  "config-version" = "2.9";
                  bind = "0.0.0.0:25565";
                  motd = "pigsgomoo";
                  "show-max-players" = 20;
                  "online-mode" = false;
                  "force-key-authentication" = false;
                  "player-info-forwarding-mode" = "legacy";
                  "forwarding-secret-file" = "forwarding.secret";
                  "announce-forge" = true;
                  servers = {
                    survival = "127.0.0.1:25566";
                    creative = "127.0.0.1:25567";
                    csds = "127.0.0.1:25568";
                    sil = "127.0.0.1:25569";
                    vaulthunters = "127.0.0.1:25570";
                    vaulthunters-skyblock = "127.0.0.1:25571";
                    try = [ "survival" ];
                  };
                  "forced-hosts" = {
                    "${addresses.survival}" = [ "survival" ];
                    "${addresses.creative}" = [ "creative" ];
                    "${addresses.csds}" = [ "csds" ];
                    "${addresses.sil}" = [ "sil" ];
                    "${addresses.vaulthunters}" = [ "vaulthunters" ];
                    "${addresses.vhsb}" = [ "vaulthunters-skyblock" ];
                    "vh.lan" = [ "vaulthunters" ];
                  };
                  advanced = {
                    "compression-threshold" = 256;
                    "login-ratelimit" = 3000;
                    "connection-timeout" = 5000;
                    "read-timeout" = 30000;
                    "haproxy-protocol" = false;
                    "bungee-plugin-message-channel" = true;
                    "show-ping-requests" = false;
                    "failover-on-unexpected-server-disconnect" = true;
                    "announce-proxy-commands" = true;
                    "log-command-executions" = false;
                    "log-player-connections" = true;
                  };
                  query = {
                    enabled = false;
                    port = 25565;
                    map = "Velocity";
                    "show-plugins" = false;
                  };
                };

                "plugins/Geyser-Velocity/config.yml".value = {
                  bedrock = {
                    address = "0.0.0.0";
                    port = 19132;
                    transport = "nethernet";
                    signaling = {
                      mode = "builtin";
                      "advertise-addresses" = [ "${addresses.default}:19132" ];
                    };
                  };
                  remote = {
                    "auth-type" = "offline";
                  };
                  "passthrough-motd" = true;
                  "max-players" = 20;
                };

                "plugins/reconnect/config.yml".value = {
                  debug = false;
                  check-updates = false;
                  message-on-reconnect = true;
                  reconnect-message = [ "<gray>You were reconnected to <white>%server%</white>." ];
                  not-available = true;
                  not-available-message = [ "<gray>Unable to reconnect you to your last server." ];
                  per-server-permission = false;
                  blacklist = [];
                  prevent-fallback = false;
                  prevent-fallback-message = [];
                  lite-bans-hook = false;
                  storage.method = "yaml";
                };

                # Local-only RCON endpoint on the proxy. This executes Velocity
                # commands (server switching, etc.), not backend console commands.
                "plugins/velocity-rcon/config.yml".value = {
                  enabled = true;
                  host = "0.0.0.0";
                  port = 25580;
                  password = "@rconPassword@";
                  allowed-ips = [ "127.0.0.1" "10.233.0.1" ];
                  max-clients = 3;
                  response-delay-ms = 100;
                };
              };

              symlinks = {
                "plugins/Geyser-Velocity.jar" = geyser;
                "plugins/Ambassador.jar" = ambassador;
                "plugins/SimpleReconnect.jar" = simpleReconnect;
                "plugins/velocity-rcon.jar" = velocityRcon;
              };
            };

            survival = mkServer {
              port = 25566;
              rconPort = 25581;
              gamemode = "survival";
              seed = 420;
              motd = "Survival";
            };
            creative = mkServer {
              port = 25567;
              rconPort = 25582;
              gamemode = "creative";
              seed = 420;
              motd = "Creative";
            };
            csds = mkServer {
              port = 25568;
              rconPort = 25583;
              gamemode = "creative";
              seed = 420;
              motd = "CSDS 281";
            };
            sil = mkServer {
              port = 25569;
              rconPort = 25584;
              gamemode = "survival";
              seed = 69420023628519127;
              motd = "Silas";
              animals = 15;
            };
          };
        };

        # The container has no public ports of its own. frpc opens an outbound
        # tunnel to the Linode and forwards only 25565/19132 from there.
        services.frp.instances.minecraft = {
          enable = true;
          role = "client";
          environmentFiles = [ "/var/lib/minecraft/frp.env" ];
          settings = {
            serverAddr = addresses.default;
            serverPort = 7000;
            auth = {
              method = "token";
              token = "{{ .Envs.FRP_TOKEN }}";
            };
            transport.tls.enable = true;
            proxies = [
              {
                name = "minecraft-java";
                type = "tcp";
                localIP = "127.0.0.1";
                localPort = 25565;
                remotePort = 25565;
              }
              {
                name = "geyser-signaling";
                type = "tcp";
                localIP = "127.0.0.1";
                localPort = 19132;
                remotePort = 19132;
              }
              {
                name = "geyser-game";
                type = "udp";
                localIP = "127.0.0.1";
                localPort = 19132;
                remotePort = 19132;
              }
            ];
          };
        };

        environment.systemPackages = with pkgs; [
          tmux
          jq
        ];
      };
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/minecraft 0770 ${toString minecraftUid} ${toString minecraftGid} -"
  ];

  # Shared RCON password for every Minecraft server. Kept outside the Nix
  # store and read by both the nix-minecraft units and the VH start scripts.
  system.activationScripts.minecraftEnv = {
    text = ''
      mkdir -p /var/lib/minecraft
      chown ${toString minecraftUid}:${toString minecraftGid} /var/lib/minecraft
      chmod 0770 /var/lib/minecraft
      umask 077
      touch /var/lib/minecraft/env
      if ! grep -q '^rconPassword=' /var/lib/minecraft/env; then
        printf 'rconPassword=%s\n' "$(${pkgs.openssl}/bin/openssl rand -hex 16)" >> /var/lib/minecraft/env
      fi
      chown ${toString minecraftUid}:${toString minecraftGid} /var/lib/minecraft/env
      chmod 0600 /var/lib/minecraft/env
    '';
  };

  # Keep the container from reaching host services or other local networks.
  # Its only allowed egress is the public internet (for frp and DNS); players
  # reach it through the Linode tunnel, not through a host-forwarded port.
  networking.nftables.tables.minecraft_isolation = {
    family = "inet";
    content = ''
      chain input {
        type filter hook input priority -10; policy accept;
        iifname "ve-minecraft" ct state established,related accept
        iifname "ve-minecraft" udp dport 53 accept
        iifname "ve-minecraft" tcp dport 53 accept
        iifname "ve-minecraft" drop
      }
      chain forward {
        type filter hook forward priority -10; policy accept;
        iifname "ve-minecraft" ct state established,related accept
        iifname "ve-minecraft" ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } drop
      }
    '';
  };

  # LAN shortcut: clients on enp15s0 can hit the ASUS LAN address directly
  # instead of going out to the Linode and back through frp. Only the
  # Minecraft and Geyser ports are DNAT'd into the container.
  networking.nftables.tables.minecraft_lan = {
    family = "inet";
    content = ''
      chain prerouting {
        type nat hook prerouting priority dstnat; policy accept;
        iifname "enp15s0" tcp dport 25565 dnat ip to 10.233.0.2:25565
        iifname "enp15s0" tcp dport 19132 dnat ip to 10.233.0.2:19132
        iifname "enp15s0" udp dport 19132 dnat ip to 10.233.0.2:19132
      }
    '';
  };
}
