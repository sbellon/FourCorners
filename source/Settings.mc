import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// The face's settings: which widget each corner shows (a WidgetCatalog kind),
// and switches for colored icons and bold hours. They are app properties
// (defaults in resources/settings/properties.xml), changed on the watch with
// the menu below, which the watch offers in its watch-face menu.
module Settings {
    // The corners, top row first, left before right (WatchFaceView places
    // the widgets by their index here): property ID and menu label.
    function corners() as Array<[String, ResourceId]> {
        return [
            ["TopLeft", Rez.Strings.TopLeft],
            ["TopRight", Rez.Strings.TopRight],
            ["BottomLeft", Rez.Strings.BottomLeft],
            ["BottomRight", Rez.Strings.BottomRight],
        ] as Array<[String, ResourceId]>;
    }

    // The switches in menu order: property ID and menu label.
    function switches() as Array<[String, ResourceId]> {
        return [
            ["ColorIcons", Rez.Strings.ColorIcons],
            ["BoldHours", Rez.Strings.BoldHours],
        ] as Array<[String, ResourceId]>;
    }

    // The widget kind stored for a corner property.
    function widgetKind(id as String) as Number {
        var kind = Properties.getValue(id);
        return kind instanceof Number ? kind : WidgetCatalog.OFF;
    }

    function isEnabled(id as String) as Boolean {
        return Properties.getValue(id) != false;
    }

    // Lets the running face pick up a changed setting.
    function changed() as Void {
        (Application.getApp() as WatchFaceApp).onSettingsChanged();
    }
}

class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => Rez.Strings.SettingsTitle});
        // One entry per corner, its current widget below; selecting it opens
        // the WidgetPicker.
        var corners = Settings.corners();
        for (var i = 0; i < corners.size(); i++) {
            var id = corners[i][0];
            addItem(new WatchUi.MenuItem(corners[i][1], WidgetCatalog.label(Settings.widgetKind(id)), id, null));
        }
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

    // A switch was toggled: store it. A corner was selected: open its picker.
    function onSelect(item as MenuItem) as Void {
        var id = item.getId() as String;
        if (item instanceof WatchUi.ToggleMenuItem) {
            Properties.setValue(id, item.isEnabled());
            Settings.changed();
            return;
        }
        var corners = Settings.corners();
        for (var i = 0; i < corners.size(); i++) {
            if (corners[i][0].equals(id)) {
                WatchUi.pushView(new WidgetPicker(corners[i][1], Settings.widgetKind(id)),
                                 new WidgetPickerDelegate(item), WatchUi.SLIDE_LEFT);
                return;
            }
        }
    }
}

// The list of widgets for one corner: "Off" and the WidgetCatalog kinds, the
// current one focused. Item IDs are the kinds.
class WidgetPicker extends WatchUi.Menu2 {
    function initialize(title as ResourceId, current as Number) {
        Menu2.initialize({:title => title});
        addItem(new WatchUi.MenuItem(Rez.Strings.Off, null, WidgetCatalog.OFF, null));
        var kinds = WidgetCatalog.kinds();
        for (var i = 0; i < kinds.size(); i++) {
            addItem(new WatchUi.MenuItem(kinds[i][1], null, kinds[i][0], null));
            if (kinds[i][0] == current) {
                setFocus(i + 1);
            }
        }
    }
}

class WidgetPickerDelegate extends WatchUi.Menu2InputDelegate {
    // The corner's entry in the settings menu.
    private var _corner as MenuItem;

    function initialize(corner as MenuItem) {
        Menu2InputDelegate.initialize();
        _corner = corner;
    }

    // Stores the choice, shows it in the settings menu and goes back there.
    function onSelect(item as MenuItem) as Void {
        var kind = item.getId() as Number;
        Properties.setValue(_corner.getId() as String, kind);
        _corner.setSubLabel(WidgetCatalog.label(kind));
        Settings.changed();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
