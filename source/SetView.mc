import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Set screen states (a module: class constants can't be read from another class).
module St {
    const READY = 0;
    const REST = 1;
    const HOLDING = 2;
    const DONE = 3;
}

module Buzz {
    function short() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 400)] as Array<Attention.VibeProfile>);
        }
    }

    function done() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 300), new Attention.VibeProfile(0, 150),
                new Attention.VibeProfile(100, 300), new Attention.VibeProfile(0, 150),
                new Attention.VibeProfile(100, 600)] as Array<Attention.VibeProfile>);
        }
    }

    function clock(s as Number) as String {
        return (s / 60) + ":" + (s % 60).format("%02d");
    }
}

// One move, start to finish: "SET 2 OF 3", START logs, rest timer, buzz, ... "DONE".
// UP/DOWN = reps (seconds for a hold). Hold UP = weight (weighted moves). BACK = back to the list.
class SetView extends WatchUi.View {

    var state as Number = St.READY;
    var left as Number = 0;              // rest / hold seconds left
    private var _held as Number = 0;     // seconds held so far
    private var _timer as Timer.Timer? = null;
    private var _clip as Clip = new Clip();

    function initialize() {
        View.initialize();
    }

    // The weight menu covers this screen: the timer keeps running underneath.
    function onShow() as Void {
        if ((state == St.REST || state == St.HOLDING) && _timer == null) { startTimer(); }
        if (Media.frames(session().idx) != null) { _clip.start(); }
    }

    function onHide() as Void {
        _clip.stop();
    }

    function startTimer() as Void {
        stopTimer();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function stopTimer() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }

    function tick() as Void {
        if (state == St.HOLDING) {
            _held += 1;
            left -= 1;
            if (left <= 0) { Buzz.short(); endHold(); return; }
        } else if (state == St.REST) {
            left -= 1;
            if (left <= 0) { Buzz.short(); state = St.READY; stopTimer(); }
        }
        WatchUi.requestUpdate();
    }

    // START on the ready screen.
    function press() as Void {
        var b = session();
        if (state == St.DONE) { WatchUi.popView(WatchUi.SLIDE_RIGHT); return; }
        if (state == St.REST) { state = St.READY; stopTimer(); WatchUi.requestUpdate(); return; }   // skip rest
        if (state == St.HOLDING) { endHold(); return; }                                          // stopped early
        if (Moves.pattern(b.idx) == Moves.HOLD) {
            state = St.HOLDING;
            left = b.reps;
            _held = 0;
            b.ensureRecording();
            startTimer();
            WatchUi.requestUpdate();
            return;
        }
        after(b.logEntry());
    }

    function endHold() as Void {
        var b = session();
        stopTimer();
        var target = b.reps;
        b.reps = _held;
        var rest = b.logEntry();
        if (rest >= 0) { b.reps = target; }
        after(rest);
    }

