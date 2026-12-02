import Toybox.Application.Storage;
import Toybox.Application.Properties;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Weekly (configurable) comparison against api.aladhan.com.
// The watch keeps computing times itself; the API only supplies small
// per-prayer minute offsets (max +/-5) so both agree exactly.
module Calibration {

    var lastCheck as Number = 0;

    function key(lat as Double, lon as Double, method as Number, school as Number) as String {
        return lat.format("%.2f") + "," + lon.format("%.2f") + "," + method + "," + school;
    }

    function offsets(k as String) as Array<Number> {
        var ck = Storage.getValue("calKey");
        var off = Storage.getValue("calOff");
        if (ck != null && ck.equals(k) && off instanceof Array && off.size() == 5) {
            return off as Array<Number>;
        }
        return [0, 0, 0, 0, 0];
    }

    // Called from the view once a minute; does real work at most every 10 min.
    function maybeSchedule(lat as Double, lon as Double, method as Number, school as Number,
                           tz as Double, intervalDays as Number) as Void {
        var now = Time.now().value();
        if (now - lastCheck < 600) { return; }
        lastCheck = now;

        if (!(Toybox has :Background)) { return; }

        if (intervalDays <= 0) {
            if (Background.getTemporalEventRegisteredTime() != null) {
                Background.deleteTemporalEvent();
            }
            return;
        }

        var k = key(lat, lon, method, school);
        var last = Storage.getValue("calLast");
        var ck = Storage.getValue("calKey");
        var due = (last == null) || (ck == null) || !ck.equals(k) ||
                  (now - (last as Number) >= intervalDays * 86400);

        if (!due) {
            if (Background.getTemporalEventRegisteredTime() != null) {
                Background.deleteTemporalEvent();
            }
            return;
        }

        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dstr = (g.day as Number).format("%02d") + "-" + (g.month as Number).format("%02d") + "-" + g.year;
        Storage.setValue("calReq", [lat, lon, PrayerTimes.aladhanId(method), school, dstr, k, method, tz]);

        if (Background.getTemporalEventRegisteredTime() == null) {
            // fire as soon as allowed; retries hourly until it succeeds
            var lastRun = Background.getLastTemporalEventTime();
            var when = Time.now();
            if (lastRun != null && now - lastRun.value() < 3600) {
                when = lastRun.add(new Time.Duration(3600));
            }
            try {
                Background.registerForTemporalEvent(when);
            } catch (e) {
                Background.registerForTemporalEvent(new Time.Duration(3600));
            }
        }
    }

    function hm(s) as Number {
        if (!(s instanceof String) || s.length() < 5) { return -1; }
        var h = s.substring(0, 2).toNumber();
        var m = s.substring(3, 5).toNumber();
        if (h == null || m == null) { return -1; }
        return h * 60 + m;
    }

    function apply(data as Dictionary) as Void {
        var req = Storage.getValue("calReq");
        if (!(req instanceof Array) || req.size() < 8) { return; }
        var k = data.get("k");
        if (k == null || !k.equals(req[5])) { return; }
        var ds = data.get("d") as String;
        var day = ds.substring(0, 2).toNumber();
        var mon = ds.substring(3, 5).toNumber();
        var yr = ds.substring(6, 10).toNumber();
        var t = data.get("t") as Array;

        var lat = (req[0] as Numeric).toDouble();
        var lon = (req[1] as Numeric).toDouble();
        var school = req[3] as Number;
        var local = PrayerTimes.compute(yr, mon, day, lat, lon, (req[7] as Numeric).toDouble(),
                                        req[6] as Number, school + 1);
        var idx = [0, 2, 3, 4, 5];
        var off = [0, 0, 0, 0, 0];
        for (var i = 0; i < 5; i++) {
            var api = hm(t[i]);
            var loc = PrayerTimes.toMinutes(local[idx[i]]);
            if (api >= 0 && loc >= 0) {
                var d = api - loc;
                if (d > 720) { d -= 1440; }
                if (d < -720) { d += 1440; }
                // api.aladhan.com's Asr wobbles +/-2 min depending on the time of the
                // request (it takes the sun's declination from the request clock),
                // so small Asr differences are ignored; real method tunes are kept.
                if (i == 2 && d >= -2 && d <= 2) { d = 0; }
                if (d >= -10 && d <= 10) { off[i] = d; }
            }
        }
        Storage.setValue("calOff", off);
        Storage.setValue("calKey", k);
        Storage.setValue("calLast", Time.now().value());
        if (Background.getTemporalEventRegisteredTime() != null) {
            Background.deleteTemporalEvent();
        }
    }
}
