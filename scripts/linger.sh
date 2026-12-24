#!/bin/sh
# For the probe of #366. Until it is stopped, notes every 5 s the state and the
# processor time of the app's process. A process that stays over 3 s on its way out is sampled with the whole machine.
mkdir -p .build
first=
pid=
seen=
at=0
while :; do
	now=$(ps axo pid=,stat=,time=,comm= | awk '/Operand.app\/Operand/ { print $1, $2, $3; exit }')
	new=${now%% *}
	[ "$new" = "$pid" ] || { pid=$new; first=$(date +%s); at=0; echo "STATE $(date -u +%H:%M:%S) new $now"; }
	if [ -n "$pid" ]; then
		age=$(($(date +%s) - first))
		[ "$age" -lt "$at" ] || { echo "STATE $(date -u +%H:%M:%S) $now"; at=$((age + 5)); }
		case "$(ps -o stat= -p "$pid")" in
		*[EZU?]*)
			case "$seen" in
			*" $pid "*) ;;
			*)
				sleep 3
				if kill -0 "$pid" 2> /dev/null; then
					seen="$seen $pid "
					echo "LINGER $(date -u +%H:%M:%S) $(ps -o pid=,stat=,time=,rss= -p "$pid")"
					sudo -n spindump -notarget 3 10 -noFile > ".build/linger-$pid.txt" 2> ".build/linger-$pid.err" || cat ".build/linger-$pid.err"
				fi
				;;
			esac
			;;
		esac
	fi
	sleep 1
done
