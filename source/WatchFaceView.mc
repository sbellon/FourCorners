import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// A minimal digital watch face: status icons, time, and widgets (icon + value)
// for date, heart rate, steps and battery, each of which can be switched off
// in the settings menu (Settings.mc).
//
// onUpdate() redraws the whole face: once a second for a few seconds after the
// wrist is raised, otherwise once a minute. In low-power (always-on) mode only
// a dimmed time is drawn, because the Venu 3 has an AMOLED screen that limits
// how many pixels may stay lit (burn-in protection).
//
// The icons come from the icon set chosen at build time (icons/, ICONS=... ./wf);
// every set provides the same resource IDs.
class WatchFaceView extends WatchUi.WatchFace {
    private const ICON_GAP = 8;


    // Widget corners around the time: left ones start where the hours start,
    // right ones end where the minutes end; one row above, one below the time.
    private enum Corner {
        TOP_LEFT,
        TOP_RIGHT,
        BOTTOM_LEFT,
        BOTTOM_RIGHT,
    }

    private var _lowPower as Boolean = false;

    private var _bluetoothOffIcon as BitmapResource;
    private var _dndIcon as BitmapResource;

    // The enabled widgets and their corners, in the same order.
    private var _widgets as Array<Widget> = [] as Array<Widget>;
    private var _corners as Array<Corner> = [] as Array<Corner>;
    private var _colorIcons as Boolean = true;

    // Titillium Web, rendered as bitmap fonts by tools/fetch-font (with their
    // ink positions in FontMetrics): the time's hours in Bold (or Regular, see
    // the BoldHours setting), its minutes in Regular (digits only; the time is
    // centered on its ink), and the widgets' text in Regular.
    private var _hoursFont as FontResource;
    private var _minutesFont as FontResource;
    private var _textFont as FontResource;
    private var _boldHours as Boolean = true;

    // The widgets are laid out as if the time were TIME_SCALE % smaller (scaled
    // towards the screen center), so the time sticks out a little beyond them.
    private const TIME_SCALE = 115;
    // Gap between hours and minutes, in % of the screen width. A gap rather
    // than a space: the time fonts have digits only.
    private const TIME_GAP = 7;
    // Gap between the widget rows and the digits, in % of the screen height
    // (measured at the smaller layout size, so the drawn time comes closer).
    private const ROW_GAP = 12;

    function initialize() {
        WatchFace.initialize();
        _minutesFont = WatchUi.loadResource(Rez.Fonts.TimeRegular) as FontResource;
        _hoursFont = _minutesFont;
        _textFont = WatchUi.loadResource(Rez.Fonts.Text) as FontResource;
        _bluetoothOffIcon = loadIcon(Rez.Drawables.BluetoothOffIcon);
        _dndIcon = loadIcon(Rez.Drawables.DndIcon);

        // Before the widgets subscribe: their notifications come through here.
        Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
        applySettings();
    }

    // Creates the enabled widgets. Switched-off widgets are not created at all,
    // so their icons aren't loaded and their complications not subscribed to.
    function applySettings() as Void {
        Complications.unsubscribeFromAllUpdates();
        _widgets = [] as Array<Widget>;
        _corners = [] as Array<Corner>;
        _colorIcons = Settings.isEnabled("ColorIcons");
        // The bold font is only loaded when used.
        _boldHours = Settings.isEnabled("BoldHours");
        _hoursFont = _boldHours ? WatchUi.loadResource(Rez.Fonts.TimeBold) as FontResource : _minutesFont;
        if (Settings.isEnabled("ShowDate")) {
            addWidget(new DateWidget(loadIcon(Rez.Drawables.CalendarIcon), Graphics.COLOR_BLUE), TOP_RIGHT);
        }
        if (Settings.isEnabled("ShowHeartRate")) {
            addWidget(new ComplicationWidget(loadIcon(Rez.Drawables.HeartIcon), Graphics.COLOR_RED,
                                             Complications.COMPLICATION_TYPE_HEART_RATE),
                      BOTTOM_LEFT);
        }
        if (Settings.isEnabled("ShowSteps")) {
            addWidget(new ComplicationWidget(loadIcon(Rez.Drawables.StepsIcon), Graphics.COLOR_PURPLE,
                                             Complications.COMPLICATION_TYPE_STEPS),
                      BOTTOM_RIGHT);
        }
        if (Settings.isEnabled("ShowBattery")) {
            // As many levels as the icon set has (Lucide 4, Tabler/Phosphor 5, Material 8).
            var batteryIds = IconSet.batteryIcons();
            var batteryIcons = [] as Array<BitmapResource>;
            for (var i = 0; i < batteryIds.size(); i++) {
                batteryIcons.add(loadIcon(batteryIds[i]));
            }
            addWidget(new BatteryWidget(batteryIcons, loadIcon(Rez.Drawables.BatteryChargingIcon),
                                        loadIcon(Rez.Drawables.BatteryAlertIcon)),
                      TOP_LEFT);
        }
    }

