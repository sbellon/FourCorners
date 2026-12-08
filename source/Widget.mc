import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// A value on the face: an icon followed by a short text, e.g. a heart and "62".
// Subclasses supply the text (and may change the icon or its color); drawing
// is shared. The icons are white bitmaps, tinted when drawn (drawBitmap2,
// API 4.2.1).
class Widget {
    // Between the icon's ink and the text's ink (the icons are cropped to
    // their ink, the text's blank sides come from FontMetrics).
    private const ICON_GAP = 12;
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

    // A subscribed complication has a new value: takes it if the widget uses
    // that complication, and tells whether it did.
    function update(id as Complications.Id) as Boolean {
        return false;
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
        // The text's ink starts ICON_GAP after the icon, or ends ICON_GAP before it.
        var chars = text.toCharArray();
        var textLeft = textBefore
            ? iconLeft - ICON_GAP - textWidth + blankSide(chars, FontMetrics.TEXT_RIGHT, chars.size() - 1)
            : iconLeft + iconWidth + ICON_GAP - blankSide(chars, FontMetrics.TEXT_LEFT, 0);
        var left = textBefore ? textLeft : iconLeft;
        var right = textBefore ? iconLeft + iconWidth : textLeft + textWidth;
        var inkHeight = FontMetrics.TEXT_INK_BOTTOM - FontMetrics.TEXT_INK_TOP;
        var halfHeight = (icon.getHeight() > inkHeight ? icon.getHeight() : inkHeight) / 2;
        _bounds = [left, y - halfHeight, right, y + halfHeight];
        var iconColor = colorIcons ? iconColor() : null;
        dc.drawBitmap2(iconLeft, y - icon.getHeight() / 2, icon,
                       iconColor != null ? {:tintColor => iconColor} : null);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textLeft, y - (FontMetrics.TEXT_INK_TOP + FontMetrics.TEXT_INK_BOTTOM) / 2,
                    font, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // The blank columns on one side (FontMetrics.TEXT_LEFT or TEXT_RIGHT) of
    // chars[i]; 0 if there is no such character or the font lacks it.
    private function blankSide(chars as Array<Char>, side as Array<Number>, i as Number) as Number {
        if (i < 0 || i >= chars.size()) {
            return 0;
        }
        var index = FontMetrics.textIndex(chars[i]);
        return index >= 0 ? side[index] : 0;
    }
}

// A widget showing one of the watch's built-in complications (heart rate,
// steps, ...). It subscribes to the complication and keeps the last value it
// was sent, so drawing doesn't query the sensors. The view passes the change
// notifications on to update().
class ComplicationWidget extends Widget {
    private var _id as Complications.Id;
    protected var _value as Complications.Value or Null = null;
    // Appended to a known value, e.g. "%".
    private var _suffix as String;

    function initialize(icon as BitmapResource, iconColor as ColorType?, type as Complications.Type,
                        suffix as String) {
        Widget.initialize(icon, iconColor);
        _suffix = suffix;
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

    // The value as text: numbers rounded, with the suffix; "--" if unknown.
    function text() as String {
        var value = number();
        if (value == null) {
            var text = _value;
            return text instanceof String ? text : "--";
        }
        return Math.round(value).toNumber().format("%d") + _suffix;
    }

    // The value as a number to show, or null if it is none (unknown or text).
    // Subclasses convert units here.
    function number() as Numeric? {
        var value = _value;
        return value instanceof Number || value instanceof Float || value instanceof Long
            || value instanceof Double ? value : null;
    }
}

// Altitude, sent in meters: in feet if the watch shows elevation in statute
// units. Without a unit, like the temperature.
class AltitudeWidget extends ComplicationWidget {
    function initialize(icon as BitmapResource, iconColor as ColorType?) {
        ComplicationWidget.initialize(icon, iconColor, Complications.COMPLICATION_TYPE_ALTITUDE, "");
    }

    // No long press: neither the altitude nor the air pressure complication
    // opens anything on the Venu 3 (the watch only vibrates; tested).
    function complication() as Complications.Id? {
        return null;
    }

    function number() as Numeric? {
        var meters = ComplicationWidget.number();
        if (meters != null && System.getDeviceSettings().elevationUnits == System.UNIT_STATUTE) {
            return meters.toFloat() / 0.3048;
        }
        return meters;
    }
}

// Battery charge in percent; the icon shows charging, an alert at 5 % and
// below, the empty level icon up to 10 %, and above that the other levels
// in equal steps. The icon is red up to 10 %, yellow up to 50 %, green above.
class BatteryWidget extends ComplicationWidget {
    private const ALERT_UP_TO = 5;
    private const EMPTY_UP_TO = 10;
    private const YELLOW_UP_TO = 50;

    // Level icons from empty to full (as many as icons/icons.tsv lists).
    private var _levelIcons as Array<BitmapResource>;
    private var _chargingIcon as BitmapResource;
    private var _alertIcon as BitmapResource;

