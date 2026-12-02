import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

class SholatAnalogView extends WatchUi.WatchFace {

    // ---- static text ----
    const NAMES = ["SUBUH", "DZUHUR", "ASHAR", "MAGHRIB", "ISYA"];
    const SHORT = ["SUB", "DZU", "ASH", "MAG", "ISY"];
    const DAYS = ["MINGGU", "SENIN", "SELASA", "RABU", "KAMIS", "JUMAT", "SABTU"];
    const DAYS3 = ["MIN", "SEN", "SEL", "RAB", "KAM", "JUM", "SAB"];
    const MONTHS = ["JAN", "FEB", "MAR", "APR", "MEI", "JUN", "JUL", "AGU", "SEP", "OKT", "NOV", "DES"];
    const HMONTHS = ["MUHARRAM", "SAFAR", "RABIUL AWAL", "RABIUL AKHIR", "JUMADIL AWAL", "JUMADIL AKHIR",
                     "RAJAB", "SYA'BAN", "RAMADHAN", "SYAWAL", "DZULQA'DAH", "DZULHIJJAH"];
    const ACCENTS = [0x00AA55, 0xFFAA00, 0x00AAFF, 0x00FFAA, 0xFF5500, 0xFF5555, 0xAA55FF, 0xFFFFFF];

    // ---- settings ----
    var mAccent as Number = 0x00AA55;
    var mTimeColor as Number = 0xFFFFAA;
    var mTimeStyle as Number = 0;
    var mFields as Array<Number> = [0, 1, 2];
    var mShowHijri as Boolean = true;
    var mHijriAdj as Number = 0;
    var mShowProgress as Boolean = true;
    var mAfter as Number = 15;
    var mMethod as Number = 0;
    var mSchool as Number = 0;
    var mAdj as Array<Number> = [0, 0, 0, 0, 0];
    var mCalInterval as Number = 7;
    var mLocSrc as Number = 0;

    // ---- fonts ----
    var mTimeFont = null;
    var mDataFont = null;
    var mVec as Boolean = false;
    var fRing = null;
    var fRingNext = null;
    var fDate = null;
    var fCount = null;
    var fCountM = null;
    var fCountS = null;
    var fHijri = null;

    // ---- cached schedule ----
    var mSchedKey as String? = null;
    var mP as Array<Number> = [0, 0, 0, 0, 0];   // today's 5 prayers (minutes)
    var mSunrise as Number = 0;
    var mTomorrowFajr as Number = 0;
    var mLocStamp as Number = 0;
    var mLat as Double = -6.2088d;
    var mLon as Double = 106.8456d;

    var cx as Number = 130;
    var cy as Number = 130;
    var R as Number = 130;
    var mS as Float = 1.0;
    var mSleep as Boolean = false;
    var mBurnIn as Boolean = false;
    var mAodFont = null;
    var fAod = null;

    function initialize() {
        WatchFace.initialize();
        loadSettings();
    }

    function onLayout(dc as Dc) as Void {
        cx = dc.getWidth() / 2;
        cy = dc.getHeight() / 2;
        R = cx;
        mS = dc.getWidth() / 260.0;
        var ds = System.getDeviceSettings();
        mBurnIn = (ds has :requiresBurnInProtection) && ds.requiresBurnInProtection;
        loadFonts();
    }

    function invalidate() as Void {
        loadSettings();
        loadFonts();
        mSchedKey = null;
        mLocStamp = 0;
    }

    // ------------------------------------------------------------------
    function prop(k as String, def) {
        try {
            var v = Properties.getValue(k);
            if (v != null) { return v; }
        } catch (e) { }
        return def;
    }

