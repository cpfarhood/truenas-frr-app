# TrueNAS Scale FRR Plugin

<img src="frr/icon.svg" width="150" align="right" />

**Free Range Routing (FRR)** for TrueNAS Scale (Electric Eel / 24.10+).

This plugin allows you to run a full BGP router directly on your TrueNAS host, enabling advanced networking scenarios like:

*   **Kubernetes MetalLB BGP Peering** (advertising generic service IPs).
*   **Anycast Services**.
*   **Redundant Network Paths**.

> [!WARNING]
> This plugin runs in **Host Network Mode** with **Privileged** access. It attaches directly to your TrueNAS network stack. Incorrect configuration can disrupt connectivity to the NAS.

## Features

*   **Native Docker Compose**: Built for the new Docker-based middleware in TrueNAS Scale 24.10.
*   **Host Networking**: Speaks BGP directly on the host interface (not nat'ed).
*   **Simple UI Config**: Configure basic ASN, Router ID, Neighbors, and Networks via the TrueNAS UI.
*   **Advanced "Raw" Append**: Paste any valid FRR configuration (Route Maps, Prefix Lists, BFDD, etc.) to extend the functionality without limits.

## Installation

1.  Add this repository to your TrueNAS Scale Catalog.
2.  Install the **truenas-frr** app.
3.  Configure your local ASN and Router ID.

## Configuration

### Basic Options
| Field | Description |
|Str|---|
| **Local ASN** | Your Autonomous System Number (e.g., 65001). |
| **Router ID** | Unique ID for this router (usually the IPv4 address). |
| **Neighbors** | List of BGP peers to connect to (IP, Remote ASN, Password). |
| **Networks** | List of CIDRs to list/advertise to peers. |

### Advanced Configuration
Need Route Maps, Prefix Lists, or other Daemons?

Use the **"Raw Config Append"** field in the *Advanced* section. Whatever you paste there is appended to the generated `frr.conf`.

**Example: Advertising with a Route Map**

```ciscolike
!
router bgp 65001
 address-family ipv4 unicast
  neighbor 192.168.1.1 route-map RM-OUT out
 exit-address-family
!
route-map RM-OUT permit 10
 match ip address prefix-list PL-ADVERTISE
!
ip prefix-list PL-ADVERTISE seq 5 permit 10.0.0.0/24
!
```

## Logging
Logs are printed to `stdout` and can be viewed directly in the TrueNAS Apps UI ("Logs" tab) or via `docker logs`.

## Credits
*   [FRRouting](https://frrouting.org/)

## Status Page
This plugin includes a modern **FastHTML** status dashboard.
- **Port**: Configurable in UI (Default: `8085`).
- **Features**: Real-time view of BGP Neighbors and Learned Routes so you don't have to SSH in to check connectivity.

## IP Forwarding
This plugin automatically enables IP forwarding (`net.ipv4.ip_forward=1`) on the container startup. Since it runs in privileged mode, this enables forwarding for the host interface, allowing the TrueNAS box to act as a router.

## License
This project is licensed under the **GPLv2 License**, same as the upstream FRR project. See the [LICENSE](LICENSE) file for details.

> [!IMPORTANT]
> **Ephemeral Configuration**: This container generates its configuration on startup based on your UI settings. Any changes made manually via the FRR CLI (`vtysh` -> `conf t`) or `write memory` will be **LOST** upon container restart. Always update the configuration via the App UI in TrueNAS.

> [!NOTE]
> **IPv6**: IPv6 forwarding is currently disabled by default.
