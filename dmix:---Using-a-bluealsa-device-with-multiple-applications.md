
# Using Bluealsa with Dmix

## Introduction

A bluealsa PCM can only be opened by one process at a time. This can be inconvenient in many scenarios. For example, many audio applications keep the alsa PCM device open, even when they are not actively streaming any audio, and so it is necessary to close each application before any other can use the device; desktop systems may like to emit system sounds while music is playing; etc.

ALSA provides a solution to this with the "dmix" plugin. That plugin allows multiple open connections, mixes the streams together, then sends the result as a single stream to the hardware device. Unfortunately dmix works as a front-end only with hardware (ie "hw" type) devices, and not with any other plugin types, including bluealsa.

So it is not possible to configure bluealsa as a "slave" device for dmix. We are forced to find an indirect method; that is, use a "hw" device that can forward the mixed stream on to a bluealsa PCM. Fortunately, ALSA provides just such a device, the "Loopback" device, which is a kernel driver that implements a virtual sound card.

This wiki article describes one way that bluealsa can be used with the ALSA Loopback device and the dmix plugin to achieve mixing of multiple audio streams into a single bluealsa playback PCM.

## Overview

In this solution, we use ALSA's `dmix` plugin to mix the streams, ALSA's `Loopback` kernel module to provide the hardware sound card interface required by dmix, and ALSA's `alsaloop` utility to transfer the mixed stream from the Loopback device to a bluealsa PCM device. As you will see, this is cumbersome to achieve manually, but fortunately much of the work can be scripted. An example scripted solution is given at the end of this article.

### snd-aloop
The Loopback device is created by a kernel module called `snd-aloop`. This module is part of the upstream Linux kernel sources, and the majority of distributions now include it by default. To use it you have to load it, for example with:
```
sudo modprobe snd-aloop
```
Once loaded, the module creates a virtual soundcard called `Loopback`. This card provides two PCM devices, one for capture and one for playback. One application plays an audio stream into device 0, and another captures that same stream from device 1. To illustrate:
```
aplay -D hw:Loopback,0 music.wav
arecord -D hw:Loopback,1 captured.wav
```
The card does not perform any format conversions or resampling, so the two applications must use the same sample format, channel count, and sample rate. The card permits a range of formats, to see which are available, try:
```
aplay -D hw:Loopback --dump-hw-params /dev/zero
```
The Loopback device will adopt the configuration negotiated with the first application to connect, which can be either the playback or the capture device, and the second application must accept that configuration. For that reason, it is common to use Loopback in combination with the `plug` plugin on the second connection. So for example, format conversion can be achieved if we connect the capture side first with the desired output format, then connect the playback side through plug:
```
arecord -f float_le -c 2 -r 8000 -D hw:Loopback,1 capture.wav &
aplay -D plughw:Loopback,0 /usr/share/sounds/alsa/Front_Center.wav 
``` 
The source file is mono, S16_LE, sampled at 48000 Hz; the captured file will be stereo FLOAT_LE sampled at 8000Hz.

The Loopback device actually supports multiple "substreams": the previous examples used the default substream, number 0. The `snd-aloop` module produces 8 substreams by default, but that number can be varied if required by passed a parameter when the module is loaded.

Each output substream is paired with the corresponding input substream. So, for example, `hw:Loopback,0,2` will output the stream that is being sent to `hw:Loopback,1,2`. As noted above, if the substream is not specified it defaults to 0.

### alsaloop
The second piece of the puzzle is `alsaloop`. Just as Loopback is a device that connects two applications, so alsaloop is an application that connect two devices. We will use it to capture a stream from the Loopback output device and send it to a bluealsa PCM device. alsaloop will try to manage the end-to-end latency between the devices, and we need to choose the target latency carefully to avoid underruns. It also allows the user to specify a desired audio format for the loop, which we can use to avoid unnecessary format conversions. So a simple usage scenario setting the latency to 50 milliseconds would be:
```
alsaloop -C hw:Loopback,1,0 -P bluealsa:DEV=XX:XX:XX:XX:XX:XX,PROFILE=a2dp -c2 -r48000 -fs16_le -t 50000
```
If this is run before an application connects to the Loopback input device, the the Loopback will be configured as stereo S16_LE format with a sample rate of 48000Hz. This avoids any conversion by the bluealsa device.

Now an application that wishes to playback to the bluealsa device can do so as:
```
aplay -D plughw:Loopback,0,0 music.wav
```

### dmix
The final puzzle piece is `dmix`. By wrapping the Loopback input device as a dmix "slave", we can allow multiple applications to send audio the the bluealsa PCM device simultaneously. To achieve this, we need to write an ALSA configuration entry.
 
The official ALSA documentation for dmix can be found here: https://www.alsa-project.org/alsa-doc/alsa-lib/pcm_plugins.html


## Limitations
	- device disconnection
	- complexity

## Automation
	- writable config file
		- suitable directories
			- single user => .local/bluealsa/bmix.conf
			- all users => /var/lib/bluealsa/bmix.conf
	- 21-bmix.conf
	- bmixd.bash

```
[Unit]
Description=Bluealsa Dmix daemon
Documentation=https://github.com/Arkq/bluez-alsa/wiki/Dmix
After=bluealsa.service
Wants=bluealsa.service
ConditionPathExists=/proc/asound/Loopback

[Service]
Type=simple
Environment=BMIX_ALSA_CONF=/var/lib/bluealsa/bmix.conf
ExecStartPre=
ExecStart=/usr/local/bin/bmixd.bash
Restart=on-failure
ProtectSystem=Strict
User=bmix
Group=audio

[Install]
WantedBy=bluetooth.target
```
