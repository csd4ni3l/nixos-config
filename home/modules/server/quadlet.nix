# Renders a podman quadlet unit as a sops template, so the unit is written as
# plain text into the user's quadlet directory and secrets can be interpolated
# into it.
{
  lib,
  config,
  ...
}: let
  quadletDir = "${config.home.homeDirectory}/.config/containers/systemd";

  toLines = entries: lib.concatStringsSep "\n" entries;

  render = {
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
    capabilities ? [],
    tmpfs ? [],
    shmSize ? null,
    workingDirectory ? null,
    execStartPre ? [],
    health ? null,
    wants ? [],
    after ? ["network-online.target"],
    restart ? null,
    timeoutStartSec ? null,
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
      ++ map (c: "AddCapability=${c}") capabilities
      ++ map (t: "Tmpfs=${t}") tmpfs
      ++ lib.optionals (shmSize != null) ["ShmSize=${shmSize}"]
      ++ lib.optionals (workingDirectory != null) ["SetWorkingDirectory=${workingDirectory}"]
      ++ map (e: "ExecStartPre=${e}") execStartPre
      ++ (
        if health == null
        then []
        else ["HealthCmd=${health.cmd}" "HealthInterval=${health.interval}" "HealthRetries=3" "HealthStartPeriod=${health.startPeriod}" "HealthTimeout=${health.timeout}"]
      );

    service =
      lib.optionals (restart != null) ["Restart=${restart}"]
      ++ lib.optionals (timeoutStartSec != null) ["TimeoutStartSec=${timeoutStartSec}"];

    sections =
      ["[Unit]\n${toLines unit}" "[Container]\n${toLines container}"]
      ++ lib.optionals (service != []) ["[Service]\n${toLines service}"]
      ++ ["[Install]\n${toLines ["WantedBy=default.target"]}"];
  in "${toLines sections}\n";
in {
  # Returns a sops template for a quadlet unit named <name>.container.
  mkQuadlet = spec: let
    rendered = render spec;
  in {
    "${spec.name}-container" = {
      path = "${quadletDir}/${spec.name}.container";
      content = rendered;
    };
  };
}
