# Introduction

The BlueALSA ALSA CTL plugin can be used to define ALSA CTLs (mixer devices)
in your own configuration file (e.g. ~/.asoundrc), or you can use the
pre-defined configuration that is included in the bluez-alsa project. This
wiki article gives an overview of both approaches.

# Simplest usage

The default mode for the BlueALSA CTL is to create a mixer offering volume
controls and battery level indicators for all _*connected*_ BlueALSA PCMs. It is
typically used with `alsamixer` to give a visual mixer interface in a
terminal window. To start `alsamixer` with the default BlueALSA mixer, use
```shell
alsamixer -D bluealsa
```

When a device connects, the mixer will create new controls for it, and when a 
device disconnects, the mixer will remove its controls. `alsamixer` will show
these changes dynamically.

In this mode, control names are constructed by combining the device
bluetooth alias with either the profile type ('A2DP' or 'SCO') of the controlled
PCM or the word "Battery" for battery level indicators. If two or more connected
devices have the same alias then an index number is added to the name to make it
unique.

> The bluetooth "alias" of a device is by default the same as its "name".
> The name is a string defined by the device manufacturer and embedded in its
firmware. Typically two identical devices will have identical names.
> The "alias" is created by Bluez and stored locally on the host computer. So
the alias can be changed using a tool such as `bluetoothctl` to make it unique
if desired. As manufacturers tend to use long names for their devices the
alias can also be useful to give a short "nickname" to a device.

A BlueALSA CTL device has no associated soundcard, so `alsamixer` will not list
it in its F6 menu - the user will have to type out "bluealsa" in the "enter
device name..." box.

Although this default mode works well with `alsamixer`, there are some
limitations that may make it unsuitable for some applications. In particular:

- If device aliases are not unique then the index number associated with each is
  not easily predictable in advance; so it can be difficult to programmatically
  associate a PCM with its volume control.
- A consequence of the alsa-lib implementation of controls is that when one 
  bluetooth device connects or disconnects it is necessary to remove all
  controls from all devices in the mixer and create a new set. This invalidates
  pointers held by applications and can cause application crashes. (Hardware
  sound cards do not have randomly appearing and disappearing controls, so many,
  or even most, applications are not programmed correctly to deal with it.)

# Single device mixers

> *Note: single device mixer support is in the current bluez-alsa source
code but not yet in any releases.*

The BlueALSA CTL also implements an alternative mode that presents controls only
for one specified device. In this case the control names are simply the profile
type of the controlled PCM ('A2DP' or 'SCO') or the word "Battery". There is
never any need for index suffixes or device alias. Immediately this overcomes
the two main issues of the default mode.

Single device mode is achieved by including the device bluetooth address as an
argument to the ALSA device id, for example:
```shell
alsamixer -D bluealsa:00:11:22:33:44:55
```

A notable difference between single-device mode and the default mode is in
the cases of the device not being connected when the mixer is opened, and when
the device disconnects while the mixer is open. 

For the default mode, the mixer will still open, even if no devices are
connected, but will display no controls. In single device mode the open
request will fail with an error message.

Similarly, in default mode when a device disconnects the mixer remains open
but removes the set of controls and creates a new control set without the 
disconnected device. That new set will be empty if no devices remain. If the
device then re-connects the mixer will again create a new set of controls with
the newly connected device included.

In single device mode when its device disconnects then the mixer will close. The
`alsamixer` application will continue running with no associated device or
controls, but will not automatically re-open the mixer if the device
re-connects. The user can use `F6` to open a new device.

As a special case, a single device mixer can be opened with the address
`00:00:00:00:00:00`. This will create a mixer with controls for the most
recently connected device *at the time the mixer is opened*. Once created, that
mixer behaves the same as if it had been opened with the actual address of the
device: it does not change to a new device if another is subsequently connected.
 

# Defining BlueALSA mixers in the ALSA configuration

To define a BlueALSA mixer in your `~/.asoundrc` file, create a `ctl` node of
type `bluealsa`. The configuration node has the following fields:

```
ctl.name {
    type bluealsa       # Bluetooth PCM
    [device STR]        # Device address in format XX:XX:XX:XX:XX:XX
    [battery STR]       # Include battery level indicator ("yes"/"no")
    [service STR]       # D-Bus name of bluealsa service (default org.bluealsa)
}
```

All the fields (except `type`) are optional.

