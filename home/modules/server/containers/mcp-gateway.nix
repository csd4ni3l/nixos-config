{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  home = config.home.homeDirectory;

  quadlet = import ../quadlet.nix {inherit config lib;};

  ntfyTopics = "mcp";

  slskSrc = pkgs.applyPatches {
    name = "slsk-mcp-src";
    src = pkgs.fetchFromGitHub {
      owner = "voidtype";
      repo = "slsk_mcp";
      rev = "df06ca17e2931246b1f139abf028a22e808da7a3";
      hash = "sha256-fnBXTmAvGec6WPrjrj/tGF1Na99RM3VuRdVpls3lHgg=";
    };
    patches = [./slsk-dest-dir.patch];
  };

  ncoreSrc = pkgs.fetchgit {
    url = "https://git.csd4ni3l.hu/csd4ni3l/ncore-mcp.git";
    rev = "0bc638e9b444551b9b7af4a85a9c809513789246";
    hash = "sha256-j6n0aZxQAwgKL6bUFpV1uv4X+7OF2RqRXWXU9papQpU=";
  };

  mcpGatewaySrc = pkgs.fetchgit {
    url = "https://git.csd4ni3l.hu/csd4ni3l/mcp-gateway.git";
    rev = "93d307892c81737323b92cb4ed5ca926eb213d51";
    hash = "sha256-cz7t5pxQb2xdsOIl59ibKWXX9PVm8lXCewId57FXY7w=";
  };

  # Merge the MCP sources into the slsk build context so all COPY paths resolve.
  gatewayContext = pkgs.runCommand "mcp-gateway-build-context" {} ''
    cp -a ${slskSrc}/. $out/
    chmod -R u+w $out
    cp -a ${./../../../../pkgs/mornye-mcp} $out/mornye-mcp
    cp -a ${mcpGatewaySrc} $out/mcp-gateway
    cp -a ${ncoreSrc} $out/ncore-mcp
  '';

  mornyeMcpFingerprint = builtins.hashString "sha256" (toString (builtins.path {
    path = ./../../../../pkgs/mornye-mcp;
    name = "mornye-mcp-src";
  }));

  containerfile = pkgs.writeText "mcp-gateway-Containerfile" ''
    FROM docker.io/python:3.12-slim@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016

    USER root

    RUN groupadd --gid 1001 gateway \
     && useradd --uid 1001 --gid 1001 --create-home --home-dir /home/gateway \
          --shell /usr/sbin/nologin gateway

    RUN apt-get update \
     && apt-get install -y --no-install-recommends ca-certificates curl gnupg git \
     && curl -fsSL https://deb.nodesource.com/setup_24.x -o /tmp/nodesource.sh \
     && bash /tmp/nodesource.sh \
     && apt-get install -y --no-install-recommends nodejs \
     && rm -f /tmp/nodesource.sh \
     && rm -rf /var/lib/apt/lists/* \
     && node --version | grep -q '^v24\.'

    RUN curl -LsSf https://astral.sh/uv/install.sh -o /tmp/uv-install.sh \
     && env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh /tmp/uv-install.sh \
     && rm -f /tmp/uv-install.sh

    RUN npm install -g --no-fund --no-audit \
          navidrome-mcp@2.6.0 \
          @ni-c/freshrss-mcp@0.3.2 \
          @ni-c/ntfy-mcp@0.3.0 \
          open-meteo-mcp-server@2.5.2 \
          mcp-lrclib@2.0.1 \
          musicbrainz-mcp@1.2.6 \
          @safedep/vet@1.20.0

    RUN mkdir -p /opt/playwright-mcp \
     && printf '%s\n' '{"name":"playwright-mcp-patchright","private":true,"dependencies":{"@playwright/mcp":"0.0.80"},"overrides":{"playwright-core":"npm:patchright-core@1.63.0"}}' > /opt/playwright-mcp/package.json \
     && npm install --prefix /opt/playwright-mcp --no-fund --no-audit \
     && ln -s /opt/playwright-mcp/node_modules/.bin/playwright-mcp /usr/local/bin/playwright-mcp \
     && npm cache clean --force

    RUN npx -y playwright@1.63.0 install --with-deps chrome \
     && rm -rf /root/.npm /var/lib/apt/lists/*

    ENV UV_CACHE_DIR=/opt/uv/cache
    ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python
    ENV UV_PROJECT_ENVIRONMENT=/opt/slsk-venv

    WORKDIR /build/slsk
    COPY pyproject.toml uv.lock ./
    RUN uv sync --frozen --no-dev --no-install-project
    COPY . .
    COPY --chown=gateway:gateway mornye-mcp /build/mornye-mcp
    COPY --chown=gateway:gateway ncore-mcp /build/ncore-mcp
    COPY --chown=gateway:gateway mcp-gateway /build/mcp-gateway
    RUN uv sync --frozen --no-dev \
     && chmod -R a+rX /opt/slsk-venv /opt/uv \
     && cd /build/ncore-mcp \
     && UV_PROJECT_ENVIRONMENT=/opt/ncore-venv uv sync --frozen --no-dev \
     && chmod -R a+rX /opt/ncore-venv \
     && python3 -m pip install --no-cache-dir /build/mcp-gateway

    RUN mkdir -p /home/gateway/.local /home/gateway/.cache \
     && chown -R gateway:gateway /home/gateway /opt/uv/cache
    USER gateway
    ENV HOME=/home/gateway
    ENV UV_TOOL_BIN_DIR=/home/gateway/.local/bin
    RUN uv tool install mcp-nixos==3.1.0 \
     && uv tool install 'qbt-kit[mcp]==0.1.3'

    ARG MORNYE_MCP_FINGERPRINT=unknown
    RUN echo "mornye-mcp source fingerprint: ''${MORNYE_MCP_FINGERPRINT}" \
     && uv tool install --from /build/mornye-mcp mornye-mcp --force --no-cache

    CMD ["mcp-gateway", "--config", "/config.yaml"]
  '';
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/playwright-mcp"
    "${config.home.homeDirectory}/containers/mcp-gateway/torrents"
  ];

  sops.secrets."navidrome-mcp-navidrome-url" = {};
  sops.secrets."navidrome-mcp-navidrome-username" = {};
  sops.secrets."navidrome-mcp-navidrome-password" = {};
  sops.secrets."slsk-mcp-username" = {};
  sops.secrets."slsk-mcp-password" = {};
  sops.secrets."mcp-gateway-token" = {};
  sops.secrets."mornye-web-token" = {};
  sops.secrets."freshrss-mcp-url" = {};
  sops.secrets."freshrss-mcp-user" = {};
  sops.secrets."freshrss-mcp-api-password" = {};
  sops.secrets."ntfy-mcp-url" = {};
  sops.secrets."vikunja-mcp-url" = {};
  sops.secrets."vikunja-mcp-token" = {};
  sops.secrets."ncore-mcp-username" = {};
  sops.secrets."ncore-mcp-password" = {};
  sops.secrets."qbittorrent-mcp-url" = {};
  sops.secrets."qbittorrent-mcp-username" = {};
  sops.secrets."qbittorrent-mcp-password" = {};
  sops.secrets."degoog-mcp-auth-token" = {};

  sops.templates."mcp-gateway-config".content = ''
    server:
      host: 0.0.0.0
      port: 39400
    auth:
      enabled: true
      bearer_token: "${config.sops.placeholder."mcp-gateway-token"}"
      public_paths:
        - /health
    backends:
      navidrome:
        description: "Navidrome music library and radio station management"
        command: navidrome-mcp
        env:
          NAVIDROME_URL: "${config.sops.placeholder."navidrome-mcp-navidrome-url"}"
          NAVIDROME_USERNAME: "${config.sops.placeholder."navidrome-mcp-navidrome-username"}"
          NAVIDROME_PASSWORD: "${config.sops.placeholder."navidrome-mcp-navidrome-password"}"
      slsk:
        description: "Soulseek file search and download"
        command: /opt/slsk-venv/bin/slsk-mcp
        cwd: /home/gateway
        env:
          SLSK_USERNAME: "${config.sops.placeholder."slsk-mcp-username"}"
          SLSK_PASSWORD: "${config.sops.placeholder."slsk-mcp-password"}"
          SLSK_DOWNLOAD_DIR: /music
      freshrss:
        description: "FreshRSS feed reader"
        command: freshrss-mcp
        env:
          FRESHRSS_URL: "${config.sops.placeholder."freshrss-mcp-url"}"
          FRESHRSS_USER: "${config.sops.placeholder."freshrss-mcp-user"}"
          FRESHRSS_API_PASSWORD: "${config.sops.placeholder."freshrss-mcp-api-password"}"
      ntfy:
        description: "ntfy push notifications"
        command: ntfy-mcp
        env:
          NTFY_URL: "${config.sops.placeholder."ntfy-mcp-url"}"
          NTFY_TOPICS: "${ntfyTopics}"
      lrclib:
        description: "LRCLIB lyrics search, plain and time-synced (keyless)"
        command: mcp-lrclib
      musicbrainz:
        description: "MusicBrainz music metadata, cover art, tags/ratings (reads keyless)"
        command: musicbrainz-mcp
      open-meteo:
        description: "Open-Meteo weather forecast and geocoding (keyless)"
        command: open-meteo-mcp-server
      nixos:
        description: "NixOS package and option search"
        command: /home/gateway/.local/bin/mcp-nixos
      mornye:
        description: "Extension-based music downloader (Tidal/Deezer/Qobuz) + job queue"
        command: /home/gateway/.local/bin/mornye-mcp
        env:
          MORNYE_URL: "http://127.0.0.1:64500"
          MORNYE_WEB_TOKEN: "${config.sops.placeholder."mornye-web-token"}"
      vet:
        description: "SafeDep vet supply-chain scanning"
        command: vet -l /tmp/vet-mcp.log server mcp --server-type stdio
        env:
          VET_DISABLE_TELEMETRY: "true"
      playwright:
        description: "Undetected browser automation (Patchright)"
        command: playwright-mcp --config /etc/playwright-mcp/config.json --isolated --no-sandbox
      vikunja:
        description: "Vikunja tasks, projects and labels (official MCP)"
        http_url: "${config.sops.placeholder."vikunja-mcp-url"}"
        streamable_http: true
        headers:
          Authorization: "Bearer ${config.sops.placeholder."vikunja-mcp-token"}"
      ncore:
        description: "nCore torrent search, details and .torrent downloads (read-only)"
        command: /opt/ncore-venv/bin/ncore-mcp
        env:
          NCORE_USERNAME: "${config.sops.placeholder."ncore-mcp-username"}"
          NCORE_PASSWORD: "${config.sops.placeholder."ncore-mcp-password"}"
          NCORE_DOWNLOAD_DIR: /torrents
      qbittorrent:
        description: "qBittorrent torrent management"
        command: /home/gateway/.local/bin/qbt-mcp
        env:
          QBT_URL: "${config.sops.placeholder."qbittorrent-mcp-url"}"
          QBT_USERNAME: "${config.sops.placeholder."qbittorrent-mcp-username"}"
          QBT_PASSWORD: "${config.sops.placeholder."qbittorrent-mcp-password"}"
      degoog:
        description: "Degoog web search, scraping and research"
        http_url: "http://127.0.0.1:4443/mcp"
        streamable_http: true
        headers:
          Authorization: "Bearer ${config.sops.placeholder."degoog-mcp-auth-token"}"
  '';

  home.file.".config/playwright-mcp/config.json".text = ''
    {
      "browser": {
        "launchOptions": {
          "channel": "chrome",
          "headless": true
        },
        "contextOptions": {
          "locale": "hu-HU",
          "timezoneId": "Europe/Budapest",
          "viewport": {"width": 1440, "height": 900}
        }
      }
    }
  '';

  home.file.".config/containers/systemd/mcp-gateway.build".text = ''
    [Unit]
    Description=mcp-gateway image build

    [Build]
    ImageTag=localhost/mcp-gateway:latest
    File=${containerfile}
    SetWorkingDirectory=${gatewayContext}
  '';

  home.file.".config/containers/systemd/mcp-gateway.container".text = quadlet.renderContainer {
    name = "mcp-gateway";
    description = "mcp-gateway";
    image = "localhost/mcp-gateway:latest";
    userNS = "keep-id:uid=1001,gid=1001";
    network = "container:openwebui";
    volumes = [
      "${home}/.config/sops-nix/secrets/rendered/mcp-gateway-config:/config.yaml:ro"
      "${home}/containers/navidrome/music:/music"
      "${home}/containers/mcp-gateway/torrents:/torrents"
      "${home}/.config/playwright-mcp/config.json:/etc/playwright-mcp/config.json:ro"
    ];
    environment = ["MCP_GATEWAY_LOG_LEVEL=info"];
    execStartPre = [
      "${pkgs.podman}/bin/podman build --build-arg MORNYE_MCP_FINGERPRINT=${mornyeMcpFingerprint} -t localhost/mcp-gateway:latest -f ${containerfile} ${gatewayContext}"
    ];
    timeoutStartSec = "900";
  };
}
