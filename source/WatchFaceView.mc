import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// A minimal digital watch face: time, date, battery and steps.
//
// onUpdate() redraws the whole face: once a second while the watch is active,
// once a minute in low-power (always-on) mode. In low-power mode only a dimmed
// time is drawn, because the Venu 3 has an AMOLED screen that limits how many
// pixels may stay lit (burn-in protection).
class WatchFaceView extends WatchUi.WatchFace {
    private var _lowPower as Boolean = false;

    function initialize() {
        WatchFace.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Time, following the watch's 12/24-hour setting.
        var clock = System.getClockTime();
        var settings = System.getDeviceSettings();
        var hour = clock.hour;
        if (!settings.is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var time = hour.format(settings.is24Hour ? "%02d" : "%d") + ":" + clock.min.format("%02d");

        dc.setColor(_lowPower ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h / 2, Graphics.FONT_NUMBER_THAI_HOT, time,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (_lowPower) {
            return;
        }

        // Date; FORMAT_MEDIUM gives weekday and month names in the watch's language.
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var date = Lang.format("$1$, $2$ $3$", [info.day_of_week, info.day, info.month]);
        dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 20 / 100, Graphics.FONT_MEDIUM, date, Graphics.TEXT_JUSTIFY_CENTER);

        // Battery and steps below the time.
        var battery = System.getSystemStats().battery.format("%d") + "%";
        var steps = ActivityMonitor.getInfo().steps;
        var stepsText = steps != null ? steps.format("%d") : "--";
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 66 / 100, Graphics.FONT_SMALL, stepsText + " steps", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(cx, h * 76 / 100, Graphics.FONT_SMALL, battery, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // The user looked at the watch: back to the full face.
    function onExitSleep() as Void {
        _lowPower = false;
        WatchUi.requestUpdate();
    }

    // The watch goes to low-power (always-on) mode.
    function onEnterSleep() as Void {
        _lowPower = true;
        WatchUi.requestUpdate();
    }
}
