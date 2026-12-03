import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// A minimal digital watch face: status icons, date, time, heart rate, steps
// and battery.
//
// onUpdate() redraws the whole face: once a second while the watch is active,
// once a minute in low-power (always-on) mode. In low-power mode only a dimmed
// time is drawn, because the Venu 3 has an AMOLED screen that limits how many
// pixels may stay lit (burn-in protection).
//
// The icons come from the icon set chosen at build time (icons/, ICONS=... ./wf);
// every set provides the same resource IDs.
class WatchFaceView extends WatchUi.WatchFace {
    private const ICON_GAP = 8;

    private var _lowPower as Boolean = false;

    private var _heartIcon as BitmapResource;
    private var _stepsIcon as BitmapResource;
    private var _calendarIcon as BitmapResource;
    private var _bluetoothOffIcon as BitmapResource;
    private var _dndIcon as BitmapResource;
    // Battery level icons from empty to full, then charging and alert.
    private var _batteryIcons as Array<BitmapResource>;
    private var _batteryChargingIcon as BitmapResource;
    private var _batteryAlertIcon as BitmapResource;

    function initialize() {
        WatchFace.initialize();
        _heartIcon = WatchUi.loadResource(Rez.Drawables.HeartIcon) as BitmapResource;
        _stepsIcon = WatchUi.loadResource(Rez.Drawables.StepsIcon) as BitmapResource;
        _calendarIcon = WatchUi.loadResource(Rez.Drawables.CalendarIcon) as BitmapResource;
        _bluetoothOffIcon = WatchUi.loadResource(Rez.Drawables.BluetoothOffIcon) as BitmapResource;
        _dndIcon = WatchUi.loadResource(Rez.Drawables.DndIcon) as BitmapResource;
        // As many levels as the icon set has (Lucide 4, Tabler/Phosphor 5, Material 8).
        var batteryIds = IconSet.batteryIcons();
        _batteryIcons = [] as Array<BitmapResource>;
        for (var i = 0; i < batteryIds.size(); i++) {
            _batteryIcons.add(WatchUi.loadResource(batteryIds[i]) as BitmapResource);
        }
        _batteryChargingIcon = WatchUi.loadResource(Rez.Drawables.BatteryChargingIcon) as BitmapResource;
        _batteryAlertIcon = WatchUi.loadResource(Rez.Drawables.BatteryAlertIcon) as BitmapResource;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var settings = System.getDeviceSettings();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Time, following the watch's 12/24-hour setting: hours and minutes
        // separated by a gap and told apart by color (hours bright, minutes grey).
        var clock = System.getClockTime();
        var hour = clock.hour;
        if (!settings.is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var hours = hour.format(settings.is24Hour ? "%02d" : "%d");
        var minutes = clock.min.format("%02d");
        var font = Graphics.FONT_NUMBER_THAI_HOT;
        // A gap rather than a space: the number fonts need not have a space glyph.
        var gap = w * 4 / 100;
        var hoursWidth = dc.getTextWidthInPixels(hours, font);
        var left = cx - (hoursWidth + gap + dc.getTextWidthInPixels(minutes, font)) / 2;
        var justify = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(_lowPower ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, h / 2, font, hours, justify);
        dc.setColor(_lowPower ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + hoursWidth + gap, h / 2, font, minutes, justify);
        if (_lowPower) {
            return;
        }

        // Status icons at the top: phone not connected, do not disturb.
        var status = [] as Array<BitmapResource>;
        if (!settings.phoneConnected) {
            status.add(_bluetoothOffIcon);
        }
        if (settings.doNotDisturb) {
            status.add(_dndIcon);
        }
        drawIconRow(dc, status, cx, h * 9 / 100);

        // Date as "dd D": two-letter weekday and day of the month.
        // FORMAT_MEDIUM gives the weekday name in the watch's language.
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var weekday = info.day_of_week as String;
        var date = weekday.substring(0, 2) + " " + (info.day as Number).format("%d");
        drawIconText(dc, _calendarIcon, date, Graphics.FONT_MEDIUM, Graphics.COLOR_LT_GRAY, cx, h * 24 / 100);

        // Heart rate and steps below the time, battery at the bottom.
        var hr = heartRate();
        drawIconText(dc, _heartIcon, hr != null ? hr.format("%d") : "--", Graphics.FONT_SMALL,
                     Graphics.COLOR_LT_GRAY, cx - w / 5, h * 70 / 100);
        var steps = ActivityMonitor.getInfo().steps;
        drawIconText(dc, _stepsIcon, steps != null ? steps.format("%d") : "--", Graphics.FONT_SMALL,
                     Graphics.COLOR_LT_GRAY, cx + w / 5, h * 70 / 100);

        var stats = System.getSystemStats();
        drawIconText(dc, batteryIcon(stats), stats.battery.format("%d") + "%", Graphics.FONT_SMALL,
                     Graphics.COLOR_LT_GRAY, cx, h * 82 / 100);
    }

    // Current heart rate, or the most recent sample from the history.
    private function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return sample.heartRate;
        }
        return null;
    }

    // The level icon closest to the charge: with n icons, icon i stands for
    // i / (n - 1) of a full battery.
    private function batteryIcon(stats as System.Stats) as BitmapResource {
        if (stats.charging) {
            return _batteryChargingIcon;
        } else if (stats.battery < 10) {
            return _batteryAlertIcon;
        }
        var last = _batteryIcons.size() - 1;
        var index = (stats.battery * last / 100 + 0.5).toNumber();
        return _batteryIcons[index < 0 ? 0 : (index > last ? last : index)];
    }

    // Draws icon and text side by side, the pair centered on x, vertically centered on y.
    private function drawIconText(dc as Dc, icon as BitmapResource, text as String,
                                  font as FontDefinition, color as ColorType, x as Number, y as Number) as Void {
        var iconWidth = icon.getWidth();
        var total = iconWidth + ICON_GAP + dc.getTextWidthInPixels(text, font);
        var left = x - total / 2;
        dc.drawBitmap(left, y - icon.getHeight() / 2, icon);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + iconWidth + ICON_GAP, y, font, text,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Draws icons next to each other, the row centered on x, vertically centered on y.
    private function drawIconRow(dc as Dc, icons as Array<BitmapResource>, x as Number, y as Number) as Void {
        var total = 0;
        for (var i = 0; i < icons.size(); i++) {
            total += icons[i].getWidth() + (i > 0 ? ICON_GAP : 0);
        }
        var left = x - total / 2;
        for (var i = 0; i < icons.size(); i++) {
            dc.drawBitmap(left, y - icons[i].getHeight() / 2, icons[i]);
            left += icons[i].getWidth() + ICON_GAP;
        }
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
