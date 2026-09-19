#!/bin/bash
# Helper for the amorey.roku widget, also usable from keybindings.
#
#   roku.sh discover      print "ip<TAB>name" for every Roku on the local network
#   roku.sh select <ip>   remember <ip> as the Roku to control
#   roku.sh host          print the remembered Roku's ip
#   roku.sh key <name>    send an ECP keypress (Play, Home, VolumeUp, ...) to it
#
# Discovery probes port 8060 on each local /24 instead of SSDP, because SSDP
# replies are usually dropped by the firewall Omarchy enables by default.

set -uo pipefail

STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/amorey.roku/host"

tag() { sed -n "s:.*<$1>\(.*\)</$1>.*:\1:p" | head -1; }

probe() {
  local ip=$1 info name
  info=$(curl -s -m 1 "http://$ip:8060/query/device-info") || return
  [[ $info == *"<device-info>"* ]] || return
  name=$(tag user-device-name <<<"$info")
  [[ -n $name ]] || name=$(tag friendly-device-name <<<"$info")
  printf '%s\t%s\n' "$ip" "${name:-Roku}"
}

discover() {
  local cidr base i
  for cidr in $(ip -4 -o addr show scope global | awk '{print $4}'); do
    base=${cidr%.*}
    for i in $(seq 1 254); do
      probe "$base.$i" &
    done
  done
  wait
}

case "${1:-}" in
discover)
  discover | sort -t. -k4,4n
  ;;
select)
  [[ ${2:-} =~ ^[A-Za-z0-9.:-]+$ ]] || { echo "roku.sh: bad host: ${2:-}" >&2; exit 1; }
  mkdir -p "$(dirname "$STATE_FILE")"
  printf '%s\n' "$2" >"$STATE_FILE"
  ;;
host)
  cat "$STATE_FILE" 2>/dev/null
  ;;
key)
  [[ -n ${2:-} ]] || { echo "usage: roku.sh key <name>" >&2; exit 1; }
  host=$(cat "$STATE_FILE" 2>/dev/null)
  [[ -n $host ]] || { echo "roku.sh: no Roku selected; open the widget first" >&2; exit 1; }
  curl -s -o /dev/null -m 2 -d '' "http://$host:8060/keypress/$2"
  ;;
*)
  sed -n '2,8s/^# \{0,1\}//p' "$0"
  exit 1
  ;;
esac
