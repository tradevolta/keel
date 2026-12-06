# Storage (keel_fs)

**What it does.** Storage that survives a reset:

- **`Keel.FS.KV`**: a key-value store on a [flash region](../hal/flash.md)
  that a power cut can't corrupt. Records are appended with a CRC-32;
  the last valid one for a key wins; a full sector is compacted into the
  next.
- **`Keel.FS.SD_SPI`**: an SD card (SDSC, SDHC, SDXC) in SPI mode as a
  block device of 512-byte blocks.
- **`Keel.FS.FAT`**: FAT16 and FAT32 files in the root directory, 8.3
  names, no heap. Writes go data first, then the FAT, then the
  directory, so a power cut never leaves a file's size covering data not
  written.
- `Keel.FS.Block_Device` (what FAT needs from a medium), `Keel.FS.Dates`
  (FAT time stamps), `Keel.FS.CRC`, `Keel.FS.Bytes`.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Key-value store | yes, on QSPI flash sectors | yes, on bank 2 pages |
| SD card | yes, on SPI | no: SPI1 can't run slow enough for the card's 400 kHz start-up |
| FAT | on an SD card, or a disk image in a host test | (host only) |

Results are `Keel.FS.Result`: `Ok`, `Not_Found`, `Full`, `Corrupt`,
`Device_Error`, `Unsupported`, `Bad_Name`.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Mount (Store, R)`, `Format (Store, R)` | `Keel.FS.KV` | Open the store; erase and set it up the first time |
| `Get (Store, Key, Value, Length, R)` | `Keel.FS.KV` | Read a value (bytes) |
| `Put (Store, Key, Bytes, R)`, `Delete` | `Keel.FS.KV` | Write or delete |
| `Iterate`, `Used`, `Capacity` | `Keel.FS.KV` | Walk the keys; space |
| `Init (Card, Stat)`, `Kind`, `Blocks` | `Keel.FS.SD_SPI` | Wake the card at 400 kHz, then speed up |
| `Mount (Volume, Card, R)` | `Keel.FS.FAT` | Find the FAT16/FAT32 volume |
| `Open (Volume, Card, File, "LOG.CSV", Append, R)` | `Keel.FS.FAT` | Open or create a file |
| `Write`, `Read`, `Sync`, `Close`, `Size`, `List` | `Keel.FS.FAT` | Use it; `Sync` makes the size and FAT safe on the card |

Reference: [Keel.FS](../reference/keel_fs/keel-fs.md),
[Keel.FS.KV](../reference/keel_fs/keel-fs-kv.md),
[Keel.FS.SD_SPI](../reference/keel_fs/keel-fs-sd_spi.md),
[Keel.FS.FAT](../reference/keel_fs/keel-fs-fat.md).

## The key-value store

### Pico 2 W

```ada title="examples/docs_pico2w/src/kv_settings.adb"
--8<-- "examples/docs_pico2w/src/kv_settings.adb"
```

### NUCLEO-G474RE

The store's code is the same; only the flash region differs.

```ada title="examples/docs_nucleo/src/nucleo_settings.adb"
--8<-- "examples/docs_nucleo/src/nucleo_settings.adb"
```

## A CSV log on an SD card (Pico 2 W)

```ada title="examples/docs_pico2w/src/sd_logger.adb"
--8<-- "examples/docs_pico2w/src/sd_logger.adb"
```

!!! tip "Format the card on a PC"
    Keel mounts an existing FAT16 or FAT32 volume; it doesn't format
    cards. Format the card FAT32 on your computer first (cards over
    32 GB usually come as exFAT, which Keel doesn't read).