    function after(rest as Number) as Void {
        if (rest < 0) {
            state = St.DONE;
            stopTimer();
            Buzz.done();
        } else if (rest == 0) {
            state = St.READY;      // straight to the other hand
            Buzz.short();
        } else {
            state = St.REST;
            left = rest;
            startTimer();
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var b = session();
        var i = b.idx;
        Ui.clear(dc);
        // The name is left off a clip screen: the clip sits where it would be (it's on the list already).
        if (!(state == St.READY && Media.frames(i) != null)) {
            var name = Moves.name(i);
            var f = dc.getTextWidthInPixels(name, Graphics.FONT_SMALL) > 290 ? Graphics.FONT_TINY : Graphics.FONT_SMALL;
            Ui.center(dc, 100, f, name, Ui.WHITE);
        }

        if (state == St.DONE) {
            Ui.center(dc, 55, Graphics.FONT_XTINY, Moves.SETS + " OF " + Moves.SETS + " SETS", Ui.GREEN);
            Ui.center(dc, 190, Graphics.FONT_LARGE, "DONE", Ui.GREEN);
            Ui.check(dc, 195, 245, true);
            Ui.center(dc, 295, Graphics.FONT_XTINY, b.nextText, Ui.WHITE);
            Ui.center(dc, 328, Graphics.FONT_XTINY, Moves.weighted(i) ? "START list · hold UP lb" : "START  back to the list", Ui.GREY);
            return;
        }

        var hand = b.hand();
        var top = "SET " + b.setNo() + " OF " + Moves.SETS + (hand.length() > 0 ? "  ·  " + hand : "");
        Ui.dots(dc, 145, Moves.SETS, b.setNo() - 1, null);

        if (state == St.REST) {
            Ui.center(dc, 55, Graphics.FONT_XTINY, "REST  ·  NEXT SET " + b.setNo() + (hand.length() > 0 ? " " + hand : ""), Ui.ORANGE);
            Ui.center(dc, 205, Graphics.FONT_NUMBER_HOT, Buzz.clock(left), Ui.ORANGE);
            Ui.center(dc, 270, Graphics.FONT_SMALL, b.reps + " " + Moves.unit(i) + weightText(), Ui.WHITE);
            Ui.center(dc, 328, Graphics.FONT_XTINY, "START  skip rest", Ui.GREY);
            return;
        }
        if (state == St.HOLDING) {
            Ui.center(dc, 55, Graphics.FONT_XTINY, top, Ui.ORANGE);
            Ui.center(dc, 205, Graphics.FONT_NUMBER_HOT, left.toString(), Ui.GREEN);
            Ui.center(dc, 270, Graphics.FONT_SMALL, "HOLD", Ui.GREEN);
            Ui.center(dc, 328, Graphics.FONT_XTINY, "START  let go early", Ui.GREY);
            return;
        }
        var hint = Moves.pattern(i) == Moves.HOLD ? "START  begin hold" : "START  log set";
        hint = Moves.weighted(i) ? "START log · hold UP lb" : hint;
        var frames = Media.frames(i);
        if (frames != null) {
            // Clip on top (the motion to copy), this set's reps and weight under it.
            Ui.center(dc, 30, Graphics.FONT_XTINY, top, Ui.ORANGE);
            _clip.draw(dc, frames as Array<ResourceId>, i, 105, 44);
            Ui.center(dc, 304, Graphics.FONT_SMALL, b.reps + " " + Moves.unit(i) + weightText(), Ui.WHITE);
            Ui.center(dc, 334, Graphics.FONT_XTINY, hint, Ui.GREY);
            return;
        }
        Ui.center(dc, 55, Graphics.FONT_XTINY, top, Ui.ORANGE);
        Ui.center(dc, 205, Graphics.FONT_NUMBER_HOT, b.reps.toString(), Ui.WHITE);
        Ui.center(dc, 270, Graphics.FONT_SMALL, Moves.unit(i) + weightText(), Ui.WHITE);
        Ui.center(dc, 300, Graphics.FONT_XTINY, Moves.cue(i), Ui.GREY);
        Ui.center(dc, 328, Graphics.FONT_XTINY, hint, Ui.GREY);
    }

    function weightText() as String {
        var b = session();
        return Moves.weighted(b.idx) ? " @ " + b.setLbNow() + " lb" : "";
    }
}

class SetDelegate extends WatchUi.BehaviorDelegate {

    private var _v as SetView;

    function initialize(v as SetView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        _v.press();
        return true;
    }

    function onPreviousPage() as Boolean { return step(1); }
    function onNextPage() as Boolean { return step(-1); }

    // Reps (or hold seconds) for the next entry. Works on the ready and rest screens.
    function step(d as Number) as Boolean {
        if (_v.state == St.HOLDING || _v.state == St.DONE) { return true; }
        var b = session();
        var by = Moves.pattern(b.idx) == Moves.HOLD ? d * Moves.HOLD_STEP : d;
        b.reps = b.reps + by < 1 ? 1 : b.reps + by;
        WatchUi.requestUpdate();
        return true;
    }

    // Hold UP: pick the weight from a list (5 lb steps), the current one already selected.
    // On the DONE screen it sets next time's weight instead.
    function onMenu() as Boolean {
        var b = session();
        if (!Moves.weighted(b.idx)) { return true; }
        var cur = b.weight(b.idx);       // after DONE this is next time's (already bumped) weight
        var ws = Moves.weightChoices(cur);
        var focus = 0;
        var title = _v.state == St.DONE ? "Next time lb" : "Weight lb";
        if (Moves.pattern(b.idx) == Moves.RAMP) { title = _v.state == St.DONE ? "Next set 1 lb" : "Set 1 lb"; }
        var m = new WatchUi.Menu2({ :title => title });
        for (var k = 0; k < ws.size(); k++) {
            var w = ws[k];
            if (w == cur) { focus = k; }
            m.addItem(new WatchUi.MenuItem(w + " lb", w == cur ? "current" : null, w, null));
        }
        m.setFocus(focus);
        WatchUi.pushView(m, new WeightDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

    function onBack() as Boolean {
        _v.stopTimer();
        _v.onHide();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

class WeightDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        session().setWeight(item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
