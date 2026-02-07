# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

TrueNAS Scale FRR Plugin — an official-format TrueNAS catalog app that runs Free Range Routing (FRR) BGP daemon on TrueNAS Scale 25.10+. Uses the ix_lib Jinja2 template system to generate Docker Compose at deploy time. Runs in **host network mode** with **privileged** access, directly attaching to the host network stack.

## Repository Structure

The app follows the official TrueNAS apps catalog format under `ix-dev/community/frr/`:

- **`app.yaml`** — App catalog metadata (name, version, capabilities, run-as context, lib version).
- **`ix_values.yaml`** — Static defaults: image repositories/tags and constants. Not user-editable through the UI.
- **`questions.yaml`** — TrueNAS UI configuration schema. Defines the form fields users see when installing/configuring the app. Uses 4 standard groups: FRR Configuration, Network Configuration, Labels Configuration, Resources Configuration.
- **`README.md`** — Brief app description.
- **`templates/docker-compose.yaml`** — Jinja2 template using `ix_lib.base.render.Render`. Generates the final Docker Compose for two services: `frr` (BGP daemon) and `frr-status` (FastHTML web dashboard). Injects `frr.conf`, `daemons`, and `entrypoint.sh` as Docker configs.
- **`templates/test_values/basic-values.yaml`** — CI test configuration with sample BGP settings.

The `docker/status/` directory contains the Dockerfile and source for the frr-status image build.

## Configuration Flow

TrueNAS UI (`questions.yaml`) → values merged with `ix_values.yaml` → Jinja2 template renders `frr.conf` + `daemons` + `entrypoint.sh` as Docker configs → injected into container at deploy time → entrypoint runs sysctl + frrinit.sh.

Configuration is **ephemeral** — regenerated on every deploy. Manual `vtysh` changes are lost.

## CI / Validation

```bash
# The CI pipeline runs YAML linting (see .gitea/workflows/ci.yaml)
# Locally, you can validate with:
yamllint -d '{extends: default, rules: {line-length: disable, truthy: disable, document-start: disable, comments-indentation: disable}}' ix-dev/
```

## Status Image Build

A separate CI workflow (`.gitea/workflows/build-status.yaml`) builds and pushes the `frr-status` Docker image to `git.farh.net/farhoodliquor/frr-status`. It triggers on pushes to `main` that modify files in `docker/status/`. The image bakes in `python-fasthtml`.

## Important Constraints

- The base FRR image is `quay.io/frrouting/frr` (default tag: `10.3.1`). It includes Python3 and `vtysh`.
- The `frr-status` service uses a pre-built image (`git.farh.net/farhoodliquor/frr-status`) with `python-fasthtml` baked in.
- When adding new UI fields in `questions.yaml`, the corresponding variable must be consumed in `templates/docker-compose.yaml` via the `values.frr.*` namespace.
- The docker-compose.yaml is a Jinja2 template, not plain YAML. It uses `ix_lib` API calls like `tpl.add_container()`, `configs.add()`, `environment.add_env()`, etc.

## BFD Toggle

The `enable_bfd` boolean (FRR Configuration group in `questions.yaml`) controls BFD support:
- In the Jinja2 template: sets `bfdd=yes` in the daemons config and adds `neighbor X.X.X.X bfd` for each peer plus a `bfd` config section in `frr.conf`

## Graceful Shutdown

The injected entrypoint uses a signal-trap pattern instead of `exec`. SIGTERM/SIGINT triggers `frrinit.sh stop`, which sends BGP NOTIFICATION cease messages to peers before shutting down — rather than letting hold timers expire. Grace period is set to 30 seconds.

## MCP Servers

The project is configured (`.mcp.json`) with Gitea (git.farh.net), Kubernetes, and Flux MCP servers for remote repository management and cluster operations.
