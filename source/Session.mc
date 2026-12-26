import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Time;

// Storage keys: r<i> target reps (seconds), w<i> lb, d<i> epoch day the move was finished,
// last<s> last move used in section s (+1), gR / gL last grip test best, gPR / gPL the test before,
// gDay epoch day of the last test.
class Session {

    // set_kind values in the FIT file (same field names as Iron Coach, so the nightly reads both):
    const KIND_SET = 20;     // exercise = Moves index, set_weight = lb, set_reps = reps, hold_s for holds
    const KIND_TEST = 21;    // grip test squeeze: exercise 0 right / 1 left, set_weight = lb, set_reps = try
    const MODE = 20;         // session_mode for Forge (was "Bonus" until 12-23)

    private var _s as ActivityRecording.Session? = null;
    private var _fWeight as FitContributor.Field? = null;
    private var _fReps as FitContributor.Field? = null;
    private var _fKind as FitContributor.Field? = null;
    private var _fCount as FitContributor.Field? = null;
    private var _fEx as FitContributor.Field? = null;
    private var _fHold as FitContributor.Field? = null;
    private var _fMode as FitContributor.Field? = null;
    var sets as Number = 0;          // entries logged this session

    // ---- the move being done ----
    var idx as Number = -1;
    var entry as Number = 0;         // entries logged for this move (per-hand moves: R, L, R, L...)
    var reps as Number = 0;          // reps (seconds) for the next entry, UP/DOWN changes it
    var lb as Number = 0;
    private var _target as Number = 0;
    private var _allHit as Boolean = true;
    private var _fewest as Number = 999;
    var nextText as String = "";     // shown on the Done screen

    function initialize() {}

    static function count(key as String) as Number {
        var v = Application.Storage.getValue(key);
        return (v instanceof Number) ? v : 0;
    }

    static function today() as Number {
        var off = System.getClockTime().timeZoneOffset;
        return (Time.now().value() + off) / 86400;
    }

    function targetReps(i as Number) as Number {
        var v = Application.Storage.getValue("r" + i);
        return (v instanceof Number) ? v : Moves.startReps(i);
    }

    function weight(i as Number) as Number {
        var v = Application.Storage.getValue("w" + i);
        return (v instanceof Number) ? v : Moves.startLb(i);
    }

    function doneToday(i as Number) as Boolean {
        return count("d" + i) == today();
    }

    function lastIn(sec as Number) as Number {
        return count("last" + sec) - 1;
    }

    // "3x5 @ 95 lb", "3x5 each hand", "3x20 sec".
    function recipe(i as Number) as String {
        var p = Moves.pattern(i);
        var s = Moves.SETS + "x" + targetReps(i);
        if (p == Moves.CHAL) {
            var best = count("cb" + i);
            var kind = Moves.chKind(i);
            var head = kind == Moves.CH_EMOM ? "35 min EMOM"
                : (best > 0 ? (kind == Moves.CH_TIME ? "Best round " : "Best ") + Moves.clock(best)
                    : Moves.chRounds(i) + " rounds for time");
            return head;
        }
        if (p == Moves.HAND) { return s + " each hand"; }
        if (p == Moves.RAMP) { return s + " each side @ " + weight(i) + " lb"; }
        if (p == Moves.HOLD) { return s + " sec"; }
        if (p == Moves.ROLL) { return s + " rolls @ " + weight(i) + " lb"; }
        if (p == Moves.HEAVY) { return s + " @ " + weight(i) + " lb"; }
        return s + " reps";
    }

    function begin(i as Number) as Void {
        idx = i;
        entry = 0;
        _target = targetReps(i);
        reps = _target;
        lb = weight(i);
        _allHit = true;
        _fewest = 999;
        nextText = "";
        Application.Storage.setValue("last" + Moves.section(i), i + 1);
    }

    function setNo() as Number {
        return Moves.sided(idx) ? entry / 2 + 1 : entry + 1;
    }

    function hand() as String {
        if (!Moves.sided(idx)) { return ""; }
        return entry % 2 == 0 ? "RIGHT" : "LEFT";
    }

    // This set's weight (ramp moves: base + 5 lb per set).
    function setLbNow() as Number {
        return Moves.setLb(idx, lb, setNo());
    }

    function finished() as Boolean {
        return idx >= 0 && entry >= Moves.entries(idx);
    }

    // Weight picked from the menu. Mid-move: this set and the rest use it. After DONE: it becomes
    // next time's weight (undoes an auto +5 lb you're not ready for).
    function setWeight(w as Number) as Void {
        if (w < Moves.STEP_LB) { w = Moves.STEP_LB; }
        Application.Storage.setValue("w" + idx, w);
        if (finished()) {
            nextText = "Next time: " + w + " lb";
        } else {
            lb = w;
        }
    }

