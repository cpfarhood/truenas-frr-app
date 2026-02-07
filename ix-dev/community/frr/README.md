# FRR (Free Range Routing)

[FRR](https://frrouting.org/) is a free and open source Internet routing protocol suite for Linux. This app runs the BGP daemon with an optional BFD subsystem and includes a web status dashboard.

- Runs in **host network mode** with **privileged** access to manage the host routing table.
- Configuration is **ephemeral** -- `frr.conf` is regenerated on every deploy from the UI settings.
- The status dashboard auto-refreshes every 5 seconds showing BGP neighbor state and learned routes.
