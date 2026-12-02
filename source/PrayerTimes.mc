import Toybox.Lang;
import Toybox.Math;

// Astronomical prayer-time calculation (port of PrayTimes.org v2.3,
// the same algorithm used by api.aladhan.com / islamic-network).
// All math is done in Double: a Julian date needs ~15 significant digits.
module PrayerTimes {

    // [fajrAngle, ishaAngle, ishaMinutes (0 = use angle), aladhanMethodId]
    const METHODS = [
        [20.0d, 18.0d, 0, 20],  // 0 Kemenag RI
        [20.0d, 18.0d, 0, 17],  // 1 JAKIM
        [20.0d, 18.0d, 0, 11],  // 2 MUIS
        [18.0d, 17.0d, 0, 3],   // 3 MWL
        [15.0d, 15.0d, 0, 2],   // 4 ISNA
        [19.5d, 17.5d, 0, 5],   // 5 Egypt
        [18.5d, 0.0d, 90, 4],   // 6 Umm al-Qura
        [18.0d, 18.0d, 0, 1],   // 7 Karachi
        [18.0d, 17.0d, 0, 13],  // 8 Diyanet
        [19.5d, 0.0d, 90, 8],   // 9 Gulf
        [12.0d, 12.0d, 0, 12]   // 10 UOIF
    ];

    const NAN_T = -9999.0d;

    function aladhanId(method as Number) as Number {
        return METHODS[clampMethod(method)][3] as Number;
    }

    function clampMethod(m as Number) as Number {
        if (m < 0 || m >= METHODS.size()) { return 0; }
        return m;
    }

    // ---- degree helpers -------------------------------------------------
    function dtr(d as Double) as Double { return d * Math.PI / 180.0d; }
    function rtd(r as Double) as Double { return r * 180.0d / Math.PI; }
    function dsin(d as Double) as Double { return Math.sin(dtr(d)); }
    function dcos(d as Double) as Double { return Math.cos(dtr(d)); }
    function dtan(d as Double) as Double { return Math.tan(dtr(d)); }
    function darcsin(x as Double) as Double { return rtd(Math.asin(x)); }
    function darccot(x as Double) as Double { return rtd(Math.atan(1.0d / x)); }
    function darctan2(y as Double, x as Double) as Double { return rtd(Math.atan2(y, x)); }

    function fix(a as Double, b as Double) as Double {
        a = a - b * Math.floor(a / b);
        return (a < 0) ? a + b : a;
    }
    function fixAngle(a as Double) as Double { return fix(a, 360.0d); }
    function fixHour(a as Double) as Double { return fix(a, 24.0d); }

    function julian(year as Number, month as Number, day as Number) as Double {
        if (month <= 2) { year -= 1; month += 12; }
        var a = Math.floor(year / 100.0d);
        var b = 2 - a + Math.floor(a / 4.0d);
        return Math.floor(365.25d * (year + 4716)) + Math.floor(30.6001d * (month + 1)) + day + b - 1524.5d;
    }

    // returns [declination, equationOfTime]
    function sunPosition(jd as Double) as Array<Double> {
        var d = jd - 2451545.0d;
        var g = fixAngle(357.529d + 0.98560028d * d);
        var q = fixAngle(280.459d + 0.98564736d * d);
        var l = fixAngle(q + 1.915d * dsin(g) + 0.020d * dsin(2.0d * g));
        var e = 23.439d - 0.00000036d * d;
        var ra = darctan2(dcos(e) * dsin(l), dcos(l)) / 15.0d;
        var eqt = q / 15.0d - fixHour(ra);
        var decl = darcsin(dsin(e) * dsin(l));
        return [decl, eqt];
    }