    function loadSettings() as Void {
        var th = prop("Theme", 0) as Number;
        if (th < 0 || th >= ACCENTS.size()) { th = 0; }
        mAccent = ACCENTS[th];
        var tc = prop("TimeColor", 0) as Number;
        mTimeColor = (tc == 1) ? 0xFFFFFF : ((tc == 2) ? mAccent : 0xFFFFAA);
        if (th == 7 && tc == 0) { mTimeColor = 0xFFFFFF; }
        mTimeStyle = prop("TimeStyle", 0) as Number;
        mFields = [prop("Field1", 0) as Number, prop("Field2", 1) as Number, prop("Field3", 2) as Number];
        mShowHijri = prop("ShowHijri", true) as Boolean;
        mHijriAdj = prop("HijriAdj", 0) as Number;
        mShowProgress = prop("ShowProgress", true) as Boolean;
        mAfter = prop("AfterWindow", 15) as Number;
        mMethod = prop("Method", 0) as Number;
        mSchool = prop("AsrSchool", 0) as Number;
        mAdj = [prop("AdjFajr", 0) as Number, prop("AdjDhuhr", 0) as Number, prop("AdjAsr", 0) as Number,
                prop("AdjMaghrib", 0) as Number, prop("AdjIsha", 0) as Number];
        mCalInterval = prop("CalInterval", 7) as Number;
        mLocSrc = prop("LocSrc", 0) as Number;
    }

    function vfont(size as Number, fallback) {
        if (Graphics has :getVectorFont) {
            var f = Graphics.getVectorFont({:face => ["RobotoCondensedBold", "RobotoCondensedRegular", "RobotoMedium", "RobotoRegular", "RobotoBlack", "Swiss721Bold"], :size => size});
            if (f != null) { return f; }
        }
        return fallback;
    }

    function loadFonts() as Void {
        mTimeFont = WatchUi.loadResource(mTimeStyle == 1 ? Rez.Fonts.TimeOutline : Rez.Fonts.TimeSolid);
        mDataFont = WatchUi.loadResource(Rez.Fonts.DataFont);
        mVec = (Graphics has :getVectorFont) && (Graphics.Dc has :drawRadialText);
        fRing = mVec ? vfont(z(19), null) : null;
        if (fRing == null) {
            // No usable vector font on this device (e.g. vivoactive 5, venu 2, fr255):
            // use bundled bitmap fonts and draw arc text glyph by glyph.
            mVec = false;
            fRing = WatchUi.loadResource(Rez.Fonts.RingFont);
            fRingNext = WatchUi.loadResource(Rez.Fonts.RingNextFont);
            fDate = fRing;
            fCount = WatchUi.loadResource(Rez.Fonts.CountFont);
            fCountS = WatchUi.loadResource(Rez.Fonts.CountSFont);
            fCountM = fCountS;
            fHijri = WatchUi.loadResource(Rez.Fonts.HijriFont);
            if (mBurnIn) {
                mAodFont = (mTimeStyle == 1) ? mTimeFont : WatchUi.loadResource(Rez.Fonts.TimeOutline);
                fAod = fCountS;
            }
            return;
        }
        fRingNext = vfont(z(22), Graphics.FONT_XTINY);
        fDate = vfont(z(22), Graphics.FONT_XTINY);
        fCount = vfont(z(32), Graphics.FONT_MEDIUM);
        fCountM = vfont(z(30), Graphics.FONT_SMALL);
        fCountS = vfont(z(28), Graphics.FONT_TINY);
        fHijri = vfont(z(17), Graphics.FONT_XTINY);
        if (mBurnIn) {
            mAodFont = (mTimeStyle == 1) ? mTimeFont : WatchUi.loadResource(Rez.Fonts.TimeOutline);
            fAod = vfont(z(24), Graphics.FONT_SMALL);
        }
    }

