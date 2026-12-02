import Toybox.Application;
import Toybox.Application.Properties;
import Toybox.Lang;
import Toybox.WatchUi;

// On-watch settings: each item cycles through its values when selected.
// Works for sideloaded watch faces too (phone settings need the Connect IQ store).
class SholatSettingsMenu extends WatchUi.Menu2 {

    // [property, title, values, labels]
    var mDefs as Array;

    function initialize() {
        Menu2.initialize({:title => "Sholat Face Analog"});
        var fieldVals = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
        var fieldLbl = ["Detak jantung", "Baterai", "Langkah", "Kalori", "Body Battery", "Stres",
                        "Jarak (km)", "Lantai", "Notifikasi", "Solar", "Menit intensitas", "Kosong"];
        var adjVals = [-10, -9, -8, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
        var adjLbl = [];
        for (var i = 0; i < adjVals.size(); i++) {
            var v = adjVals[i];
            adjLbl.add((v > 0 ? "+" : "") + v + " menit");
        }
        mDefs = [
            ["Theme", "Tema warna", [0, 1, 2, 3, 4, 5, 6, 7],
                ["Hijau zamrud", "Emas", "Biru", "Toska", "Oranye", "Merah", "Ungu", "Putih"]],
            ["TimeStyle", "Gaya angka jam", [0, 1], ["Solid tebal", "Outline"]],
            ["TimeColor", "Warna angka jam", [0, 1, 2], ["Krem", "Putih", "Warna tema"]],
            ["Field1", "Data kiri", fieldVals, fieldLbl],
            ["Field2", "Data tengah", fieldVals, fieldLbl],
            ["Field3", "Data kanan", fieldVals, fieldLbl],
            ["ShowProgress", "Cincin progres", [true, false], ["Tampil", "Sembunyi"]],
            ["ShowHijri", "Tanggal Hijriah", [true, false], ["Tampil", "Sembunyi"]],
            ["HijriAdj", "Koreksi Hijriah", [-2, -1, 0, 1, 2], ["-2 hari", "-1 hari", "0", "+1 hari", "+2 hari"]],
            ["AfterWindow", "Tanda waktu masuk", [0, 5, 10, 15, 20, 30], ["Mati", "5 menit", "10 menit", "15 menit", "20 menit", "30 menit"]],
            ["Method", "Metode", [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
                ["Kemenag RI", "JAKIM", "MUIS", "MWL", "ISNA", "Mesir", "Umm al-Qura", "Karachi", "Diyanet", "Gulf", "UOIF"]],
            ["AsrSchool", "Mazhab Ashar", [0, 1], ["Syafi'i", "Hanafi"]],
            ["LocSrc", "Sumber lokasi", [0, 1], ["Otomatis", "Manual (dari HP)"]],
            ["AdjFajr", "Koreksi Subuh", adjVals, adjLbl],
            ["AdjDhuhr", "Koreksi Dzuhur", adjVals, adjLbl],
            ["AdjAsr", "Koreksi Ashar", adjVals, adjLbl],
            ["AdjMaghrib", "Koreksi Maghrib", adjVals, adjLbl],
            ["AdjIsha", "Koreksi Isya", adjVals, adjLbl],
            ["CalInterval", "Kalibrasi aladhan", [7, 3, 1, 0], ["Seminggu sekali", "Tiap 3 hari", "Tiap hari", "Mati"]]
        ];
        for (var i = 0; i < mDefs.size(); i++) {
            var d = mDefs[i];
            addItem(new WatchUi.MenuItem(d[1], labelFor(i), i, {}));
        }
    }

    function current(i as Number) {
        var d = mDefs[i];
        var v = null;
        try { v = Properties.getValue(d[0]); } catch (e) { v = null; }
        return v;
    }

    function posOf(i as Number) as Number {
        var d = mDefs[i];
        var v = current(i);
        var vals = d[2] as Array;
        for (var j = 0; j < vals.size(); j++) {
            if (vals[j] == v) { return j; }
        }
        return -1;
    }

    function labelFor(i as Number) as String {
        var p = posOf(i);
        if (p < 0) {
            var v = current(i);
            return v == null ? "-" : v.toString();
        }
        return mDefs[i][3][p];
    }

    function cycle(i as Number) as Void {
        var d = mDefs[i];
        var vals = d[2] as Array;
        var p = posOf(i) + 1;
        if (p >= vals.size() || p < 0) { p = 0; }
        Properties.setValue(d[0], vals[p]);
        var item = getItem(findItemById(i));
        if (item != null) { item.setSubLabel(labelFor(i)); }
        Application.getApp().onSettingsChanged();
    }
}

class SholatSettingsDelegate extends WatchUi.Menu2InputDelegate {
    var mMenu as SholatSettingsMenu;

    function initialize(menu as SholatSettingsMenu) {
        Menu2InputDelegate.initialize();
        mMenu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        mMenu.cycle(item.getId() as Number);
        WatchUi.requestUpdate();
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
