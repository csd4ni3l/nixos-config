## Desktop environment

The laptop runs niri as a scrollable, keyboard-driven Wayland compositor with Dux Shell for the bar, launcher, notifications, control center and lockscreen. Dux Greeter handles login. X11-only applications run through xwayland-satellite.

Stylix applies the Nord base16 theme across the desktop. Firefox, Zed, MangoHud and Qt are themed by hand because Stylix would overwrite their own styling. The desktop uses Inter, DejaVu Serif, JetBrainsMono Nerd Font, Noto Color Emoji and the Bibata cursor.

Audio uses PipeWire with WirePlumber, plus ALSA and Pulse compatibility for older applications. `mpris-proxy` exposes media controls so headset buttons work. `gnome-keyring` holds secrets, `wl-mirror` provides screen mirroring, and xdg-desktop-portal runs both GTK and GNOME backends so sandboxed apps can open files.

## Applications

Most desktop applications run inside a jail.nix sandbox. Browsers, chat clients, the ArtCraft document suite, media players and editors, 3D printing tools, coding agents and game launchers are sandboxed with access only to the files and devices they need. See [SANDBOXING.md](SANDBOXING.md) for the model and its limits.

System utilities stay unsandboxed because they need broad access to the session or hardware. This includes the file manager, image viewer, archive manager, audio mixer, system monitor, terminal, virtual machine manager and backup client. Mission Center is one example, because monitoring system resources closely is not useful inside a namespace with a filtered view of the machine.

Source files open in GNOME Text Editor by default rather than Zed. Zed is sandboxed and cannot be launched repeatedly against different files without creating separate jails. It also cannot see files outside its bound paths. Zed is still available for development work when those constraints are acceptable.

Directories, text files, images, PDFs, office documents, archives, audio, video and web links have default applications configured for each type. The Craft suite handles its own formats. SVG files open in VectorCraft and common layered image formats open in PhotoCraft.

## Browser

Firefox is configured through locked enterprise policies and an arkenfox `user.js`. The policies prevent Firefox from overriding these settings:

- Telemetry, studies, accounts, screenshots, Pocket, recommendations, profile import, the master password and the desktop background are disabled.
- AI features are disabled and locked. Translations remain available.
- Firefox's password manager and autofill are disabled because Bitwarden handles credentials.
- Tracking protection is strict, HTTPS-only mode is enforced, and the URL shortener allowlist is delegated to uBlock Origin.
- Cookies, cache, form data and sessions are cleared on shutdown except for an allowlist of sites where staying signed in matters.
- uBlock Origin, Bitwarden and the Nord theme are force-installed from AMO. Other extensions are blocked.
- DNS over HTTPS is disabled and locked. The VPN and local resolver handle DNS.
- Downloads go to `~/Downloads`, which is one of the few paths Firefox can write to.

The arkenfox configuration adds fingerprint resistance and English locale spoofing. It disables URL bar suggestions, prefetching, DRM and machine learning features. History stays enabled and survives restarts.

The default search engine is self-hosted `degoog` on homelabvm, aliased as `@dg`. Normal and private windows both use it.

## Gaming

Steam, Heroic Games Launcher, Prism Launcher, ProtonPlus, Anime Game Launcher, GeForce Infinity and the game launchers all run inside jail.nix sandboxes. Gamescope provides the nested compositor, GameMode adjusts CPU governor and priority while a game runs, and `ntsync` improves synchronisation for Windows primitives. MangoHud and amdgpu_top provide monitoring and overlays. `dmemcg-booster` manages cgroup limits for foreground games.

Anime Game Launcher comes from a third-party flake and has telemetry domains blocked at the network level. MangoHud has a hand-written theme, so Stylix leaves it alone.

On rig, games and desktop applications run unsandboxed as the login user. Sunshine streams the session to framework16 through Moonlight. Free the AI models before gaming because the GPU is shared between the AI containers and the desktop.

## Virtualisation

virt-manager connects to the rootless `qemu://session` URI. The login user is not in the `libvirtd` group because that group grants access to rootful QEMU. Rootless podman uses pasta for networking, and docker-compose is available for local stacks on the laptop.

Every virtual machine needs a built-in Virtio SCSI controller and a built-in Virtio network card. Kernel modules cannot load after boot, so a module needed for root storage or networking would arrive too late. See [HARDENING.md](HARDENING.md) and the installation notes in the README.

## Backups

The laptop runs an hourly proxmox-backup-client timer over the persisted home directory. It excludes caches, Steam libraries, toolchains, images and virtual disks. Run `backup-size [depth]` to inspect what would be included and how large it is. The servers do not run this backup job.
