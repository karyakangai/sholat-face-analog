# Privacy Policy — Sholat Face Analog

_Last updated: 22 November 2026_

Sholat Face Analog is a Garmin Connect IQ watch face by Febi Hariadi. This policy explains what data it uses.

## Data processed on the watch
- **Location (latitude/longitude):** used to calculate prayer times. It is read from the phone's weather location, the last GPS fix, or coordinates you enter in the settings. It stays on the watch, except for the calibration request described below.
- **Activity and device data:** heart rate, battery, steps and the other data fields you choose. These are read from the watch and shown on screen only. They are never stored by the watch face or sent anywhere.

## Data sent off the watch
When calibration is enabled (weekly by default), the watch sends one request through your phone to the public API **api.aladhan.com**. The request contains only:
- latitude and longitude,
- the selected calculation method,
- the selected Asr school,
- today's date.

The response contains the day's prayer times, which are used to fine-tune the on-watch calculation. No name, account, device identifier, health data or other personal data is sent. The developer does not receive or store any of this data. The request is subject to [AlAdhan's own terms and privacy policy](https://aladhan.com).

You can turn calibration off in the settings (**Kalibrasi aladhan → Mati**). The watch face then works fully offline.

## No tracking
There are no ads, no analytics and no third-party SDKs.

## Contact
febihariadi@gmail.com · Source code: https://github.com/karyakangai/sholat-face-analog
