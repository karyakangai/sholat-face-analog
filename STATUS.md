# Sholat Face Analog — Status

Last updated: 2026-12-02

## Versions
| Version | Status | Notes |
|---|---|---|
| 0.1 | Scaffold | Code copied from sholat-face 1.1.1, renamed |
| 0.2 | Ready to build | Analog layout (`SholatAnalogView.mc`), digital-only settings/fonts removed. Not compiled yet |

- App ID (manifest): `29179e7a95dc4ad69750a8f77e2a2cc7` (separate app, do NOT reuse Sholat Face's `5a1e7c3d…`)
- Developer key: same key as Sholat Face (on Febi's Mac, never committed)
- Source of the shared engine: `karyakangai/sholat-face` 1.1.1

## Build
```bash
monkeyc -f monkey.jungle -d fr955 -o bin/SholatFaceAnalog.prg -y <developer_key.der> -r
monkeyc -f monkey.jungle -e -o bin/SholatFaceAnalog.iq -y <developer_key.der> -r
```
Simulator/SDK not available in the cloud workspace: write code + Python PNG previews there, build and test on Febi's Mac/FR955.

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
- [ ] First compile with SDK 9.3 on Febi's Mac (fix any type-check errors)
- [ ] Test on FR955: hands over countdown text readable? initials at 3/9 o'clock not touching side fields?
- [ ] Check other resolutions (218–454 px) + AOD on an AMOLED device + bitmap-font devices (vivoactive 5)
- [ ] Store assets (icon, screenshots, hero) + listing "Sholat Face Analog: Islamic Prayer Times"
