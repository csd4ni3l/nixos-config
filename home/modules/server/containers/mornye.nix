{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  home = config.home.homeDirectory;

  quadlet = import ../quadlet.nix {inherit config lib;};

  mornyeSrc = pkgs.fetchFromGitHub {
    owner = "mornyeapp";
    repo = "Mornye-Python";
    rev = "24a28453b3c18ebe25a3888538f920625948d91c";
    hash = "sha256-RXuis0mILx2PWgd9iKhkAojyJVa/mQiUXOPJ6eKN8nk=";
  };

  # Pinned at Mornye-Extension f296e68a18428a94a97df5c65b43efe604abe92f.
  tideSflx = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/f296e68a18428a94a97df5c65b43efe604abe92f/extensions/tidal-web.sflx";
    hash = "sha256-l7877SixyPto0ZUdUNURDvJ6Z9yC0rkmSyIwlsnhH9E=";
  };
  deezerSflx = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/f296e68a18428a94a97df5c65b43efe604abe92f/extensions/deezer.sflx";
    hash = "sha256-hvPvsQaMLMB/4ZfeYjli5tNcFxZppzLHLLTGvnfPQ9I=";
  };
  qobuzSflx = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/f296e68a18428a94a97df5c65b43efe604abe92f/extensions/qobuz-web.sflx";
    hash = "sha256-sJgZzIPKyTc8tZckYyL/Uq6BYhTmTjA7xUkaxEWy3Tg=";
  };
  utilitiesSflx = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/f296e68a18428a94a97df5c65b43efe604abe92f/extensions/utilities.sflx";
    hash = "sha256-a2y3FzhtTjJvkQi8VlQY5hT6NDR3w9d/WMgxtLnrj/k=";
  };
  ytmSflx = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/f296e68a18428a94a97df5c65b43efe604abe92f/extensions/ytmusic-spotiflac.sflx";
    hash = "sha256-pLNFSROQV3E3RS8TPs3/8qtm6oUO5aDx5yHOevpbCM8=";
  };

  # Unpack on build, injecting _registry_sha256 so installed manifests match
  # registry metadata.
  pinnedExtensions =
    pkgs.runCommand "mornye-extensions" {
      nativeBuildInputs = [pkgs.jq pkgs.unzip];
    } ''
      mkdir -p $out
      unpack() {
        id="$1"
        archive="$2"
        sha="$(sha256sum "$archive" | cut -d' ' -f1)"
        mkdir -p "$out/$id"
        unzip -q "$archive" -d "$out/$id"
        jq --arg sha "$sha" '. + {_registry_sha256: $sha}' \
          "$out/$id/manifest.json" > "$out/$id/manifest.json.tmp"
        mv "$out/$id/manifest.json.tmp" "$out/$id/manifest.json"
      }
      unpack tidal-web ${tideSflx}
      unpack deezer ${deezerSflx}
      unpack qobuz-web ${qobuzSflx}
      unpack utilities ${utilitiesSflx}
      unpack ytmusic-spotiflac ${ytmSflx}
    '';

  # MORNYE_REGISTRIES is unset, so the registry cannot overwrite the pins.
  seedExtensions = pkgs.writeShellScript "mornye-seed-extensions" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [pkgs.coreutils pkgs.jq]}:$PATH
    target=${lib.escapeShellArg "${home}/containers/mornye/data/extensions"}
    mkdir -p "$target"

    seed() {
      src="$1"
      name="$(basename "$src")"
      version="$(jq -r '.version' "$src/manifest.json")"
      sha="$(jq -r '._registry_sha256 // empty' "$src/manifest.json")"
      dest="$target/$name"

      if [ -f "$dest/manifest.json" ] \
         && [ "$(jq -r '.version' "$dest/manifest.json")" = "$version" ] \
         && [ "$(jq -r '._registry_sha256 // empty' "$dest/manifest.json")" = "$sha" ]; then
        return 0
      fi

      tmp="$target/.$name.tmp"
      rm -rf "$tmp"
      cp -r "$src" "$tmp"
      chmod -R u+rwX "$tmp"
      if [ -f "$dest/settings.json" ]; then
        cp "$dest/settings.json" "$tmp/settings.json"
      fi
      rm -rf "$dest"
      mv "$tmp" "$dest"
    }

    seed ${pinnedExtensions}/tidal-web
    seed ${pinnedExtensions}/deezer
    seed ${pinnedExtensions}/qobuz-web
    seed ${pinnedExtensions}/utilities
    seed ${pinnedExtensions}/ytmusic-spotiflac
  '';

  containerfile = pkgs.writeText "mornye-Containerfile" ''
    FROM docker.io/python:3.12-slim@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016

    ENV PYTHONDONTWRITEBYTECODE=1 \
        PYTHONUNBUFFERED=1 \
        DISPLAY=:99

    # tini/procps for the solver's pkill; Chromium for signed-session
    # handshakes; Xvfb is started on demand by --web.
    RUN apt-get update \
     && apt-get install -y --no-install-recommends \
          tini \
          procps \
          ca-certificates \
          ffmpeg \
          flac \
          nodejs \
          xvfb \
          chromium \
          fonts-liberation \
     && rm -rf /var/lib/apt/lists/*

    WORKDIR /app

    COPY . .

    RUN python3 -m pip install --no-cache-dir .

    ARG APP_UID=1000
    ARG APP_GID=1000
    ENV HOME=/home/mornye

    RUN groupadd --gid "''${APP_GID}" mornye \
     && useradd --uid "''${APP_UID}" --gid "''${APP_GID}" \
          --create-home --home-dir "''${HOME}" mornye \
     && mkdir -p /data /downloads \
                 "''${HOME}/.mornye/extensions" \
                 "''${HOME}/.mornye/signed_sessions" \
     && chown -R mornye:mornye /app /data /downloads "''${HOME}"

    COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
    RUN chmod +x /usr/local/bin/docker-entrypoint.sh

    USER mornye

    ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/docker-entrypoint.sh"]
    CMD ["--help"]
  '';
in {
  homelab.containerDirs = [
    "${home}/containers/mornye/data"
    "${home}/containers/mornye/downloads"
  ];

  sops.secrets."mornye-web-token" = {};

  # sops template: the token is substituted after activation.

  sops.templates = quadlet.mkQuadlet {
    name = "mornye";
    description = "mornye";
    image = "mornye.build";
    userNS = "keep-id:uid=1000,gid=1000";
    network = "container:openwebui";
    volumes = [
      "${home}/containers/mornye/data:/data"
      "${home}/containers/mornye/downloads:/downloads"
    ];
    environment = [
      "MORNYE_DATA_DIR=/data"
      "MORNYE_CACHE_DIR=/data/.cache"
      "MORNYE_DOWNLOAD_DIR=/downloads"
      "MORNYE_WEB_TOKEN=${config.sops.placeholder."mornye-web-token"}"
    ];
    shmSize = "1g";
    exec = "--web --host 127.0.0.1 --port 64500";
    health = {
      cmd = "python3 -c \"import urllib.request; urllib.request.urlopen('http://127.0.0.1:64500/healthz', timeout=5)\"";
      interval = "30s";
      startPeriod = "60s";
      timeout = "10s";
    };
    execStartPre = ["${seedExtensions}"];
    restart = "on-failure";
    timeoutStartSec = "900";
  };

  home.file.".config/containers/systemd/mornye.build".text = ''
    [Unit]
    Description=mornye image build

    [Build]
    ImageTag=localhost/mornye:latest
    File=${containerfile}
    SetWorkingDirectory=${mornyeSrc}

    [Service]
    TimeoutStartSec=900
  '';
}
