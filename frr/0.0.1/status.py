from fasthtml.common import *
import subprocess
import json
import os

app, rt = fast_app(hdrs=(picolink,))

def get_vtysh_json(command):
    try:
        result = subprocess.run(['vtysh', '-c', command], capture_output=True, text=True)
        return json.loads(result.stdout)
    except Exception as e:
        return {"error": str(e)}

def BgpSummary():
    data = get_vtysh_json('show bgp summary json')
    if "error" in data:
        return Div(f"Error: {data['error']}", cls="error")
    
    # Parse generic FRR BGP summary structure (ipv4 unicast default)
    # Note: Structure varies slightly by FRR version, simplistic parsing here
    peers = data.get('ipv4Unicast', {}).get('peers', {})
    
    rows = []
    for peer_ip, info in peers.items():
        state = info.get('state', 'Unknown')
        rows.append(
            Tr(
                Td(peer_ip),
                Td(str(info.get('remoteAs', ''))),
                Td(info.get('uptime', '')),
                Td(str(info.get('pfxRcvd', ''))),
                Td(state, style=f"color: {'green' if state == 'Established' else 'red'}")
            )
        )

    return Div(
        H3("BGP Neighbors"),
        Table(
            Thead(Tr(Th("Neighbor"), Th("ASN"), Th("Uptime"), Th("Prefixes"), Th("State"))),
            Tbody(*rows)
        ),
        cls="card"
    )

def Routes():
    data = get_vtysh_json('show ip route json')
    if "error" in data:
        return Div("Could not fetch routes (is bgpd running?)")

    # Filter for BGP routes (code 'B') or specific protocols
    # Flatten structure
    rows = []
    for prefix, info_list in data.items():
        for info in info_list:
            proto = info.get('protocol', '')
            if proto == "bgp":
                rows.append(
                    Tr(
                        Td(prefix),
                        Td(proto),
                        Td(info.get('nexthops', [{}])[0].get('ip', ''))
                    )
                )

    if not rows:
        return Div("No BGP Routes learned yet.")

    return Div(
        H3("Learned BGP Routes"),
        Table(
            Thead(Tr(Th("Prefix"), Th("Protocol"), Th("Next Hop"))),
            Tbody(*rows)
        ),
        cls="card"
    )

@rt("/")
def get():
    return Titled("TrueNAS FRR Status",
        Div(
            BgpSummary(),
            Br(),
            Routes(),
            hx_get="/",
            hx_trigger="every 5s",
            hx_swap="innerHTML"
        )
    )

if __name__ == '__main__':
    port = int(os.environ.get("HTTP_PORT", 8085))
    serve(host="0.0.0.0", port=port)
