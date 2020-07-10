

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