The `device` option causes the plugin to create a single device mixer for the
given device address. The value for `device` must be an actual bluetooth MAC
address, device names and aliases are not valid. Without this option, or if
given the special address `FF:FF:FF:FF:FF:FF`, the created mixer is in
default mode and shows all connected bluetooth audio devices. There is also
another "special" address `00:00:00:00:00:00` which can be used here to select
the most recently connected device in single-device mode.

The `battery` option causes the plugin to include a (read-only) battery level
indicator, provided the device supports this. If the value is "yes" then the
battery indicator is enabled, any other value disables it.

The `service` option specifies the D-Bus name used by the bluealsa service. It
defaults to "org.bluealsa", which is the default used by the server, so only
needs to be specified in special cases.

For example, to create a mixer called "mybluemixer":
```
ctl.mybluemixer {
	type bluealsa
}
```

That definition creates a mixer device called "mybluemixer" which includes
volume controls for all connected devices. It does not include battery level
indicators. To include battery indicators, use:
```
ctl.mybluemixer {
	type bluealsa
	battery "yes"
}
```

To define a mixer name for a specific bluetooth audio device:
```
ctl.bt-headphones {
	type bluealsa
	device "00:11:22:33:44:55"
	battery "yes"
}
```

This creates a mixer device called "bt-headphones" with controls only for
the device with address 00:11:22:33:44:55, and can be particularly
useful if you have also created a PCM device called "bt-headphones".
See the wiki page
[Using the bluealsa ALSA pcm plugin](Using-the-bluealsa-ALSA-pcm-plugin)
for more information on defining PCM devices.

With that definition in your `~/.asoundrc` file, you can then open a mixer for
the headphones using:
```shell
alsamixer -D bt-headphones
```

> *A note on choosing a name for your CTL definition:
> The name `ctl.bluealsa` is pre-defined by the bluez-alsa installation (see
next section), so __should not be used as a name for your own CTL devices__ as
doing so will most likely have unexpected or undesirable results.*

# The Predefined "bluealsa" CTL

As a convenience for users, the bluez-alsa project also installs a global ALSA
configuration file which defines a parameterized CTL device named "bluealsa".
You can see the BlueALSA ALSA configuration file here:
[20-bluealsa.conf](https://github.com/Arkq/bluez-alsa/blob/master/src/asound/20-bluealsa.conf)

The `ctl.bluealsa` arguments map to the bluealsa plugin parameters as follows:

| plugin parameter | ctl.bluealsa argument name | default name | default value |
|------------------|----------------------------|--------------|---------------|
| device | DEV | defaults.bluealsa.mixer | "FF:FF:FF:FF:FF:FF" |
| battery | BAT | defaults.bluealsa.battery | "yes" |
| service | SRV | defaults.bluealsa.service | "org.bluealsa" |

You can refer to a BlueALSA CTL without needing to create a configuration in
 `~/.asoundrc` with:
```
bluealsa:DEV=00:11:22:33:44:55,BAT=yes,SRV=org.bluealsa
```

The pre-defined configuration also provides values for all the defaults in the
above table, so the above example could more simply be written as
```
bluealsa:DEV=00:11:22:33:44:55
```

The default value for device is "FF:FF:FF:FF:FF:FF" which selects all
connected devices.

ALSA permits arguments to be given as positional parameters as an alternative
to explicitly naming them. **When using positional parameters it is important
that the values are given in the correct sequence - DEV,BAT,SRV**.

> *Note - before bluez-alsa release 3.0.0, the sequence of the arguments was
SRV,BAT so the following positional parameter examples will not
work with releases 2.1.0 and earlier.*

> ... and the argument DEV did not exist until after release 3.1.0

Using positional parameters, we could also write our example as:

```
bluealsa:00:11:22:33:44:55,yes,org.bluealsa
```

or, taking advantage of the default definitions again:

```
bluealsa:00:11:22:33:44:55
```

So, without needing to create a `~/asoundrc` file at all, we can display a mixer
for the same headphones as in the example above with:
```shell
alsamixer -D bluealsa:00:11:22:33:44:55
```

The defaults can be overridden by defining the ones you want to change in your
own configuration (e.g in `~/.asoundrc.conf`) for example:

```
defaults.bluealsa.mixer "00:11:22:33:44:55"
defaults.bluealsa.battery "no"
defaults.bluealsa.service "org.bluealsa"
```

# References

- ALSA configuration file syntax https://www.alsa-project.org/alsa-doc/alsa-lib/conf.html
