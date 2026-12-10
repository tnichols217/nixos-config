# VanillaTweaks datapacks as plain directories (fixed-output derivation).
#
# VanillaTweaks has an unofficial API that builds a zip on demand from a JSON
# pack selection and returns {"status":"success","link":"/download/..."}. We
# download both the survival datapacks and the quality-of-life crafting tweaks,
# then unpack every inner zip into its own directory. Minecraft accepts
# directories in world/datapacks, so this keeps binary zips out of the repo and
# out of the final store path.
{
  pkgs,
  lib ? pkgs.lib,
}: let
  inherit (pkgs) cacert curl jq libarchive runCommandLocal;

  version = "1.21";

  datapacksRequest = builtins.toJSON {
    survival = [
      "afk display"
      "anti creeper grief"
      "anti enderman grief"
      "anti ghast grief"
      "armored elytra"
      "chunk loaders"
      "custom nether portals"
      "durability ping"
      "elevators"
      "fast leaf decay"
      "more mob heads"
      "multiplayer sleep"
      "player head drops"
      "silence mobs"
      "track raw statistics"
      "track statistics"
      "unlock all recipes"
      "villager workstation highlights"
      "xp management"
    ];
  };

  craftingRequest = builtins.toJSON {
    "quality of life" = [
      "unpackable ice"
      "unpackable nether wart"
      "unpackable wool"
      "craftable gravel"
      "craftable horse armor"
      "craftable coral blocks 3x3"
      "craftable notch apples"
      "craftable name tags"
      "craftable blackstone"
      "craftable bundles leather"
      "back to blocks"
      "double slabs"
      "dropper to dispenser"
      "rotten flesh to leather"
      "charcoal to black dye"
      "coal to black dye"
      "sandstone dyeing"
      "universal dyeing"
      "straight to shapeless"
      "blackstone cobblestone"
      "powder to glass"
    ];
  };
in
  runCommandLocal "vanilla-tweaks-datapacks" {
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    outputHash = "sha256-xUEekn4k1uYqP2IaiFmntFta+NHw7lrmPLNxOQnOV34=";

    impureEnvVars = lib.fetchers.proxyImpureEnvVars;
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    nativeBuildInputs = [curl jq libarchive];
  } ''
    set -euo pipefail

    workdir=$(mktemp -d)
    trap 'rm -rf "$workdir"' EXIT

    # fetch_zip <endpoint> <packs-json> <destination>
    fetch_zip() {
      local endpoint="$1"
      local packs="$2"
      local dest="$3"
      local response status link

      response=$(curl -fsS --retry 5 --retry-delay 3 \
        --data-urlencode "packs=$packs" \
        --data-urlencode "version=${version}" \
        "https://vanillatweaks.net/assets/server/$endpoint")

      status=$(jq -r '.status // empty' <<<"$response")
      link=$(jq -r '.link // empty' <<<"$response")

      if [ "$status" != "success" ] || [ -z "$link" ]; then
        echo "VanillaTweaks $endpoint failed: $response" >&2
        exit 1
      fi

      curl -fsSL --retry 5 --retry-delay 3 \
        -o "$dest" "https://vanillatweaks.net$link"
    }

    fetch_zip zipdatapacks.php '${datapacksRequest}' "$workdir/datapacks.zip"
    fetch_zip zipcraftingtweaks.php '${craftingRequest}' "$workdir/crafting.zip"

    mkdir -p "$out"

    # The datapacks download is a zip of individual datapack zips. Unpack each
    # inner zip into a directory named after the zip, without the .zip suffix.
    mkdir -p "$workdir/datapacks"
    bsdtar -xf "$workdir/datapacks.zip" -C "$workdir/datapacks"
    for pack in "$workdir"/datapacks/*.zip; do
      name=$(basename "$pack" .zip)
      mkdir -p "$out/$name"
      bsdtar -xf "$pack" -C "$out/$name"
    done

    # Crafting tweaks is a single datapack.
    mkdir -p "$out/vanilla-tweaks-crafting"
    bsdtar -xf "$workdir/crafting.zip" -C "$out/vanilla-tweaks-crafting"
  ''
