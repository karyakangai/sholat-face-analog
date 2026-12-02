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

// Analog watch face. Hands show the time; the rim shows the prayers of the
// next 12 hours at their hour-hand angle; the text below the center counts
// down to the next prayer. Every coordinate is designed at 260 px and scaled by z().
class SholatAnalogView extends WatchUi.WatchFace {

    // ---- static text ----
    const NAMES = ["SUBUH", "DZUHUR", "ASHAR", "MAGHRIB", "ISYA"];
    const SHORT = ["SUB", "DZU", "ASH", "MAG", "ISY"];
    const INITIAL = ["S", "D", "A", "M", "I"];
    const DAYS = ["MINGGU", "SENIN", "SELASA", "RABU", "KAMIS", "JUMAT", "SABTU"];
    const DAYS3 = ["MIN", "SEN", "SEL", "RAB", "KAM", "JUM", "SAB"];
    const MONTHS = ["JAN", "FEB", "MAR", "APR", "MEI", "JUN", "JUL", "AGU", "SEP", "OKT", "NOV", "DES"];
    const HMONTHS = ["MUHARRAM", "SAFAR", "RABIUL AWAL", "RABIUL AKHIR", "JUMADIL AWAL", "JUMADIL AKHIR",
                     "RAJAB", "SYA'BAN", "RAMADHAN", "SYAWAL", "DZULQA'DAH", "DZULHIJJAH"];
    const ACCENTS = [0x00AA55, 0xFFAA00, 0x00AAFF, 0x00FFAA, 0xFF5500, 0xFF5555, 0xAA55FF, 0xFFFFFF];

    // ---- layout (260 px design) ----
    const R_TICK = 128;     // outer edge of the minute track
    const R_ARC = 112;      // progress arc
    const R_MK_IN = 103;    // prayer marker, inner end
    const R_MK_OUT = 121;   // prayer marker, outer end
    const R_INIT = 93;      // prayer initial (S/D/A/M/I)
    const L_HOUR = 64;      // hour hand length
    const L_MIN = 98;       // minute hand length (stops inside the markers)

    // ---- settings ----
    var mAccent as Number = 0x00AA55;
    var mFields as Array<Number> = [2, 0, 1];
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
    var mDataFont = null;
    var mVec as Boolean = false;
    var fDate = null;
    var fHijri = null;
    var fInit = null;
    var fName = null;
    var fBig = null;
    var fBigM = null;
    var fBigS = null;
    var fAod = null;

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
        mFields = [prop("Field1", 2) as Number, prop("Field2", 0) as Number, prop("Field3", 1) as Number];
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

    // All text is drawn straight (no radial text), so devices without vector
    // fonts only swap in the bundled bitmap fonts; the layout stays the same.
    function loadFonts() as Void {
        mDataFont = WatchUi.loadResource(Rez.Fonts.DataFont);
        mVec = (Graphics has :getVectorFont);
        fBig = mVec ? vfont(z(42), null) : null;
        if (fBig == null) {
            mVec = false;
            fDate = WatchUi.loadResource(Rez.Fonts.RingNextFont);
            fHijri = WatchUi.loadResource(Rez.Fonts.HijriFont);
            fInit = fHijri;
            fName = fDate;
            fBig = WatchUi.loadResource(Rez.Fonts.CountFont);
            fBigM = WatchUi.loadResource(Rez.Fonts.CountSFont);
            fBigS = fBigM;
            fAod = fBigM;
            return;
        }
        fDate = vfont(z(21), Graphics.FONT_XTINY);
        fHijri = vfont(z(15), Graphics.FONT_XTINY);
        fInit = vfont(z(15), Graphics.FONT_XTINY);
        fName = vfont(z(22), Graphics.FONT_XTINY);
        fBigM = vfont(z(36), Graphics.FONT_MEDIUM);
        fBigS = vfont(z(30), Graphics.FONT_SMALL);
        fAod = vfont(z(22), Graphics.FONT_TINY);
    }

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
        var dow = g.day_of_week as Number;    // 1 = Sunday ... 6 = Friday

        // which prayer is next?
        var k = 5;
        for (var i = 0; i < 5; i++) {
            if (mP[i] > nowM) { k = i; break; }
        }
        var nextIdx = k % 5;
        var nextT = (k < 5) ? mP[k] : mTomorrowFajr + 1440;
        var prevIdx = (k + 4) % 5;
        var prevT = (k > 0) ? mP[k - 1] : mP[4] - 1440;
        var nFri = (nextIdx == 1) && (k < 5 ? dow == 6 : dow == 5);
        var pFri = (prevIdx == 1) && (dow == 6);
        var nName = nFri ? "JUMAT" : NAMES[nextIdx];
        var pName = pFri ? "JUMAT" : NAMES[prevIdx];

        // "waktu masuk": the previous prayer started less than mAfter minutes ago
        // (not for Subuh once the sun is up).
        var since = nowM - prevT;
        var entered = mAfter > 0 && since >= 0 && since < mAfter
                      && !(prevIdx == 0 && nowM >= mSunrise && nowM < mP[1]);

