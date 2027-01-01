## Overview

Every host shares the same mainline kernel flags, large module blacklist, runtime module lock, SecureBlue sysctl set, systemd service hardening, lack of SUID binaries, `run0` in place of `sudo`, restricted SSH, closed firewall and impermanent root filesystem.

The laptop carries the physical security controls. It is the machine that travels and accepts random devices, so it gets USBGuard, PAM lockout and MAC randomisation. The servers are keys-only SSH hosts where those controls would mostly get in the way. rig is a desktop tower with a fixed set of preloaded hardware and a shared GPU, so it has its own boot and graphics exceptions.

## Kernel

Every host runs the mainline kernel. The hardened kernel is not usable because it disables user namespaces, which rootless podman and every jail depend on.

The kernel parameters cover speculative execution mitigations, heap zeroing, IOMMU isolation, KVM memory encryption, entropy sources and log noise. They have a cost. The mitigation set, slab zeroing options and `slab_nomerge` reduce performance in memory-heavy work and games. IOMMU isolation gives every device its own domain. Legacy 32-bit interfaces and CPU entropy trust are disabled.

A large module blacklist removes unused network protocols, IPsec, Sun RPC, NFS, CIFS, 9p, ceph, legacy filesystems, FireWire, Thunderbolt, GNSS, TV tuners, joystick and gameport drivers, CAN bus, RDMA, debug modules and a few modules involved in recent kernel exploits. Bluetooth stays enabled. Kernel-side NFS, CIFS, 9p and squashfs mounts are unavailable as a result, but userspace implementations such as gvfs still work.

The runtime module lock means nothing loads after boot. Each host preloads the storage, input, network, audio, firewall and graphics modules it needs. New hardware requires a rebuild and an updated preload list. Virtual machines need built-in Virtio SCSI and network drivers for the same reason. On rig, the NVIDIA modules are preloaded so the container toolkit can create the CDI device nodes at boot.

## sysctl

The shared sysctl set comes from SecureBlue and adds a few local restrictions. The effects worth knowing are:

- `ping` is blocked, although other ICMP types still work so path MTU discovery can function.
- `io_uring` is disabled system-wide, not only for unprivileged users.
- Core dumps are disabled.
- `perf`, eBPF profiling and attaching to processes you did not start require privileges.
- `kexec` is disabled, so changing kernels requires a reboot.
- `dmesg` is restricted for unprivileged users.
- Reverse path filtering is strict, which can break networks with unusual routing or middleboxes.

`kernel-hardening-checker` and `lynis` are installed on every host to check whether settings survived a nixpkgs update.

## No SUID

`sudo` is replaced by `run0`, which always asks for the root password. SUID binaries are stripped or replaced with file capabilities. `su`, `newgrp`, `sg`, `pkexec` and the QEMU bridge helper are removed. Other binaries such as `fusermount3`, `unix_chkpwd`, `gamemoded`, `gnome-keyring-daemon` and the uid/gid mapping helpers keep only the specific capabilities they need.

`nosuid` is mounted on the root filesystem, `/persist` and `/boot`, and on `/nix` on the VMs. The laptop and rig leave `/nix` executable without `nosuid` because otherwise the file capabilities would be ignored. The kernel ignores file capabilities on a `nosuid` filesystem, so those capabilities do not work on the VMs and FUSE is unavailable there. Rootless podman uses native overlay and is unaffected.

`sudo` still exists as a symlink to `run0` for compatibility. It does not understand sudo options.

## Login controls and USB devices

PAM faillock is enabled on the laptop. Three failed attempts on login, `run0`, `su`, SSH or polkit lock the account out for thirty minutes. The counters live in tmpfs and clear on reboot. Recovery needs access to the console.

USBGuard is also laptop-only and blocks devices by default. Every USB stick, phone, headset, camera, key or printer needs a rule before it works. The rules are stored in a sops secret. Devices present at boot use a separate policy, so a bad rule can disable a device before login. The built-in Framework keyboard survives because it is on the internal platform path.

## Systemd services

Most services run with a strict filesystem view, no new privileges, a protected home directory, a narrowed address family list and native syscall architecture. NetworkManager and Bluetooth get stricter device policies, hidden other processes and syscall filters on top. Polkit, fwupd, dbus-broker, upower and other core services get lighter versions of the same treatment.

Some services stay unhardened where strict settings break them. `udisks2` needs broader access to mount removable media. `journald`, `logind`, PipeWire, WirePlumber and gnome-keyring are also left with their defaults. NetworkManager gets only the TUN device it needs for VPNs and Tor, and it cannot load JIT code.

The approach is iterative. Add hardening, test what breaks, keep the restrictive setting or back off one directive. Expect to revisit this after nixpkgs updates.

## Network

