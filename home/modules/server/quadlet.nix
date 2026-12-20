# Renders podman quadlet units. Units are described as data and written either
# as a sops template, so secrets can be interpolated, or as a plain home file.
{
  lib,
  config,
  ...
}: let
  quadletDir = ".config/containers/systemd";

  toLines = entries: lib.concatStringsSep "\n" entries;

  renderContainer = {
    name,
    description,
    image,
    containerName ? name,
    exec ? null,
    userNS ? null,
    user ? null,
    network ? null,
    ports ? [],
    volumes ? [],
    environment ? [],
    devices ? [],
    podmanArgs ? [],
    capabilities ? [],
    tmpfs ? [],
    shmSize ? null,
    workingDirectory ? null,
    execStartPre ? [],
    health ? null,
    wants ? [],
    after ? ["network-online.target"],
    restart ? "always",
    restartSec ? "5s",
    timeoutStartSec ? null,
    install ? true,
  }: let
    unit = ["Description=${description}"] ++ map (w: "Wants=${w}") wants ++ map (a: "After=${a}") after;

    container =
      ["ContainerName=${containerName}" "Image=${image}"]
      ++ lib.optionals (exec != null) ["Exec=${exec}"]
      ++ lib.optionals (userNS != null) ["UserNS=${userNS}"]
      ++ lib.optionals (user != null) ["User=${user}"]
      ++ lib.optionals (network != null) ["Network=${network}"]
      ++ map (p: "PublishPort=${p}") ports
      ++ map (v: "Volume=${v}") volumes
      ++ map (e: "Environment=${e}") environment
      ++ map (d: "AddDevice=${d}") devices
      ++ map (a: "PodmanArgs=${a}") podmanArgs
      ++ map (c: "AddCapability=${c}") capabilities
      ++ map (t: "Tmpfs=${t}") tmpfs
      ++ lib.optionals (shmSize != null) ["ShmSize=${shmSize}"]
      ++ lib.optionals (workingDirectory != null) ["SetWorkingDirectory=${workingDirectory}"]
      ++ (
        if health == null
        then []
        else
          ["HealthCmd=${health.cmd}"]
          ++ lib.optionals ((health.interval or null) != null) ["HealthInterval=${health.interval}"]
          ++ lib.optionals ((health.retries or 3) != null) ["HealthRetries=${toString (health.retries or 3)}"]
          ++ lib.optionals ((health.startPeriod or null) != null) ["HealthStartPeriod=${health.startPeriod}"]
          ++ lib.optionals ((health.timeout or null) != null) ["HealthTimeout=${health.timeout}"]
      );

    service =
      lib.optionals (restart != null) ["Restart=${restart}"]
      ++ lib.optionals (restartSec != null) ["RestartSec=${restartSec}"]
      ++ lib.optionals (timeoutStartSec != null) ["TimeoutStartSec=${timeoutStartSec}"]
      ++ map (e: "ExecStartPre=${e}") execStartPre;

    sections =
      ["[Unit]\n${toLines unit}" "[Container]\n${toLines container}"]
      ++ lib.optionals (service != []) ["[Service]\n${toLines service}"]
      ++ lib.optionals install ["[Install]\n${toLines ["WantedBy=default.target"]}"];
  in "${toLines sections}\n";

  renderNetwork = {
    name,
    networkName ? name,
    subnet ? null,
    gateway ? null,
    ipv6 ? null,
  }: let
    network =
      ["NetworkName=${networkName}"]
      ++ lib.optionals (subnet != null) ["Subnet=${subnet}"]
      ++ lib.optionals (gateway != null) ["Gateway=${gateway}"]
      ++ lib.optionals (ipv6 != null) ["IPv6=${toString ipv6}"];
  in "[Network]\n${toLines network}\n";
in {
  # renders the unit text directly, for modules that write it themselves
  inherit renderContainer renderNetwork;

  # sops template for the unit <name>.container, so secrets can be interpolated.
  mkQuadlet = spec: {
    "${spec.name}-container" = {
      path = "${config.home.homeDirectory}/${quadletDir}/${spec.name}.container";
      content = renderContainer spec;
    };
  };

  # Plain home file for the unit <name>.container, for units without secrets.
  mkQuadletFile = spec: {
    "${quadletDir}/${spec.name}.container" = {
      text = renderContainer spec;
    };
  };

  mkNetworkFile = spec: {
    "${quadletDir}/${spec.name}.network" = {
      text = renderNetwork spec;
    };
  };
}
