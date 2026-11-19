# Optional n2n / EasyN2N LAN console

The console is optional and is not imported by the shared profiles. Add it to
`~/.config/ahdg/home.nix`:

```nix
{ ... }:
{
  imports = [ /home/YOUR_USER/.config/nix/home/modules/n2n.nix ];
  services.n2n-web.enable = true;
}
```

Switch Home Manager, then run `n2n-install-host`. Its Polkit prompt installs
the root-owned helper and `n2n-lan.service`. Repeat this after changing the
helper or n2n package. A GC root at `/nix/var/nix/gcroots/ahdg-n2n` retains
the host client closure.

Open **n2n 联机** from the application launcher or visit
`http://127.0.0.1:11212`. The Web service starts at login. Connect/apply and
disconnect request administrator authentication; the LAN client is not
enabled at boot.

## Connect

Use the same server, community and encryption key as the EasyN2N participants.
Separate public supernodes do not necessarily federate a community. An empty
key selects no payload encryption; a nonempty key selects AES. An empty
address requests one from the supernode; a manual address must be unique in
the group's subnet. Assigned addresses can change on reconnect.

The member list shows peers known to this client. An active process or
successful server registration does not establish peer reachability; test a
friend's virtual IP and the game's listening port. The console enables
multicast but does not bridge the physical LAN or change the host firewall.

## Server list and latency

The **服务器** tab accepts manual `hostname:port`/IPv4 endpoints and HTTPS
subscriptions containing `[{"server":"hostname","port":"7777"}]`.
Refresh replaces subscription entries, preserves manual entries and deduplicates
the selector. Invalid downloads leave the saved list intact. Subscription
refresh is manual; editing the list never reconnects the VPN automatically.

While open, the console measures server latency about every 30 seconds using
n2n's UDP PING/PONG protocol. This is server RTT along the current route,
not friend-to-friend game latency. A timeout can also mean a server restricts
the community or does not answer the probe.

## Local state and diagnostics

| Item | Path / command |
| --- | --- |
| User connection config | `~/.local/state/n2n-web/config.json` |
| Subscription URLs/list | `~/.local/state/n2n-web/servers.json` |
| Privileged client config | `/var/lib/n2n-lan/config.json` |
| Client status/logs | `systemctl status n2n-lan`, `journalctl -u n2n-lan` |
| Web service | `systemctl --user status n2n-web` |
| Virtual interface | `ip -4 addr show n2n0` |

Config files use mode 0600 and remain outside Git/Nix. The console binds to
loopback, validates local requests, and delegates structured operations to the
privileged helper. HTTPS subscriptions have size/entry limits.

When hosting, allow the game's required ports from the intended VPN subnet
on `n2n0`. For Mindustry this is TCP/UDP 6567. If direct connections work but
LAN discovery fails, inspect multicast routing (`ip route get 227.2.7.7`,
`ip maddr`); a proxy TUN can capture discovery traffic. The console does not
repair game-specific multicast routes.

Behavior and protocol tests are in `tests/n2n-web-test.py`.
