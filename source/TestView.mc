import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Weekly grip test on the dynamometer: right, left, right, left, right, left (hands rest in turn).
// The number starts at that hand's last best. UP/DOWN = 1 lb, hold UP = step 1 <-> 10. START logs.
class TestView extends WatchUi.View {

    var tryIdx as Number = 0;            // 0..5
    var value as Number = 0;
    var bigStep as Boolean = false;
    var right as Array<Number> = [] as Array<Number>;
    var left as Array<Number> = [] as Array<Number>;

    function initialize() {
        View.initialize();
        value = start(0);
    }

    function handIdx() as Number { return tryIdx % 2; }      // 0 right, 1 left

    function start(h as Number) as Number {
        var mine = h == 0 ? right : left;
        if (mine.size() > 0) { return mine[mine.size() - 1]; }
        var last = Session.count(h == 0 ? "gR" : "gL");
        return last > 0 ? last : 100;
    }

    function finished() as Boolean { return tryIdx >= Moves.TEST_TRIES * 2; }

    function log() as Void {
        if (finished()) { return; }
        session().testSqueeze(handIdx(), value, tryIdx / 2 + 1);
        (handIdx() == 0 ? right : left).add(value);
        tryIdx += 1;
        if (finished()) {
            session().saveTest(right, left);
            Buzz.done();
        } else {
            value = start(handIdx());
            Buzz.short();
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Ui.clear(dc);
        Ui.center(dc, 100, Graphics.FONT_SMALL, "Grip Test", Ui.WHITE);
        if (finished()) {
            // gPR / gPL hold the test before this one
            Ui.center(dc, 55, Graphics.FONT_XTINY, "BEST OF " + Moves.TEST_TRIES, Ui.GREEN);
            Ui.center(dc, 175, Graphics.FONT_MEDIUM, "R  " + Moves.trend(Moves.best(right), Session.count("gPR")), Ui.WHITE);
            Ui.center(dc, 230, Graphics.FONT_MEDIUM, "L  " + Moves.trend(Moves.best(left), Session.count("gPL")), Ui.WHITE);
            Ui.center(dc, 280, Graphics.FONT_XTINY, "lb  ·  next test in " + Moves.TEST_DAYS + " days", Ui.GREY);
            Ui.center(dc, 328, Graphics.FONT_XTINY, "START  back to the list", Ui.GREY);
            return;
        }
        var hand = handIdx() == 0 ? "RIGHT" : "LEFT";
        Ui.center(dc, 55, Graphics.FONT_XTINY, hand + "  ·  TRY " + (tryIdx / 2 + 1) + " OF " + Moves.TEST_TRIES, Ui.ORANGE);
        Ui.dots(dc, 145, Moves.TEST_TRIES * 2, tryIdx, null);
        Ui.center(dc, 205, Graphics.FONT_NUMBER_HOT, value.toString(), Ui.WHITE);
        Ui.center(dc, 270, Graphics.FONT_SMALL, "lb", Ui.WHITE);
        Ui.center(dc, 300, Graphics.FONT_XTINY, "Squeeze, then set the number", Ui.GREY);
        Ui.center(dc, 328, Graphics.FONT_XTINY, "START log · hold UP step " + (bigStep ? "1" : "10"), Ui.GREY);
    }
}

class TestDelegate extends WatchUi.BehaviorDelegate {

    private var _v as TestView;

    function initialize(v as TestView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        if (_v.finished()) { WatchUi.popView(WatchUi.SLIDE_RIGHT); return true; }
        _v.log();
        return true;
    }

    function onPreviousPage() as Boolean { return step(1); }
    function onNextPage() as Boolean { return step(-1); }

    function step(d as Number) as Boolean {
        if (_v.finished()) { return true; }
        var v = _v.value + d * (_v.bigStep ? 10 : 1);
        _v.value = v < 0 ? 0 : (v > 265 ? 265 : v);
        WatchUi.requestUpdate();
        return true;
    }

    function onMenu() as Boolean {
        _v.bigStep = !_v.bigStep;
        WatchUi.requestUpdate();
        return true;
    }
}
