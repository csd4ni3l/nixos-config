My hardened dendritic NixOS configuration for my laptop, desktop tower & VMs. Every host runs the mainline kernel. Lots of hardening options, modern Wayland, and plenty of tools and apps.

- **Config Layout:** Dendritic, everything is modular
- **Secrets:** Managed by sops, using post-quantum age encryption

## Documentation

| Doc | Covers |
| --- | --- |
| [docs/APPS.md](docs/APPS.md) | Every app on framework16 and every container on the VMs, whether it's sandboxed, and how it's set up |
| [docs/CLI.md](docs/CLI.md) | Shell, aliases, terminal, dev toolchain, privilege model, Nix setup, and how to rebuild |
| [docs/CONTAINERS.md](docs/CONTAINERS.md) | Every container, who runs it, the full port map, network wiring, and the known trade-offs |
| [docs/HARDENING.md](docs/HARDENING.md) | What's enforced per host, what it costs, and the list of things it doesn't cover |
| [docs/SANDBOXING.md](docs/SANDBOXING.md) | How jail.nix wraps apps, what each one can touch, and where the sandbox stops helping |

## Framework16
  - **WM:** niri
  - **Shell:** Dux Shell
  - **Main Browser:** Declarative Firefox managed via Home Manager and Enterprise policies (AI chatbot and link previews off, translations available, no telemetry, anti-fingerprinting, arkenfox included, UBlock Origin, Bitwarden, and extra user.js firefox hardening)
  - **Theme**: Nord managed through Stylix + zsh-syntax-highlighting + matching Firefox theme extension
  - **Gaming:** Steam, MangoHud, GameMode, Gamescope, Prism Launcher, Anime Game Launcher on Linux (AAGL), GeForce Infinity, ProtonPlus (to install Proton versions)
  - **Virtualization:** rootless podman + user session virt-manager (QEMU)
  - **Bootloader:** Limine with Secure Boot
  - **File System:** ext4 protected by LUKS
  - **Kernel:** Linux Mainline
  - **Jail.nix:** GUI (and some CLI) apps are sandboxed and have least-privilege access to system resources and files where possible. See [docs/SANDBOXING.md](docs/SANDBOXING.md)
  - **Impermanence:** Only select directories and files are kept on each reboot, / is a tmpfs, and the system remains clean.
  - **Kernel Hardening:** SecureBlue module blacklist, SecureBlue kernel flags and some extras, protected kernel image & kernel modules locked at runtime
  - **System Hardening:** SecureBlue sysctl options and some extras, NTS (Network Time Security), closed firewall, disabling unnecessary services, extensive systemctl hardening, USBGuard is implemented, PAM faillock is in use and locks after 3 wrong tries, DNSCrypt. See [docs/HARDENING.md](docs/HARDENING.md)
  - **No SUID:** no SUID binaries at all, SUIDs replaced by capabilities or removed altogether, run0 instead of sudo, noexec on /boot, nosuid on /, /persist and /boot
  - **Development:** Go, Rust, Python (uv), C, Zed Editor, Ghidra
  - **Apps:** Tor Browser, Ladybird in alpha, the ArtCraft Craft App Suite (WordCraft, DeckCraft, GridCraft, PdfCraft, VectorCraft, PhotoCraft), Orca Slicer, Kdenlive, mpv, Audacity, Supersonic, Pear Desktop, OBS, Obsidian, Gnome Calculator, Fedora Media Writer, Monero Wallet, Nicotine+, Slick (Slack client mod), Fluxer Canary, Proton VPN, Nautilus, Loupe, File Roller, Pavucontrol, Mission Center. See [docs/APPS.md](docs/APPS.md)
  - **CLI/TUI:** Zsh with zsh-syntax-highlighting and theming, yazi, btop, htop, eza, fzf, bat, and common tools. See [docs/CLI.md](docs/CLI.md)
  
  The security part of this configuration is currently incomplete, as NixOS does not currently have stable MAC (Mandatory Access Control) support. Similar sandboxing is being done using jail.nix. Once AppArmor as well as apparmor.d will stabilize on NixOS, it will be implemented for maximum security.

