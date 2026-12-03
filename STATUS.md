# Sholat Face Analog — Status

Last updated: 2026-12-02

## Versions
| Version | Status | Notes |
|---|---|---|
| 0.1 | Scaffold | Code copied from sholat-face 1.1.1, renamed |
| 1.0.0 | Submitted to Connect IQ Store 2026-12-03, pending review | Store page: https://apps.garmin.com/apps/5f2cf4f1-3538-431c-81a0-c8fa6228de2f |
| 0.2 | Builds, runs in simulator (2026-12-02) | Analog layout (`SholatAnalogView.mc`), digital-only settings/fonts removed. Not yet on the watch |

- App ID (manifest): `29179e7a95dc4ad69750a8f77e2a2cc7` (separate app, do NOT reuse Sholat Face's `5a1e7c3d…`)
- Developer key: same key as Sholat Face (on Febi's Mac, never committed)
- Source of the shared engine: `karyakangai/sholat-face` 1.1.1

## Build
```bash
monkeyc -f monkey.jungle -d fr955 -o bin/SholatFaceAnalog.prg -y <developer_key.der> -r
monkeyc -f monkey.jungle -e -o bin/SholatFaceAnalog.iq -y <developer_key.der> -r
```
Build runs on Febi's Mac (set up 2026-12-02): SDK Manager with SDK 9.3.0 + device files, Java = Temurin (brew).
Repo on the Mac: `~/Documents/KaryaKangAI/sholat-face-analog`; key: `~/Documents/KaryaKangAI/Garmin_Sholat_Whatch_Face/sholatface_developer_key.der`.
```bash
export PATH="$(ls -d ~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/*/bin | tail -1):$PATH"
connectiq & monkeydo bin/SholatFaceAnalog.prg fr955     # simulator
```
Simulator defaults to a Kansas position with the Mac's time zone, so prayer times look wrong: use Settings → Set Position (-6.2088, 106.8456).
The cloud workspace can download the SDK but not the device files (need Garmin login), so it cannot compile.

## Layout notes (agreed 2026-12-02)
- Base: snapshot 2 structure (index ticks, open center) + minute track on the rim. Accent = theme color.
- Prayer markers on the rim at 12-hour angle, **only prayers within the next 12 hours**. Next prayer thick + accent, others thin grey. Initials S/D/A/M/I with vector fonts only.
- Progress arc previous → next prayer, filled up to the hour-hand angle.
- Countdown below center in two lines (name medium, time large Bebas). "Waktu masuk" state (`5m lalu`) in inverted colors.
- Date + Hijri above center. All text is straight (no `drawRadialText`), so Hijri shows on every device; devices without vector fonts only swap to the bundled bitmap fonts.
- Data fields: Field1 top (default steps), Field2 at 9 o'clock (HR), Field3 at 3 o'clock (battery).
- No hour numerals. No second hand in v1. Hands outlined in black so text under them stays readable.
- AOD: hand outlines + next-prayer marker + small countdown, shifted each minute.
- Design drawn at 260 px; every coordinate through `z(v)`.

## Open items
- [x] Create GitHub repo `karyakangai/sholat-face-analog` and push scaffold
- [x] Analog layout (`onUpdate`, `drawAod`) + `tools/preview.py` analog version (`docs/preview.png`)
- [x] Settings: dropped TimeStyle/TimeColor; dropped time_solid/time_outline/ring_font fonts
- [x] First compile with SDK 9.3 on Febi's Mac (BUILD SUCCESSFUL, no changes needed)
- [x] Decided 2026-12-03: skip sideload, upload to the Store as a normal (not beta) app and test by downloading it from the developer dashboard while it is pending review
- [ ] Decide: initial "I" looks like a tick mark; keep, or use 3-letter labels
- [ ] Test on FR955: hands over countdown text readable? initials at 3/9 o'clock not touching side fields?
- [ ] Check other resolutions (218–454 px) + AOD on an AMOLED device + bitmap-font devices (vivoactive 5)
- [x] Store assets in `store/` (`tools/mkstore.py`) + `store/listing.md`
- [x] Build `.iq` (`-e`, 61 device variants) and submit v1.0.0 (2026-12-03). Privacy URL karyakangai.com/sholat/privasi, contact febihariadi@gmail.com, category Analog
- [ ] Test on FR955 once downloadable (Download button was disabled right after submit), incl. phone settings
- [ ] Simulator check fr965 (AMOLED/AOD), vivoactive5 (bitmap fonts), fenix7x (280 px) — skipped before submit
- [ ] Privacy page karyakangai.com/sholat/privasi: mention it also covers Sholat Face Analog
