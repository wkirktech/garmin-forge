import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

module Ch {
    const READY = 0;   // round waiting for START
    const GO = 1;      // round clock running
    const REST = 2;    // 5 min between rounds
    const DONE = 3;
}

// A for-time circuit (KB Challenge 1): START starts the round clock, START after each move,
// then round 2 (no rest, START when ready), then both times and whether round 2 beat round 1.
class ChallengeView extends WatchUi.View {

    var state as Number = Ch.READY;
    var round as Number = 0;      // 0-based
    var k as Number = 0;          // move in the round
    var left as Number = 0;       // rest seconds
    var times as Array<Number> = [0, 0] as Array<Number>;
    private var _t0 as Number = 0;
    private var _timer as Timer.Timer? = null;
    private var _clip as Clip = new Clip();

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        if (state != Ch.DONE) { _clip.start(); }
        if ((state == Ch.GO || state == Ch.REST) && _timer == null) { startTimer(); }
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
        if (state == Ch.REST) {
            left -= 1;
            if (left <= 0) { Buzz.short(); state = Ch.READY; stopTimer(); }
        }
        WatchUi.requestUpdate();
    }

    function elapsed() as Number {
        return (System.getTimer() - _t0) / 1000;
    }

    function move() as Number {
        return Moves.CH1[k] as Number;
    }

    function press() as Void {
        var b = session();
        if (state == Ch.DONE) { WatchUi.popView(WatchUi.SLIDE_RIGHT); return; }
        if (state == Ch.REST) { state = Ch.READY; stopTimer(); WatchUi.requestUpdate(); return; }
        if (state == Ch.READY) {
            b.ensureRecording();
            _t0 = System.getTimer();
            state = Ch.GO;
            k = 0;
            startTimer();
            Buzz.short();
            WatchUi.requestUpdate();
            return;
        }
        // GO: this move is done
        b.challengeMove(move());
        k += 1;
        if (k < Moves.CH1.size()) { Buzz.short(); WatchUi.requestUpdate(); return; }
        var secs = elapsed();
        times[round] = secs;
        b.challengeRound(round + 1, secs);
        round += 1;
        k = 0;
        if (round >= Moves.CH_ROUNDS) {
            state = Ch.DONE;
            stopTimer();
            _clip.stop();
            Buzz.done();
        } else {
            state = Ch.READY;      // no rest period (user 12-26): round 2 starts on START
            stopTimer();
            Buzz.done();
        }
        WatchUi.requestUpdate();
    }

    function line(m as Number) as String {
        var b = session();
        return Moves.startReps(m) + " " + Moves.name(m) + (Moves.weighted(m) ? " @ " + b.lb : "");
    }

    function fit(dc as Graphics.Dc, y as Number, s as String, color as Number) as Void {
        var f = dc.getTextWidthInPixels(s, Graphics.FONT_SMALL) > 300 ? Graphics.FONT_TINY : Graphics.FONT_SMALL;
        if (f == Graphics.FONT_TINY && dc.getTextWidthInPixels(s, f) > 300) { f = Graphics.FONT_XTINY; }
        Ui.center(dc, y, f, s, color);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Ui.clear(dc);
        var n = Moves.CH1.size();
        if (state == Ch.DONE) {
            var best = Session.count("cb" + session().idx);
            Ui.center(dc, 70, Graphics.FONT_XTINY, "KB CHALLENGE 1  ·  DONE", Ui.GREEN);
            Ui.center(dc, 130, Graphics.FONT_SMALL, "Round 1  " + Moves.clock(times[0]), Ui.WHITE);
            Ui.center(dc, 175, Graphics.FONT_SMALL, "Round 2  " + Moves.clock(times[1]), Ui.WHITE);
            Ui.center(dc, 225, Graphics.FONT_XTINY, Moves.beat(times[0], times[1]), times[1] < times[0] ? Ui.GREEN : Ui.ORANGE);
            Ui.center(dc, 262, Graphics.FONT_XTINY, "Best round " + Moves.clock(best), Ui.GREY);
            Ui.center(dc, 328, Graphics.FONT_XTINY, "START  back to the list", Ui.GREY);
            return;
        }
        var m = move();
        var frames = Media.frames(m);
        var top = state == Ch.GO
            ? "R" + (round + 1) + "  ·  " + Moves.clock(elapsed()) + "  ·  " + (k + 1) + "/" + n
            : "ROUND " + (round + 1) + " OF " + Moves.CH_ROUNDS + (round > 0 ? "  ·  BEAT " + Moves.clock(times[0]) : "");
        Ui.center(dc, 30, Graphics.FONT_XTINY, top, Ui.ORANGE);
        if (frames != null) {
            _clip.draw(dc, frames as Array<ResourceId>, m, 105, 44);
        } else {
            Ui.center(dc, 165, Graphics.FONT_XTINY, Moves.cue(m), Ui.GREY);
        }
        fit(dc, 304, line(m), Ui.WHITE);
        var hint = state == Ch.READY ? "START  begin the clock" : "START  done";
        if (state == Ch.GO && k + 1 < n) { hint = "START done · next " + Moves.startReps(Moves.CH1[k + 1] as Number); }
        Ui.center(dc, 334, Graphics.FONT_XTINY, hint + (state == Ch.READY && round == 0 ? " · hold UP lb" : ""), Ui.GREY);
    }
}

class ChallengeDelegate extends WatchUi.BehaviorDelegate {

    private var _v as ChallengeView;

    function initialize(v as ChallengeView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        _v.press();
        return true;
    }

    // Hold UP: the challenge kettlebell (before the clock starts).
    function onMenu() as Boolean {
        if (_v.state != Ch.READY) { return true; }
        var b = session();
        var cur = b.weight(b.idx);
        var ws = Moves.weightChoices(cur);
        var focus = 0;
        var m = new WatchUi.Menu2({ :title => "Kettlebell lb" });
        for (var i = 0; i < ws.size(); i++) {
            var w = ws[i];
            if (w == cur) { focus = i; }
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