## Rig
  - **Desktop:** KDE using a KWin virtual display (NVIDIA GPU)
  - **Theme**: Nord managed through Stylix + zsh-syntax-highlighting + matching Firefox theme extension
  - **Bootloader:** systemd-boot
  - **Users**: privileged user for management/Sunshine, unprivileged deploy user for AI services
  - **Services:** llama.cpp and ComfyUI as rootless podman quadlets under `deploy` with NVIDIA CDI. See [docs/CONTAINERS.md](docs/CONTAINERS.md)
  - **Inference API:** authenticated nginx endpoints on TCP 11435 (llama.cpp OpenAI API), 8189 (ComfyUI) and 8191 (`POST /free`), LAN only
  - **Gaming:** Steam, Heroic, Prism, ProtonPlus, AAGL, MangoHud, GameMode and Gamescope, streamed to framework16 with Sunshine and Moonlight
  - **Desktop apps:** Firefox, OBS Studio, mpv, Kate, Dolphin, Konsole, Gwenview, Okular, Ark, KCalc, Proton VPN, Mission Center
  - **Bootloader:** systemd-boot
  - **File System:** ext4
  - **Kernel:** Linux Mainline
  - **No SUID:** no SUID binaries at all, SUIDs replaced by capabilities or removed altogether, run0 instead of sudo, noexec on /boot, nosuid on /, /persist, /boot and /nix
  - **Impermanence:** Only select directories and files are kept on each reboot, / is a tmpfs, and the system remains clean.
  - **Kernel Hardening:** SecureBlue module blacklist, SecureBlue kernel flags and some extras, protected kernel image & kernel modules locked at runtime
  - **System Hardening:** SecureBlue sysctl options and some extras, NTS (Network Time Security), closed firewall (except SSH, Sunshine & inference), disabling unnecessary services, extensive systemctl hardening, DNSCrypt
  - **CLI/TUI:** Zsh with zsh-syntax-highlighting and theming, yazi, btop, htop, eza, fzf, bat, and common tools 

## PublicVM, AnotherPublicVM, HomeLabVM & VPS
  - **Containers**: Rootless podman. See [docs/CONTAINERS.md](docs/CONTAINERS.md)
  - **Users**: privileged user for management, unprivileged deploy/guest user for deployment
  - **Bootloader:** systemd-boot
  - **File System:** ext4
  - **Kernel:** Linux Mainline
  - **No SUID:** no SUID binaries at all, SUIDs replaced by capabilities or removed altogether, run0 instead of sudo, noexec on /boot, nosuid on /, /persist, /boot and /nix
  - **Impermanence:** Only select directories and files are kept on each reboot, / is a tmpfs, and the system remains clean.
  - **Kernel Hardening:** SecureBlue module blacklist, SecureBlue kernel flags and some extras, protected kernel image & kernel modules locked at runtime
  - **System Hardening:** SecureBlue sysctl options and some extras, NTS (Network Time Security), closed firewall (except Pangolin gateway & SSH), disabling unnecessary services, extensive systemctl hardening, DNSCrypt
  - **CLI/TUI:** Zsh with zsh-syntax-highlighting and theming, yazi, btop, htop, eza, fzf, bat, and common tools 

## Installation

