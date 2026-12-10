{ ports, ... }:
{
  # Public endpoint for the Minecraft tunnel. The ASUS container runs frpc and
  # only ever connects outbound; these are the only ports frps exposes.
  services.frp.instances.minecraft = {
    enable = true;
    role = "server";
    environmentFiles = [ "/var/lib/secrets/frp.env" ];
    settings = {
      bindPort = ports.frp;
      auth = {
        method = "token";
        token = "{{ .Envs.FRP_TOKEN }}";
      };
      transport.tls.force = true;
      allowPorts = [
        { single = 25565; }
        { single = ports.geyser; }
      ];
    };
  };

  networking.firewall = {
    allowedTCPPorts = [
      ports.frp
      25565
      ports.geyser
    ];
    allowedUDPPorts = [ ports.geyser ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/secrets 0700 root root -"
  ];
}