    // ------------------------------------------------------------------
    // Location: manual, or automatic (phone location via weather, last GPS fix)
    function updateLocation() as Void {
        var now = Time.now().value();
        if (mLocStamp != 0 && now - mLocStamp < 900) { return; }
        mLocStamp = now;

        if (mLocSrc == 1) {
            mLat = (prop("Lat", -6.2088) as Numeric).toDouble();
            mLon = (prop("Lon", 106.8456) as Numeric).toDouble();
            return;
        }
        var loc = null;
        try {
            if (Toybox has :Weather) {
                var cc = Weather.getCurrentConditions();
                if (cc != null && cc.observationLocationPosition != null) {
                    loc = cc.observationLocationPosition.toDegrees();
                }
            }
        } catch (e) { loc = null; }
        if (!validLoc(loc)) {
            try {
                var info = Position.getInfo();
                if (info != null && info.position != null && info.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                    loc = info.position.toDegrees();
                }
            } catch (e) { loc = null; }
        }
        if (!validLoc(loc)) {
            try {
                var ai = Activity.getActivityInfo();
                if (ai != null && ai.currentLocation != null) { loc = ai.currentLocation.toDegrees(); }
            } catch (e) { loc = null; }
        }
        if (validLoc(loc)) {
            mLat = (loc[0] as Numeric).toDouble();
            mLon = (loc[1] as Numeric).toDouble();
            Storage.setValue("loc", [mLat.toFloat(), mLon.toFloat()]);
        } else {
            var s = Storage.getValue("loc");
            if (s instanceof Array && s.size() == 2) {
                mLat = (s[0] as Numeric).toDouble();
                mLon = (s[1] as Numeric).toDouble();
            } else {
                mLat = -6.2088d;      // Jakarta until the first sync
                mLon = 106.8456d;
            }
        }
    }

    function validLoc(l) as Boolean {
        if (!(l instanceof Array) || l.size() < 2 || l[0] == null || l[1] == null) { return false; }
        var a = (l[0] as Numeric).toDouble();
        var b = (l[1] as Numeric).toDouble();
        if (a > 90 || a < -90 || b > 180 || b < -180) { return false; }
        if (a == 0.0d && b == 0.0d) { return false; }
        return true;
    }

    // ------------------------------------------------------------------
    function ensureSchedule(g as Gregorian.Info, tz as Double) as Void {
        updateLocation();
        var ck = Calibration.key(mLat, mLon, mMethod, mSchool);
        var k = "" + g.year + "-" + g.month + "-" + g.day + "|" + tz + "|" + ck;
        Calibration.maybeSchedule(mLat, mLon, mMethod, mSchool, tz, mCalInterval);
        if (mSchedKey != null && mSchedKey.equals(k)) { return; }

        var off = Calibration.offsets(ck);
        var t = PrayerTimes.compute(g.year as Number, g.month as Number, g.day as Number,
                                    mLat, mLon, tz, mMethod, mSchool + 1);
        var idx = [0, 2, 3, 4, 5];
        for (var i = 0; i < 5; i++) {
            mP[i] = PrayerTimes.toMinutes(t[idx[i]]) + mAdj[i] + off[i];
        }
        mSunrise = PrayerTimes.toMinutes(t[1]);

        var tm = Gregorian.info(Time.now().add(new Time.Duration(86400)), Time.FORMAT_SHORT);
        var t2 = PrayerTimes.compute(tm.year as Number, tm.month as Number, tm.day as Number,
                                     mLat, mLon, tz, mMethod, mSchool + 1);
        mTomorrowFajr = PrayerTimes.toMinutes(t2[0]) + mAdj[0] + off[0];
        mSchedKey = k;
    }

    // ------------------------------------------------------------------
    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var clock = System.getClockTime();
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var tz = clock.timeZoneOffset / 3600.0d;
        ensureSchedule(g, tz);

        var nowM = clock.hour * 60 + clock.min;
        var friday = (g.day_of_week == 6);

        // which prayer is next?
        var k = 5;
        for (var i = 0; i < 5; i++) {
            if (mP[i] > nowM) { k = i; break; }
        }
        var nextIdx = k % 5;
        var nextT = (k < 5) ? mP[k] : mTomorrowFajr + 1440;
        var prevIdx = (k + 4) % 5;
        var prevT = (k > 0) ? mP[k - 1] : mP[4] - 1440;

