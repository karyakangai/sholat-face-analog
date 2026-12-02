import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Application.Properties;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

(:background)
class SholatAnalogApp extends Application.AppBase {

    var mView as SholatAnalogView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        mView = new SholatAnalogView();
        return [mView];
    }

    function getServiceDelegate() {
        return [new SholatServiceDelegate()];
    }

    // On-watch "Customize" menu (long-press / Watch face > Customize)
    function getSettingsView() {
        var menu = new SholatSettingsMenu();
        return [menu, new SholatSettingsDelegate(menu)];
    }

    function onSettingsChanged() as Void {
        if (mView != null) { mView.invalidate(); }
        WatchUi.requestUpdate();
    }

    // Data returned by the background aladhan.com calibration request
    function onBackgroundData(data) as Void {
        if (data instanceof Dictionary) {
            var t = data.get("t");
            if (t instanceof Array && t.size() == 5) {
                Calibration.apply(data);
            }
        }
        if (mView != null) { mView.invalidate(); }
        WatchUi.requestUpdate();
    }
}
