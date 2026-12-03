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

    private const TIME_FONT = Graphics.FONT_NUMBER_THAI_HOT;
    private const WIDGET_FONT = Graphics.FONT_SMALL;

    // Where the digits of TIME_FONT (Yantramanav Regular on the Venu 3) are
    // inked within their text box, in font units, from the font file: a line is
    // LINE_UNITS high, the digits span DIGIT_TOP to DIGIT_BOTTOM from its top,
    // and digit d leaves DIGIT_LEFT[d] / DIGIT_RIGHT[d] blank at its sides. The
    // time is centered and the widgets aligned on the ink, not on the box.
    private const LINE_UNITS = 2656;
    private const DIGIT_TOP = 595;
    private const DIGIT_BOTTOM = 1944;
    private const DIGIT_LEFT = [102, 167, 87, 90, 50, 141, 118, 69, 92, 74] as Array<Number>;
    private const DIGIT_RIGHT = [103, 425, 82, 121, 43, 98, 67, 82, 93, 116] as Array<Number>;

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

    // The time is drawn TIME_SCALE % as large as TIME_FONT, in the same
    // typeface as a scalable font, around the same center. The widgets keep the
    // layout of TIME_FONT, so the time sticks out a little beyond them. Falls
    // back to TIME_FONT if the scalable font isn't available.
    private const TIME_SCALE = 115;
    private const TIME_FACE = "YantramanavRegular";
    private var _timeFont as FontType = TIME_FONT;

    // Gap between hours and minutes, in % of the screen width (at TIME_FONT
    // size; scaled with the time). A gap rather than a space: the number fonts
    // need not have a space glyph.
    private const TIME_GAP = 6;
    // Gap between the widget rows and the digits, in % of the screen height
    // (measured at TIME_FONT size, so the drawn time comes a bit closer).
    private const ROW_GAP = 12;

    // Picks the scalable font's size by measuring: its size unit needn't be
    // the line height that TIME_FONT is measured in.
    function onLayout(dc as Dc) as Void {
        var probe = Graphics.getVectorFont({:face => TIME_FACE, :size => 100});
        if (probe != null) {
            var size = 100 * dc.getFontHeight(TIME_FONT) * TIME_SCALE / (100 * dc.getFontHeight(probe));
            var font = Graphics.getVectorFont({:face => TIME_FACE, :size => size});
            if (font != null) {
                _timeFont = font;
            }
        }
    }

    function initialize() {
        WatchFace.initialize();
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
        var hoursWidth = dc.getTextWidthInPixels(hours, TIME_FONT);
        var timeWidth = hoursWidth + gap + dc.getTextWidthInPixels(minutes, TIME_FONT);
        var left = cx - timeWidth / 2;
        var minutesRight = left + timeWidth;
        // Box top such that the digits' ink is vertically centered.
        var lineHeight = dc.getFontHeight(TIME_FONT);
        var top = h / 2 - lineHeight * (DIGIT_TOP + DIGIT_BOTTOM) / (2 * LINE_UNITS);

        // The same, scaled up, for drawing (see TIME_SCALE).
        var drawnHeight = dc.getFontHeight(_timeFont);
        var drawnGap = gap * drawnHeight / lineHeight;
        var drawnHoursWidth = dc.getTextWidthInPixels(hours, _timeFont);
        var drawnLeft = cx - (drawnHoursWidth + drawnGap + dc.getTextWidthInPixels(minutes, _timeFont)) / 2;
        var drawnTop = h / 2 - drawnHeight * (DIGIT_TOP + DIGIT_BOTTOM) / (2 * LINE_UNITS);
        dc.setColor(_lowPower ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(drawnLeft, drawnTop, _timeFont, hours, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_lowPower ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(drawnLeft + drawnHoursWidth + drawnGap, drawnTop, _timeFont, minutes, Graphics.TEXT_JUSTIFY_LEFT);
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

        // Widgets around the time, aligned on the ink of the first hours digit
        // and the last minutes digit; the rows keep a gap to the digits.
        var firstDigit = hour >= 10 || settings.is24Hour ? hour / 10 : hour;
        var inkLeft = left + lineHeight * DIGIT_LEFT[firstDigit] / LINE_UNITS;
        var inkRight = minutesRight - lineHeight * DIGIT_RIGHT[clock.min % 10] / LINE_UNITS;
        var rowGap = h * ROW_GAP / 100;
        for (var i = 0; i < _widgets.size(); i++) {
            var widget = _widgets[i];
            var corner = _corners[i];
            var halfHeight = widget.icon().getHeight() / 2;
            var y = corner == TOP_LEFT || corner == TOP_RIGHT
                ? top + lineHeight * DIGIT_TOP / LINE_UNITS - rowGap - halfHeight
                : top + lineHeight * DIGIT_BOTTOM / LINE_UNITS + rowGap + halfHeight;
            var alignRight = corner == TOP_RIGHT || corner == BOTTOM_RIGHT;
            widget.draw(dc, alignRight ? inkRight : inkLeft, y, alignRight, WIDGET_FONT, Graphics.COLOR_LT_GRAY,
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