        // AMOLED always-on: outline time + next prayer only, shifted every minute
        if (mSleep && mBurnIn) {
            drawAod(dc, clock, nextIdx, nextT, friday);
            return;
        }

        // 1) progress ring (prev prayer -> next prayer)
        if (mShowProgress) {
            var span = nextT - prevT;
            var frac = (span > 0) ? (nowM - prevT).toFloat() / span : 0.0;
            if (frac < 0) { frac = 0.0; }
            if (frac > 1) { frac = 1.0; }
            dc.setPenWidth(z(2));
            dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(cx, cy, R - z(3));
            if (frac > 0.005) {
                dc.setPenWidth(z(5));
                dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
                if (frac >= 0.999) {
                    dc.drawCircle(cx, cy, R - z(3));
                } else {
                    var end = 90 - (360 * frac).toNumber();
                    if (end < 0) { end += 360; }
                    dc.drawArc(cx, cy, R - z(3), Graphics.ARC_CLOCKWISE, 90, end);
                }
            }
        }

        // 2) ring of 5 prayers, next one on top
        if (mVec) {
            var SP = 50;
            for (var j = -2; j <= 2; j++) {
                var idx = (nextIdx + j + 5) % 5;
                var tm = mP[idx];
                if (j == 0) { tm = nextT % 1440; }
                var nm = (idx == 1 && friday) ? "JUM" : SHORT[idx];
                dc.setColor(j == 0 ? mAccent : 0xAAAAAA, Graphics.COLOR_TRANSPARENT);
                drawArcText(dc, nm + " " + fmtHM(tm), j == 0 ? fRingNext : fRing, 90 - j * SP, R - z(16), true);
            }
        } else {
            drawPrayerRows(dc, nextIdx, nextT, friday);
        }

