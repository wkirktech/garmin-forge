import Toybox.Lang;
import Toybox.Test;

// Build with -t, run with monkeydo /t.

(:test)
function movesAreWellFormed(logger as Logger) as Boolean {
    var bad = 0;
    for (var i = 0; i < Moves.ALL.size(); i++) {
        var m = Moves.ALL[i] as Array;
        var ok = m.size() == 7 && ((Moves.section(i) >= 0 && Moves.section(i) < Moves.SECTIONS.size())
            || Moves.section(i) == Moves.HIDDEN);
        if (Moves.pattern(i) != Moves.TEST && Moves.pattern(i) != Moves.CHAL) { ok = ok && Moves.startReps(i) >= 1; }
        if (Moves.weighted(i)) { ok = ok && Moves.startLb(i) > 0; }
        if (!ok) { logger.debug("bad move " + i); bad += 1; }
    }
    return bad == 0 && Moves.name(17).equals("Grip Test") && Moves.pattern(17) == Moves.TEST;
}

(:test)
function heavyAddsWeightOnlyWhenAllHit(logger as Logger) as Boolean {
    var hit = Moves.next(0, 5, 90, true, 5);       // slant squat 3x5 @ 90, all hit: weight stays (user picks)
    var miss = Moves.next(0, 5, 90, false, 3);
    return hit[0] == 5 && hit[1] == 90 && miss[0] == 5 && miss[1] == 90;
}

(:test)
function repsGrowFromTheFewestDone(logger as Logger) as Boolean {
    var rope = Moves.next(20, 1, 0, true, 1);      // rope pull-ups 1,1,1 -> 2
    var pull = Moves.next(10, 5, 0, true, 7);      // pull-ups 7,7,8 vs 5 -> 8
    var low = Moves.next(10, 5, 0, false, 2);      // missed -> stays 5
    return rope[0] == 2 && pull[0] == 8 && low[0] == 5;
}

(:test)
function gripperCapsAtEight(logger as Logger) as Boolean {
    var a = Moves.next(18, 5, 0, true, 5);
    var b = Moves.next(18, 8, 0, true, 8);
    return a[0] == 6 && b[0] == 8 && Moves.entries(18) == 6
        && Moves.restAfter(18, 0) == 0 && Moves.restAfter(18, 1) == 60;
}

(:test)
function rollerAndHold(logger as Logger) as Boolean {
    var roll = Moves.next(19, 1, 10, true, 1);
    var hang = Moves.next(21, 20, 0, true, 20);
    return roll[0] == 1 && roll[1] == 10 && hang[0] == 25 && Moves.restAfter(0, 0) == 90;
}

(:test)
function sectionOrderPutsLastFirstAndTestOnTop(logger as Logger) as Boolean {
    var lower = Moves.order(0, 7);                 // pistol used last
    var grip = Moves.order(3, 19);                 // wrist roller used last
    var upper = Moves.order(1, 7);                 // last move is from another section: ignored
    return lower[0] == 7 && lower[1] == 0 && lower.size() == 13
        && grip[0] == 17 && grip[1] == 19 && grip.size() == 5
        && upper[0] == 10 && upper.size() == 10;
}

(:test)
function gripTrendAndDue(logger as Logger) as Boolean {
    return Moves.best([100, 112, 108]) == 112
        && Moves.trend(112, 109).equals("112 (+3)") && Moves.trend(104, 105).equals("104 (-1)")
        && Moves.trend(100, 0).equals("100")
        && Moves.testDue(0, 20800) && Moves.testDue(20790, 20797) && !Moves.testDue(20795, 20797);
}

(:test)
function newMovesAndWeightChoices(logger as Logger) as Boolean {
    var ws = Moves.weightChoices(20);
    var calf = Moves.next(23, 12, 25, true, 12);
    return Moves.name(22).equals("Deep Push-ups") && Moves.section(22) == 1
        && Moves.name(23).equals("Weighted Calf Raise") && Moves.weighted(23) && calf[1] == 25
        && Moves.name(24).equals("Hanging Leg Raises") && Moves.section(24) == 2
        && ws[0] == 5 && ws[2] == 15 && ws[ws.size() - 1] == 70;
}

(:test)
function tibRaiseRampsPerSet(logger as Logger) as Boolean {
    var n = Moves.next(25, 10, 20, true, 10);
    return Moves.setLb(25, 20, 1) == 20 && Moves.setLb(25, 20, 2) == 20 && Moves.setLb(25, 20, 3) == 20
        && Moves.entries(25) == 6 && Moves.restAfter(25, 0) == 0 && Moves.restAfter(25, 1) == 60
        && n[0] == 11 && n[1] == 20 && Moves.setLb(0, 90, 3) == 90;
}

(:test)
function plyoBoxSection(logger as Logger) as Boolean {
    var plyo = Moves.order(4, -1);
    return Moves.SECTIONS.size() == 5 && plyo.size() == 6 && plyo[0] == 36
        && Moves.entries(36) == 6 && Moves.weighted(37) && !Moves.weighted(41);
}

(:test)
function kbChallengeIsTheCircuit(logger as Logger) as Boolean {
    var reps = 0;
    for (var k = 0; k < Moves.CH1.size(); k++) { reps += Moves.startReps(Moves.CH1[k]); }
    var list = Moves.order(5, -1);
    return reps == 150 && list.size() == 3 && list[0] == 42 && Moves.order(Moves.HIDDEN, -1).size() == 17
        && Moves.chMoves(48).size() == 5 && Moves.chMoves(54).size() == 7 && Moves.chRounds(54) * Moves.chMoves(54).size() == 35
        && Moves.chKind(54) == Moves.CH_EMOM && Moves.chWork(54) + Moves.chRest(54) == 60
        && Moves.clock(372).equals("6:12") && Moves.beat(372, 358).equals("Beat round 1 by 0:14")
        && Moves.beat(358, 368).equals("0:10 slower than round 1");
}
