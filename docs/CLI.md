## Shell

zsh is configured at the system level and again through Home Manager for the login user. Home Manager keeps its configuration under `~/.config/zsh`, so the shell uses a normal directory instead of loose dotfiles. Bash and other login shell files are created empty on purpose. Falling back to bash or sh gives a clean shell instead of inheriting an unexpected configuration.

Completion comes from the Home Manager zsh module. zsh-autosuggestions shows previous commands as grey text, and zsh-syntax-highlighting uses a hand-written Nord palette. `Ctrl+Left` and `Ctrl+Right` move by word. The prompt is oh-my-posh with the `nordtron` theme.

History holds 1000 entries and is shared between open sessions. Duplicates and commands starting with a space are ignored. The zoxide database and shell history live on persisted storage, so they survive reboots.

The laptop terminal is kitty with 10000 lines of scrollback, no audio bell and no confirmation on close.

## Aliases

Common aliases are shared across hosts. `cd` uses zoxide, `ls` uses eza, `cat` uses bat, `top` uses btop, and `mount` and `umount` go through `run0`. The laptop adds `ssh` through `kitten ssh` so kitty's terminfo is available on the remote side, plus `rebuild` to run a NixOS rebuild.

Aliases only apply at an interactive prompt. Scripts still call the real commands, so `cd` in a script changes directory normally.

Some aliases have trade-offs. `cat` is bat with paging disabled so pipelines work. Reading a long file interactively requires `bat --paging=always`. `ls` is eza and does not accept every GNU flag. Desktop mounts use udisks2 directly and do not prompt for a password.

## Tools

Everyday tools cover file navigation and search with eza, fd, fzf, yazi, ripgrep and bat, plus git and lazygit, btop, htop, cava, jq, sqlite, sops and age. `EZA_COLORS` follows the Nord palette on the laptop.

The laptop also has Go, Rust through rustup, Python through uv, a C toolchain, bun, ccache, mold, gitleaks, gosec, sqlc, Zed, Ghidra, zola, ffmpeg, xorriso, language servers and formatters. Coding agents opencode and freehand are installed and sandboxed.

Zed has extensions for the languages and formats used here. The journal uses jrnl with nano, encryption enabled and a 79-column wrap, stored in a persisted directory.

## Privilege

There is no `sudo`. Privilege escalation goes through `run0`, which always asks for the root password. `sudo` remains as a symlink to `run0` so software that calls it does not fail, but it does not accept sudo options.

The login user is in `wheel`, the only group allowed to escalate. To work as a container user, run `run0 su deploy` or `run0 su guest`. Plain `su` fails because it no longer has its SUID bit.

## Nix

Flakes and the nix command are enabled. Garbage collection runs daily and removes store paths older than two days. Hardlink optimisation is enabled. There is no trash, so garbage collection is immediate and final.

All hosts fetch from cache.nixos.org and use no third-party binary caches. The Nix store lives under `/persist`, so it survives reboots and garbage collection can actually reclaim space. Anything that must survive a rebuild or garbage collection belongs outside the store in persisted state.

Installation runs through nixos-anywhere and disko, which wipe the target disk. See the README for the install steps.

## Rebuilding

The laptop uses the `rebuild` alias to build the current checkout under `~/Projects/nixos-config`.

The VMs and rig use the `rebuild` command from `home/modules/server/rebuild.nix`. It keeps a persistent clone under `/persist`, pulls with fast-forward only, shows the incoming commits and asks before switching. It refuses to switch when stdout is not a terminal so a scripted run cannot apply an unreviewed update. `rebuild --no-pull` builds the existing clone, and `rebuild --help` prints the usage.

## Host difference

The servers and rig pull in only the shared CLI modules. They get zsh, the common aliases, file and search tools, btop, lazygit, git, podman, docker-compose, passt, sops and age. They do not get kitty, oh-my-posh, cava, the jrnl configuration, the development toolchain or the Home Manager git configuration.

That last difference matters for git. Commits on a VM have no configured name, email or default branch, and `git pull` there creates merge commits instead of rebasing. The `rebuild` command avoids this by using fast-forward only pulls.

## Shell environment limits

Several system-wide hardening settings change what works in a terminal:

- Core dumps are disabled, so a segfault leaves nothing for gdb.
- `ptrace` is restricted to your own children, so attaching to another process or service needs `run0`.
- `perf` and eBPF profiling require privileged capabilities.
- `io_uring` is disabled, so software built on liburing fails with `EPERM`.
- Kernel messages do not reach the console. `journalctl -kf` from another terminal is the way to watch them.
- Kernel modules cannot load after boot. New hardware requires a rebuild and a preload entry.
- opencode, freehand and Zed run sandboxed, including shells they spawn. See [SANDBOXING.md](SANDBOXING.md).
- Repeated failed `run0` prompts lock privileged operations for thirty minutes on the laptop, sharing the login lockout counter. See [HARDENING.md](HARDENING.md).
