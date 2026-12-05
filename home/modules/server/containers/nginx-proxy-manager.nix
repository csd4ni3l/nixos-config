{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/nginx-proxy-manager/data"
    "${config.home.homeDirectory}/containers/nginx-proxy-manager/letsencrypt"
  ];

  home.file = quadlet.mkQuadletFile {
    name = "nginx-proxy-manager";
    description = "NginxProxyManager Container";
    image = "docker.io/jc21/nginx-proxy-manager:2.17.1";
    network = "host";
    volumes = [
      "%h/containers/nginx-proxy-manager/data:/data:Z"
      "%h/containers/nginx-proxy-manager/letsencrypt:/etc/letsencrypt:Z"
    ];
    restart = "on-failure";
  };
}
