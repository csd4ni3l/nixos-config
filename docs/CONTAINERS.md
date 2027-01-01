## How it works

Every container is a rootless podman quadlet. Home Manager renders the units into `~/.config/containers/systemd/` and creates their data directories during activation. Rebuilding a host reloads systemd and restarts changed containers, so there is no compose file or separate deploy step.

Services publish on loopback by default. Anything that needs to be reached from outside goes through a reverse proxy or the Pangolin tunnel, except Frigate on rig which publishes directly for private LAN ranges. Containers that need each other join a shared podman network. Everything else keeps its own network namespace.

Persistent data lives under `~/containers/<service>/` on the persisted filesystem. Secrets come from sops and are injected when the unit is rendered. Images are pinned and updated by scheduled pull requests, with local builds pinned by digest.

Every unit restarts automatically with a short delay. Stop a container through systemd with `systemctl --user stop <name>.service`. Running `podman stop` directly bypasses the unit and systemd starts it again.

## Users

| User | Role |
| --- | --- |
| `user` | The login user. Owns interactive sessions and, on rig, the desktop, Steam and Sunshine. |
| `deploy` | Runs the normal container services. No SSH access. |
| `guest` | Runs the Forgejo Actions runner on publicvm. No SSH access. |

`deploy` and `guest` have lingering enabled, so their user services and containers start at boot and keep running after logout. The split is a security boundary. CI jobs run as `guest` and cannot read `deploy`'s home or secrets or manage its containers. The runner is further confined to its own state directory and runs jobs in unprivileged rootless containers.

SSH accepts only the login user. Reaching a service user means switching locally with `run0`.

## vps

This is the public edge and the only host expected to be reachable from outside.

Pangolin provides the tunnel control plane, Gerbil carries the WireGuard side, Traefik terminates HTTP and TLS for tunneled traffic, and CrowdSec reads Traefik's logs and blocks traffic it considers hostile. They share a network so they find each other by name. Gerbil needs the TUN device and is the one container with extra privileges.

LiveKit provides WebRTC media. Its signaling goes through Traefik on the Pangolin network, while its media ports are published directly and opened on the firewall by the host config.

## homelabvm

Most services sit behind Nginx Proxy Manager. It runs on the host network because it needs the privileged web ports, which means it sees every interface. That is an accepted trade-off rather than something hidden behind another namespace.

Several stacks have their own internal wiring:

- Karakeep uses its own Meilisearch and headless browser. FreshRSS uses its own Postgres. Neither dependency is published outside the stack.
- OpenWebUI's network namespace also hosts the MCP gateway, Mornye and open-terminal. The MCP gateway gives OpenWebUI one endpoint instead of many MCP servers, and open-terminal is reachable only inside that namespace.
- open-terminal is the most privileged service here because it runs arbitrary shell commands. Its containment is the set of mounts it gets, so anything it can reach on the container network should be treated as reachable from a shell.
- The MCP gateway, Mornye and open-terminal are local builds pinned by digest. Their dependencies and extensions are baked in at build time so nothing is fetched at runtime.
- Navidrome has a companion user service that syncs playlists when music files change. The script lives in the Nix store, not in the writable music directory, and the service has a small set of allowed paths.

## rig

The GPU services run as `deploy` and share the GPU.

WyzeBridge exposes the Wyze camera as RTSP on loopback and exposes its WebUI on loopback too. Frigate joins the same internal podman network as WyzeBridge and pulls the camera over RTSP from there, so RTSP never reaches the LAN. Frigate runs the NVR locally with GPU-accelerated detection through ONNX Runtime, recording and snapshots on the persisted disk, and old recordings pruned when space gets low. Its UI and API are published directly on TCP 8971 for private LAN ranges.

llama.cpp and ComfyUI also run on loopback. Both load models on demand and share the GPU, so the `rig-ai` service coordinates handing the GPU between them and holds requests while a backend switches. Nginx exposes the inference endpoints to private LAN ranges behind bearer authentication, and the `rig-ai` service provides a local endpoint that frees both backends before gaming without stopping the containers.

GPU access uses NVIDIA CDI. The NVIDIA container toolkit generates the CDI specification at boot, the GPU containers request the GPU device through it, and `deploy` is in the `video` and `render` groups so rootless podman can open the devices.

## publicvm

`deploy` runs Forgejo and the Pangolin Site connector. The site connector uses userspace WireGuard, so it needs neither capabilities nor a TUN device.

`guest` runs the Forgejo Actions runner, which executes code written by other people. Jobs run as unprivileged rootless containers with no host volumes or IPv6, one at a time, and the runner's state is confined to a persistence mount owned by `guest`. The runner's podman socket belongs to `guest`, not the login user.

## Operational notes

Rootless podman depends on user namespaces. A kernel or sysctl change that restricts unprivileged user namespaces stops every container on every host at once.

Hosts update by hand. There is no automatic rebuild timer. `rebuild` pulls the repository, shows incoming commits and switches the system when run. Pinned image tags are bumped through scheduled Forgejo pull requests and applied on the next rebuild.

## Adding a container

1. Add a module under `home/modules/server/containers/`, using the quadlet helpers so networking, restarts and unit generation stay consistent.
2. Declare every data directory so Home Manager creates it under the persisted home.
3. Use a sops template when the container needs secrets. Keep the secret names and values in the module, not in documentation.
4. Publish web services on loopback. Join an existing podman network only when the container needs to talk to another container.
5. Import the module in the matching `home/deploy-<host>.nix` or `home/guest-<host>.nix`.
6. Open a firewall port only when something genuinely needs to connect from outside, and only on the vps.

Home Manager activation reloads the quadlets, so there is no manual reload step.
