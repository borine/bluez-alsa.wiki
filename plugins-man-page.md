================
bluealsa-plugins
================
----------------------------
Bluetooth Audio ALSA Plugins
----------------------------

:Date: June 2021
:Manual section: 8
:Manual group: System Manager's Manual
:Version: $VERSION$

NAME
====

bluealsa-plugins - use of the BlueALSA PCM and CTL ALSA plugins

DESCRIPTION
===========

BlueALSA allows applications using the ALSA alsa-lib API to access bluetooth audio devices using the same interface as is used for hardware soundcards. Users of those applications can then use bluetooth speakers, headphones, headsets and hands-free devices much as if they were local devices. This integration is achieved by 2 ALSA plugins, one for PCM audio streams and one for CTL volume controls.

USAGE
=====

Possibly the most common use-case of BlueALSA is to connect one bluetooth A2DP speaker (or headphones) and send audio to it from an ALSA application. A default BlueALSA installation allows you to do this by simply using an ALSA device called bluealsa. For example:

aplay -D bluealsa music.wav

or

vlc --alsa-audio-device=bluealsa

Similarly, if you have one 'phone connected with A2DP profile, you can record from it with:

arecord -D bluealsa -f s16_le -c 2 -r 48000 recording.wav

The need to specify an audio format is a requirement of arecord, otherwise it will convert the stream to mono, 8-bit samples at 8000Hz.

To use the last connected HFP/HSP device, you will need

aplay -D bluealsa:PROFILE=sco music.wav

and similarly for capture.

In the above scenarios the PCM device bluealsa refers to the last connected bluetooth A2DP device. It uses the pre-defined bluealsa PCM, and takes advantage of the default behavior which is to use the most recently connected device. This default was introduced in bluez-alsa release 3.1.0.

If you have more than one device connected, and the one you want to use is not the last one connected (or you are using an older release of bluez-alsa), then you need to specify the device, which you can do by either defining your own PCM or by passing parameters to the predefined bluealsa PCM. See the following sections for details.

FILES
=====

/etc/alsa/conf.d/20-bluealsa.conf
    BlueALSA device configuration file.
    ALSA additional configuration, defines the `bluealsa` PCM and CTL devices.

/usr/share/bluealsa/alsa-dynamic.conf
    BlueALSA dynamic device configuration file
    ALSA global configuration, defines hooks to update the ALSA configuration as devices connect or disconnect. Must be included in the ALSA global configuration to take effect - see ALSA_CONFIG_PATH_ environment variable below.

ENVIRONMENT
===========

    ALSA_CONFIG_PATH

    LIBASOUND_THREAD_SAFE


EXAMPLES
========


SEE ALSO
========

``bluetoothd(8)``

Project web site at https://github.com/Arkq/bluez-alsa

COPYRIGHT
=========

Copyright (c) 2016-2021 Arkadiusz Bokowy.

The bluez-alsa project is licensed under the terms of the MIT license.