    // Log one entry. Returns the rest in seconds before the next one (-1 = move finished).
    function logEntry() as Number {
        var hold = Moves.pattern(idx) == Moves.HOLD;
        record(Moves.weighted(idx) ? setLbNow() : 0, hold ? 0 : reps, KIND_SET, idx, hold ? reps : 0);
        if (reps < _target) { _allHit = false; }
        if (reps < _fewest) { _fewest = reps; }
        entry += 1;
        if (finished()) {
            var n = Moves.next(idx, _target, lb, _allHit, _fewest);
            Application.Storage.setValue("r" + idx, n[0]);
            Application.Storage.setValue("w" + idx, n[1]);
            Application.Storage.setValue("d" + idx, today());
            nextText = n[0] != _target ? "Next time: " + n[0] + " " + Moves.unit(idx)
                : (Moves.weighted(idx) ? "Next time: same, " + lb + " lb" : "Same target next time");
            return -1;
        }
        // a hold keeps its target each set; reps carry what you just did
        if (hold) { reps = _target; }
        return Moves.restAfter(idx, entry - 1);
    }

    // Grip test: save the best of each hand once all tries are in.
    function saveTest(right as Array<Number>, left as Array<Number>) as Void {
        var r = Moves.best(right);
        var l = Moves.best(left);
        Application.Storage.setValue("gPR", count("gR"));
        Application.Storage.setValue("gPL", count("gL"));
        Application.Storage.setValue("gR", r);
        Application.Storage.setValue("gL", l);
        Application.Storage.setValue("gDay", today());
        Application.Storage.setValue("d" + 17, today());
    }

    // KB challenge: one move of a round done (reps @ the challenge kettlebell).
    // timed (EMOM) moves log seconds worked in hold_s instead of reps. Each move has its own weight (w<m>).
    function challengeMove(m as Number, secs as Number) as Void {
        record(Moves.weighted(m) ? weight(m) : 0, secs > 0 ? 0 : Moves.startReps(m), KIND_SET, m, secs);
    }

    // A round finished: logged under the challenge (set_reps = round, hold_s = seconds).
    function challengeRound(round as Number, secs as Number) as Void {
        record(lb, round, KIND_SET, idx, secs);
        Application.Storage.setValue("d" + idx, today());
    }

    // Keep the best (lowest) time: best round for challenge 1, best total for circuits.
    function challengeBest(secs as Number) as Void {
        var best = count("cb" + idx);
        if (best <= 0 || secs < best) { Application.Storage.setValue("cb" + idx, secs); }
    }

    function testSqueeze(handIdx as Number, lbs as Number, tryNo as Number) as Void {
        record(lbs, tryNo, KIND_TEST, handIdx, 0);
    }

    // ---- recording ----

    function isRecording() as Boolean { return _s != null; }

    function record(w as Number, r as Number, kind as Number, ex as Number, hold as Number) as Void {
        ensureRecording();
        (_fEx as FitContributor.Field).setData(ex);
        (_fHold as FitContributor.Field).setData(hold);
        (_fWeight as FitContributor.Field).setData(w);
        (_fReps as FitContributor.Field).setData(r);
        (_fKind as FitContributor.Field).setData(kind);
        sets += 1;
        (_fCount as FitContributor.Field).setData(sets);
    }

    function ensureRecording() as Void {
        if (_s != null) { return; }
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        var s = ActivityRecording.createSession({
            :name => "Forge",
            :sport => Activity.SPORT_TRAINING,
            :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
        });
        // Per-second record fields, like Iron Coach (laps make Connect read "Lap 1" aloud).
        var rec = { :mesgType => FitContributor.MESG_TYPE_RECORD };
        _fWeight = s.createField("set_weight", 0, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "lb" });
        _fReps = s.createField("set_reps", 1, FitContributor.DATA_TYPE_UINT8, rec);
        _fKind = s.createField("set_kind", 2, FitContributor.DATA_TYPE_UINT8, rec);
        _fCount = s.createField("set_count", 7, FitContributor.DATA_TYPE_UINT16, rec);
        _fEx = s.createField("exercise", 8, FitContributor.DATA_TYPE_UINT8, rec);
        _fHold = s.createField("hold_s", 9, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "s" });
        _fMode = s.createField("session_mode", 10, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION });
        s.start();
        _s = s;
    }

    function save() as Void {
        if (_s == null) { return; }
        (_fMode as FitContributor.Field).setData(MODE);
        var s = _s as ActivityRecording.Session;
        s.stop();
        s.save();
        _s = null;
    }

    function discard() as Void {
        if (_s == null) { return; }
        var s = _s as ActivityRecording.Session;
        s.stop();
        s.discard();
        _s = null;
    }
}
