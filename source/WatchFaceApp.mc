import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class WatchFaceApp extends Application.AppBase {
    // Null while the app runs only for the settings menu.
    private var _view as WatchFaceView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = new WatchFaceView();
        _view = view;
        return [view, new WatchFaceInput(view)];
    }

    // The settings menu, offered by the watch in its watch-face menu.
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [new SettingsMenu(), new SettingsMenuDelegate()];
    }

    // Called by the settings menu (and by the system if settings come from elsewhere).
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.applySettings();
            WatchUi.requestUpdate();
        }
    }
}