        // AMOLED always-on: hand outlines + next prayer only, shifted every minute
        if (mSleep && mBurnIn) {
            drawAod(dc, clock, nowM, nName, nextT);
            return;
        }

        // 1) dial: minute track + hour indices
        drawDial(dc);

        // 2) progress arc, previous prayer -> next prayer; the lit part ends at the hour hand
        if (mShowProgress) {
            drawProgress(dc, prevT, nextT, nowM);
        }

        // 3) prayer markers for the next 12 hours (+ the one that just started)
        drawMarkers(dc, nowM, nextT, dow);
        if (entered) {
            drawMarker(dc, prevT, prevIdx, pFri, true);
        }

        // 4) top field, date, Hijri date
        drawField(dc, mFields[0], cx, z(60), 0);
        var mon = MONTHS[(g.month as Number) - 1];
        var dateL = DAYS[dow - 1] + ", " + g.day + " " + mon;
        if (dc.getTextWidthInPixels(dateL, fDate) > z(150)) {
            dateL = DAYS3[dow - 1] + ", " + g.day + " " + mon;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, z(85), fDate, dateL, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (mShowHijri) {
            var jd = PrayerTimes.jdn(g.year as Number, g.month as Number, g.day as Number) + mHijriAdj;
            if (nowM >= mP[3]) { jd += 1; }   // Islamic day starts at Maghrib
            var hj = PrayerTimes.hijriFromJdn(jd);
            dc.setColor(0x999999, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, z(104), fHijri, "" + hj[0] + " " + HMONTHS[(hj[1] - 1) % 12] + " " + hj[2],
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // 5) side fields at 9 and 3 o'clock
        drawField(dc, mFields[1], z(48), cy, 1);
        drawField(dc, mFields[2], z(212), cy, 2);

        // 6) next prayer + countdown (two lines), or "waktu masuk" state
        var top;
        var big;
        if (entered) {
            top = pName;
            big = (since == 0) ? "MASUK" : "" + since + "m lalu";
        } else {
            top = nName;
            var rem = nextT - nowM;
            big = (rem >= 60) ? "" + (rem / 60) + "j " + (rem % 60) + "m" : "" + rem + "m";
        }
        var yName = z(165);
        if (entered) {
            // inverted pill so the start of a prayer stands out (watch faces can't vibrate)
            var w = dc.getTextWidthInPixels(top, fName) + z(16);
            var h = dc.getFontHeight(fName);
            dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - w / 2, yName - h / 2, w, h, z(5));
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        }
        dc.drawText(cx, yName, fName, top, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, cx, z(196), [big], [fBig, fBigM, fBigS], z(124));

        // 7) hands on top of everything
        var hT = ((clock.hour % 12) * 60 + clock.min) / 2.0;
        var mT = clock.min * 6.0;
        drawHand(dc, hT, L_HOUR, 12, 4.5, 9, false);
        drawHand(dc, mT, L_MIN, 14, 3.2, 10, false);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, z(7));
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, z(5));
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, z(2));
    }

    // ------------------------------------------------------------------
    // Geometry. theta = clockwise degrees from 12 o'clock, r = radius in design px.
    function px(theta as Float, r as Float) as Number {
        return (cx + r * mS * Math.sin(Math.toRadians(theta)) + 0.5).toNumber();
    }

    function py(theta as Float, r as Float) as Number {
        return (cy - r * mS * Math.cos(Math.toRadians(theta)) + 0.5).toNumber();
    }

    // minutes of the day -> hour-hand angle on a 12-hour dial
    function angleOf(m as Number) as Float {
        return ((((m % 720) + 720) % 720) / 2.0).toFloat();
    }

    // clock angle -> Dc.drawArc degrees (0 = 3 o'clock, counter-clockwise)
    function arcDeg(theta as Float) as Number {
        var a = (90.0 - theta + 0.5).toNumber();
        return ((a % 360) + 360) % 360;
    }

    function drawDial(dc as Dc) as Void {
        for (var i = 0; i < 60; i++) {
            var t = (i * 6).toFloat();
            if (i % 5 == 0) {
                dc.setPenWidth(i == 0 ? z(5) : z(3));
                dc.setColor(i == 0 ? mAccent : 0xBBBBBB, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(px(t, 116.0), py(t, 116.0), px(t, R_TICK.toFloat()), py(t, R_TICK.toFloat()));
            } else {
                dc.setPenWidth(z(1) < 1 ? 1 : z(1));
                dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(px(t, 123.0), py(t, 123.0), px(t, R_TICK.toFloat()), py(t, R_TICK.toFloat()));
            }
        }
    }

    function drawProgress(dc as Dc, prevT as Number, nextT as Number, nowM as Number) as Void {
        var span = nextT - prevT;
        if (span <= 0 || span >= 720) { return; }   // can't be shown on a 12-hour dial
        var r = z(R_ARC);
        var a0 = arcDeg(angleOf(prevT));
        dc.setPenWidth(z(3));
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, a0, arcDeg(angleOf(nextT)));
        var done = nowM - prevT;
        if (done >= 2) {
            if (done > span) { done = span; }
            dc.setPenWidth(z(4));
            dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, a0, arcDeg(angleOf(prevT + done)));
        }
    }

    // Only prayers within the next 12 hours, so every angle on the dial means one time.
    function drawMarkers(dc as Dc, nowM as Number, nextT as Number, dow as Number) as Void {
        for (var d = 0; d <= 1; d++) {
            for (var i = 0; i < 5; i++) {
                var t = (d == 0) ? mP[i] : ((i == 0) ? mTomorrowFajr : mP[i]) + 1440;
                if (t <= nowM || t > nowM + 720) { continue; }
                var fri = (i == 1) && (d == 0 ? dow == 6 : dow == 5);
                drawMarker(dc, t, i, fri, t == nextT);
            }
        }
    }

    function drawMarker(dc as Dc, t as Number, idx as Number, fri as Boolean, hi as Boolean) as Void {
        var th = angleOf(t);
        dc.setPenWidth(hi ? z(5) : z(3));
        dc.setColor(hi ? mAccent : 0x999999, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(px(th, R_MK_IN.toFloat()), py(th, R_MK_IN.toFloat()), px(th, R_MK_OUT.toFloat()), py(th, R_MK_OUT.toFloat()));
        dc.setColor(hi ? mAccent : 0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(th, R_INIT.toFloat()), py(th, R_INIT.toFloat()), fInit, fri ? "J" : INITIAL[idx],
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Sword hand with a black outline so text under it stays readable.
    // outline=true draws only the edges (AMOLED always-on).
    function drawHand(dc as Dc, theta as Float, len as Number, tail as Number, halfW as Float, tip as Number, outline as Boolean) as Void {
        if (!outline) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(handPoly(theta, len + 2, tail + 2, halfW + 1.6, tip));
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(handPoly(theta, len, tail, halfW, tip));
            return;
        }
        var p = handPoly(theta, len, tail, halfW, tip);
        dc.setPenWidth(z(1) < 1 ? 1 : z(1));
        for (var i = 0; i < p.size(); i++) {
            var q = p[(i + 1) % p.size()];
            dc.drawLine(p[i][0], p[i][1], q[0], q[1]);
        }
    }

    function handPoly(theta as Float, len as Number, tail as Number, halfW as Float, tip as Number) as Array {
        var r = Math.toRadians(theta);
        var ux = Math.sin(r) * mS;     // along the hand
        var uy = -Math.cos(r) * mS;
        var nx = -uy;                  // across the hand
        var ny = ux;
        var pts = [[-tail, -halfW], [len - tip, -halfW], [len, 0.0], [len - tip, halfW], [-tail, halfW]];
        var out = [];
        for (var i = 0; i < pts.size(); i++) {
            var a = pts[i][0];
            var b = pts[i][1];
            out.add([(cx + a * ux + b * nx + 0.5).toNumber(), (cy + a * uy + b * ny + 0.5).toNumber()]);
        }
        return out;
    }

    // Burn-in safe always-on screen: thin hand outlines, next-prayer marker and a
    // small countdown; everything shifts a few pixels every minute.
    function drawAod(dc as Dc, clock, nowM as Number, nName as String, nextT as Number) as Void {
        var cx0 = cx;
        var cy0 = cy;
        cx += ((clock.min % 5) - 2) * z(3);
        cy += (((clock.min / 5) % 3) - 1) * z(3);

        var th = angleOf(nextT);
        dc.setPenWidth(z(3));
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(px(th, R_MK_IN.toFloat()), py(th, R_MK_IN.toFloat()), px(th, R_MK_OUT.toFloat()), py(th, R_MK_OUT.toFloat()));

        var rem = nextT - nowM;
        var remS = (rem >= 60) ? "" + (rem / 60) + "j " + (rem % 60) + "m" : "" + rem + "m";
        dc.drawText(cx, cy + z(62), fAod, nName + " " + remS, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0x888888, Graphics.COLOR_TRANSPARENT);
        drawHand(dc, ((clock.hour % 12) * 60 + clock.min) / 2.0, L_HOUR, 12, 4.5, 9, true);
        drawHand(dc, clock.min * 6.0, L_MIN, 14, 3.2, 10, true);
        dc.setPenWidth(z(1) < 1 ? 1 : z(1));
        dc.drawCircle(cx, cy, z(4));

        cx = cx0;
        cy = cy0;
    }

    // ------------------------------------------------------------------
    // One data field: icon + value. align 0 = centered on x, 1 = starts at x, 2 = ends at x.
    function drawField(dc as Dc, id as Number, x as Number, y as Number, align as Number) as Void {
        if (id < 0 || id >= 11) { return; }
        var v = fieldValue(id);
        var iconW = z(13);
        var w = iconW + z(3) + dc.getTextWidthInPixels(v, mDataFont);
        var x0 = (align == 0) ? x - w / 2 : ((align == 1) ? x : x - w);
        dc.setColor(mAccent, Graphics.COLOR_TRANSPARENT);
        drawIcon(dc, id, x0, y);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + iconW + z(3), y, mDataFont, v, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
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
