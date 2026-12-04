import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// A minimal digital watch face: status icons, time, and four widgets (icon +
// value) around it; which widget each corner shows is chosen in the settings
// menu (Settings.mc) from WidgetCatalog.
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


    private var _lowPower as Boolean = false;

    private var _bluetoothOffIcon as BitmapResource;
    private var _dndIcon as BitmapResource;

    // The widgets and their corners, in the same order. Corners are around the
    // time, one row above and one below, the icons on the outside at fixed
    // places over the hours and the minutes. A corner is its index in
    // Settings.corners(): 0 and 1 the top row, 2 and 3 the bottom one, even
    // ones left, odd ones right.
    private var _widgets as Array<Widget> = [] as Array<Widget>;
    private var _corners as Array<Number> = [] as Array<Number>;
    private var _colorIcons as Boolean = true;

    // Titillium Web, rendered as bitmap fonts by tools/fetch-font (with their
    // ink positions in FontMetrics): the time's hours in Bold (or Regular, see
    // the BoldHours setting), its minutes in Regular (digits only; the time is
    // centered on its ink), and the widgets' text in Regular.
    private var _hoursFont as FontResource;
    private var _minutesFont as FontResource;
    private var _textFont as FontResource;
    private var _boldHours as Boolean = true;

    // Gap between hours and minutes, in % of the screen width. A gap rather
    // than a space: the time fonts have digits only.
    private const TIME_GAP = 7;
    // Gap between the widget rows and the digits' ink, in % of the screen height.
    private const ROW_GAP = 10;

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

    // Creates the corners' widgets. Unused ones are not created at all, so
    // their icons aren't loaded and their complications not subscribed to.
    function applySettings() as Void {
        Complications.unsubscribeFromAllUpdates();
        _widgets = [] as Array<Widget>;
        _corners = [] as Array<Number>;
        _colorIcons = Settings.isEnabled("ColorIcons");
        // The bold font is only loaded when used.
        _boldHours = Settings.isEnabled("BoldHours");
        _hoursFont = _boldHours ? WatchUi.loadResource(Rez.Fonts.TimeBold) as FontResource : _minutesFont;
        var corners = Settings.corners();
        for (var corner = 0; corner < corners.size(); corner++) {
            var widget = WidgetCatalog.create(Settings.widgetKind(corners[corner][0]));
            if (widget != null) {
                _widgets.add(widget);
                _corners.add(corner);
            }
        }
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

    // A subscribed complication has a new value: the widgets showing it keep it
    // until the next regular redraw (no extra redraw, to save battery). The
    // same widget may be in several corners.
    function onComplicationChanged(id as Complications.Id) as Void {
        for (var i = 0; i < _widgets.size(); i++) {
            var widget = _widgets[i];
            if (widget instanceof ComplicationWidget) {
                widget.update(id);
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
        // The gap between hours and minutes stays put: the hours' ink ends gap / 2
        // left of the center, the minutes' ink starts gap / 2 right of it.
        var gap = w * TIME_GAP / 100;
        var hoursLeft = _boldHours ? FontMetrics.TIME_BOLD_LEFT : FontMetrics.TIME_REGULAR_LEFT;
        var hoursRight = _boldHours ? FontMetrics.TIME_BOLD_RIGHT : FontMetrics.TIME_REGULAR_RIGHT;
        var hoursX = cx - gap / 2 + hoursRight[hour % 10] - dc.getTextWidthInPixels(hours, _hoursFont);
        var minutesX = cx + gap / 2 - FontMetrics.TIME_REGULAR_LEFT[clock.min / 10];
        var top = h / 2 - (FontMetrics.TIME_INK_TOP + FontMetrics.TIME_INK_BOTTOM) / 2;
        dc.setColor(_lowPower ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(hoursX, top, _hoursFont, hours, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_lowPower ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(minutesX, top, _minutesFont, minutes, Graphics.TEXT_JUSTIFY_LEFT);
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

        // Widgets around the time, their icons at fixed places: centered on the
        // first hours digit and the last minutes digit as they'd be for "00 00"
        // (the digits are tabular). The text sits on the time's side of the icon.
        var hoursAdvance = dc.getTextWidthInPixels("0", _hoursFont);
        var minutesAdvance = dc.getTextWidthInPixels("0", _minutesFont);
        var leftIconX = cx - gap / 2 + hoursRight[0] - 2 * hoursAdvance
            + (hoursAdvance + hoursLeft[0] - hoursRight[0]) / 2;
        var rightIconX = cx + gap / 2 - FontMetrics.TIME_REGULAR_LEFT[0] + minutesAdvance
            + (minutesAdvance + FontMetrics.TIME_REGULAR_LEFT[0] - FontMetrics.TIME_REGULAR_RIGHT[0]) / 2;
        // The rows keep ROW_GAP to the digits' ink.
        var rowGap = h * ROW_GAP / 100;
        for (var i = 0; i < _widgets.size(); i++) {
            var widget = _widgets[i];
            var corner = _corners[i];
            var halfHeight = widget.icon().getHeight() / 2;
            var y = corner < 2
                ? top + FontMetrics.TIME_INK_TOP - rowGap - halfHeight
                : top + FontMetrics.TIME_INK_BOTTOM + rowGap + halfHeight;
            var right = corner % 2 == 1;
            widget.draw(dc, right ? rightIconX : leftIconX, y, right, _textFont, Graphics.COLOR_LT_GRAY, _colorIcons);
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
