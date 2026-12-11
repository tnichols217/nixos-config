{
  pkgs,
  addresses,
  ports,
  ...
}:
{
  # networking.wireless = {
  #   enable = true;
  #   userControlled.enable = true;
  #   networks = {
  #     "NICHOLS 5Ghz" = {
  #       psk = "0194815801";
  #     };
  #   };
  # };

  networking = {

    useNetworkd = true;
    nftables.enable = true;

    # bridges.brwg.interfaces = [ ];

    # interfaces.brwg.useDHCP = false;
    # interfaces.brwg.ipv4.addresses = [{
    #   address = "10.0.2.1";
    #   prefixLength = 24;
    # }];

    networkmanager.unmanaged = [ "interface-name:ve-*" ];

    nat = {
      enable = true;
      internalInterfaces = [
        "ve-+"
        "vb-+"
        "brwg"
      ];
      # nftables does not expand iptables-style interface wildcards, so add
      # the container subnet explicitly. This is what actually makes the
      # minecraft container's outbound traffic get masqueraded.
      internalIPs = [ "10.233.0.0/24" ];
      # internalIPs = [ "10.0.1.0/24" ];
      # internalInterfaces = [ "ve-sonarr" "ve-prowlarr" "ve-transmission" "ve-lidarr" "ve-jellyfin" "ve-radarr" "ve-readarr" ];
      enableIPv6 = true;
    };
  };

  # DNS for the isolated minecraft container
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = false;
    alwaysKeepRunning = true;
    settings = {
      "bind-dynamic" = true;
      listen-address = [ "10.233.0.1" ];
      no-hosts = true;
    };
  };

  systemd.services."ssh-tunnel" = {
    serviceConfig = {
      RestartSec = "5";
      Restart = "always";
      PartOf = [ "sshd.service" ];
    };
    path = with pkgs; [ nix ];
    script = ''
      ${pkgs.openssh}/bin/ssh -NR 443:localhost:443 -R 80:localhost:80 -R ${toString ports.ssh}:localhost:22 ports@${addresses.default} -i /home/tev/.ssh/ed25519
    '';
    wantedBy = [ "multi-user.target" ];
  };

  systemd.network = {
    enable = true;
    netdevs = {
      # "20-brwg" = {
      #   netdevConfig = {
      #     Kind = "bridge";
      #     Name = "brwg";
      #   };
      # };
      "10-wg0" = {
        netdevConfig = {
          Kind = "wireguard";
          Name = "wg0";
        };
        wireguardConfig = {
          PrivateKeyFile = "/var/lib/mullvad/priv";
        };
        wireguardPeers = [
          {
            # wireguardPeerConfig = {
            PublicKey = "0qSP0VxoIhEhRK+fAHVvmfRdjPs2DmmpOCNLFP/7cGw=";
            AllowedIPs = [
              "0.0.0.0/0"
              "::0/0"
            ];
            Endpoint = "193.32.248.66:51820";
            # };
          }
        ];
      };
    };
    networks = {
      "10-wg0" = {
        matchConfig.Name = "wg0";
        # networkConfig.Bridge = "brwg";
        linkConfig.RequiredForOnline = "yes";
        address = [
          "10.67.135.222/32"
          "fc00:bbbb:bbbb:bb01::4:87dd/128"
        ];
        dns = [ "10.64.0.1" ];
        networkConfig = {
          IPMasquerade = "both";
          # IPForward = true;
        };
        routes = [
          {
            # routeConfig = {
            Gateway = "10.64.0.1";
            Destination = "10.64.0.0/16";
            GatewayOnLink = "yes";
            # };
          }
        ];
        DHCP = "no";
      };
      # "10-ve" = {
      #   matchConfig = {
      #     Kind = "veth";
      #     Name = "ve-*";
      #   };
      #   networkConfig = {
      #     IPMasquerade = "both";
      #   };
      # };
      # "40-br0" = {
      #   matchConfig.Name ="brwg";
      #   bridgeConfig = {};
      #   linkConfig.RequiredForOnline = "no";
      # };
    };
  };
}
