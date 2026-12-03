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
    // Extra margin around the drawn widget that still counts as a touch on it.
    private const TOUCH_MARGIN = 10;

    protected var _icon as BitmapResource;
    protected var _iconColor as ColorType?;
    // Where the widget was last drawn: [left, top, right, bottom], or null.
    private var _bounds as [Number, Number, Number, Number]? = null;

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

    // The complication whose app a long press on the widget opens, or null.
    function complication() as Complications.Id? {
        return null;
    }

    // Whether the point lies on the widget as last drawn (with TOUCH_MARGIN).
    function contains(x as Number, y as Number) as Boolean {
        var b = _bounds;
        return b != null && x >= b[0] - TOUCH_MARGIN && x <= b[2] + TOUCH_MARGIN
            && y >= b[1] - TOUCH_MARGIN && y <= b[3] + TOUCH_MARGIN;
    }

    // Draws icon and text side by side, vertically centered on y (the text on
    // its digits' ink), the icon centered on x: the text right of the icon, or
    // with textBefore left of it (so the icon can be on the outside). font is
    // the Text font (FontMetrics.TEXT_*). Without colorIcons the icon stays white.
    function draw(dc as Dc, x as Number, y as Number, textBefore as Boolean, font as FontResource,
                  color as ColorType, colorIcons as Boolean) as Void {
        var icon = icon();
        var text = text();
        var iconWidth = icon.getWidth();
        var textWidth = dc.getTextWidthInPixels(text, font);
        var iconLeft = x - iconWidth / 2;
        var textLeft = textBefore ? iconLeft - ICON_GAP - textWidth : iconLeft + iconWidth + ICON_GAP;
        var left = textBefore ? textLeft : iconLeft;
        var inkHeight = FontMetrics.TEXT_INK_BOTTOM - FontMetrics.TEXT_INK_TOP;
        var halfHeight = (icon.getHeight() > inkHeight ? icon.getHeight() : inkHeight) / 2;
        _bounds = [left, y - halfHeight, left + iconWidth + ICON_GAP + textWidth, y + halfHeight];
        var iconColor = colorIcons ? iconColor() : null;
        dc.drawBitmap2(iconLeft, y - icon.getHeight() / 2, icon,
                       iconColor != null ? {:tintColor => iconColor} : null);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textLeft, y - (FontMetrics.TEXT_INK_TOP + FontMetrics.TEXT_INK_BOTTOM) / 2,
                    font, text, Graphics.TEXT_JUSTIFY_LEFT);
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

    function complication() as Complications.Id? {
        return _id;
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

    // A long press opens the calendar: the "next calendar event" complication
    // (the date complications open nothing on the Venu 3; tested). Used only
    // for that, not for the text.
    function complication() as Complications.Id? {
        return new Complications.Id(Complications.COMPLICATION_TYPE_CALENDAR_EVENTS);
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
