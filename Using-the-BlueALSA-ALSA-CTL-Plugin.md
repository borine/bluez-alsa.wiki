# Introduction

The BlueALSA ALSA CTL plugin can be used to define
ALSA CTLs (mixer devices) in your own configuration file (e.g. ~/.asoundrc),
or you can use the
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
In this mode, control names are constructed by concatenating the device
bluetooth alias with either the profile type ('A2DP' or 'SCO') of the controlled
PCM or the word "Battery" for battery level indicators. If two or more connected
devices have the same alias then an index number is added to the name to make it
unique.

A BlueALSA CTL device has no associated soundcard, so `alsamixer` will not list
it in its F6 menu - the user will have to type out "bluealsa" in the "enter
device name..." box.

Although this default mode works well with `alsamixer`, there are some
limitations that make it unsuitable for all applications. In particular:

- If alias names are not unique then the index number associated with each is
  not easily predictable in advance so it can be difficult to programatically
  map a PCM to its volume control
- A consequence of the alsa-lib implementation of controls is that when one 
  bluetooth device connects or disconnects it is necessary to remove all
  controls from all devices in the mixer and create a new set. This invalidates
  pointers held by applications and can cause application crashes. (Hardware
  sound cards do not have randomly appearing and disappearing controls, so many,
  or even most, applications are not programmed correctly to deal with it.)

# Single device mixers

The BlueALSA CTL implements an alternative mode that presents controls only for
one specific device. In this case the control names are simply the profile type
of the controlled PCM or the word "Battery". There is never any need for index
suffixes or device alias. Immediately this overcomes the two main issues of the
default mode.


