#!/bin/bash

# an array to store pulseaudio module ids so they can be removed later
declare -A modules

# get device alias from Bluez
get_alias() {
	alias=$(dbus-send --print-reply=literal --system --dest=org.bluez \
	    /org/bluez/hci0/dev_$1 \
	    org.freedesktop.DBus.Properties.Get string:"org.bluez.Device1" string:"Alias")
	echo ${alias#   variant}
}

# add a device to PulseAudio
add_device() {
	alias="$(get_alias $1)"
	device="bluealsa_raw:DEV=${1//_/:},PROFILE=$2"
	mode=$3
	name=bluealsa.$3.$1.$2
	description="Bluetooth:\ ${alias// /\\ }\ ($2)"

	module_id=$(pactl load-module module-alsa-$mode device="'$device'" ${mode}_name="'$name'" ${mode}_properties="device.description='$description'")

	if [[ -n "$module_id" ]] ; then
		modules[$name]=$module_id
		pacmd update-${mode}-proplist $name device.icon_name=bluetooth
	fi
}

# remove a device from PulseAudio
remove_device() {
	name=bluealsa.$3.$1.$2
	module_id=${modules[$name]}
	if [[ -n "$module_id" ]] ; then
		pactl unload-module $module_id 2>/dev/null
		unset modules[$name]
	fi
}

# get list of connected devices
get_devices() {
	dbus-send --print-reply --system --dest=org.bluealsa \
		/org/bluealsa org.bluealsa.Manager1.GetPCMs 2>/dev/null | awk '
		addr && profile && mode {
			printf("%s %s %s\n", addr, profile, mode)
			addr = ""
			profile = ""
			mode = ""
		}
		!/variant/ && /object path/ {
			match($0, /dev_([[:xdigit:]_]+)\/(a2dp|sco|hfp|hsp)/, arr)
			if (RSTART > 0) {
				addr = arr[1]
				profile = arr[2]
				if (substr($0, length($0) - length(profile) + 1) == profile)
					reverse_mode = 1
				else
					profile = ""
				next
			}
			addr = ""
		}
		addr && /string "Mode/ {
			m = 1
			next
		}
		addr && /string "Transport"/ {
			t = 1
			next
		}
		m && /string/ {
			sub(/^.*string /,"")
			gsub("\"","")
			mode = $0
			if (reverse_mode) {
				if ($0 == "source") {
					mode = "sink"
				}
				else {
					mode = "source"
				}
			}
			next
		}
		m && /)/ {
			m = 0
			next
		}
		m && /]/ {
			m = 0
			next
		}
		t && /A2DP/ {
			profile = "a2dp"
			t = 0
			next
		}
		t && /HFP|HSP/ {
			profile = "sco"
			t = 0
			next
		}
		t && /)/ {
			t = 0
			next
		}
	'
}

add_initial_devices() {
	readarray -t devices < <(get_devices)
	for device in "${devices[@]}" ; do
		add_device $device
	done
}

# bluealsa changed its d-bus api after version 2.1.0
bluealsa_version=$(bluealsa --version)
case "$bluealsa_version" in
	0.*|1.*|2.0.*|2.1*)
	handle_add_event() {
		args=( $(echo "$1" | sed -ne "s#.*/dev_\([^/]*\)/\([^'][^']*\)'.*'Modes': <\[\([^]]*\)\].*#\1 \2 \3#p") )
		addr="${args[0]}"
		profile="${args[1]}"
		for ((i = 2; i < "${#args[@]}"; i++)); do
			mode="${args[$i]//,/}"
			mode="${mode//"'"/}"
			case $mode in
				'sink') add_device $addr $profile 'source' ;;
				'source') add_device $addr $profile 'sink' ;;
			esac
		done
	}
	handle_remove_event() {
		args=( $(echo "$1" | sed -ne "s#.*dev_\([^/]*\)/\([^']*\)'.*#\1 \2#p") )
		for mode in sink 'source' ; do 
			remove_device "${args[0]}" "${args[1]}" $mode
		done
	}

	;;
	*)
	handle_add_event() {
		args=( $(echo "$1" | sed -ne "s#.*<objectpath '/org/bluez/hci0/dev_\([^'][^']*\)'>.*'Transport': <'\([^'][^']*\)'>.*'Mode': <'\([^'][^']*\)'>.*#\1 \2 \3#p") )
		addr="${args[0]}"
		case "${args[1]}" in
			A2DP*) profile='a2dp' ;;
			HF*) profile='sco' ;;
		esac
		mode="${args[2]}"
		add_device "$addr" "$profile" "$mode"
	}
	handle_remove_event() {
		args=( $(echo "$1" | sed -ne "s#.*dev_\([^/]*\)/\([^/]*\)/\([^']*\)'.*#\1 \2 \3#p") )
		addr="${args[0]}"
		case "${args[1]}" in
			a2dp*) profile='a2dp' ;;
			hfp*) profile='sco' ;;
		esac
		mode="${args[2]}"
		remove_device "$addr" "$profile" "$mode"
	}
	;;
esac

# remove all devices if bluealsa service terminates
handle_service_stopped_event() {
	for module_id in "${modules[@]}" ; do
		pactl unload-module $module_id 2>/dev/null
		unset modules[$name]
	done
}

# create a temporary named pipe to communicate with dbus monitor
PIPE=$(mktemp -u)
mkfifo $PIPE
# attach it to unused file descriptor FD
exec {FD}<>$PIPE
# unlink the named pipe
rm $PIPE

# make sure the pipeline is shut down if this script interrupted
trap "kill %1; exec {FD}>&-; handle_service_stopped_event; exit 0" INT TERM

# start dbus monitor in background
gdbus monitor --system --dest org.bluealsa >&$FD &

# load initial set of connected devices
add_initial_devices

# now listen for connect signals
while read 
do
	case "$REPLY" in
		*PCMAdded*)
			handle_add_event "$REPLY"
			;;
		*PCMRemoved*)
			handle_remove_event "$REPLY"
			;;
		'The name org.bluealsa does not have an owner'*)
			handle_service_stopped_event
			;;
	esac
done  <&$FD
