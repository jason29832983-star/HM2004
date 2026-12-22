#!/bin/sh
CTRL="/sys/devices/platform/soc/1fb64000.ethernet/multicast_gem_rx"
IDLE_LIMIT=5
LOG_EVENTS="${MCAST_GEM_LOG:-0}"
idle=0
cur=""

[ -w "$CTRL" ] || exit 0

log_event() {
	[ "$LOG_EVENTS" = "1" ] && logger -t mcast-gem-auto "$1"
}

has_iptv_join() {
	awk '
		$2 == "br-iptv" || $2 == "pon0.45" || $2 == "pon0.50" { in_dev=1; next }
		NF >= 3 && $1 ~ /^[0-9]+$/ { in_dev=0; next }
		in_dev && $1 != "010000E0" && $1 ~ /^[0-9A-Fa-f]{8}$/ { found=1; exit 0 }
		END { exit found ? 0 : 1 }
	' /proc/net/igmp 2>/dev/null
}

# Initial read
cur="$(cat "$CTRL" 2>/dev/null)"

while true; do
	if [ ! -w "$CTRL" ]; then
		sleep 5
		continue
	fi

	if has_iptv_join; then
		idle=0
		if [ "$cur" != "on" ]; then
			if echo on > "$CTRL" 2>/dev/null; then
				cur="on"
				log_event "IPTV multicast join detected -> multicast_gem_rx=on"
			fi
		fi
	else
		idle=$((idle + 1))
		if [ "$idle" -ge "$IDLE_LIMIT" ] && [ "$cur" != "off" ]; then
			if echo off > "$CTRL" 2>/dev/null; then
				cur="off"
				log_event "IPTV idle ${IDLE_LIMIT}s -> multicast_gem_rx=off"
			fi
		fi
	fi
	sleep 1
done
