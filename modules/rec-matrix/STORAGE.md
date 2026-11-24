# REC MATRIX: per-Part storage as a STORE client

The design for review on sambanks/octabam#983, before the build. REC MATRIX
moves out of BRAIN: the matrix and QUANT become Part data, kept in a side
file and handled at STORE's events, the way MIDI SCENES keeps
`scenes.work`. The module then declares `requires=("STORE",)` and no longer
needs BRAIN.

## What is stored

Per Part (bank × 4 + Part, 64 contexts), a working copy and a saved copy,
as stock keeps a Part:

| bytes | field |
|---|---|
| 0–15 | eight 16-bit masks, recorder 1 first (bit 0 A, 1 B, 2 C, 3 D, 4 AB, 5 CD, 6–13 T1–T8, 14 MAIN, 15 CUE) |
| 16 | QUANT: 0 OFF, 1 1/2, 2..5 one to four trigs |
| 17–19 | reserved, 0 (room for a per-Part setting later without a new version) |

20 bytes a record. The default record (a new project, a missing file, a
cleared Part) is every mask 0 and QUANT OFF.

Which recorders use MTRX stays where it is: each track's SRC3 byte in the
Part (`+0x606 + 12·t`, value 11), saved, reloaded and pasted by stock.

## The file

`recmtrx.work` in the project directory, beside the bank files, and its
copy `recmtrx.strd`. Big-endian, as the existing side files:

| offset | size | field |
|---|---|---|
| 0 | 4 | magic `RMXW` |
| 4 | 4 | version, 1 |
| 8 | 4 | payload length, 2,560 |
| 12 | 4 | CRC-32 of the payload (`store_crc32`) |
| 16 | 1,280 | working records, context 0 to 63 |
| 1,296 | 1,280 | saved records, context 0 to 63 |

2,576 bytes in all. A file with another magic, version or length, or a
failing CRC, is refused with `store_refuse` and never written over; its
banks start at the default record. Its client number comes from STORE's
registry, as SCALES' does, with a line in `store_info_text`
(`RECMTRX.WORK`, "MTRX routings").

## STORE events

| event | REC MATRIX |
|---|---|
| `loadall_post` | read the file, all 16 banks; a missing file gives the default record everywhere |
| `loadmask_post` | read the masked banks' records from the file |
| `newproj` | every record to the default; due for writing |
| `bankw_post` | write `recmtrx.work` whole if a record changed |
| `pstore_pre` | the same, before the project store |
| `pstore_post` | copy `recmtrx.work` to `recmtrx.strd` |
| `preload_post` | copy `recmtrx.strd` to `recmtrx.work`, then read it, all banks |
| `partsaved` (d0 = Part) | the current bank's working record to its saved record |
| `partclear` (d0 = Part) | the working record to the default; stock's Clear ends in Part Save, so `partsaved` then sets the saved record to the default too |
| `PART_CALLBACKS` `replace_pre` | Part Reload: the saved record to the working record (see "Open" below) |
| `tocs1` / `fromcs1` | the current bank's eight records (160 B) to and from CS1, if a range can be had (Open) |

The file is written only at the save events, not on every edit.

`bankcopy` is not handled: the file is project-wide, so `pstore_post` and
`preload_post` copy it whole, as MIDI SCENES does. If a stock operation
copies single banks' `.work` / `.strd` files outside the project store and
reload, it needs handling; we'll check the six `bankcopy` sites for that.

## Editing and playing

- **The editor** edits the working record of the Part being edited
  (`store_part_ui_context`). An edit marks that Part unsaved and the
  project edited, as a stock Part edit does and as MIDI SCENES' lock edit
  does (`bank + 0x95048`, `0x100b145e`, `bank + 0x9b332`, `0x100f8598`), so
  SAVE PROJECT writes the file and RELOAD PART (FUNC + CUE) is offered.
- **The mixer** reads, per recorder, the working record of the Part its
  track plays (`store_part_audio_context`). When that context changes (a
  pattern change to another Part), the recorder takes the new Part's masks
  in that frame with the usual 64-sample ramp, and any change waiting on
  QUANT is dropped.
- **A STORE Part client.** To use the context calls, REC MATRIX registers
  in `PART_CLIENTS` with a read window over the eight SRC3 bytes and no
  write offsets, and declares the window in `Claims.part_window`. It reads
  SRC3 through `store_part_read` instead of the bank address it uses now.
- **Copy and paste** of a whole matrix between Parts is the editor's own
  (a key pair inside the matrix, to be chosen). Stock's Part paste does not
  carry the matrix (Open).

## Size

2,576 bytes on the card. In DRAM: 2,560 B of records, the 4,120-byte STORE
file context, the paths, and a few flags. BRAIN's eight REC rows and QUANT
row go, and with them the module's BRAIN dependency.

## Open

1. **Telling a reload from other replacements.** `replace_pre` receives
   the destination Part only. Part Reload (saved to working), Part Paste
   (clipboard to working) and a bank load all reach it. REC MATRIX acts on
   a reload only, so it needs the copy's source. Would you take `d1` =
   source address (0 for the init path) in `replace_pre`? With it, a
   source equal to `bank + 0x9504a + p·0x18b2` is a reload. Without it,
   we'd measure what else distinguishes them. Either way we'll measure
   which operations reach the callback (your point 7).
2. **Stock Part paste.** The copy to the clipboard doesn't reach STORE (its
   destination is not a working Part), so at paste time the matrix of the
   copied Part is unknown. Phase 1 leaves the matrix alone on a stock
   paste, as MIDI SCENES does, and offers the editor's own copy and paste.
   Is a `partcopy` event something you'd consider later?
3. **CS1.** Stock keeps unsaved Part edits over a power cycle in CS1. The
   current bank's records are 160 bytes. Is there a range REC MATRIX could
   use, beside MIDI SCENES' at the top of PLOCKS P2's? If not, phase 1 does
   without, and an unsaved matrix edit is lost at power-off.
4. **Conflicts** for the PR. No address in REC MATRIX's manifest appears in
   REC THRESHOLD's, REC_TRIG_MUTE's or FREE LOOP's. REC THRESHOLD and
   REC MATRIX widen neighbouring fields of the same recorder descriptor
   entry (TRIG, slot 3; SRC3, slot 4) and neighbouring lines of the Part
   validator (`0x40002c92/98`; `0x40002cb2/b8`). Both will be built
   together under the port before the PR, and the list declared by name.

## Measurements to bring with the PR

- The file's size on the card and the time of a write at `bankw_post`.
- Under the port, per operation: SAVE PART, RELOAD PART (FUNC + CUE and the
  menu), CLEAR PART, stock PASTE, SAVE PROJECT, RELOAD PROJECT, a new
  project, a bank change, and a pattern change to another Part mid-take.
  For each: the records before and after, and which STORE events and
  callbacks fired.
- A refused file: a wrong CRC, version and length each refused, the file
  left unwritten, and the three recovery answers.
- The port gates for the mixer and editor already listed in the README.
