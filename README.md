# 🛡️ MikroTik Port Scanner Protection

Firewall rules to detect and block port scanners and Nmap reconnaissance techniques on MikroTik routers. Catches common TCP-based scan types and silently drops all traffic from offending IPs for two weeks.

---

## How It Works

The ruleset uses a **two-phase detect-and-drop** approach:

1. **Drop phase** — Rule `#0` checks if the source IP is already on the `port scanners` address list. If so, the packet is immediately dropped — no further rules are evaluated.
2. **Detect phase** — Rules `#1–7` inspect TCP flag combinations. On a match, the source IP is added to the `port scanners` list with a **2-week expiry**.

```
Incoming packet
       │
       ▼
┌─────────────────────────┐
│  IP in "port scanners"? │──YES──▶ DROP
└─────────────────────────┘
       │ NO
       ▼
┌─────────────────────────┐
│  Matches scan pattern?  │──YES──▶ Add to list ──▶ DROP (next packet)
└─────────────────────────┘
       │ NO
       ▼
   Allow through
```

> ⚠️ **Rule order matters.** The drop rule must be at position `0`. Detection rules follow after.

---

## Detected Scan Types

| Rule | TCP Flags | Scan Type |
|------|-----------|-----------|
| 1 | `psd=21,3s,3,1` | Generic port scan detection |
| 2 | `fin,!syn,!rst,!psh,!ack,!urg` | Nmap FIN stealth scan (`-sF`) |
| 3 | `fin,syn` | Illegal SYN+FIN combination |
| 4 | `syn,rst` | Illegal SYN+RST combination |
| 5 | `fin,psh,urg,!syn,!rst,!ack` | FIN/PSH/URG Xmas-style scan (`-sX`) |
| 6 | `fin,syn,rst,psh,ack,urg` | All-flags scan |
| 7 | `!fin,!syn,!rst,!psh,!ack,!urg` | Nmap NULL scan (`-sN`) |

---

## Quick Install

Copy and paste all commands into your **MikroTik terminal** in order:

```routeros
# 1. Drop rule (must be first)
/ip firewall filter add chain=input src-address-list="port scanners" action=drop comment="Drop port scanners" disabled=no

# 2. Detection rules
/ip firewall filter add chain=input protocol=tcp psd=21,3s,3,1 action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="Port scanners to list" disabled=no
/ip firewall filter add chain=input protocol=tcp tcp-flags=fin,!syn,!rst,!psh,!ack,!urg action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="NMAP FIN Stealth scan"
/ip firewall filter add chain=input protocol=tcp tcp-flags=fin,syn action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="SYN/FIN scan"
/ip firewall filter add chain=input protocol=tcp tcp-flags=syn,rst action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="SYN/RST scan"
/ip firewall filter add chain=input protocol=tcp tcp-flags=fin,psh,urg,!syn,!rst,!ack action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="FIN/PSH/URG scan"
/ip firewall filter add chain=input protocol=tcp tcp-flags=fin,syn,rst,psh,ack,urg action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="ALL/ALL scan"
/ip firewall filter add chain=input protocol=tcp tcp-flags=!fin,!syn,!rst,!psh,!ack,!urg action=add-src-to-address-list address-list="port scanners" address-list-timeout=2w comment="NMAP NULL scan"
```

The full script is also available in [`scripts/port-scanner-protection.rsc`](scripts/port-scanner-protection.rsc).

---

## Verify Rule Order

After applying, confirm the drop rule is at position `0`:

```routeros
/ip firewall filter print
```

If out of order, move it:

```routeros
/ip firewall filter move [find comment="Drop port scanners"] destination=0
```

---

## Testing with Kali Linux

See [`docs/testing.md`](docs/testing.md) for the full testing guide.

Quick reference — run each from Kali, replacing `TARGET_IP`:

| Test | Command |
|------|---------|
| Generic port scan | `nmap -sS --min-rate 5000 TARGET_IP` |
| FIN stealth | `sudo nmap -sF TARGET_IP` |
| SYN/FIN | `sudo nmap --scanflags SYNFIN TARGET_IP` |
| SYN/RST | `sudo nmap --scanflags SYNRST TARGET_IP` |
| Xmas scan | `sudo nmap -sX TARGET_IP` |
| All flags | `sudo nmap --scanflags FSRPAUEC TARGET_IP` |
| NULL scan | `sudo nmap -sN TARGET_IP` |

**Reset your IP between tests:**

```routeros
/ip firewall address-list remove [find where list="port scanners"]
```

---

## Monitoring

```routeros
# View blocked IPs
/ip firewall address-list print where list="port scanners"

# Watch rule hit counters
/ip firewall filter print stats

# View firewall log (if logging enabled)
/log print where topics~"firewall"
```

---

## Optional: Add Logging

Insert a log rule before the drop rule to record detections:

```routeros
/ip firewall filter add chain=input src-address-list="port scanners" action=log log-prefix="PortScan" comment="Log port scanners"
/ip firewall filter move [find comment="Log port scanners"] destination=0
```

---

## Notes

- Rules protect **the router itself** (`chain=input`). To protect LAN hosts behind the router, duplicate rules on `chain=forward`.
- The PSD parameters `21,3s,3,1` mean: 21+ ports scanned within 3 seconds, weight thresholds 3 and 1. Adjust for your environment.
- Legitimate TCP connections (SYN, ACK, FIN+ACK, RST) do **not** match any detection rule.
- False positives are rare but possible with aggressive load balancers or broken TCP stacks.
- Blocked IPs are automatically removed after **2 weeks** (`address-list-timeout=2w`).

---

## License

MIT — free to use and modify. Contributions welcome.
