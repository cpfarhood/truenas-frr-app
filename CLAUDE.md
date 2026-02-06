# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

TrueNAS Scale FRR Plugin — a Docker Compose-based app that runs Google's Free Range Routing (FRR) daemon on TrueNAS Scale 24.10+ (Electric Eel). Configures FRR in host-mode Docker networking to enable route propagation to/from the host. Runs in **host network mode** with **privileged** access, directly attaching to the host network stack.

## Repository Structure

All app files live under `frr/`. The versioned directory (`frr/0.0.1/`) contains the actual application:

- **`questions.yaml`** — TrueNAS UI configuration schema. Defines the form fields users see when installing/configuring the app. Variable names here must match what `docker-compose.yaml` and `entrypoint.sh` expect.
- **`ix_values.yaml`** — Default values for all `questions.yaml` variables.
- **`docker-compose.yaml`** — Two services: `frr` (BGP daemon) and `frr-status` (FastHTML web dashboard). Both use the same base FRR image and host networking.
- **`entrypoint.sh`** — Generates `/etc/frr/daemons` and `/etc/frr/frr.conf` at startup from environment variables, then starts FRR. Uses embedded Python3 to parse JSON neighbor/network lists.
- **`status.py`** — FastHTML status dashboard that queries `vtysh` for BGP neighbor and route data, auto-refreshes via HTMX every 5 seconds.
- **`item.yaml`** — App catalog metadata (categories, icon URL).

## Configuration Flow

TrueNAS UI (`questions.yaml`) → environment variables → `docker-compose.yaml` → `entrypoint.sh` generates `frr.conf` → FRR starts.

Key environment variables: `BGP_AS`, `BGP_ROUTER_ID`, `FRR_NEIGHBORS_JSON` (JSON array), `FRR_NETWORKS_JSON` (JSON array), `FRR_EXTRA_CONFIG` (raw FRR config text).

Configuration is **ephemeral** — regenerated on every container restart. Manual `vtysh` changes are lost.

## CI / Validation

```bash
# The CI pipeline runs YAML linting and ShellCheck (see .gitea/workflows/ci.yaml)
# Locally, you can validate with:
yamllint frr/
shellcheck frr/0.0.1/entrypoint.sh
```

CI rules for yamllint: `line-length: disable`, `truthy: disable`, `document-start: disable`.

ShellCheck runs via `ludeeus/action-shellcheck@2.0.0` with `scandir: frr/`.

## Status Image Build

A separate CI workflow (`.gitea/workflows/build-status.yaml`) builds and pushes the `frr-status` Docker image to `git.farh.net/farhoodliquor/frr-status`. It triggers on pushes to `main` that modify `Dockerfile.status` or `status.py`. The image bakes in `python-fasthtml` so the status container no longer needs to `pip install` on every startup.

## Important Constraints

- The base FRR image is `quay.io/frrouting/frr` (default tag: `10.3.1`). It includes Python3 and `vtysh`.
- The `frr-status` service uses a pre-built image (`git.farh.net/farhoodliquor/frr-status`) with `python-fasthtml` baked in. The `status.py` bind mount allows live overrides.
- When adding new UI fields in `questions.yaml`, the corresponding variable must be wired through `docker-compose.yaml` environment and consumed in `entrypoint.sh`.
- When creating a new version, copy the entire versioned directory (e.g., `frr/0.0.1/` → `frr/0.0.2/`).

## BFD Toggle

The `enable_bfd` boolean (Advanced group in `questions.yaml`) controls BFD support:
- Passed as `ENABLE_BFD` env var through `docker-compose.yaml`
- In `entrypoint.sh`: sets `bfdd=yes` in the daemons file and adds `neighbor X.X.X.X bfd` for each peer plus a `bfd` config section in `frr.conf`

## Graceful Shutdown

`entrypoint.sh` uses a signal-trap pattern instead of `exec`. SIGTERM/SIGINT triggers `frrinit.sh stop`, which sends BGP NOTIFICATION cease messages to peers before shutting down — rather than letting hold timers expire.

## MCP Servers

The project is configured (`.mcp.json`) with Gitea (git.farh.net), Kubernetes, and Flux MCP servers for remote repository management and cluster operations.
