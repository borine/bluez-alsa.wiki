# dsnoop: sharing a bluetooth source among multiple capture applications

## Introduction

A bluealsa PCM permits only one process to capture from it at a time. For hardware sound cards ALSA provides a plugin, `dsnoop`, that permits multiple processes to open a single capture PCM simultaneously. Unfortunately no such plugin exists for software PCMs such as bluealsa. We must find an indirect method, introducing a virtual hardware device as a proxy for bluealsa. This is analogous to the `dmix` playback issue which is discussed in another wiki article here: [Using bluealsa with dmix](Using-bluealsa-with-dmix); and we can use that same ALSA Loopback virtual sound card as the proxy for capture. See that article for an introduction to the Loopback card if you are not already familiar with it.
 
In this article, we describe a method that uses `bluealsa-aplay` to perform the bluealsa capture and to feed the stream to a Loopback PCM; applications can then capture from the Loopback using `dsnoop`.

## Method

### ALSA configuration

When creating an ALSA configuration for this method, the most important points to consider are:
- the Loopback device takes its stream parameters from the first process that opens it, no matter if that process opens the capture side or the playback side. All other processes must accept those parameters. Therefore it is essential to force an agreed configuration. We achieve this by pre-defining format, channels and rate and using this within our PCM definitions. In order to avoid unnecessary format conversions it is recommended to choose values that are used by the bluetooth device (or the majority of you devices if, for example, some use a sample rate of 48000Hz whereas others use 44100Hz).

- bluealsa-aplay opens a fresh playback connection for each bluetooth device. Therefore we need to mix these streams together when feeding them to the Loopback. For this reason we use a dmix plugin in the Loopback interface to bluealsa-aplay.

```
bluealsa_aplay.format "s16_le"
bluealsa_aplay.rate 48000
bluealsa_aplay.channels 2

pcm.bluetooth_capture {
	type dsnoop
	ipc_key 1026
	ipc_perm 0666
	slave {
		pcm "hw:Loopback,0,0" 
		channels {
			@func refer
			name "bluealsa_aplay.channels"
		}
		rate  {
			@func refer
			name "bluealsa_aplay.rate"
		}
		format {
			@func refer
			name "bluealsa_aplay.format"
		}
	}
	bindings {
		0 0
		1 1
	}
	hint {
		show {
			@func refer
			name defaults.namehint.extended
		}
		description "Bluetooth audio sources"
	}
}

pcm.bluealsa-aplay {
	type plug
	slave {
		type dmix
		ipc_key 1025
		ipc_perm 0600
		slave {
			pcm "hw:Loopback,1,0"
			channels {
				@func refer
				name "bluealsa_aplay.channels"
			}
			rate  {
				@func refer
				name "bluealsa_aplay.rate"
			}
			format {
				@func refer
				name "bluealsa_aplay.format"
			}
		}
		bindings {
			0 0
			1 1
		}
	}
	hint.show off
}
```

### bluealsa-aplay

A single instance of `bluealsa-aplay` can be used to capture from multiple connected bluealsa devices and send each stream to a playback device. In this solution we want that device to be our virtual Loopback PCM. With the above ALSA configuration we can achieve this simply with:
```
bluealsa-aplay --profile-a2dp --pcm=bluealsa-aplay 00:00:00:00:00:00
```

## Notes

1. If using this method in combination with the "bmix" playback method described in [Using bluealsa with dmix](Using-bluealsa-with-dmix) then you must reserve the first Loopback substream for use by bluealsa-aplay. In the file `/etc/default/bmix` include the line
   ```
   BMIX_LOOPBACK=1
   ```
   This will ensure that substream 0 is reserved for use by bluealsa-aplay.

2. This method is aimed principally at the A2DP profile. It will also work with HSP/HFP profiles, but as written all streams will be resampled to stereo at 48000Hz. 