        // 3) date
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var dow = (g.day_of_week as Number) - 1;
        var mon = MONTHS[(g.month as Number) - 1];
        var dateL = DAYS[dow] + ", " + g.day + " " + mon;
        if (dc.getTextWidthInPixels(dateL, fDate) > z(124)) {
            dateL = DAYS3[dow] + ", " + g.day + " " + mon;
        }
        dc.drawText(cx, z(44), fDate, dateL, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // 4) big time
        var h = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) { h = 12; }
        }
        var timeStr = h.format("%02d") + ":" + clock.min.format("%02d");
        dc.setColor(mTimeColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, z(106), mTimeFont, timeStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // 5) next prayer / countdown
        var since = nowM - prevT;
        var line;
        var lineS;
        var alt;
        var pName = (prevIdx == 1 && friday) ? "JUMAT" : NAMES[prevIdx];
        var nName = (nextIdx == 1 && friday) ? "JUMAT" : NAMES[nextIdx];
        if (mAfter > 0 && since >= 0 && since < mAfter && !(prevIdx == 0 && nowM >= mSunrise && nowM < mP[1])) {
            line = (since == 0) ? "WAKTU " + pName : pName + " " + since + "m lalu";
            lineS = "WAKTU " + pName;
            alt = pName;
        } else {
            var rem = nextT - nowM;
            var remS = (rem >= 60) ? "" + (rem / 60) + "j " + (rem % 60) + "m" : "" + rem + "m";
            line = nName + " " + remS;
            lineS = (nName.length() > 5 ? SHORT[nextIdx] : nName) + " " + remS;
            alt = remS;
        }
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, cx, z(161), [line, lineS, alt], [fCount, fCountM, fCountS], z(194));

        // 6) data row
        drawDataRow(dc, z(193));

        // 7) Hijri date along the bottom edge
        if (mShowHijri && mVec) {
            var jd = PrayerTimes.jdn(g.year as Number, g.month as Number, g.day as Number) + mHijriAdj;
            if (nowM >= mP[3]) { jd += 1; }   // Islamic day starts at Maghrib
            var hj = PrayerTimes.hijriFromJdn(jd);
            var hs = "" + hj[0] + " " + HMONTHS[(hj[1] - 1) % 12] + " " + hj[2];
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            drawArcText(dc, hs, fHijri, 270, R - z(15), false);
        }
    }

    // ------------------------------------------------------------------
    function timeString(clock) as String {
        var h = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) { h = 12; }
        }
        return h.format("%02d") + ":" + clock.min.format("%02d");
    }

    // Burn-in safe Always-On screen: few lit pixels, position drifts each minute
    function drawAod(dc as Dc, clock, nextIdx as Number, nextT as Number, friday as Boolean) as Void {
        var ox = ((clock.min % 5) - 2) * z(4);
        var oy = (((clock.min / 5) % 3) - 1) * z(4);
        dc.setColor(0x999999, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + ox, z(112) + oy, mAodFont, timeString(clock), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var nm = (nextIdx == 1 && friday) ? "JUMAT" : NAMES[nextIdx];
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + ox, z(172) + oy, fAod, nm + " " + fmtHM(nextT), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // scale a 260px-design value to this screen
    function z(v as Numeric) as Number {
        return (v * mS + 0.5).toNumber();
    }

    function onEnterSleep() as Void {
        mSleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        mSleep = false;
        WatchUi.requestUpdate();
    }

    function fmtHM(m as Number) as String {
        m = ((m % 1440) + 1440) % 1440;
        var h = m / 60;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) { h = 12; }
        }
        return h.format("%02d") + ":" + (m % 60).format("%02d");
    }

    function drawFit(dc as Dc, x as Number, y as Number, texts as Array, fonts as Array, maxW as Number) as Void {
        for (var i = 0; i < texts.size(); i++) {
            for (var f = 0; f < fonts.size(); f++) {
                if (dc.getTextWidthInPixels(texts[i], fonts[f]) <= maxW) {
                    dc.drawText(x, y, fonts[f], texts[i], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                    return;
                }
            }
        }
        var last = texts[texts.size() - 1];
        dc.drawText(x, y, fonts[fonts.size() - 1], last, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Devices without vector fonts can't rotate text, so the ring becomes
    // straight rows: next prayer on top, the other four in two rows at the bottom.
    function drawPrayerRows(dc as Dc, nextIdx as Number, nextT as Number, friday as Boolean) as Void {
        var J = Graphics.TEXT_JUSTIFY_VCENTER;
        var nm = (nextIdx == 1 && friday) ? "JUMAT" : NAMES[nextIdx];
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, z(23), fRingNext, nm + " " + fmtHM(nextT), Graphics.TEXT_JUSTIFY_CENTER | J);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        var ys = [z(216), z(237)];
        var fs = [fRing, fHijri];
        for (var k = 1; k <= 2; k++) {
            var a = (nextIdx - k + 5) % 5;
            var b = (nextIdx + k) % 5;
            var na = (a == 1 && friday) ? "JUM" : SHORT[a];
            var nb = (b == 1 && friday) ? "JUM" : SHORT[b];
            dc.drawText(cx - z(3), ys[k - 1], fs[k - 1], na + " " + fmtHM(mP[a]), Graphics.TEXT_JUSTIFY_RIGHT | J);
            dc.drawText(cx + z(3), ys[k - 1], fs[k - 1], nb + " " + fmtHM(mP[b]), Graphics.TEXT_JUSTIFY_LEFT | J);
        }
    }

    // Text along the bezel. top=true reads clockwise (upper half),
    // top=false reads counter-clockwise (bottom half, upright).
    function drawArcText(dc as Dc, txt as String, font, angle as Number, radius as Number, top as Boolean) as Void {
        if (mVec) {
            dc.drawRadialText(cx, cy, font, txt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                              angle, radius, top ? Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE : Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE);
        } else {
            dc.drawText(cx + radius * Math.cos(Math.toRadians(angle)), cy - radius * Math.sin(Math.toRadians(angle)),
                        font, txt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ------------------------------------------------------------------
    // Data fields: 0 HR, 1 battery, 2 steps, 3 calories, 4 body battery, 5 stress,
    // 6 distance, 7 floors, 8 notifications, 9 solar, 10 intensity minutes, 11 none
    function drawDataRow(dc as Dc, y as Number) as Void {
        var vals = [];
        var ids = [];
        for (var i = 0; i < 3; i++) {
            var id = mFields[i];
            if (id >= 0 && id < 11) {
                ids.add(id);
                vals.add(fieldValue(id));
            }
        }
        var n = ids.size();
        if (n == 0) { return; }
        var iconW = z(13);
        var gap = z(9);
        var widths = [];
        var total = 0;
        for (var i = 0; i < n; i++) {
            var w = dc.getTextWidthInPixels(vals[i], mDataFont);
            widths.add(w);
            total += iconW + z(2) + w;
        }
        var maxW = z(196);
        if (total + gap * (n - 1) > maxW) { gap = z(5); }
        total += gap * (n - 1);
        var x = cx - total / 2;
        for (var i = 0; i < n; i++) {
            dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
            drawIcon(dc, ids[i], x, y);
            x += iconW + z(2);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, mDataFont, vals[i], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            x += widths[i] + gap;
        }
    }

    function thousands(v as Number) as String {
        if (v >= 100000) { return "" + (v / 1000) + "k"; }
        if (v >= 1000) { return "" + (v / 1000) + "," + (v % 1000).format("%03d"); }
        return v.toString();
    }

    function fieldValue(id as Number) as String {
        try {
            var am = ActivityMonitor.getInfo();
            switch (id) {
                case 0: {
                    var hr = null;
                    var ai = Activity.getActivityInfo();
                    if (ai != null) { hr = ai.currentHeartRate; }
                    if (hr == null && (ActivityMonitor has :getHeartRateHistory)) {
                        var s = ActivityMonitor.getHeartRateHistory(1, true).next();
                        if (s != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) { hr = s.heartRate; }
                    }
                    return hr == null ? "--" : hr.toString();
                }
                case 1:
                    return "" + System.getSystemStats().battery.toNumber() + "%";
                case 2:
                    return am.steps == null ? "--" : thousands(am.steps);
                case 3:
                    return am.calories == null ? "--" : thousands(am.calories);
                case 4:
                    if ((Toybox has :SensorHistory) && (SensorHistory has :getBodyBatteryHistory)) {
                        var b = SensorHistory.getBodyBatteryHistory({:period => 1}).next();
                        if (b != null && b.data != null) { return b.data.toNumber().toString(); }
                    }
                    return "--";
                case 5:
                    if ((Toybox has :SensorHistory) && (SensorHistory has :getStressHistory)) {
                        var st = SensorHistory.getStressHistory({:period => 1}).next();
                        if (st != null && st.data != null) { return st.data.toNumber().toString(); }
                    }
                    return "--";
                case 6:
                    return am.distance == null ? "--" : (am.distance / 100000.0).format("%.1f");
                case 7:
                    return (am has :floorsClimbed && am.floorsClimbed != null) ? am.floorsClimbed.toString() : "--";
                case 8:
                    return System.getDeviceSettings().notificationCount.toString();
                case 9: {
                    var ss = System.getSystemStats();
                    if ((ss has :solarIntensity) && ss.solarIntensity != null) { return "" + ss.solarIntensity + "%"; }
                    return "--";
                }
                case 10:
                    if ((am has :activeMinutesWeek) && am.activeMinutesWeek != null) { return am.activeMinutesWeek.total.toString(); }
                    return "--";
            }
        } catch (e) { }
        return "--";
    }

    // 13x13 vector icons centred vertically on y
    function drawIcon(dc as Dc, id as Number, x as Number, y as Number) as Void {
        switch (id) {
            case 0: // heart
                dc.fillCircle(x + z(3), y - z(2), z(3));
                dc.fillCircle(x + z(9), y - z(2), z(3));
                dc.fillPolygon([[x, y - z(1)], [x + z(12), y - z(1)], [x + z(6), y + z(6)]]);
                break;
            case 1: { // battery
                var pct = System.getSystemStats().battery;
                dc.setPenWidth(z(1));
                dc.drawRectangle(x, y - z(5), z(11), z(10));
                dc.fillRectangle(x + z(11), y - z(2), z(2), z(4));
                var w = ((pct / 100.0) * z(7)).toNumber();
                if (w < 1) { w = 1; }
                dc.fillRectangle(x + z(2), y - z(3), w, z(6));
                break;
            }
            case 2: // footsteps
                dc.fillEllipse(x + z(3), y - z(1), z(2), z(4));
                dc.fillCircle(x + z(3), y + z(5), z(2));
                dc.fillEllipse(x + z(9), y - z(3), z(2), z(4));
                dc.fillCircle(x + z(9), y + z(3), z(2));
                break;
            case 3: // flame
                dc.fillPolygon([[x + z(6), y - z(7)], [x + z(11), y], [x + z(10), y + z(5)], [x + z(6), y + z(7)], [x + z(2), y + z(5)], [x + z(1), y], [x + z(4), y - z(2)]]);
                break;
            case 4: // bolt
                dc.fillPolygon([[x + z(8), y - z(7)], [x + z(2), y + z(1)], [x + z(6), y + z(1)], [x + z(4), y + z(7)], [x + z(11), y - z(2)], [x + z(7), y - z(2)]]);
                break;
            case 5: // stress bars
                dc.fillRectangle(x, y + z(1), z(3), z(5));
                dc.fillRectangle(x + z(5), y - z(2), z(3), z(8));
                dc.fillRectangle(x + z(10), y - z(6), z(3), z(12));
                break;
            case 6: // pin
                dc.fillCircle(x + z(6), y - z(2), z(5));
                dc.fillPolygon([[x + z(2), y], [x + z(10), y], [x + z(6), y + z(7)]]);
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x + z(6), y - z(2), z(2));
                break;
            case 7: // stairs
                dc.fillPolygon([[x, y + z(6)], [x, y + z(2)], [x + z(4), y + z(2)], [x + z(4), y - z(2)], [x + z(8), y - z(2)], [x + z(8), y - z(6)], [x + z(12), y - z(6)], [x + z(12), y + z(6)]]);
                break;
            case 8: // envelope
                dc.setPenWidth(z(1));
                dc.drawRectangle(x, y - z(5), z(13), z(10));
                dc.drawLine(x, y - z(5), x + z(6), y + z(1));
                dc.drawLine(x + z(12), y - z(5), x + z(6), y + z(1));
                break;
            case 9: // sun
                dc.fillCircle(x + z(6), y, z(3));
                dc.setPenWidth(z(1));
                dc.drawLine(x + z(6), y - z(7), x + z(6), y - z(5));
                dc.drawLine(x + z(6), y + z(5), x + z(6), y + z(7));
                dc.drawLine(x - z(1), y, x + z(1), y);
                dc.drawLine(x + z(11), y, x + z(13), y);
                dc.drawLine(x + z(1), y - z(5), x + z(2), y - z(4));
                dc.drawLine(x + z(11), y - z(5), x + z(10), y - z(4));
                dc.drawLine(x + z(1), y + z(5), x + z(2), y + z(4));
                dc.drawLine(x + z(11), y + z(5), x + z(10), y + z(4));
                break;
            case 10: // stopwatch
                dc.setPenWidth(z(2));
                dc.drawCircle(x + z(6), y + z(1), z(5));
                dc.setPenWidth(z(1));
                dc.drawLine(x + z(6), y + z(1), x + z(6), y - z(2));
                dc.fillRectangle(x + z(4), y - z(7), z(5), z(2));
                break;
        }
    }
}
