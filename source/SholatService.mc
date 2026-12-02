import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

// Runs in the background process (hourly while a calibration is due).
// Asks api.aladhan.com for today's timings and hands them to the app.
(:background)
class SholatServiceDelegate extends System.ServiceDelegate {

    var mReq as Array?;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var req = Storage.getValue("calReq");
        if (!(req instanceof Array) || req.size() < 6) {
            Background.exit(null);
            return;
        }
        mReq = req;
        // req = [lat, lon, aladhanMethod, school, "DD-MM-YYYY", key]
        var url = "https://api.aladhan.com/v1/timings/" + req[4];
        var params = {
            "latitude" => req[0].format("%.5f"),
            "longitude" => req[1].format("%.5f"),
            "method" => req[2].toString(),
            "school" => req[3].toString()
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, params, options, method(:onReceive));
    }

    function onReceive(code as Number, data as Dictionary or String or Null) as Void {
        var out = null;
        if (code == 200 && data instanceof Dictionary) {
            var d = data.get("data");
            if (d instanceof Dictionary) {
                var t = d.get("timings");
                if (t instanceof Dictionary) {
                    out = {
                        "t" => [t.get("Fajr"), t.get("Dhuhr"), t.get("Asr"), t.get("Maghrib"), t.get("Isha")],
                        "d" => mReq[4],
                        "k" => mReq[5]
                    };
                }
            }
        }
        Background.exit(out);
    }
}
