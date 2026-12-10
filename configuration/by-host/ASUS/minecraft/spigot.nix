# Spigot server package, shaped for nix-minecraft's
# `services.minecraft-servers.servers.<name>.package` option.
#
# Upstream Spigot does not publish server jars: the only official
# distribution is BuildTools, which downloads Maven, Mojang jars and
# dependencies, then compiles and remaps the server. Running that inside a
# fixed-output derivation is slow and not bit-reproducible (BuildTools/Maven
# embed timestamps), which makes the FOD hash fragile across rebuilds.
#
# Instead this fetches a version-pinned jar from the GetBukkit mirror. That
# mirror publishes the SHA-256 for every jar and builds them with the official
# BuildTools. Trust caveat: GetBukkit is not an official SpigotMC endpoint, so
# the jar is trusted because the hash below is pinned in this repository. To
# remove the mirror from the trust path entirely, build the jar yourself:
#
#   java -jar BuildTools.jar --rev 1.21.1
#
# The published checksum is available at
# https://getbukkit.org/api/jars/spigot/1.21.1 and matches the size/layout of
# the Spigot 1.21.1 jar that was previously deployed.
#
# Both `package = import ./minecraft/spigot.nix { inherit pkgs; };` and
# `package = pkgs.callPackage ./minecraft/spigot.nix { };` work.
{
  pkgs,
  version ? "1.21.1",
  jar ? pkgs.fetchurl {
    name = "spigot-${version}.jar";
    url = "https://getbukkit.org/spigot/spigot-${version}.jar";
    # sha256 dc5508243bc6cb3208314ee39057f7c1b18544ed133b2928cc56eff17095cabe
    hash = "sha256-3FUIJDvGyzIIMU7jkFf3wbGFRO0TOykozFbv8XCVyr4=";
  },
  # Spigot 1.21.x requires Java 21. Pin the major version rather than using
  # `jre_headless`, whose default will move to newer Java releases.
  java ? pkgs.jdk21_headless,
}:
pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spigot";
  inherit version;
  src = jar;

  # The artifact is already the runnable bootstrap jar.
  dontUnpack = true;
  preferLocalBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib/minecraft"
    cp -v "$src" "$out/lib/minecraft/server.jar"

    cat > "$out/bin/minecraft-server" << EOF
    #!/bin/sh
    exec ${java}/bin/java \$@ -jar $out/lib/minecraft/server.jar nogui
    EOF

    chmod +x "$out/bin/minecraft-server"

    runHook postInstall
  '';

  passthru = {
    # Exposed for tooling that wants the raw jar (for example to seed a local
    # cache or to compare against a BuildTools-produced artifact).
    inherit jar java;
  };

  meta = with pkgs.lib; {
    description = "Spigot Minecraft server (${version})";
    homepage = "https://www.spigotmc.org/";
    license = licenses.gpl3Only;
    platforms = platforms.unix;
    mainProgram = "minecraft-server";
  };
})
