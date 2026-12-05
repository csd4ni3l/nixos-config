{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/pangolin/config/crowdsec"
    "${config.home.homeDirectory}/containers/pangolin/config/crowdsec/db"
    "${config.home.homeDirectory}/containers/pangolin/config/traefik/logs"
    "${config.home.homeDirectory}/containers/pangolin/config/letsencrypt"
  ];

  home.file =
    quadlet.mkNetworkFile {
      name = "pangolin";
      subnet = "172.20.0.0/24";
      gateway = "172.20.0.1";
      ipv6 = "true";
    }
    // quadlet.mkQuadletFile {
      name = "pangolin";
      description = "Pangolin Control Panel";
      image = "docker.io/fosrl/pangolin:1.27.2";
      network = "pangolin.network";
      volumes = ["%h/containers/pangolin/config:/app/config:Z"];
      health = {
        cmd = "curl -f http://localhost:3001/api/v1/";
        interval = "10s";
        retries = 15;
        timeout = "10s";
      };
      restart = "always";
    }
    // quadlet.mkQuadletFile {
      name = "crowdsec";
      description = "CrowdSec";
      image = "docker.io/crowdsecurity/crowdsec:v1.8.2";
      network = "pangolin.network";
      ports = ["127.0.0.1:8080:8080"];
      exec = "-t";
      volumes = [
        "%h/containers/pangolin/config/crowdsec:/etc/crowdsec:Z"
        "%h/containers/pangolin/config/crowdsec/db:/var/lib/crowdsec/data:Z"
        "%h/containers/pangolin/config/traefik/logs:/var/log/traefik:Z"
      ];
      environment = [
        "COLLECTIONS=crowdsecurity/traefik crowdsecurity/appsec-virtual-patching crowdsecurity/appsec-generic-rules"
        "ENROLL_INSTANCE_NAME=pangolin-crowdsec"
        "ENROLL_TAGS=docker"
        "GID=1000"
        "PARSERS=crowdsecurity/whitelists"
      ];
      health = {
        cmd = "cscli lapi status";
        interval = "10s";
        startPeriod = "30s";
        timeout = "5s";
      };
      restart = "on-failure";
    }
    // quadlet.mkQuadletFile {
      name = "gerbil";
      description = "Gerbil Tunnel";
      image = "docker.io/fosrl/gerbil:1.6.0";
      network = "pangolin.network";
      after = ["network-online.target" "pangolin.service"];
      capabilities = ["NET_ADMIN"];
      devices = ["/dev/net/tun"];
      ports = [
        "51820:51820/udp"
        "21820:21820/udp"
        "42712:42712/udp"
        "42712:42712/tcp"
        "63536:63536/udp"
        "80:80"
        "443:443"
      ];
      exec = "--reachableAt=http://gerbil:3004 --generateAndSaveKeyTo=/var/config/key --remoteConfig=http://pangolin:3001/api/v1/";
      volumes = ["%h/containers/pangolin/config:/var/config:Z"];
      restart = "always";
    }
    // quadlet.mkQuadletFile {
      name = "traefik";
      description = "Traefik Reverse Proxy";
      image = "docker.io/traefik:v3.8.0";
      network = "gerbil.container";
      after = ["network-online.target" "pangolin.service" "crowdsec.service"];
      exec = "--configFile=/etc/traefik/traefik_config.yml";
      volumes = [
        "%h/containers/pangolin/config/traefik:/etc/traefik:ro,Z"
        "%h/containers/pangolin/config/letsencrypt:/letsencrypt:Z"
      ];
      restart = "always";
    };
}
