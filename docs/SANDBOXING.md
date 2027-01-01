## The model

Every sandboxed app is wrapped in bubblewrap at build time. The wrapper starts the app in a new mount namespace where almost nothing exists. The home directory is an empty tmpfs, and only explicitly listed paths are bind-mounted back in. User, IPC, PID, UTS, cgroup and network namespaces are unshared unless the app needs them. The environment is cleared and rebuilt from scratch.

Paths that are not bound simply do not exist. An app that asks for a missing file gets no error that reveals whether the file exists on the host.

## What every jail gets

The base wrapper and shared combinators provide a small, consistent environment:

- A synthetic `/proc` for the new PID namespace and a minimal `/dev`.
- A private tmpfs for `/tmp` and an empty tmpfs for the home directory before app-specific binds are added.
- Read-only access to the Nix store, the system profile, Nix user settings, font configuration and GTK/Qt configuration.
- A generated `/etc` with release information, profiles, and fake passwd and group files containing only root and the current user.
- The Wayland compositor socket, PipeWire and Pulse sockets, GPU devices when present, and the current session runtime directory.
- A private tmpfs cache so caches from one app are not shared with another.
- Environment variables for locale, user identity, appearance and the forwarded `PATH`.
- `--die-with-parent` and a new session so child processes do not outlive the app.

Because the home directory starts empty, apps only read and write what is explicitly bound. Settings that reset or saves that vanish are usually a missing bind, not corruption. Caches are per jail by default. Browsers, chat clients, music clients and Zed bind host cache directories so their font, shader and runtime caches survive between launches.

The system profile is mounted whole. A jailed app can therefore run anything in the system profile, including `run0`. The sandbox limits filesystem access, not the programs available to the app.

## D-Bus

D-Bus traffic goes through xdg-dbus-proxy, which the wrapper starts on the host before exposing the socket inside the jail. Only a narrow set of names is allowed. Apps can talk to the core desktop bus, the file manager, accessibility services, notifications and the desktop portal. They can own their own bus name.

The portal interface is what makes file pickers, printing and dialogs work, and it is also the widest gap in the policy. The wildcard covers the Secret portal, so an app can ask the keyring for secrets. Coding agents opencode and freehand do not get a D-Bus proxy or a session bus at all.

## Network

Jails have two network states. With network access, the jail shares the host network namespace and also gets the files needed for DNS and TLS, including resolver configuration, hosts, NSS configuration, CA certificates, timezone data and its own hostname. Browsers, downloaders and updaters need this.

Without network access, the network namespace is unshared. The app gets loopback and nothing else, with no outbound sockets, DNS or CA bundle. OBS, Kdenlive and Audacity run this way because they do not need to reach the network.

Neither mode filters egress. An app with network access can reach the router, the local network and anything the login user can reach, including Tor Browser.

## What apps can touch

Each app's module lists its own mounts and network access. The pattern is deliberate and narrow:

- Browsers get their profile, cache and Downloads directory, plus a bounded place for browser-managed files. Firefox can optionally get full `/dev` access or only a FIDO token.
- The ArtCraft document apps need `~/Documents` and `~/Downloads` so documents open and save where the user expects. Vector and photo tools also get Pictures.
- Media players read the media directories. Editors write to the project or media directory they work on.
- Game launchers and Steam get their own state directories, device nodes, controllers, `/sys`, `/run/media` and shader caches.
- Coding agents get their own state, configuration and the current working directory.
- Terminal-oriented tools use the terminal combinators instead of the full GUI set.
- open-terminal is a long-running user service rather than a launched app. It can execute shell commands, so its containment comes from the mounts it receives, including music, projects, games and removable media. Anything reachable on its network is effectively reachable from that shell.

Some apps still run with no network access even on the laptop. The list is in the app modules and in [APPS.md](APPS.md).

## Steam

Steam keeps its own NixOS bubblewrap FHS wrapper and runs it nested inside the jail.nix sandbox. Bubblewrap binds are recursive, so the inner wrapper sees the jail's view of the filesystem rather than the host's.

