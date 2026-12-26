import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Plays a move's clip frames at 3 fps (same as Iron Coach). Keeps only the current frame in memory.
class Clip {

    private var _frame as Number = 0;
    private var _timer as Timer.Timer? = null;
    private var _bmp as WatchUi.BitmapResource? = null;
    private var _key as String = "";

    function initialize() {}

    function start() as Void {
        stop();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 333, true);
    }

    function stop() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
        _bmp = null;
        _key = "";
    }

    function tick() as Void {
        _frame += 1;
        WatchUi.requestUpdate();
    }

    // Tall 180x240 at x, y; a wide 240x180 clip is centered in the same 180x240 area.
    function draw(dc as Graphics.Dc, frames as Array<ResourceId>, m as Number, x as Number, y as Number) as Void {
        var f = _frame % frames.size();
        var key = m + "_" + f;
        if (!key.equals(_key)) {
            _bmp = null;
            _bmp = WatchUi.loadResource(frames[f]) as WatchUi.BitmapResource;
            _key = key;
        }
        var bmp = _bmp as WatchUi.BitmapResource;
        dc.drawBitmap(x + (180 - bmp.getWidth()) / 2, y + (240 - bmp.getHeight()) / 2, bmp);
    }
}
