# Inside the LE32B350 port

## From the remote to the panel

The banked 8051 firmware handles the Samsung menu, IR input and hardware control. The DoomGeneric engine runs on the 32-bit little-endian OpenRISC-compatible AEON processor inside the TV's existing MHEG5 task. The engine is stored on IC4019 and reads shareware game data from IC4020. The processors exchange messages to deliver keys, request graphics buffers and acknowledge completed swaps.

Doom renders a 320 × 200 image. Two ARGB4444 surfaces each have a 640-byte row stride. The game draws one surface while the TV displays the other. The 8051 acknowledges each buffer switch so the engine knows when it can reuse the previous surface.

The port configures the graphics output processor (GOP) to scale the game window. The horizontal and vertical source increments are 1280/4096 and 1067/4096. Adding 171 pixels to the horizontal position centers the 1024 × 768 output on the 1366 × 768 panel. This gives Doom its original 4:3 display proportions while keeping the engine's render cost at 320 × 200. [8051 graphics setup](source/doom_panel.asm)

## Why the pistol first played at power-on

Early builds put a pistol MP3 in TV melody resource 10. A shot heard when switching on the set proved the TV could decode those bytes. The counter visible during play counted requests sent by the game. It could increase while the speakers remained silent. Moving the clip to its own slot in v37 fixed its ownership, but in-game playback was still silent on the set.

V38 sends an effect ID from the game to the 8051 using mailbox class 7, command `0x7E`. The game queues up to eight pending effects. The 8051 checks the game session and speaker settings, then calls the same bank-14 setup routine used at power-on (`0x3661`). Only the game caller substitutes its selected clip at the end of that routine. Normal TV power events still select their own melodies. The stock playback routine at `0x3E5D` services DSP refill requests and transfers the selected MP3 from flash. This is single-clip playback. Music and the full Doom sound mixer are outside this implementation. [Game queue](source/game_sounds.c) · [8051 routing and DSP progress](source/doom_effects.asm)

| Trigger | Selection | IC4019 file offset | Bytes |
| --- | --- | --- | ---: |
| TV power on | TV resource 10 | `0x5D6408` | 36,864 |
| TV power off | TV resource 11 | `0x5E1C08` | 32,768 |
| Pistol | Game effect 1 | `0x7F0000` | 6,144 |
| Door opening | Game effect 2 | `0x7F1800` | 32,768 |
| Item pickup | Game effect 3 | `0x7F9800` | 6,144 |

The two TV melodies were synthesized for this project. Run `python3 source/power_cues.py on on.mp3` or use `off` to recreate a clip. The pistol is carried forward from the project base. The other game effects come from the local IWAD lumps `DSDOROPN` and `DSITEMUP`. Each MP3 is aligned to 2 KiB by extending its ID3 tag before the audio frames. [Power melody synthesizer](source/power_cues.py)

## Reading the evidence

In the v38 status display, the first digit after `A` is the effect ID. The low digit combines three observations: output sampled (bit 0), speaker unmuted at selection (bit 1) and the flash cursor advanced after the first DMA transfer (bit 2). For example, `A17` identifies the pistol with all three observations. `S` counts pistol requests sent by the game. Neither counter measures loudspeaker output.

In emulation the engine generated packets for two shots, a nearby opening door and an item pickup. With simulated DSP requests, the MCU selected the expected address and length for each packet. With the refill withheld, the pistol stopped at `A13`. The separate physical listening test established that gameplay sound reaches the speakers. The intermittent end blip has no identified cause.
