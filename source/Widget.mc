import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// A value on the face: an icon followed by a short text, e.g. a heart and "62".
// Subclasses supply the text (and may change the icon or its color); drawing
// is shared. The icons are white bitmaps, tinted when drawn (drawBitmap2,
// API 4.2.1).
class Widget {
    private const ICON_GAP = 8;

    protected var _icon as BitmapResource;
    protected var _iconColor as ColorType?;

    // iconColor: tint of the icon, or null to leave it white.
    function initialize(icon as BitmapResource, iconColor as ColorType?) {
        _icon = icon;
        _iconColor = iconColor;
    }

    function icon() as BitmapResource {
        return _icon;
    }

    function iconColor() as ColorType? {
        return _iconColor;
    }

    function text() as String {
        return "--";
    }

    // Draws icon and text side by side, vertically centered on y: starting at x,
    // or with alignRight ending at x. Without colorIcons the icon stays white.
    function draw(dc as Dc, x as Number, y as Number, alignRight as Boolean, font as FontDefinition,
                  color as ColorType, colorIcons as Boolean) as Void {
        var icon = icon();
        var text = text();
        var iconWidth = icon.getWidth();
        var left = alignRight ? x - (iconWidth + ICON_GAP + dc.getTextWidthInPixels(text, font)) : x;
        var iconColor = colorIcons ? iconColor() : null;
        dc.drawBitmap2(left, y - icon.getHeight() / 2, icon,
                       iconColor != null ? {:tintColor => iconColor} : null);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + iconWidth + ICON_GAP, y, font, text,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

// A widget showing one of the watch's built-in complications (heart rate,
// steps, ...). It subscribes to the complication and keeps the last value it
// was sent, so drawing doesn't query the sensors. The view passes the change
// notifications on to update().
class ComplicationWidget extends Widget {
    private var _id as Complications.Id;
    protected var _value as Complications.Value or Null = null;

    function initialize(icon as BitmapResource, iconColor as ColorType?, type as Complications.Type) {
        Widget.initialize(icon, iconColor);
        _id = new Complications.Id(type);
        try {
            _value = Complications.getComplication(_id).value;
            Complications.subscribeToUpdates(_id);
        } catch (e) {
            // Not available on this watch: the widget shows "--".
            System.println("complication " + type + ": " + e.getErrorMessage());
        }
    }

    // Takes the new value if the notification is for this widget's complication.
    function update(id as Complications.Id) as Boolean {
        if (!_id.equals(id)) {
            return false;
        }
        _value = Complications.getComplication(id).value;
        return true;
    }

    function text() as String {
        var value = _value;
        if (value == null) {
            return "--";
        } else if (value instanceof String) {
            return value;
        }
        return value.format("%d");
    }
}

// Battery charge in percent; the icon shows the level, charging, or an alert
// below 10 %. The icon is red below 10 %, yellow below 50 %, green from there.
class BatteryWidget extends ComplicationWidget {
    private const ALERT_BELOW = 10;
    private const GREEN_FROM = 50;

    // Level icons from empty to full (as many as the icon set has).
    private var _levelIcons as Array<BitmapResource>;
    private var _chargingIcon as BitmapResource;
    private var _alertIcon as BitmapResource;

    function initialize(levelIcons as Array<BitmapResource>, chargingIcon as BitmapResource,
                        alertIcon as BitmapResource) {
        ComplicationWidget.initialize(levelIcons[levelIcons.size() - 1], null, Complications.COMPLICATION_TYPE_BATTERY);
        _levelIcons = levelIcons;
        _chargingIcon = chargingIcon;
        _alertIcon = alertIcon;
    }

    // The level icon closest to the charge: with n icons, icon i stands for
    // i / (n - 1) of a full battery.
    function icon() as BitmapResource {
        var charge = _value;
        if (System.getSystemStats().charging) {
            return _chargingIcon;
        } else if (!(charge instanceof Number)) {
            return _icon;
        } else if (charge < ALERT_BELOW) {
            return _alertIcon;
        }
        var last = _levelIcons.size() - 1;
        var index = (charge * last / 100.0 + 0.5).toNumber();
        return _levelIcons[index < 0 ? 0 : (index > last ? last : index)];
    }

    function iconColor() as ColorType? {
        var charge = _value;
        if (!(charge instanceof Number)) {
            return null;
        } else if (charge < ALERT_BELOW) {
            return Graphics.COLOR_RED;
        } else if (charge >= GREEN_FROM) {
            return Graphics.COLOR_GREEN;
        }
        return Graphics.COLOR_YELLOW;
    }

    function text() as String {
        return _value != null ? ComplicationWidget.text() + "%" : "--";
    }
}

// Today's date as "dd D": two-letter weekday (in the watch's language) and day
// of the month. Not the date complication: that one has a fixed format. The
// text is computed once per day.
class DateWidget extends Widget {
    private var _day as Number = -1;
    private var _text as String = "";

    function initialize(icon as BitmapResource, iconColor as ColorType?) {
        Widget.initialize(icon, iconColor);
    }

    function text() as String {
        var today = Time.today().value();
        if (today != _day) {
            var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
            _text = (info.day_of_week as String).substring(0, 2) + " " + (info.day as Number).format("%d");
            _day = today;
        }
        return _text;
    }
}
