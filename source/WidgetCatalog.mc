import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// All widgets a corner can show. Each kind has a number, stored in the corner
// settings (resources/settings/properties.xml), so never renumber or reuse
// one; OFF leaves the corner empty.
//
// To add a widget: a new number below, an entry in kinds() and a case in
// create(), plus its label in the strings (English and German).
module WidgetCatalog {
    enum {
        OFF = 0,
        BATTERY = 1,
        DATE = 2,
        HEART_RATE = 3,
        STEPS = 4,
        NOTIFICATIONS = 5,
        WEATHER = 6,
        CALORIES = 7,
        FLOORS = 8,
        PULSE_OX = 9,
        RESPIRATION = 10,
        ALTITUDE = 11,
        STRESS = 12,
        BODY_BATTERY = 13,
    }

    // The kinds in menu order (after "Off"): number and label.
    function kinds() as Array<[Number, ResourceId]> {
        return [
            [BATTERY, Rez.Strings.Battery],
            [DATE, Rez.Strings.Date],
            [HEART_RATE, Rez.Strings.HeartRate],
            [STEPS, Rez.Strings.Steps],
            [NOTIFICATIONS, Rez.Strings.Notifications],
            [WEATHER, Rez.Strings.Weather],
            [CALORIES, Rez.Strings.Calories],
            [FLOORS, Rez.Strings.Floors],
            [PULSE_OX, Rez.Strings.PulseOx],
            [RESPIRATION, Rez.Strings.Respiration],
            [ALTITUDE, Rez.Strings.Altitude],
            [STRESS, Rez.Strings.Stress],
            [BODY_BATTERY, Rez.Strings.BodyBattery],
        ] as Array<[Number, ResourceId]>;
    }

    // The menu label of a kind ("Off" for OFF and unknown numbers).
    function label(kind as Number) as ResourceId {
        var kinds = kinds();
        for (var i = 0; i < kinds.size(); i++) {
            if (kinds[i][0] == kind) {
                return kinds[i][1];
            }
        }
        return Rez.Strings.Off;
    }

    // A new widget of the kind, with its icons loaded; null for OFF and for
    // unknown numbers (e.g. a stored kind that was removed).
    function create(kind as Number) as Widget? {
        switch (kind) {
            case BATTERY: {
                // As many levels as the icon set has (Lucide 4, Tabler/Phosphor 5, Material 8).
                var ids = IconSet.batteryIcons();
                var levels = [] as Array<BitmapResource>;
                for (var i = 0; i < ids.size(); i++) {
                    levels.add(loadIcon(ids[i]));
                }
                return new BatteryWidget(levels, loadIcon(Rez.Drawables.BatteryChargingIcon),
                                         loadIcon(Rez.Drawables.BatteryAlertIcon));
            }
            case DATE:
                return new DateWidget(loadIcon(Rez.Drawables.CalendarIcon), Graphics.COLOR_BLUE);
            case HEART_RATE:
                return new ComplicationWidget(loadIcon(Rez.Drawables.HeartIcon), Graphics.COLOR_RED,
                                              Complications.COMPLICATION_TYPE_HEART_RATE, "");
            case STEPS:
                return new ComplicationWidget(loadIcon(Rez.Drawables.StepsIcon), Graphics.COLOR_PURPLE,
                                              Complications.COMPLICATION_TYPE_STEPS, "");
            case NOTIFICATIONS:
                return new ComplicationWidget(loadIcon(Rez.Drawables.NotificationsIcon), Graphics.COLOR_ORANGE,
                                              Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT, "");
            case WEATHER:
                return new WeatherWidget();
            case CALORIES:
                return new ComplicationWidget(loadIcon(Rez.Drawables.CaloriesIcon), Graphics.COLOR_YELLOW,
                                              Complications.COMPLICATION_TYPE_CALORIES, "");
            case FLOORS:
                return new ComplicationWidget(loadIcon(Rez.Drawables.FloorsIcon), 0xAAAA00,
                                              Complications.COMPLICATION_TYPE_FLOORS_CLIMBED, "");
            case PULSE_OX:
                return new ComplicationWidget(loadIcon(Rez.Drawables.PulseOxIcon), Graphics.COLOR_PINK,
                                              Complications.COMPLICATION_TYPE_PULSE_OX, "%");
            case RESPIRATION:
                return new ComplicationWidget(loadIcon(Rez.Drawables.RespirationIcon), 0x55FFFF,
                                              Complications.COMPLICATION_TYPE_RESPIRATION_RATE, "");
            case ALTITUDE:
                return new AltitudeWidget(loadIcon(Rez.Drawables.AltitudeIcon), 0xAA5500);
            case STRESS:
                return new ComplicationWidget(loadIcon(Rez.Drawables.StressIcon), 0xFF8800,
                                              Complications.COMPLICATION_TYPE_STRESS, "");
            case BODY_BATTERY:
                return new ComplicationWidget(loadIcon(Rez.Drawables.BodyBatteryIcon), 0x00CC99,
                                              Complications.COMPLICATION_TYPE_BODY_BATTERY, "");
        }
        return null;
    }

    function loadIcon(id as ResourceId) as BitmapResource {
        return WatchUi.loadResource(id) as BitmapResource;
    }
}
