# Testing Guide — Kali Linux

This guide walks through verifying each firewall rule using Nmap from a Kali Linux machine.

## Prerequisites

```bash
sudo apt install nmap
```

Replace `TARGET_IP` with your MikroTik router's IP in all commands.

---

## Important: Reset Between Tests

Once your IP is added to the `port scanners` list, **all traffic from you is dropped** — including subsequent Nmap scans. This means the scan will appear to fail even if it would have triggered a different rule.

Remove your IP from the list on MikroTik before each new test:

```routeros
# Remove all IPs from the list
/ip firewall address-list remove [find where list="port scanners"]

# Or remove only your Kali IP
/ip firewall address-list remove [find where address=YOUR_KALI_IP]
```

---

## Monitor in Real Time

Open a second terminal connected to MikroTik and watch for hits as you scan:

```routeros
# Watch the address list populate
/ip firewall address-list print where list="port scanners"

# Watch rule packet counters
/ip firewall filter print stats
```

---

## Test Cases

### Rule 0 — Drop rule (baseline verification)

Run any scan, then verify your IP is listed and blocked:

```bash
nmap -sS TARGET_IP
ping TARGET_IP       # Should stop responding once listed
```

---

### Rule 1 — Port Scan Detection (PSD)

High-rate SYN scan to trigger the PSD matcher (21+ ports in 3 seconds):

```bash
nmap -sS --min-rate 5000 TARGET_IP
```

**What to expect:** Your IP appears in the address list. The PSD rule uses a weighted algorithm — `psd=21,3s,3,1` — so sending bursts of connection attempts to different ports is what triggers it.

---

### Rule 2 — Nmap FIN Stealth Scan

Sets only the FIN flag. On closed ports, RFC 793 says a RST should be returned. Firewalls often pass this silently, making it useful for OS/port fingerprinting.

```bash
sudo nmap -sF TARGET_IP
```

---

### Rule 3 — SYN/FIN Scan

Simultaneously sets SYN and FIN — an illegal combination in any legitimate TCP handshake.

```bash
sudo nmap --scanflags SYNFIN TARGET_IP
```

---

### Rule 4 — SYN/RST Scan

Sets both SYN and RST — another illegal combination never seen in normal traffic.

```bash
sudo nmap --scanflags SYNRST TARGET_IP
```

---

### Rule 5 — FIN/PSH/URG Scan (Xmas Scan)

Sets FIN, PSH, and URG simultaneously without SYN, RST, or ACK. Named "Xmas" because the flags light up like a Christmas tree. Nmap's `-sX` does exactly this.

```bash
sudo nmap -sX TARGET_IP
```

---

### Rule 6 — ALL/ALL Scan

Sets all 6 standard TCP flags at once. This is always malformed — no legitimate TCP implementation produces this.

```bash
sudo nmap --scanflags FSRPAUEC TARGET_IP
```

> `FSRPAUEC` = FIN + SYN + RST + PSH + ACK + URG + ECE + CWR

---

### Rule 7 — Nmap NULL Scan

Sends a TCP packet with **no flags set**. RFC 793 says closed ports should reply with RST; open ports typically drop the packet silently.

```bash
sudo nmap -sN TARGET_IP
```

---

## Expected Results Summary

| Rule | Nmap Command | IP Added to List? |
|------|-------------|-------------------|
| 1 (PSD) | `nmap -sS --min-rate 5000` | ✅ Yes |
| 2 (FIN) | `nmap -sF` | ✅ Yes |
| 3 (SYN/FIN) | `nmap --scanflags SYNFIN` | ✅ Yes |
| 4 (SYN/RST) | `nmap --scanflags SYNRST` | ✅ Yes |
| 5 (Xmas) | `nmap -sX` | ✅ Yes |
| 6 (ALL) | `nmap --scanflags FSRPAUEC` | ✅ Yes |
| 7 (NULL) | `nmap -sN` | ✅ Yes |

---

## Troubleshooting

**Scan seems to work but IP not listed:**
- Check rule order with `/ip firewall filter print` — drop rule must be at `#0`
- Confirm rules are not disabled (`disabled=yes`)
- For PSD, try increasing scan rate: `--min-rate 10000`

**All scans appear blocked immediately:**
- Your IP is already on the list from a previous test
- Run the remove command above and try again

**Rules not matching after import:**
- Verify you imported the `.rsc` file with `/import`
- Check for syntax errors: `/ip firewall filter print` should show all 8 rules
