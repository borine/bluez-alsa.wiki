# Using Bluealsa and PulseAudio Together

PulseAudio (https://www.freedesktop.org/wiki/Software/PulseAudio/) is the de-facto Linux standard audio server, particularly for desktop installations. Many linux distributions' desktops require PulseAudio in order to provide full functionality.

PulseAudio has its own bluetooth audio implementation which is sufficient in many common usage scenarios. However, it does not support the range of bluetooth codecs and other features that are offered by Bluealsa. Therefore it is sometimes desirable to have installed both Bluealsa (for all bluetooth audio capabilities) and PulseAudio (for desktop integration, audio stream routing, etc, etc). Unfortunately, Bluez allows only one service to register as provider of a bluetooth profile. Therefore, it is necessary to disable the PulseAudio bluetooth modules in order to use Pulseaudio in combination with Bluealsa.

## Preparing PulseAudio for use with Bluealsa

Many distributions deliver the PulseAudio bluetooth modules as separate packages, and so for these the simplest solution is to uninstall those packages. For example, on Ubuntu
```
sudo apt purge pulseaudio-module-bluetooth
```

If the modules cannot be uninstalled, then they can still be disabled in the PulseAudio global configuration. This is achieved by editing the file **/etc/pulse/default.pa** to comment out the bluetooth module entries as shown here:

```
### Automatically load driver modules for Bluetooth hardware
#.ifexists module-bluetooth-policy.so
#load-module module-bluetooth-policy
#.endif

#.ifexists module-bluetooth-discover.so
#load-module module-bluetooth-discover
#.endif
```

Restart the PulseAudio service to read the new configuration. On most desktop systems this service is configured to automatically restart, so it is sufficient to type:
```
pulseaudio --kill
```
## Adding Bluealsa Devices as PulseAudio Sinks / Sources

It is recommended to allow PulseAudio to perform a crny necessary audio format conversions internally, and not to use the alsa-lib "plug" or other alsa plugins. This is especially important if you have libasound version 1.1.2 or 1.1.3 which will otherwise cause the PulseAudio deamon to deadlock. A simple way to achieve this is to create a file **21-bluealsa-raw.conf** in the appropriate alsa config directory

- **/usr/local/share/alsa/alsa.conf.d/21-bluealsa-raw.conf**
- **/etc/alsa/conf.d/21-bluealsa-raw.conf**

Put the following into that file:
```
pcm.bluealsa_raw {
	@args [ SRV DEV PROFILE DELAY ]
	@args.SRV {
		type string
		default {
			@func refer
			name defaults.bluealsa.service
		}
	}
	@args.DEV {
		type string
		default {
			@func refer
			name defaults.bluealsa.device
		}
	}
	@args.PROFILE {
		type string
		default {
			@func refer
			name defaults.bluealsa.profile
		}
	}
	@args.DELAY {
		type integer
		default {
			@func refer
			name defaults.bluealsa.delay
		}
	}
	type bluealsa
	service $SRV
	device $DEV
	profile $PROFILE
	delay $DELAY
}
```
Each bluetooth device that you wish to use with PulseAudio needs to be added individually as a sink, source, or both as appropriate. If you wish to use both A2DP and SCO profiles for a single device, then they too will need to be added individually.

The way to add a device is to use the `pactl` or `pacmd` utilities. In order to later remove a device, it is helpful to make a note of the module index allocated to it. The utility `pactl` returns that index on successful completion; for that reason it is the preferred way to load the device. It is also helpful to give the device a user-friendly name both for use by command-line tools and in the description displayed in graphical tools such as `pavucontrol` or other desktop sound control applications/widgets.

To load a playback (sink) device, set its internal name (used by command line tools such as `pactl` and `pacmd`), and record its allocated module index, type:
```
MODULE=$(pactl load-module module-alsa-sink device='bluealsa_raw:DEV=XX:XX:XX:XX:XX:XX,PROFILE=a2dp' sink_name=MyFriendlyName)
```
To set the graphical display description, type:
```
pacmd update-sink-proplist MyFriendlyName device.description="My Friendly Description"
```

PulseAudio will remove the device when it is disconnected. To forcibly remove the device fro PulseAudio, type
```
pactl unload-module $MODULE
```

The procedure for a capture (source) device is the same, except to use `pactl load-module module-alsa-source`.

## Automating The Addition Of Bluetooth Devices to PulseAudio

It is possible to automate the above procedure by running a service that listens for D-Bus PCMAdded events from bluealsa and invokes the above commands in response.

This script is a simple example to demonstrate how that might be done:

```
#!/bin/bash

get_alias() {
	alias=$(dbus-send --print-reply=literal --system --dest=org.bluez /org/bluez/hci0/dev_$1 org.freedesktop.DBus.Properties.Get string:"org.bluez.Device1" string:"Alias")
	echo ${alias#   variant}
}

make_description() {
	echo "Bluetooth: $1 ($2)"
}

handle_add_event() {
	address=${1//_/:}
	alias="$(get_alias $1)"
	transport=$2
	mode=$3
	name=${alias// /_}_${transport}_${mode}
	description="Bluetooth: $alias ($transport)"
	case $transport in
		A2DP*) profile=a2dp ;;
		HFP*)  profile=sco ;;
	esac

	pactl load-module module-alsa-$mode device="bluealsa_raw:DEV=$address,PROFILE=$profile" ${mode}_name=$name >/dev/null
	pacmd update-${mode}-proplist "$name" "device.description='$description'"
}

# create a temporary named pipe to communicate with dbus monitor
PIPE=$(mktemp -u)
mkfifo $PIPE
# attach it to unused file descriptor FD
exec {FD}<>$PIPE
# unlink the named pipe
rm $PIPE

# make sure the pipeline is shut down if this script interrupted
trap "kill %1; exec {FD}>&-; trap - EXIT; exit 1" INT
trap "kill %1; exec {FD}>&-" EXIT

# start dbus monitor in background
gdbus monitor --system --dest org.bluealsa >&$FD &

# sed command to extract the device info from the dbus signal
SED_CMD="s#.*<objectpath '/org/bluez/hci0/dev_\([^'][^']*\)'>.*'Transport': <'\([^'][^']*\)'>.*'Mode': <'\([^'][^']*\)'>.*#\1 \2 \3#p"

# now listen for connect signals
while read 
do
	case "$REPLY" in
		*PCMAdded*)
			EVENT=$(echo "$REPLY" | sed -ne "$SED_CMD")
			handle_add_event $EVENT
			;;
	esac
done  <&$FD
```

If you are running PulseAudio within your desktop session and using systemd, then the above script (or your own improved service) can be launched whenever you log in to the desktop by enabling it as a systemd user service.

For example, if you install the above script as **/usr/local/bin/bluepulse.bash**, create the following file:

**~/.config/systemd/user/bluepulse.service**
```
[Unit]
Description=Bluealsa PulseAudio Integration

[Service]
Type=simple
ExecStart=/usr/local/bin/bluepulse.bash

[Install]
WantedBy=default.target
```
Then enable it to start at login with:
```
systemctl --user enable bluepulse.service
```
You can also start it with
```
systemctl --user start bluepulse.service
```