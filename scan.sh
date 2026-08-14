#!/usr/bin/env bash
# NetReaper - System Security Scanner Backend
# Usage: scan.sh <module> [args]
# Modules: ports, nmap, lan, aur, auth, connections, processes, interfaces, summary

MODULE="$1"

case "$MODULE" in

  ports)
    echo "[*] Scanning open ports (ss)..."
    echo ""
    ss -tlnp 2>/dev/null | awk '
      NR==1 { printf "%-12s %-30s %-20s %s\n", "STATE", "LOCAL ADDRESS", "PEER ADDRESS", "PROCESS"; next }
      { printf "%-12s %-30s %-20s %s\n", $1, $4, $5, $6 }
    '
    echo ""
    echo "[*] UDP listeners..."
    echo ""
    ss -ulnp 2>/dev/null | awk '
      NR==1 { printf "%-12s %-30s %-20s %s\n", "STATE", "LOCAL ADDRESS", "PEER ADDRESS", "PROCESS"; next }
      { printf "%-12s %-30s %-20s %s\n", $1, $4, $5, $6 }
    '
    ;;

  nmap)
    echo "[*] Deep port scan — localhost (all 65535 ports)..."
    echo "[!] This will take 30-60 seconds..."
    echo ""
    if command -v nmap &>/dev/null; then
      nmap -p- --open -T4 --min-rate=1000 127.0.0.1 2>/dev/null
    else
      echo "[!] nmap not found. Install with: sudo pacman -S nmap"
    fi
    ;;

  lan)
    echo "[*] Initializing local network discovery..."
    echo ""
    SUBNET=$(ip route | grep -v default | grep -E 'dev (en|wl|eth|wlan)' | awk '{print $1}' | head -n 1)
    [ -z "$SUBNET" ] && SUBNET=$(ip route | grep src | awk '{print $1}' | head -n 1)

    if [ -z "$SUBNET" ]; then
      echo "[!] ERR: Could not determine local subnet."
    else
      echo "  TARGET SUBNET: $SUBNET"
      echo "  MODE: Ping Sweep (-sn)"
      echo "--------------------------------------------------"
      echo ""
      if command -v nmap &>/dev/null; then
        nmap -sn "$SUBNET" | awk '
          /Nmap scan report for/ {
            line=$0; sub(/Nmap scan report for /, "", line)
            printf "[+] HOST: %s\n", line
          }
          /MAC Address:/ {
            mac=$3; vendor=substr($0, index($0,$4))
            printf "    MAC:  %-17s %s\n", mac, vendor
          }
        '
        echo ""
        echo "[*] Sweep complete."
      else
        echo "[!] nmap not found. Install with: sudo pacman -S nmap"
      fi
    fi
    ;;

  aur)
    ACTION="$2"
    PKG="$3"

    if ! command -v yay &>/dev/null; then
      echo "[!] ERR: 'yay' is not installed."
      exit 1
    fi

    if [ "$ACTION" == "search" ]; then
      echo "[*] Querying AUR for: $PKG"
      echo "--------------------------------------------------"
      yay -Ss "$PKG" --color=never 2>/dev/null | sed 's/^/  /'
      echo ""
      echo "[*] EOF"
    elif [ "$ACTION" == "list" ]; then
      echo "[*] Querying installed packages..."
      echo "--------------------------------------------------"
      if [ -n "$PKG" ]; then
        yay -Q 2>/dev/null | grep -i "$PKG" | sed 's/^/  /'
      else
        yay -Q 2>/dev/null | sed 's/^/  /'
      fi
      echo ""
      echo "[*] EOF"
    fi
    ;;

  auth)
    echo "[*] Scanning System Logs for Anomalies..."
    echo ""
    echo "--- FAILED AUTHENTICATION ATTEMPTS ---"
    journalctl -q -p 4 -n 20 --no-pager \
      | grep -iE 'failed password|authentication failure|invalid user' \
      | awk '{$1=$2=$3=""; print $0}' | sed 's/^[ \t]*//' > /tmp/auth_fails
    if [ -s /tmp/auth_fails ]; then
      cat /tmp/auth_fails | sed 's/^/  [!!] /'
    else
      echo "  [OK] No recent auth failures detected."
    fi
    rm -f /tmp/auth_fails

    echo ""
    echo "--- FAILED SYSTEM SERVICES ---"
    FAILED=$(systemctl --failed --plain --no-legend 2>/dev/null)
    if [ -n "$FAILED" ]; then
      echo "$FAILED" | awk '{print "  [!!] CRASHED SERVICE: "$1}'
    else
      echo "  [OK] All systemd services are healthy."
    fi
    ;;

  connections)
    echo "[*] Active established connections..."
    echo ""
    ss -tnp state established 2>/dev/null | awk '
      NR==1 { printf "%-30s %-30s %s\n", "LOCAL ADDRESS", "PEER ADDRESS", "PROCESS"; next }
      { printf "%-30s %-30s %s\n", $3, $4, $5 }
    '
    echo ""
    echo "[*] Connection summary by state..."
    echo ""
    ss -s 2>/dev/null
    ;;

  processes)
    echo "[*] Top processes by CPU..."
    echo ""
    ps aux --sort=-%cpu 2>/dev/null | awk '
      NR==1 { printf "%-10s %-8s %-6s %-6s %s\n", "USER", "PID", "CPU%", "MEM%", "COMMAND"; next }
      NR<=21 { printf "%-10s %-8s %-6s %-6s %s\n", $1, $2, $3, $4, $11 }
    '
    echo ""
    echo "[*] Processes with open network sockets..."
    echo ""
    ss -tlnp 2>/dev/null | grep -oP 'pid=\K[0-9]+' | sort -u | while read pid; do
      name=$(ps -p "$pid" -o comm= 2>/dev/null)
      user=$(ps -p "$pid" -o user= 2>/dev/null)
      [ -n "$name" ] && printf "  PID %-8s  USER %-12s  CMD %s\n" "$pid" "$user" "$name"
    done
    ;;

  interfaces)
    echo "[*] Network interfaces..."
    echo ""
    ip -s link 2>/dev/null | awk '
      /^[0-9]+:/ { split($0, a, ": "); iface = a[2]; printf "\n  INTERFACE: %s\n", iface }
      /link\//   { printf "  TYPE:  %s\n", $1 }
      /inet /    { printf "  IPv4:  %s\n", $2 }
      /inet6 /   { printf "  IPv6:  %s\n", $2 }
    '
    echo ""
    ip addr 2>/dev/null | grep -E "inet |inet6 " | awk '{ printf "  %-18s via %s\n", $2, $NF }'
    echo ""
    echo "[*] Routing table..."
    echo ""
    ip route 2>/dev/null
    ;;

  summary)
    echo "[*] Quick system threat surface summary"
    echo ""
    OPEN_PORTS=$(ss -tlnp 2>/dev/null | tail -n +2 | wc -l)
    ESTABLISHED=$(ss -tnp state established 2>/dev/null | tail -n +2 | wc -l)
    LISTENING_UDP=$(ss -ulnp 2>/dev/null | tail -n +2 | wc -l)
    IFACES=$(ip link 2>/dev/null | grep -c "^[0-9]")

    echo "  HOST        $(hostname)"
    echo "  KERNEL      $(uname -r)"
    echo "  USER        $(whoami)"
    echo "  UPTIME      $(uptime -p 2>/dev/null | sed 's/up //')"
    echo "  PROCESSES   $(ps aux 2>/dev/null | wc -l)"
    echo "  CPU         $(grep 'model name' /proc/cpuinfo | head -1 | cut -d: -f2 | xargs)"
    echo "  RAM         $(free -h | awk '/^Mem/{print $3 " used / " $2 " total"}')"
    echo "  DISK        $(df -h / | awk 'NR==2{print $3 " used / " $2 " total ("$5" full)"}')"
    echo ""
    echo "  OPEN TCP    $OPEN_PORTS listening ports"
    echo "  OPEN UDP    $LISTENING_UDP listening ports"
    echo "  ESTABLISHED $ESTABLISHED active connections"
    echo "  INTERFACES  $IFACES network interfaces"
    echo ""
    echo "[*] Risk indicators..."
    echo ""

    ss -tlnp 2>/dev/null | grep -P ":(23|21|69|2323|4444|1337|31337|6666|6667)\s" \
      && echo "  [!!] SUSPICIOUS PORT OPEN" \
      || echo "  [OK] No common backdoor ports detected"

    WORLD_OPEN=$(ss -tlnp 2>/dev/null | grep " 0.0.0.0:")
    if [ -n "$WORLD_OPEN" ]; then
      echo "$WORLD_OPEN" | awk '{print "  [!!] WORLD-OPEN LISTENER: "$4}'
    else
      echo "  [OK] No world-open listeners detected"
    fi

    FAILED_SVCS=$(systemctl --failed --plain --no-legend 2>/dev/null)
    if [ -n "$FAILED_SVCS" ]; then
      echo "$FAILED_SVCS" | awk '{print "  [!!] CRASHED SERVICE: "$1}'
    else
      echo "  [OK] All systemd services healthy"
    fi
    ;;

  *)
    echo "Usage: scan.sh <module>"
    echo "Modules: ports | nmap | lan | aur | auth | connections | processes | interfaces | summary"
    ;;
esac