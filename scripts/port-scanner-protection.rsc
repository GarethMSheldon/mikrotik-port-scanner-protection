# MikroTik Port Scanner Protection
# ===================================
# Detects and blocks common TCP port scanning techniques including
# Nmap FIN, NULL, Xmas, SYN/FIN, SYN/RST, and ALL/ALL scans.
#
# IMPORTANT: Run commands in this exact order.
# The drop rule MUST be added first so it lands at position 0.
#
# Usage: Paste into MikroTik terminal, or import via:
#   /import file=port-scanner-protection.rsc
# ===================================

# ------------------------------------------------------------------
# STEP 1: Drop rule
# Drops all traffic from IPs already on the "port scanners" list.
# Must be position 0 in the filter chain.
# ------------------------------------------------------------------
/ip firewall filter add \
  chain=input \
  src-address-list="port scanners" \
  action=drop \
  comment="Drop port scanners" \
  disabled=no

# ------------------------------------------------------------------
# STEP 2: Detection rules
# Each rule matches a specific TCP scan pattern and adds the
# source IP to the "port scanners" list for 2 weeks.
# ------------------------------------------------------------------

# Generic port scan detection using PSD (Port Scan Detection)
# Parameters: 21 ports, 3s window, weight thresholds 3 and 1
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  psd=21,3s,3,1 \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="Port scanners to list" \
  disabled=no

# Nmap FIN Stealth scan (-sF)
# Only the FIN flag is set — RFC says closed ports reply with RST
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=fin,!syn,!rst,!psh,!ack,!urg \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="NMAP FIN Stealth scan"

# SYN/FIN scan
# Illegal combination — SYN and FIN cannot both be set legitimately
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=fin,syn \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="SYN/FIN scan"

# SYN/RST scan
# Illegal combination — SYN and RST cannot both be set legitimately
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=syn,rst \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="SYN/RST scan"

# FIN/PSH/URG scan (Xmas-style, -sX)
# Sets FIN, PSH, and URG flags without SYN, RST, or ACK
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=fin,psh,urg,!syn,!rst,!ack \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="FIN/PSH/URG scan"

# ALL/ALL scan
# All 6 standard TCP flags set simultaneously — always malformed
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=fin,syn,rst,psh,ack,urg \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="ALL/ALL scan"

# Nmap NULL scan (-sN)
# No TCP flags set at all — invalid per RFC 793
/ip firewall filter add \
  chain=input \
  protocol=tcp \
  tcp-flags=!fin,!syn,!rst,!psh,!ack,!urg \
  action=add-src-to-address-list \
  address-list="port scanners" \
  address-list-timeout=2w \
  comment="NMAP NULL scan"

# ------------------------------------------------------------------
# VERIFICATION
# Run after applying to confirm drop rule is at position 0:
#   /ip firewall filter print
#
# If out of order, fix with:
#   /ip firewall filter move [find comment="Drop port scanners"] destination=0
# ------------------------------------------------------------------
