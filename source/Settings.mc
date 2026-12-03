import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// The face's settings: one switch per widget, one for colored icons and one
// for bold hours. They are app properties
// (defaults in resources/settings/properties.xml), changed on the watch with
// the menu below, which the watch offers in its watch-face menu.
module Settings {
    // The switches in menu order: property ID and menu label.
    function switches() as Array<[String, ResourceId]> {
        return [
            ["ShowDate", Rez.Strings.Date],
            ["ShowHeartRate", Rez.Strings.HeartRate],
            ["ShowSteps", Rez.Strings.Steps],
            ["ShowBattery", Rez.Strings.Battery],
            ["ColorIcons", Rez.Strings.ColorIcons],
            ["BoldHours", Rez.Strings.BoldHours],
        ] as Array<[String, ResourceId]>;
    }

    function isEnabled(id as String) as Boolean {
        return Properties.getValue(id) != false;
    }
}

class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => Rez.Strings.SettingsTitle});
        var switches = Settings.switches();
        for (var i = 0; i < switches.size(); i++) {
            var id = switches[i][0];
            addItem(new WatchUi.ToggleMenuItem(switches[i][1], null, id, Settings.isEnabled(id), null));
        }
        // Which build is installed (written by ./wf); selecting it does nothing.
        addItem(new WatchUi.MenuItem(Rez.Strings.Build, Rez.Strings.BuildVersion, "Build", null));
    }
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    // A switch was toggled: store it and let the face pick it up.
    function onSelect(item as MenuItem) as Void {
        if (item instanceof WatchUi.ToggleMenuItem) {
            Properties.setValue(item.getId() as String, item.isEnabled());
            (Application.getApp() as WatchFaceApp).onSettingsChanged();
        }
    }
}
