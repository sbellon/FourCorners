import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Touch input on the face: a long press (touch and hold) on a widget opens the
// watch's app for its complication (heart rate, steps, ...). Presses elsewhere
// are left to the watch.
class WatchFaceInput extends WatchUi.WatchFaceDelegate {
    private var _view as WatchFaceView;

    function initialize(view as WatchFaceView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Boolean {
        var point = clickEvent.getCoordinates();
        var id = _view.complicationAt(point[0], point[1]);
        if (id == null) {
            return false;
        }
        try {
            Complications.exitTo(id);
        } catch (e) {
            // No app behind this complication: leave the press to the watch.
            System.println("exitTo " + id.getType() + ": " + e.getErrorMessage());
            return false;
        }
        return true;
    }
}
