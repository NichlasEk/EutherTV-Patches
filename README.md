# EutherTV Patches

Doom running on a Samsung LE32B350 television. The stock TV firmware schedules the game, its graphics hardware scales the picture to 4:3, and its melody decoder plays effects through the built-in speakers.

On our set we played E1M1 with the remote, saw the enlarged 4:3 picture, heard the custom power-on and power-off melodies, and finally heard Doom during gameplay. An effect occasionally ends with a short blip. The cause is open. The final game build has three effects: pistol, door opening and item pickup. Each was exercised in emulation. The listening report confirmed sound during gameplay without identifying each effect individually.

## Which files do I need?

| What you have | What you can build here | Command target |
| --- | --- | --- |
| The matching factory IC4019 dump | Two synthesized cyberpunk power melodies in the original TV firmware | `power` |
| A project v36 IC4019 | Project v37 with centered 4:3 and the two power melodies | `v37` |
| A project v37 IC4019 and the Doom shareware 1.9 IWAD | Project v38 with the three working audio routes | `v38` |
| The matching factory IC4020, Miniwad and the shareware IWAD | The v27 data chip used alongside v36, v37 and v38 | `v27` |

**Starting from a factory TV?** The standalone power-melody patch works from the matching factory dump. Installing the game on IC4019 currently requires an existing project v36 or v37 base. A factory-to-Doom IC4019 build is outside this release. The v27 IC4020 data image alone cannot launch the game.

## Build locally

Use Python 3. The v38 step also uses FFmpeg with libmp3lame. Each command reads the input file and creates a new file only after checking the base, the patches and the complete output against [checksums.json](checksums.json). Run in the repository directory. Substitute paths to your own files.

```sh
python3 build.py power factory-IC4019.bin power-IC4019.bin
python3 build.py v37 v36-IC4019.bin v37-IC4019.bin
python3 build.py v38 v37-IC4019.bin v38-IC4019.bin --wad doom1.wad
python3 build.py v27 factory-IC4020.bin v27-IC4020.bin --wad doom1.wad --miniwad miniwad.wad
```

The two code IPS files contain the instruction changes. Use the script for the game upgrades: v37 copies the existing pistol clip from the v36 input before replacing the TV melodies. V38 encodes the door and pickup from your local IWAD. The reference v38 build used FFmpeg n9.1. Encoder differences can change the bytes, including the ID3 tag. A hash mismatch stops the build before the output is created.

For IC4020, use Miniwad revision `72741cc441ebb5df85d9da49873b4aa575800207` as built with DeuTex 5.2.3. The tool compacts identical lumps, then places the original shareware IWAD at offset `0x115000`. Project v27 is the revision of the data chip paired with v38. The game port used DoomGeneric revision `e257a09527062bfb986b6e5e0780839b6cbd5b71`. [Miniwad source](https://github.com/fragglet/miniwad/tree/72741cc441ebb5df85d9da49873b4aa575800207) · [DoomGeneric source](https://github.com/ozkl/doomgeneric/tree/e257a09527062bfb986b6e5e0780839b6cbd5b71)

## Tested hardware and revisions

One Samsung **LE32B350** with board **BN41-01207C**. The IC4019 dump identifies itself as **T-CRLPEUSC-2002.2**, built 2009-10-07. Both SPI devices on this board are 8 MiB Macronix MX25L6405D, JEDEC ID `C2 20 17`. The two independent factory reads of IC4020 both contained only `FF`. A matching model name or chip ID alone cannot identify the contents. Compatibility with other boards and Samsung firmware revisions is unknown.

| Project build | Observation |
| --- | --- |
| v27, IC4020 | Shareware data chip used in the physical gameplay tests. |
| v36, IC4019 | E1M1 playable with the TV remote. The pistol clip could be heard at TV power-on. |
| v37, IC4019 | Full-height 4:3 and both new TV melodies confirmed on the set. Doom was silent during play. |
| v38, IC4019 | In-game audio confirmed on the set, occasionally ending in a blip. The programmed chip matched the v38 file across all 8 MiB after a programmer power cycle. |
| Standalone power patch | Both installed clips match the ones heard on v37 byte for byte. The standalone image was verified on the host. |

The tools operate on files. For the physical experiment we kept both original reads, checked the full base against its recorded hash, programmed the chip externally, then power-cycled it in the programmer and compared all 8 MiB to the intended image. Preserve a matching pair of original dumps for your board.

[Architecture, flash offsets and how we traced the sound](ARCHITECTURE.md)
