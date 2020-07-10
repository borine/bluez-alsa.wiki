# dsnoop: sharing a bluetooth source among multiple capture applications

## Introduction

A bluealsa PCM permits only one process to capture from it at a time. For hardware sound cards ALSA provides a plugin, `dsnoop`, that permits multiple processes to open a single capture PCM simultaneously. Unfortunately no such plugin exists for software PCMs such as bluealsa. We must find an indirect method, introducing a virtual hardware device as a proxy for bluealsa. This is analogous to the `dmix` playback issue which is discussed in another wiki article here: [Using bluealsa with dmix](Using-bluealsa-with-dmix); and we can use that same ALSA Loopback virtual sound card as the proxy for capture. See that article for an introduction to the Loopback card if you are not already familiar with it.
 
In this article, we describe a method that uses `bluealsa-aplay` to perform the bluealsa capture and to feed the stream to a Loopback PCM; applications can then capture from the Loopback using `dsnoop`.

## Method

### bluealsa-aplay

A single instance of `bluealsa-aplay` can be used to capture from multiple connected bluealsa devices and send each stream to a playback device. In this solution we want that device to be our virtual Loopback PCM. If we call that PCM `bluealsa-aplay` then we can simply achieve this with:
```
bluealsa-aplay --profile-a2dp --pcm=bluealsa-aplay 00:00:00:00:00:00
```

### ALSA configuration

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

pcm.bluealsa_aplay {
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

