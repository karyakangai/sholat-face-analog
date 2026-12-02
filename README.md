# Sholat Face Analog

Analog Garmin Connect IQ watch face with Islamic prayer times. Same prayer engine as
[Sholat Face](https://github.com/karyakangai/sholat-face) (PrayTimes.org v2.3, 11 methods,
calibration against api.aladhan.com, Hijri date, on-watch settings). Only the clock changes: hands instead of digits.

> Status: work in progress. See [STATUS.md](STATUS.md).

![Preview](docs/preview.png)

## Design
- **Prayer markers on the rim** at their 12-hour angle. Only prayers within the next 12 hours are shown,
  so every marker is unambiguous. The next prayer is highlighted in the theme color.
- **Progress arc** from the previous prayer to the next one. The hour hand tip always sits on its edge.
- **Countdown below the center**, two lines: prayer name + large time left (`ASHAR` / `1j 39m`).
- Date + Hijri date above the center, three data fields (top, 9 o'clock, 3 o'clock), no hour numerals.
- No second hand in v1. UI language: Bahasa Indonesia.

## Build
Connect IQ SDK 9.3. Sign with your own developer key (never committed).
```bash
monkeyc -f monkey.jungle -d fr955 -o bin/SholatFaceAnalog.prg -y <developer_key.der> -r   # sideload
monkeyc -f monkey.jungle -e -o bin/SholatFaceAnalog.iq -y <developer_key.der> -r          # store package
```

## Credits
- Prayer time algorithm: [PrayTimes.org](http://praytimes.org) v2.3
- Fonts: Bebas Neue (SIL OFL, `docs/OFL-BebasNeue.txt`) and Roboto Condensed

## License
MIT, see [LICENSE](LICENSE).
