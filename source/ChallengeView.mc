import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

module Ch {
    const READY = 0;   // round waiting for START
    const GO = 1;      // a move in progress
    const REST = 2;    // rest countdown before the next move (circuit / EMOM)
    const DONE = 3;
}

// One screen for every KB challenge (Moves.chKind):
//  for time  - START starts the round clock, START after each move, round 2 starts on START (no rest)
//  circuit   - START after each move, rest countdown (START skips), next move starts on its own
//  EMOM      - work countdown, rest countdown, next move: all on their own (START skips ahead)
class ChallengeView extends WatchUi.View {

    var state as Number = Ch.READY;
    var round as Number = 0;      // 0-based
    var k as Number = 0;          // move in the round
    var left as Number = 0;       // countdown seconds (EMOM work, rests)
    var times as Array<Number>;
    private var _c as Number;
    private var _moves as Array<Number>;
    private var _kind as Number;
    private var _t0 as Number = 0;       // round start
    private var _start as Number = 0;    // challenge start
    private var _timer as Timer.Timer? = null;
    private var _clip as Clip = new Clip();

    function initialize() {
        View.initialize();
        _c = session().idx;
        _moves = Moves.chMoves(_c);
        _kind = Moves.chKind(_c);
        times = [] as Array<Number>;
        for (var i = 0; i < Moves.chRounds(_c); i++) { times.add(0); }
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

    function now() as Number { return System.getTimer(); }
    function elapsed() as Number { return (now() - _t0) / 1000; }
    function move() as Number { return _moves[k] as Number; }

    function tick() as Void {
        if (state == Ch.GO && _kind == Moves.CH_EMOM) {
            left -= 1;
            if (left == Moves.chWork(_c) / 2 && Moves.cue(move()).find("each leg") != null) { Buzz.short(); }   // switch legs
            if (left <= 0) { finishMove(Moves.chWork(_c)); return; }
        } else if (state == Ch.REST) {
            left -= 1;
            if (left <= 0) { nextMove(); return; }
        }
        WatchUi.requestUpdate();
    }

    function press() as Void {
        if (state == Ch.DONE) { WatchUi.popView(WatchUi.SLIDE_RIGHT); return; }
        if (state == Ch.REST) { nextMove(); return; }
        if (state == Ch.READY) {
            session().ensureRecording();
            _t0 = now();
            if (round == 0) { _start = _t0; }
            k = 0;
            begin();
            startTimer();
            Buzz.short();
            WatchUi.requestUpdate();
            return;
        }
        finishMove(_kind == Moves.CH_EMOM ? Moves.chWork(_c) - left : 0);   // GO: move done (EMOM: ended early)
    }

    function begin() as Void {
        state = Ch.GO;
        if (_kind == Moves.CH_EMOM) { left = Moves.chWork(_c); }
    }

    // After a rest: the next move (a new round starts its clock when the last move rolled over).
    function nextMove() as Void {
        if (k == 0) { _t0 = now(); }
        begin();
        Buzz.short();
        WatchUi.requestUpdate();
    }

    function finishMove(secs as Number) as Void {
        var b = session();
        b.challengeMove(move(), secs);
        k += 1;
        var roundDone = k >= _moves.size();
        if (roundDone) {
            times[round] = elapsed();
            b.challengeRound(round + 1, times[round]);
            round += 1;
            k = 0;
        }
        if (round >= times.size()) { finish(); return; }
        if (_kind == Moves.CH_TIME) {
            Buzz.short();
            if (roundDone) { state = Ch.READY; stopTimer(); Buzz.done(); }
        } else {
            state = Ch.REST;
            left = Moves.chRest(_c);
            Buzz.short();
        }
        WatchUi.requestUpdate();
    }

    function finish() as Void {
        var b = session();
        state = Ch.DONE;
        stopTimer();
        _clip.stop();
        if (_kind == Moves.CH_TIME) {
            var best = times[0];
            for (var i = 1; i < times.size(); i++) { if (times[i] < best) { best = times[i]; } }
            b.challengeBest(best);
        } else if (_kind == Moves.CH_CIRCUIT) {
            b.challengeBest((now() - _start) / 1000);
        }
        Buzz.done();
        WatchUi.requestUpdate();
    }

    function fit(dc as Graphics.Dc, y as Number, s as String, color as Number) as Void {
        var f = Graphics.FONT_SMALL;
        if (dc.getTextWidthInPixels(s, f) > 290) { f = Graphics.FONT_TINY; }
        if (dc.getTextWidthInPixels(s, f) > 290) { f = Graphics.FONT_XTINY; }
        Ui.center(dc, y, f, s, color);
    }

    function total() as Number {
        var t = 0;
        for (var i = 0; i < times.size(); i++) { t += times[i]; }
        return t;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Ui.clear(dc);
        var n = _moves.size();
        var rounds = times.size();
        if (state == Ch.DONE) {
            Ui.center(dc, 60, Graphics.FONT_XTINY, Moves.name(_c).toUpper() + "  ·  DONE", Ui.GREEN);
            var best = Session.count("cb" + _c);
            if (_kind == Moves.CH_TIME) {
                Ui.center(dc, 120, Graphics.FONT_SMALL, "Round 1  " + Moves.clock(times[0]), Ui.WHITE);
                Ui.center(dc, 165, Graphics.FONT_SMALL, "Round 2  " + Moves.clock(times[1]), Ui.WHITE);
                Ui.center(dc, 215, Graphics.FONT_XTINY, Moves.beat(times[0], times[1]), times[1] < times[0] ? Ui.GREEN : Ui.ORANGE);
                Ui.center(dc, 252, Graphics.FONT_XTINY, "Best round " + Moves.clock(best), Ui.GREY);
            } else {
                var line = "";
                for (var i = 0; i < rounds; i++) { line += (i > 0 ? "  " : "") + Moves.clock(times[i]); }
                Ui.center(dc, 120, Graphics.FONT_SMALL, rounds + " rounds", Ui.WHITE);
                Ui.center(dc, 165, Graphics.FONT_XTINY, line, Ui.WHITE);
                Ui.center(dc, 210, Graphics.FONT_SMALL, "Total " + Moves.clock(total()), Ui.GREEN);
                if (_kind == Moves.CH_CIRCUIT) { Ui.center(dc, 252, Graphics.FONT_XTINY, "Best " + Moves.clock(best), Ui.GREY); }
            }
            Ui.center(dc, 328, Graphics.FONT_XTINY, "START  back to the list", Ui.GREY);
            return;
        }
        var m = move();
        var frames = Media.frames(m);
        var top;
        if (state == Ch.REST) {
            top = "REST " + Moves.clock(left) + "  ·  NEXT " + (k + 1) + "/" + n;
        } else if (state == Ch.GO) {
            top = "R" + (round + 1) + "  ·  " + (_kind == Moves.CH_EMOM ? Moves.clock(left) + " LEFT" : Moves.clock(elapsed()))
                + "  ·  " + (k + 1) + "/" + n;
        } else {
            top = "ROUND " + (round + 1) + " OF " + rounds
                + (round > 0 && _kind == Moves.CH_TIME ? "  ·  BEAT " + Moves.clock(times[0]) : "");
        }
        Ui.center(dc, 30, Graphics.FONT_XTINY, top, state == Ch.REST ? Ui.GREEN : Ui.ORANGE);
        if (frames != null) {
            _clip.draw(dc, frames as Array<ResourceId>, m, 105, 44);
        }
        fit(dc, 300, Moves.name(m), Ui.WHITE);
        var amt = Moves.cue(m) + (Moves.weighted(m) ? " @ " + session().weight(m) + " lb" : "");
        Ui.center(dc, 326, Graphics.FONT_XTINY, amt, Ui.ORANGE);
        var hint = "START  done";
        if (state == Ch.READY) { hint = "START go · hold UP lb"; }
        else if (state == Ch.REST) { hint = "START  skip rest"; }
        else if (_kind == Moves.CH_EMOM) { hint = "START  skip ahead"; }
        Ui.center(dc, 350, Graphics.FONT_XTINY, hint, Ui.GREY);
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

    // Hold UP any time: this move's weight (during a rest: the next move's). Kept for next time.
    function onMenu() as Boolean {
        if (_v.state == Ch.DONE) { return true; }
        var mv = _v.move();
        if (!Moves.weighted(mv)) { return true; }
        var cur = session().weight(mv);
        var ws = Moves.weightChoices(cur);
        var focus = 0;
        var m = new WatchUi.Menu2({ :title => Moves.name(mv) });
        for (var i = 0; i < ws.size(); i++) {
            var w = ws[i];
            if (w == cur) { focus = i; }
            m.addItem(new WatchUi.MenuItem(w + " lb", w == cur ? "current" : null, w, null));
        }
        m.setFocus(focus);
        WatchUi.pushView(m, new MoveWeightDelegate(mv), WatchUi.SLIDE_UP);
        return true;
    }

    function onBack() as Boolean {
        _v.stopTimer();
        _v.onHide();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

// Weight for one challenge move (Storage w<move>); the timers keep running underneath.
class MoveWeightDelegate extends WatchUi.Menu2InputDelegate {

    private var _m as Number;

    function initialize(m as Number) {
        Menu2InputDelegate.initialize();
        _m = m;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Application.Storage.setValue("w" + _m, item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
