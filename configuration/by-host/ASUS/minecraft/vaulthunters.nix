# Standalone Vault Hunters (Third Edition - Remastered) Forge servers.
#
# This is a fragment for the `minecraft` container defined in
# ../../minecraft.nix. Two instances are defined:
#   - normal world, exposed as vh.pigsgomoo.com
#   - Sky Vaults, exposed as vhsb.pigsgomoo.com
#
# Both are Minecraft 1.18.2 + Forge 40.3.11. nix-minecraft packages Vanilla,
# Paper, Fabric, Quilt and NeoForge, but not legacy Forge, so each is a plain
# systemd service rather than a services.minecraft-servers entry.
{ pkgs, lib, ... }:

let
  packVersion = "4.0.3";
  forgeVersion = "1.18.2-40.3.11";

  # Kept stable so the bind-mounted data directories always have the same owner.
  minecraftUid = 980;
  minecraftGid = 980;

  # Official server pack: Vault Hunters Third Edition - Remastered 4.0.3,
  # CurseForge project 1503412, file 10203038.
  #
  # The official pack is only published on CurseForge (there is no Vault
  # Hunters modpack project on Modrinth), so nix-minecraft's
  # fetchModrinthModpack/fetchPackwizModpack helpers cannot be used.
  packZip = pkgs.fetchurl {
    name = "Vault-Hunters-3rd-Edition-remastered-${packVersion}-server-files.zip";
    url = "https://mediafilez.forgecdn.net/files/10203/38/Vault-Hunters-3rd-Edition-remastered-${packVersion}-server-files.zip";
    hash = "sha256-z8wQ4ku6D0YL/H1VYdKdIsmUuF4EMgtnQT2qeHwis+8=";
  };

  # Unpack the server pack into the Nix store. Each start script copies it into
  # its writable data directory once per pack version, so mods/configs can
  # still be edited at runtime.
  pack = pkgs.stdenvNoCC.mkDerivation {
    pname = "vault-hunters-remastered-server-files";
    version = packVersion;

    src = packZip;
    nativeBuildInputs = [ pkgs.unzip ];
    dontUnpack = true;

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      unzip -q "$src" -d "$out"

      # These are only for the pack's interactive installer. Forge is
      # installed below.
      rm -f "$out"/vh-setup-*.sh "$out"/vh-setup.bat "$out"/vh-setup-powershell.ps1

      # Client-only rendering files. The server pack includes them, but they
      # are useless (and waste space) on a dedicated server.
      rm -rf "$out/resourcepacks" "$out/shaderpacks"

      runHook postInstall
    '';
  };

  forgeInstaller = pkgs.fetchurl {
    name = "forge-${forgeVersion}-installer.jar";
    url = "https://maven.minecraftforge.net/net/minecraftforge/forge/${forgeVersion}/forge-${forgeVersion}-installer.jar";
    hash = "sha256-VlDxnPH7oDFGqCHapXfrBYaEciGVstKmxv3lf78VeYg=";
  };

  # Forge 40.3.11 output, installed once at build time.
  #
  # The Forge installer downloads Mojang/Forge artifacts, so this has to be a
  # fixed-output derivation. Its output is deterministic: two clean installer
  # runs produce byte-identical libraries trees, and the hash below pins that
  # tree. Only `libraries/` is kept; the installer's generated run scripts and
  # log are discarded.
  forgeLibraries = pkgs.stdenvNoCC.mkDerivation {
    pname = "forge-libraries";
    version = forgeVersion;

    dontUnpack = true;
    nativeBuildInputs = [ pkgs.jdk17_headless ];

    buildCommand = ''
      mkdir -p "$out"
      export HOME="$TMPDIR"
      ${pkgs.jdk17_headless}/bin/java -Duser.home="$TMPDIR" \
        -jar ${forgeInstaller} --installServer "$out"

      rm -f "$out/forge-installer.jar.log" \
        "$out/run.sh" "$out/run.bat" "$out/user_jvm_args.txt"
    '';

    outputHashMode = "recursive";
    outputHash = "sha256-SYWSnL2Txr4vY1FFJWDsJ7KUskHqdxKe02ef1hLwHsc=";
  };

  # A normal (text-only) package around the installed Forge libraries.
  # `unix_args.txt` uses relative `libraries/` paths by default; rewrite them
  # to the store path and point `-DlibraryDirectory` at it too.
  forgeServer = pkgs.stdenvNoCC.mkDerivation {
    pname = "forge-server";
    version = forgeVersion;

    dontUnpack = true;
    nativeBuildInputs = [ pkgs.makeWrapper ];

    buildCommand = ''
      mkdir -p "$out/bin" "$out/args"

      ln -s ${forgeLibraries}/libraries "$out/libraries"
      cp ${forgeLibraries}/libraries/net/minecraftforge/forge/${forgeVersion}/unix_args.txt \
        "$out/args/unix_args.txt"

      substituteInPlace "$out/args/unix_args.txt" \
        --replace-fail "-DlibraryDirectory=libraries" "-DlibraryDirectory=$out/libraries" \
        --replace-fail "libraries/" "$out/libraries/"

      # The start script invokes this as:
      #   minecraft-server <jvmOpts>
      # so the Forge args file is appended after "$@" (--append-flags),
      # resulting in: java <jvmOpts> @unix_args.txt nogui
      makeWrapper ${pkgs.jdk17_headless}/bin/java "$out/bin/minecraft-server" \
        --append-flags "@$out/args/unix_args.txt" \
        --append-flags "nogui"
    '';

    meta = {
      description = "Minecraft Forge ${forgeVersion} server";
      homepage = "https://minecraftforge.net";
      license = lib.licenses.lgpl2Only;
      platforms = lib.platforms.unix;
      mainProgram = "minecraft-server";
    };
  };

  # Proxy Compatible Forge adds player-info forwarding (and command-argument
  # wrapping) to Forge 1.18.2, which Velocity cannot do natively. Ambassador
  # runs on the Velocity side. We stay on LEGACY forwarding because the Spigot
  # backends use Velocity's legacy mode too; the VH servers bind loopback.
  pcf = pkgs.fetchurl {
    name = "proxy-compatible-forge-1.3.1.jar";
    url = "https://cdn.modrinth.com/data/vDyrHl8l/versions/qiZ49HIW/proxy-compatible-forge-1.3.1.jar";
    hash = "sha256-6lQa/2J2lw2YUGllyOcb1K1zKUUvYxsvResI7epCUnE=";
  };

  pcfConfig = pkgs.writeText "proxy-compatible-forge.toml" ''
    [forwarding]
    enabled = true
    mode = "LEGACY"
    approvedProxyHosts = [ "127.0.0.1" ]

    [crossStitch]
    enabled = true
  '';

  jvmOpts = "-Xms4G -Xmx8G -XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch -XX:G1NewSizePercent=30 -XX:G1MaxNewSizePercent=40 -XX:G1HeapRegionSize=8M -XX:G1ReservePercent=20 -XX:G1HeapWastePercent=5 -XX:G1MixedGCCountTarget=4 -XX:InitiatingHeapOccupancyPercent=15 -XX:G1MixedGCLiveThresholdPercent=90 -XX:G1RSetUpdatingPauseTimePercent=5 -XX:SurvivorRatio=32 -XX:+PerfDisableSharedMem -XX:MaxTenuringThreshold=1 -Dfml.readTimeout=120";

  mkServer =
    {
      name,
      dataDir,
      serverPort,
      voicechatPort,
      motd,
      worldType,
      skyblock,
    }:
    let
      rconPort = serverPort + 5;

      defaultServerProperties = pkgs.writeText "${name}-server.properties" ''
        allow-flight=true
        difficulty=hard
        enable-rcon=false
        enforce-secure-profile=false
        gamemode=survival
        level-name=world
        level-type=${worldType}
        max-players=10
        max-tick-time=-1
        motd=${motd}
        network-compression-threshold=256
        online-mode=false
        prevent-proxy-connections=false
        server-ip=127.0.0.1
        server-port=${toString serverPort}
        simulation-distance=6
        spawn-protection=0
        view-distance=8
        white-list=false
      '';

      start = pkgs.writeShellApplication {
        name = name;
        runtimeInputs = [
          pkgs.coreutils
          pkgs.gnused
          pkgs.gnugrep
          pkgs.openssl
        ];

        text = ''
          DATA_DIR="''${VAULT_HUNTERS_DATA_DIR:-${dataDir}}"
          JVM_OPTS="''${VAULT_HUNTERS_JVM_OPTS:-${jvmOpts}}"

          if [ ! -d "$DATA_DIR" ]; then
            echo "Data directory $DATA_DIR does not exist (expected it to be owned by the minecraft user)." >&2
            exit 1
          fi

          if [ ! -e "$DATA_DIR/.vh-pack-${packVersion}" ]; then
            echo "Installing Vault Hunters ${packVersion} server files into $DATA_DIR..."
            rm -rf \
              "$DATA_DIR"/mods \
              "$DATA_DIR"/config \
              "$DATA_DIR"/defaultconfigs \
              "$DATA_DIR"/scripts \
              "$DATA_DIR"/patchouli_books \
              "$DATA_DIR"/packmenu \
              "$DATA_DIR"/fancymenu_data \
              "$DATA_DIR"/vhsmp
            cp -r --no-preserve=all ${pack}/. "$DATA_DIR"/
            chmod -R u+w "$DATA_DIR"
            touch "$DATA_DIR/.vh-pack-${packVersion}"
          fi

          printf 'eula=true\n' > "$DATA_DIR/eula.txt"

          # Velocity's forwarding and Forge's registry/command packets need the
          # proxy bridge. Better Compatibility Checker changes the ping response
          # in a way Velocity cannot parse, so PCF's compatibility guide
          # recommends removing it from proxied servers.
          mkdir -p "$DATA_DIR/mods" "$DATA_DIR/config"
          install -m 0644 ${pcf} "$DATA_DIR/mods/proxy-compatible-forge.jar"
          install -m 0644 ${pcfConfig} "$DATA_DIR/config/proxy-compatible-forge.toml"
          rm -f "$DATA_DIR"/mods/BetterCompatibilityChecker-*.jar

          ${lib.optionalString skyblock ''
            # Match the pack's setup script: Sky Vaults disables Terralith.
            for f in "$DATA_DIR"/mods/*terralith*; do
              [ -e "$f" ] || continue
              case "$f" in
                *.disabled) ;;
                *) mv "$f" "$f.disabled" ;;
              esac
            done
          ''}

          if [ ! -e "$DATA_DIR/server.properties" ]; then
            cp ${defaultServerProperties} "$DATA_DIR/server.properties"
            chmod u+w "$DATA_DIR/server.properties"
          fi

          # RCON is bound to the container's loopback. Use the shared password
          # from /var/lib/minecraft/env; keep a per-server fallback in case the
          # env file is missing.
          rconPassword=""
          if [ -r /var/lib/minecraft/env ]; then
            rconPassword=$(sed -n 's/^rconPassword=//p' /var/lib/minecraft/env | head -n 1)
          fi
          if [ -z "''${rconPassword:-}" ]; then
            if [ ! -s "$DATA_DIR/rcon.password" ]; then
              umask 077
              ${pkgs.openssl}/bin/openssl rand -hex 16 > "$DATA_DIR/rcon.password"
            fi
            rconPassword=$(cat "$DATA_DIR/rcon.password")
          fi
          RCON_PASSWORD="$rconPassword"
          set_prop() {
            local key="$1"
            local value="$2"
            if grep -q "^''${key}=" "$DATA_DIR/server.properties"; then
              sed -i "s|^''${key}=.*|''${key}=''${value}|" "$DATA_DIR/server.properties"
            else
              printf '%s=%s\n' "$key" "$value" >> "$DATA_DIR/server.properties"
            fi
          }
          set_prop enable-rcon true
          set_prop rcon.port ${toString rconPort}
          set_prop rcon.password "$RCON_PASSWORD"

          # Both VH instances ship Simple Voice Chat, which binds UDP 24454 by
          # default. Give each instance its own port so the second server does
          # not abort on bind.
          VOICECHAT_CONFIG="$DATA_DIR/config/voicechat/voicechat-server.properties"
          if [ -f "$VOICECHAT_CONFIG" ]; then
            if grep -q '^port=' "$VOICECHAT_CONFIG"; then
              sed -i "s|^port=.*|port=${toString voicechatPort}|" "$VOICECHAT_CONFIG"
            else
              printf 'port=%s\n' "${toString voicechatPort}" >> "$VOICECHAT_CONFIG"
            fi
          fi

          read -r -a JVM_ARGS <<< "$JVM_OPTS"

          cd "$DATA_DIR"
          exec ${forgeServer}/bin/minecraft-server "''${JVM_ARGS[@]}" "$@"
        '';
      };
    in
    {
      systemd.tmpfiles.rules = [
        "d ${dataDir} 0770 ${toString minecraftUid} ${toString minecraftGid} -"
      ];

      systemd.services.${name} = {
        description = "${motd} (Minecraft 1.18.2 / Forge ${forgeVersion})";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        environment.HOME = dataDir;

        serviceConfig = {
          Type = "simple";
          User = "minecraft";
          Group = "minecraft";
          WorkingDirectory = dataDir;
          ExecStart = "${start}/bin/${name}";

          Restart = "always";
          RestartSec = 10;
          TimeoutStopSec = "120s";
          # Forge shuts down cleanly on SIGINT.
          KillSignal = "SIGINT";
          SuccessExitStatus = [ 0 130 ];
          LimitNOFILE = 65536;
          UMask = "0007";

          # The container is already isolated; keep the server from writing
          # outside its own data directory.
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          ReadWritePaths = [ dataDir ];
          PrivateDevices = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_UNIX"
          ];
          RestrictNamespaces = true;
          LockPersonality = true;
          CapabilityBoundingSet = [ "" ];
        };
      };

      environment.systemPackages = [ start pkgs.mcrcon ];
    };

  normal = mkServer {
    name = "minecraft-vaulthunters";
    dataDir = "/var/lib/minecraft/vaulthunters";
    serverPort = 25570;
    voicechatPort = 24454;
    motd = "Vault Hunters 3 Remastered ${packVersion}";
    worldType = "default";
    skyblock = false;
  };

  skyblock = mkServer {
    name = "minecraft-vaulthunters-skyblock";
    dataDir = "/var/lib/minecraft/vaulthunters-skyblock";
    serverPort = 25571;
    voicechatPort = 24455;
    motd = "Vault Hunters 3 Remastered Skyblock ${packVersion}";
    worldType = "the_vault:sky_vaults";
    skyblock = true;
  };
in
lib.mkMerge [ normal skyblock ]