    function initialize(levelIcons as Array<BitmapResource>, chargingIcon as BitmapResource,
                        alertIcon as BitmapResource) {
        ComplicationWidget.initialize(levelIcons[levelIcons.size() - 1], null, Complications.COMPLICATION_TYPE_BATTERY,
                                      "%");
        _levelIcons = levelIcons;
        _chargingIcon = chargingIcon;
        _alertIcon = alertIcon;
    }

    // Above EMPTY_UP_TO, the levels after the empty one split the rest up to
    // 100 % evenly (8 icons: 11-23 % level 1, ..., 89-100 % full).
    function icon() as BitmapResource {
        var charge = _value;
        if (System.getSystemStats().charging) {
            return _chargingIcon;
        } else if (!(charge instanceof Number)) {
            return _icon;
        } else if (charge <= ALERT_UP_TO) {
            return _alertIcon;
        } else if (charge <= EMPTY_UP_TO) {
            return _levelIcons[0];
        }
        var last = _levelIcons.size() - 1;
        var index = 1 + (charge - EMPTY_UP_TO - 1) * last / (100 - EMPTY_UP_TO);
        return _levelIcons[index > last ? last : index];
    }

    function iconColor() as ColorType? {
        var charge = _value;
        if (!(charge instanceof Number)) {
            return null;
        } else if (charge <= EMPTY_UP_TO) {
            return Graphics.COLOR_RED;
        } else if (charge > YELLOW_UP_TO) {
            return Graphics.COLOR_GREEN;
        }
        return Graphics.COLOR_YELLOW;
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

// The current weather: an icon for the condition (by day or by night, see
// icons/weather.tsv) and the temperature in the watch's unit. Four
// complications: the condition, the temperature, and sunrise and sunset to
// tell day from night. Only the icon shown is loaded; a new one when the
// condition or day/night changes. A long press opens the weather.
class WeatherWidget extends Widget {
    private var _condition as Complications.Id;
    private var _temperature as Complications.Id;
    private var _sunrise as Complications.Id;
    private var _sunset as Complications.Id;
    // The complications' last values (null until known).
    private var _values as Array<Complications.Value or Null> = [null, null, null, null];
    // The loaded icon's condition, times 2, plus 1 by night; -1 for none.
    private var _iconKey as Number = -1;

    function initialize() {
        Widget.initialize(WatchUi.loadResource(Rez.Drawables.WeatherNa) as BitmapResource, null);
        _condition = new Complications.Id(Complications.COMPLICATION_TYPE_CURRENT_WEATHER);
        _temperature = new Complications.Id(Complications.COMPLICATION_TYPE_CURRENT_TEMPERATURE);
        _sunrise = new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE);
        _sunset = new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET);
        var ids = ids();
        for (var i = 0; i < ids.size(); i++) {
            try {
                _values[i] = Complications.getComplication(ids[i]).value;
                Complications.subscribeToUpdates(ids[i]);
            } catch (e) {
                // Not available on this watch: that value stays unknown.
                System.println("weather complication " + i + ": " + e.getErrorMessage());
            }
        }
    }

    private function ids() as Array<Complications.Id> {
        return [_condition, _temperature, _sunrise, _sunset];
    }

    function complication() as Complications.Id? {
        return _condition;
    }

    function update(id as Complications.Id) as Boolean {
        var ids = ids();
        for (var i = 0; i < ids.size(); i++) {
            if (ids[i].equals(id)) {
                _values[i] = Complications.getComplication(id).value;
                return true;
            }
        }
        return false;
    }

    // The known condition (Weather.CONDITION_*), or null.
    private function condition() as Number? {
        var condition = _values[0];
        return condition instanceof Number && condition >= 0 && condition < WeatherIcons.COLORS.size()
            ? condition : null;
    }

    // Night: before sunrise or after sunset (seconds since midnight); day if
    // either is unknown.
    private function isNight() as Boolean {
        var sunrise = _values[2];
        var sunset = _values[3];
        if (!(sunrise instanceof Number) || !(sunset instanceof Number)) {
            return false;
        }
        var clock = System.getClockTime();
        var now = clock.hour * 3600 + clock.min * 60 + clock.sec;
        return now < sunrise || now >= sunset;
    }

    function icon() as BitmapResource {
        var condition = condition();
        if (condition == null) {
            return _icon;
        }
        var night = isNight();
        var key = condition * 2 + (night ? 1 : 0);
        if (key != _iconKey) {
            var ids = night ? WeatherIcons.night() : WeatherIcons.day();
            _icon = WatchUi.loadResource(ids[condition]) as BitmapResource;
            _iconKey = key;
        }
        return _icon;
    }

    function iconColor() as ColorType? {
        var condition = condition();
        return condition != null ? WeatherIcons.COLORS[condition] : null;
    }

    // The temperature (sent in degrees Celsius) in the watch's unit, e.g. "12°".
    function text() as String {
        var celsius = _values[1];
        if (!(celsius instanceof Number || celsius instanceof Float)) {
            return "--";
        }
        var degrees = celsius.toFloat();
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            degrees = degrees * 9 / 5 + 32;
        }
        return Math.round(degrees).toNumber().format("%d") + "°";
    }
}