Binding the whole root read-only was attempted and failed because NixOS fills `/bin`, `/lib64` and `/etc` with symlinks and bubblewrap cannot mount over a symlink. The jail stays on an empty root. That is also what makes the nested Steam wrapper safe, because it can only mount paths the outer jail already exposed.

Steam gets its own directories, Downloads, removable media, shader caches, input devices, the sync device for Proton, audio and hidraw nodes for rumble and LEDs. `/sys` is bound whole because the GPU bindings do not cover everything Steam checks.

There are a few consequences:

- There is no system bus proxy, so the Big Picture battery indicator does not work.
- Games that save outside the Steam directory lose those saves on exit unless a writable bind is added.
- Crash dumps go to `/tmp` inside the jail and disappear when the app exits.

## Resetting configuration

Some apps have no configuration directory bound. Their directory may exist because the host creates it, but that does not mean it is visible inside the jail. The result is that preferences, layout, recent files or connection lists reset between launches.

This affects apps such as mpv, Kdenlive, Nicotine+, Obsidian and Ghidra. The fix is a writable bind in the app's module, not a change to persistence.

## Downloads

Firefox can write to four places, its profile, its cache, Downloads and a browser-managed documents directory. It cannot see the rest of the home directory, projects, media or SSH keys. To upload a file, copy it to Downloads first and use the picker or drag it from Nautilus. Saves from web pages land in Downloads.

The file picker shows only the jail's filesystem, which is the empty home plus those four binds. It cannot save into a project directory. Downloads is not persisted unless explicitly added, so files there disappear on reboot.

The ArtCraft apps are the opposite. They can read and write all of Documents and Downloads, so files stay where they are.

## Adding a sandboxed app

1. Create a module under `modules/features/jail.nix/programs/<category>/`.
2. Import the shared jail library and call `jail.mkSandboxed` with the package, the binary name and the permissions for that app.
3. Use the default GUI permissions for graphical apps or the common access set for terminal tools. Add network access only when the app needs it.
4. Add writable binds for state the app must keep, read-only binds for data it needs to read, and the non-failing variants where a path may not exist yet.
5. Add the app's own D-Bus name to its wrapper if it needs to own one. Shared names belong in the combinators.
6. Add every new writable path to the directory creation service. The path must exist before bubblewrap starts.
7. Import the module in the framework16 host configuration.

The generated wrapper lives in the system profile. Its final bubblewrap invocation is the full record of the binds and namespaces the app receives.

## Where the model ends

The jail shares the login user's UID. It stops an app from reading files it was not given, but it does not stop the app from asking for access. Desktop portals are reachable, `run0` is in the profile and a jailed app can show a file picker or a root prompt. Approving one gives that app the user's privileges. The Secret portal also lets it ask for keyring items.

There is no seccomp filtering. The shared library has a combinator for it, but the current configuration does not use it. Any syscall the kernel allows is available. Namespaces and mounts are the whole boundary.

X11 is not isolated. X11 applications can see other windows and the display through Xwayland, so treat those apps as trusted. Firefox can receive full `/dev` access on the laptop, and Fedora Media Writer always needs it to write disk images. Full `/dev` covers cameras and microphones. GeForce Infinity gets input and hidraw devices for controllers.

Non-failing binds fail silently. A typo in a `try-` bind gives an app with missing access and no error.

`--die-with-parent` is enabled. An app that daemonises loses its sandbox when the parent exits. Ghidra backgrounds its JVM by default and was patched to stay in the foreground. Zed also starts in the foreground for the same reason.

Zed can write all of `~/Projects`, and Ghidra can write its project subtree. A bad repository or binary in those trees is inside the boundary.

This is an application-level boundary. A compromised app that finds a kernel or D-Bus bug is not stopped by it. AppArmor or SELinux would add another layer, and neither is stable on NixOS yet.

Only framework16 is sandboxed. The servers and rig do not use jail.nix for their desktop applications.

zsh does not work inside the opencode jail. Home Manager stores the zsh configuration under `~/.config/zsh`, which is not bound there, so zsh falls back to `/bin/sh`. Zed binds that directory, which is why its terminal works normally.