    private function addWidget(widget as Widget, corner as Corner) as Void {
        _widgets.add(widget);
        _corners.add(corner);
    }

    private function loadIcon(id as ResourceId) as BitmapResource {
        return WatchUi.loadResource(id) as BitmapResource;
    }

    // The complication of the widget at the given screen point, or null (also
    // in low-power mode, where no widgets are drawn).
    function complicationAt(x as Number, y as Number) as Complications.Id? {
        if (_lowPower) {
            return null;
        }
        for (var i = 0; i < _widgets.size(); i++) {
            if (_widgets[i].contains(x, y)) {
                return _widgets[i].complication();
            }
        }
        return null;
    }

    // A subscribed complication has a new value: the widget keeps it until the
    // next regular redraw (no extra redraw, to save battery).
    function onComplicationChanged(id as Complications.Id) as Void {
        for (var i = 0; i < _widgets.size(); i++) {
            var widget = _widgets[i];
            if (widget instanceof ComplicationWidget && widget.update(id)) {
                return;
            }
        }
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
        var gap = w * TIME_GAP / 100;
        var firstDigit = hour >= 10 || settings.is24Hour ? hour / 10 : hour;
        var hoursWidth = dc.getTextWidthInPixels(hours, _hoursFont);
        // The ink's extent, from the left of the hours' text box.
        var inkFrom = (_boldHours ? FontMetrics.TIME_BOLD_LEFT : FontMetrics.TIME_REGULAR_LEFT)[firstDigit];
        var inkTo = hoursWidth + gap + dc.getTextWidthInPixels(minutes, _minutesFont)
            - FontMetrics.TIME_REGULAR_RIGHT[clock.min % 10];
        var left = cx - (inkFrom + inkTo) / 2;
        var top = h / 2 - (FontMetrics.TIME_INK_TOP + FontMetrics.TIME_INK_BOTTOM) / 2;
        dc.setColor(_lowPower ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, top, _hoursFont, hours, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_lowPower ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + hoursWidth + gap, top, _minutesFont, minutes, Graphics.TEXT_JUSTIFY_LEFT);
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

        // Widgets around the time: left ones start at the first inked column of
        // the hours, right ones end at the last of the minutes, the rows keep a
        // gap to the digits; all measured on the time scaled down by TIME_SCALE.
        var frameLeft = cx - (cx - left - inkFrom) * 100 / TIME_SCALE;
        var frameRight = cx + (left + inkTo - cx) * 100 / TIME_SCALE;
        var frameTop = h / 2 - (h / 2 - top - FontMetrics.TIME_INK_TOP) * 100 / TIME_SCALE;
        var frameBottom = h / 2 + (top + FontMetrics.TIME_INK_BOTTOM - h / 2) * 100 / TIME_SCALE;
        var rowGap = h * ROW_GAP / 100;
        for (var i = 0; i < _widgets.size(); i++) {
            var widget = _widgets[i];
            var corner = _corners[i];
            var halfHeight = widget.icon().getHeight() / 2;
            var y = corner == TOP_LEFT || corner == TOP_RIGHT
                ? frameTop - rowGap - halfHeight
                : frameBottom + rowGap + halfHeight;
            var alignRight = corner == TOP_RIGHT || corner == BOTTOM_RIGHT;
            widget.draw(dc, alignRight ? frameRight : frameLeft, y, alignRight, _textFont, Graphics.COLOR_LT_GRAY,
                        _colorIcons);
        }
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
