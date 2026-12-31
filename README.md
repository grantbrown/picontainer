# picontainer

Rootless Podman wrapper for the Pi coding agent.

## Layout

- `Dockerfile` — builds a Node 24 + Pi image, clones the latest `pidev`
  extension collection (`grantbrown/pidev`, `context_window`, `handoff`), and
  installs the extensions with `pi install`.
- `build.sh` — builds the image. Supports `--ssh` / `--ssh-key PATH` for
  cloning over SSH, `--pi-version VER` to pin Pi, `--tag`, `--pull`,
  `--no-cache`, and `--no-refresh`.
- `picontainer` — launcher script invoked by the alias.
- `install.sh` — adds/removes the managed `picontainer` alias block in
  `~/.bashrc`. Supports `--uninstall`.

## Build

```bash
./build.sh                 # clone via HTTPS, latest Pi, refresh extensions
./build.sh --ssh           # clone private repos using SSH agent/key
./build.sh --pi-version 1.12.0
```

## Install

```bash
./install.sh
source ~/.bashrc
```

## Run

From any project directory:

```bash
picontainer                # interactive Pi in this folder
picontainer -p "..."       # arguments forwarded to Pi
picontainer bash           # shell in the same container environment
```

The current directory is mounted read-write at `/workspace`. Nothing else on
the host is writable.

By default:

- `~/.ssh` is mounted read-only at `/root/.ssh`.
- `~/.pi/agent/models.json` is mounted read-only at
  `/root/.pi/agent/models.json`.
- Use `--no-ssh`, `--ssh-dir PATH`, `--no-models`, or `--models PATH` to change
  this.
- `--reset` deletes the persisted volume for the current folder;
  `--ephemeral` uses a throwaway volume.
- Networking uses `--network=host` (so e.g. a host-local ramalama endpoint is
  reachable).

## Per-folder persistence

Agent state (`settings.json`, sessions, `models-store.json`) is stored in a
named Podman volume keyed by a hash of the canonical working-directory path:
`picontainer-agent-<hash>`. Each folder therefore has fully isolated state;
running in a different folder creates/uses a different volume.
