{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/pelican/data"
    "${config.home.homeDirectory}/containers/pelican/logs"
    "${config.home.homeDirectory}/containers/pelican/plugins"
  ];

  home.file."containers/pelican/Caddyfile".text = ''
    {
      admin off
      servers {
        trusted_proxies static 169.254.0.1 127.0.0.1
      }
    }

    :8080 {
      root * /var/www/html/public
      encode gzip
      php_fastcgi 127.0.0.1:9000 {
        env PHP_VALUE "upload_max_filesize = 256M
        post_max_size = 256M"
      }
      file_server
    }
  '';

  sops.secrets."pelican-panel-domain" = {};
  sops.secrets."pelican-panel-app-key" = {};
  sops.secrets."pelican-panel-le-email" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "pelican-panel";
    description = "Pelican panel";
    image = "ghcr.io/pelican/panel:v1.0.0-rc.5";
    userNS = "keep-id:uid=82,gid=82";
    after = [];
    environment = [
      "APP_URL=\"${config.sops.placeholder."pelican-panel-domain"}\""
      "APP_KEY=${config.sops.placeholder."pelican-panel-app-key"}"
      "LE_EMAIL=${config.sops.placeholder."pelican-panel-le-email"}"
      "APP_DEBUG=\"false\""
      "APP_ENV=\"production\""
    ];
    ports = ["127.0.0.1:55001:8080"];
    volumes = [
      "%h/containers/pelican/data:/pelican-data"
      "%h/containers/pelican/logs:/var/www/html/storage/logs"
      "%h/containers/pelican/plugins:/var/www/html/plugins"
      "%h/containers/pelican/Caddyfile:/etc/caddy/Caddyfile"
    ];
    restart = "always";
  };
}