Firewalls are closed by default. The VPS is the only host with public ingress. It exposes the Pangolin tunnel, the reverse proxy and LiveKit media. homelabvm allows web traffic from the LAN so its reverse proxy can serve certificates and sites. publicvm accepts only SSH and reaches everything else through the tunnel. rig allows SSH, Sunshine game streaming, Frigate and authenticated inference endpoints for private LAN ranges. There is no Tailscale or Pangolin connector on rig.

The inference proxy on rig sits in front of llama.cpp, ComfyUI and the model coordination service. Requests require a bearer token from sops, and the token is stripped before forwarding.

DNS goes through dnscrypt-proxy with a fixed resolver list. There is no split DNS and no per-app filtering. Programs that ignore `/etc/resolv.conf`, including containers with hardcoded resolvers or applications with built-in DNS over HTTPS, bypass it. Firefox has built-in DNS over HTTPS disabled and locked.

SSH accepts keys only. Root login, password authentication and forwarding are disabled. `AllowUsers` permits only the login user, so container users are reached locally with `run0 su`. Because forwarding is disabled, services bound to localhost are reached through the reverse proxy or tunnel instead.

On the laptop, Wi-Fi and Ethernet interfaces randomise MAC addresses, and Wi-Fi scans randomise as well. Networks that identify clients by hardware address, such as enterprise 802.1X setups or router allowlists, will not recognise the machine.

CrowdSec runs as a rootless container on the VPS and reads the reverse proxy logs.

## Disabled services

Several services are disabled on purpose. Avahi is off, so local network discovery for printers, projectors and shares does not work. Geolocation is off, so applications that require location refuse to start. Speech dispatch and modem management are off because they are unused. systemd-timesyncd is replaced by chrony with NTS. `sudo` is replaced by `run0`.

## Time

chrony uses NTS with five servers and has its command port disabled. NTS performs a certificate exchange over the network, so a machine without connectivity at boot has no trusted time until the link comes up. Captive portals and filtering middleboxes can therefore look like a broken clock.

## Filesystem and boot

`/` is tmpfs and only `/persist` survives reboots. The Nix store lives inside `/persist`. System state that persists includes NetworkManager connections, Secure Boot keys, Tailscale state, laptop control settings and SSH host keys on the VMs. In home directories the large document, project, music and SSH directories persist along with application state that needs to be kept. Downloads and most configuration directories reset on reboot, so new software often needs its state directory added to the persistence list.

Persistence mounts are hidden slave mounts. A container or jail sees them only when it explicitly binds a path, which does not hide the contents once a path is bound.

The laptop uses Limine with Secure Boot and checksum validation. Its keys must be enrolled before unattended boot works. The VMs use systemd-boot with the editor disabled and no Secure Boot, which is why the Proxmox setup asks for Secure Boot to be disabled. rig uses systemd-boot on a single raw ext4 disk. It is not encrypted because it only holds games and model data.

A clean root filesystem leaves no crash kernel, old initrds or forensic leftovers. That also makes post-mortem debugging harder.

## Users and privilege separation

Each host has one login user in `wheel` and `networkmanager`. Users are immutable, the shell is zsh, and the password comes from a sops secret. The password hash is the only secret required before the rest of the system boots.

Container users are separate and unprivileged, with fixed UIDs and lingering enabled so their services start at boot and survive logout. `guest` exists so CI jobs cannot read files owned by `deploy`.

virt-manager is not in `libvirtd` and uses a rootless session, so group membership does not grant rootful QEMU access.

Every privilege escalation goes through `run0` and requires the root password. There is no unattended escalation path, and an unattended rebuild is not possible. Root prompts still work over SSH because `run0` goes through systemd.

## Known gaps

- There is no mandatory access control. NixOS does not have stable AppArmor or SELinux support yet, so there is no path or label policy beyond jails, mounts and user separation.
- Kernel lockdown is disabled because upstream requires signed modules that this kernel image does not carry. Protected kernel image settings and the runtime module lock are the remaining controls.
- Jails have no seccomp filtering and no per-app network policy. Namespaces and mounts are the boundary.
- Unprivileged users can bind privileged ports on homelabvm and the VPS so Pangolin and the reverse proxy can run rootless. That is a deliberate trade-off.
- Shell configuration files remain writable at runtime. Locking them down was planned but not implemented.
- The hardened memory allocator is disabled because it broke browsers, so malloc hardening comes from nixpkgs defaults.
- PAM lockout, USBGuard and MAC randomisation are absent on the servers and rig.
- rig runs desktop apps and games unsandboxed as the login user. The GPU is shared between AI containers, the desktop and games with no isolation, so free the AI models before streaming or gaming.
- Much of the hardening assumes the current hardware set. New hardware requires revisiting the module preload list and several device policies.
- Rootless podman depends on user namespaces. A kernel or sysctl change that restricts unprivileged user namespaces stops every container on every host at once.
