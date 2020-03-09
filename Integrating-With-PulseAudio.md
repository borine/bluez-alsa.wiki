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

Each bluetooth device that you wish to use with PulseAudio needs to be added individually as a sink, source, or both as appropriate. If you wish to use both A2DP and SCO profiles for a single device, then they too will need to be added individually.

The way to add a device is to use the `pactl` or `pacmd` utilities. In order to later remove a device, it is helpful to make a note of the module index allocated to it. The utility `pactl` returns that index on successful completion; for that reason it is the preferred way to load the device. It is also helpful to give the device a user-friendly name both for use by command-line tools and in the description displayed in graphical tools such as `pavucontrol` or other desktop sound control applications/widgets.

To load a playback (sink) device, set its internal name (used by command line tools such as `pactl` and `pacmd`), and record its allocated module index, type:
```
MODULE=$(pactl load-module module-alsa-sink device='bluealsa:DEV=XX:XX:XX:XX:XX:XX,PROFILE=a2dp' sink_name=MyFriendlyName)
```
To set the graphical display description, type:
```
pacmd update-sink-proplist MyFriendlyName device.description="My Friendly Description"
```

To later remove the device, type
```
pactl unload-module $MODULE
```

The procedure for a capture (source) device is the same, except to use `pactl load-module module-alsa-source`.
