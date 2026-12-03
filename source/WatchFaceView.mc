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

    private var _lowPower as Boolean = false;

    private var _bluetoothOffIcon as BitmapResource;
    private var _dndIcon as BitmapResource;

    // The enabled widgets and where they go, in the same order: [x, y] in % of
    // the screen size (the widget is centered on that point) and the font.
    private var _widgets as Array<Widget> = [] as Array<Widget>;
    private var _slots as Array<[Number, Number, FontDefinition]> = [] as Array<[Number, Number, FontDefinition]>;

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
        _slots = [] as Array<[Number, Number, FontDefinition]>;
        if (Settings.isEnabled("ShowDate")) {
            addWidget(new DateWidget(loadIcon(Rez.Drawables.CalendarIcon)), [50, 24, Graphics.FONT_MEDIUM]);
        }
        if (Settings.isEnabled("ShowHeartRate")) {
            addWidget(new ComplicationWidget(loadIcon(Rez.Drawables.HeartIcon),
                                             Complications.COMPLICATION_TYPE_HEART_RATE),
                      [30, 70, Graphics.FONT_SMALL]);
        }
        if (Settings.isEnabled("ShowSteps")) {
            addWidget(new ComplicationWidget(loadIcon(Rez.Drawables.StepsIcon), Complications.COMPLICATION_TYPE_STEPS),
                      [70, 70, Graphics.FONT_SMALL]);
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
                      [50, 82, Graphics.FONT_SMALL]);
        }
    }

    private function addWidget(widget as Widget, slot as [Number, Number, FontDefinition]) as Void {
        _widgets.add(widget);
        _slots.add(slot);
    }

    private function loadIcon(id as ResourceId) as BitmapResource {
        return WatchUi.loadResource(id) as BitmapResource;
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

        for (var i = 0; i < _widgets.size(); i++) {
            var slot = _slots[i];
            _widgets[i].draw(dc, w * slot[0] / 100, h * slot[1] / 100, slot[2], Graphics.COLOR_LT_GRAY);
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