    // ---- the calculator --------------------------------------------------
    // Returns local times in HOURS (Double): [fajr, sunrise, dhuhr, asr, maghrib, isha]
    // A value of NAN_T means the sun never reaches that angle (extreme latitudes).
    function compute(year as Number, month as Number, day as Number,
                     lat as Double, lng as Double, tz as Double,
                     method as Number, asrFactor as Number) as Array<Double> {
        var m = METHODS[clampMethod(method)];
        var fajrAngle = m[0] as Double;
        var ishaAngle = m[1] as Double;
        var ishaMin = m[2] as Number;

        var jDate = julian(year, month, day) - lng / (15.0d * 24.0d);

        // initial guesses (hours) -> day portions
        var tFajr = 5.0d / 24.0d;
        var tRise = 6.0d / 24.0d;
        var tDhuhr = 12.0d / 24.0d;
        var tAsr = 13.0d / 24.0d;
        var tSet = 18.0d / 24.0d;
        var tIsha = 18.0d / 24.0d;

        var fajr = sunAngleTime(jDate, lat, fajrAngle, tFajr, true);
        var sunrise = sunAngleTime(jDate, lat, 0.833d, tRise, true);
        var dhuhr = midDay(jDate, tDhuhr);
        var asr = asrTime(jDate, lat, asrFactor.toDouble(), tAsr);
        var sunset = sunAngleTime(jDate, lat, 0.833d, tSet, false);
        var isha = (ishaMin > 0) ? 0.0d : sunAngleTime(jDate, lat, ishaAngle, tIsha, false);

        // adjust to local time zone
        var adj = tz - lng / 15.0d;
        fajr = addT(fajr, adj);
        sunrise = addT(sunrise, adj);
        dhuhr = addT(dhuhr, adj);
        asr = addT(asr, adj);
        sunset = addT(sunset, adj);
        isha = addT(isha, adj);

        // high-latitude safety: angle-based rule (aladhan default)
        if (sunrise != NAN_T && sunset != NAN_T) {
            var night = fixHour(sunrise - sunset);
            fajr = adjustHL(fajr, sunrise, fajrAngle, night, true);
            if (ishaMin == 0) { isha = adjustHL(isha, sunset, ishaAngle, night, false); }
        }

        var maghrib = sunset;
        if (ishaMin > 0 && maghrib != NAN_T) { isha = maghrib + ishaMin / 60.0d; }

        return [fajr, sunrise, dhuhr, asr, maghrib, isha];
    }

    function addT(t as Double, a as Double) as Double {
        return (t == NAN_T) ? t : t + a;
    }

    function midDay(jDate as Double, t as Double) as Double {
        var eqt = sunPosition(jDate + t)[1];
        return fixHour(12.0d - eqt);
    }

    function sunAngleTime(jDate as Double, lat as Double, angle as Double, t as Double, ccw as Boolean) as Double {
        var decl = sunPosition(jDate + t)[0];
        var noon = midDay(jDate, t);
        var c = (-dsin(angle) - dsin(decl) * dsin(lat)) / (dcos(decl) * dcos(lat));
        if (c > 1.0d || c < -1.0d) { return NAN_T; }
        var tt = rtd(Math.acos(c)) / 15.0d;
        return noon + (ccw ? -tt : tt);
    }

    function asrTime(jDate as Double, lat as Double, factor as Double, t as Double) as Double {
        var decl = sunPosition(jDate + t)[0];
        var diff = lat - decl;
        if (diff < 0) { diff = -diff; }
        var angle = -darccot(factor + dtan(diff));
        return sunAngleTime(jDate, lat, angle, t, false);
    }

    function adjustHL(time as Double, base as Double, angle as Double, night as Double, ccw as Boolean) as Double {
        var portion = angle / 60.0d * night;
        var diff = 0.0d;
        if (time != NAN_T) {
            diff = ccw ? fixHour(base - time) : fixHour(time - base);
        }
        if (time == NAN_T || diff > portion) {
            return base + (ccw ? -portion : portion);
        }
        return time;
    }

    // Hours (Double) -> minutes after local midnight, rounded like aladhan
    function toMinutes(h as Double) as Number {
        if (h == NAN_T) { return -1; }
        var m = Math.floor(fixHour(h + 0.5d / 60.0d) * 60.0d + 0.000001d);
        return m.toNumber();
    }

    // ---- Hijri (tabular / Kuwaiti algorithm) ---------------------------
    // jdn: integer Julian Day Number. Returns [day, month(1-12), year]
    function hijriFromJdn(jdn as Number) as Array<Number> {
        var l = jdn - 1948440 + 10632;
        var n = (l - 1) / 10631;
        l = l - 10631 * n + 354;
        var j = ((10985 - l) / 5316) * ((50 * l) / 17719) + (l / 5670) * ((43 * l) / 15238);
        l = l - ((30 - j) / 15) * ((17719 * j) / 50) - (j / 16) * ((15238 * j) / 43) + 29;
        var month = (24 * l) / 709;
        var day = l - (709 * month) / 24;
        var year = 30 * n + j - 30;
        return [day, month, year];
    }

    function jdn(year as Number, month as Number, day as Number) as Number {
        return Math.floor(julian(year, month, day) + 0.5d).toNumber();
    }
}
