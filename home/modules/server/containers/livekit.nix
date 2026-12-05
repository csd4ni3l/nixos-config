{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/livekit/config"];

  sops.secrets."livekit-api-key" = {};
  sops.secrets."livekit-api-secret" = {};

  sops.templates."livekit-config" = {
    path = "${config.home.homeDirectory}/containers/livekit/config/livekit.yaml";
    content = ''
      port: 7880
      log_level: info

      rtc:
        tcp_port: 7881
        port_range_start: 50000
        port_range_end: 50200
        use_external_ip: true

      keys:
        ${config.sops.placeholder."livekit-api-key"}: ${config.sops.placeholder."livekit-api-secret"}
    '';
  };

  # NOTE: the RTC media ports are the only ones that must be reachable from the internet.
  home.file = quadlet.mkQuadletFile {
    name = "livekit";
    description = "LiveKit WebRTC Server";
    image = "docker.io/livekit/livekit-server:v1.13.11";
    network = "pangolin.network";
    ports = ["50000-50200:50000-50200/udp"];
    volumes = ["%h/containers/livekit/config/livekit.yaml:/etc/livekit.yaml:ro,Z"];
    exec = "--config /etc/livekit.yaml";
    wants = ["network-online.target"];
    restart = "always";
  };
}