Installation is done with [nixos-anywhere](https://github.com/nix-community/nixos-anywhere). framework16 has its disko layout in `modules/hosts/framework16/disko.nix`, rig has its own single-disk raw ext4 layout in `modules/hosts/rig/disko.nix`, and the VMs share `vm-disko` and pick their disk through `nixcfgs.vm_disk_device`. nixos-anywhere runs disko for you. This wipes the disk. `/` is a tmpfs and only `/persist` survives a reboot.

| Host | Disk | Login user | Secrets | SSH |
| --- | --- | --- | --- | --- |
| `framework16` | `/dev/nvme0n1` (LUKS) | `csd4ni3l` | `modules/hosts/framework16/secrets.yml` | no |
| `rig` | `/dev/nvme0n1` | `user` | `modules/hosts/rig/secrets/*.yml` | yes |
| `vps` | `/dev/vda` | `user` | `modules/hosts/vps/secrets/*.yml` | yes |
| `anotherpublicvm` | `/dev/sda` | `user` | `modules/hosts/anotherpublicvm/secrets/*.yml` | yes |
| `homelabvm` | `/dev/sda` | `user` | `modules/hosts/homelabvm/secrets/*.yml` | yes |
| `publicvm` | `/dev/sda` | `user` | `modules/hosts/publicvm/secrets/*.yml` | yes |

SSH root login is disabled in the final system, so you need root access on the target before installing: the provider's root login or console for the VMs, a NixOS installer ISO for framework16.

### Age keys

Secrets are managed by sops-nix. Every host decrypts with an age key stored at:

```
/persist/home/<user>/.config/sops/age/keys.txt
```

Generate a post-quantum key (needs age 1.3 or newer):

```
age-keygen -pq -o keys.txt
```

Add the public key (`age1pq...`) to the right `key_groups` entry in `.sops.yaml`, then re-encrypt every secrets file for that host:

```
sops updatekeys modules/hosts/vps/secrets/user.yml
sops updatekeys modules/hosts/vps/secrets/deploy.yml
```

framework16 keeps everything in one file, so there you only run `sops updatekeys modules/hosts/framework16/secrets.yml`.

rig has separate key groups for `user` and `deploy`.

Edit a secret with:

```
sops modules/hosts/vps/secrets/user.yml
```

The only value needed for boot is `password-hash`, the login password hash. (You can switch yescrypt to another mode if you want to). Make it with:

```
mkpasswd -m yescrypt
```

### Install

The target needs the age keys before the first boot, otherwise sops-nix cannot decrypt `password-hash`. Stage them in a directory that mirrors the target filesystem:

```
mkdir -p extra/persist/home/user/.config/sops/age
install -m600 keys.txt extra/persist/home/user/.config/sops/age/keys.txt
```

for each user of the host.

For example, for the `homelabvm` host:

```
nix run github:nix-community/nixos-anywhere -- \
  --flake .#homelabvm \
  --extra-files ./extra \
  --chown /persist/home/user/.config/sops/age 1000:100 \
  --chown /persist/home/deploy/.config/sops/age 1001:100 \
  --target-host root@<address>
```

`--extra-files` is copied after disko mounts the new filesystem and before the reboot, so the key is already in `/persist` on first boot. Copied files are owned by root, and the user has to read the key as well, so `--chown` sets it to the user's UID, gid 100 (user group). Replace `.#homelabvm` with the host you want, and add each user's keys into `extra` then use --chown `/persist/home/user/.config/sops/age UID:100` for each of them in the command.

framework16 uses `csd4ni3l` (feel free to change) and an encrypted disk. disko asks for the LUKS passphrase during the install:

```
nix run github:nix-community/nixos-anywhere -- \
  --flake .#framework16 \
  --extra-files ./extra \
  --chown /persist/home/csd4ni3l/.config/sops/age 1000:100 \
  --target-host root@<address>
```

framework16 boots with limine and Secure Boot. Enroll the generated keys in firmware (use `sbctl`) before you expect it to boot on its own. The target's SSH host key changes after install, so clear the old entry with `ssh-keygen -R <address>`.

For rig, stage a key for both `user` and `deploy` using the steps above, then install. This wipes `/dev/nvme0n1`:

```
nix run github:nix-community/nixos-anywhere -- \
  --flake .#rig \
  --extra-files ./extra \
  --chown /persist/home/user/.config/sops/age 1000:100 \
  --chown /persist/home/deploy/.config/sops/age 1001:100 \
  --target-host root@<address>
```

### Proxmox VM Recommended/Tested Setup
- **BIOS: `OVMF (UEFI)` instead of `SeaBIOS`. (REQUIRED)**
- Machine: `q35`
- **Disable Secure Boot inside BIOS before booting, otherwise it won't work (or set it up properly, but i didn't) (REQUIRED)**
- **SCSI Controller: `Virtio SCSI Single` (REQUIRED for default setup with kernel module lock on)**
- Disks with `discard=on`
- QEMU Agent option ticked
- **Network Card Model: `Virtio (paravirtualized)` (REQUIRED for default setup with kernel module lock on)**

### Update Hosts

On the laptop, run the `rebuild` alias. On the VMs, run the `rebuild` command, which pulls the repo into `/persist/nix-config`, shows you the commits it's about to switch to, and asks before switching.

### Automated git updates

Scheduled Forgejo Actions under `.forgejo/workflows/` bump the version pins in this repo and open a PR:

- **update-flake** (every 3 days): `nix flake update`, evals every host's toplevel, and always opens a PR with the update output, the `X/Y hosts passed` result, and any evaluation errors
- **update-packages** (every 3 days): `nix-update` for `pkgs`, with old/new versions in the PR description
- **update-containers** (every 3 days): bumps the fully pinned `Image=` tags with skopeo, with old/new tags in the PR description
- **check** (every pull request): evals every host, checks the formatting of changed `.nix` files, and runs shellcheck over `scripts/`

## Mirrors

[![Forgejo](https://img.shields.io/badge/Forgejo-git.csd4ni3l.hu-1e90ff)](https://git.csd4ni3l.hu/csd4ni3l/nixos-config)
[![GitHub](https://img.shields.io/badge/GitHub-github.com-181717)](https://github.com/csd4ni3l/nixos-config)
[![Codeberg](https://img.shields.io/badge/Codeberg-codeberg.org-2185D0)](https://codeberg.org/csd4ni3l/nixos-config)
