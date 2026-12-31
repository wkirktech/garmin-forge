import Toybox.Lang;

// The moves and the pure math (no storage, no UI) so the tests can check it.
module Moves {

    const SECTIONS = ["Lower body", "Upper body", "Abs / core", "Grip", "Plyo box", "KB Challenge"];
    const HIDDEN = 99;   // section of moves done only inside a challenge (not listed on their own)
    const GRIP = 3;

    // Patterns (user 12-23: a fixed recipe per move, no setup):
    // Weight never changes by itself (user 12-25): every set uses the lb you pick (hold UP), and it stays there.
    const HEAVY = 0;   // sets x reps @ lb. Same reps and lb next time.
    const REPS = 1;    // sets x reps, bodyweight. Every set hit -> fewest reps done + 1.
    const HAND = 2;    // per hand, right then left. Every set hit -> +1 rep (up to HAND_CAP).
    const ROLL = 3;    // wrist roller: rolls (all the way up and down) @ lb. Same next time.
    const HOLD = 4;    // hold for seconds (timer). Every hold full -> +5 s.
    const TEST = 5;    // weekly grip test (its own screen)
    const CHAL = 7;    // a for-time challenge circuit (its own screen); its moves are listed in CH1
    const RAMP = 6;    // weighted, right side then left, same lb every set. Every set hit -> +1 rep.

    const SETS = 3;
    // Challenges (one kettlebell each). A challenge's moves are HIDDEN rows; their cue column = the amount shown.
    const CH_TIME = 0;      // rounds for time: START after each move
    const CH_CIRCUIT = 1;   // START after each move, then a rest countdown (START skips), next move on its own
    const CH_EMOM = 2;      // timed: work countdown, rest countdown, next move, all on their own
    const CH1 = [43, 44, 45, 46, 47];   // KB Challenge 1: 50-40-30-20-10, 2 rounds for time, no rest (user)
    const CH2 = [49, 50, 51, 52, 53];   // KB Challenge 2: legs, 10 each, 4 rounds, 45 s rest between moves
    const CH3 = [55, 56, 57, 58, 59, 60, 61];   // KB Challenge 3: 35 min EMOM, 40 s on / 20 s off, 5 rounds
    const STEP_LB = 5;
    const HAND_CAP = 8;      // CoC 1.5 at 3x8 per hand = ready for the No. 2
    const HOLD_STEP = 5;
    const TEST_DAYS = 7;     // grip test due again after a week
    const TEST_TRIES = 1;    // entries per hand: your high score (user 12-23: squeeze as often as you like, log the best)

    // [name, section, pattern, start reps (seconds for HOLD), start lb (0 = bodyweight), gym only, cue]
    // The index is the exercise number in the FIT file (set_kind 20): only ever add to the end.
    const ALL = [
        ["Slant-Board Squat", 0, HEAVY, 5, 90, false, "Heels up, knees over toes"],      // 0
        ["Hip Thrust", 0, HEAVY, 5, 135, true, "Bar on hips, chin tucked"],               // 1
        ["SL Deadlift", 0, HEAVY, 5, 25, false, "Each leg = 1 set, flat back"],           // 2
        ["Leg Extension", 0, HEAVY, 8, 70, true, "Pause at the top"],                     // 3
        ["Leg Curl", 0, HEAVY, 8, 70, true, "Slow on the way back"],                      // 4
        ["Hip Abductor", 0, HEAVY, 10, 90, true, "Knees in, push out"],                   // 5
        ["Hip Adductor", 0, HEAVY, 10, 90, true, "Legs out, pull in"],                    // 6
        ["Pistol Squat", 0, REPS, 5, 0, false, "Reps each leg, heel down"],               // 7
        ["BOSU Pistol Squat", 0, REPS, 5, 0, false, "Reps each leg, knee over toes"],     // 8
        ["Side Leg Raise", 0, REPS, 8, 0, false, "Reps each side"],                       // 9
        ["Pull-ups", 1, REPS, 5, 0, false, "Dead hang to chin over"],                     // 10
        ["Weighted Pull-ups", 1, HEAVY, 5, 25, false, "Added lb on the belt"],            // 11
        ["Dips", 1, REPS, 8, 0, false, "Full lockout"],                                   // 12
        ["Rope Dips", 1, REPS, 5, 0, false, "Start low, build up"],                       // 13
        ["Ab Slider", 2, REPS, 8, 0, false, "Ribs down, no sag"],                         // 14
        ["Back Extension", 2, REPS, 10, 0, false, "Squeeze glutes at the top"],           // 15
        ["Weighted Back Ext", 2, HEAVY, 8, 25, false, "Plate at the chest"],              // 16
        ["Grip Test", 3, TEST, 0, 0, false, "Your high score, each hand"],         // 17
        ["CoC Gripper 1.5", 3, HAND, 5, 0, false, "Full close, right then left"],         // 18
        ["Wrist Roller", 3, ROLL, 1, 10, false, "Arms out, all the way up and down"],     // 19
        ["Rope Pull-ups", 3, REPS, 1, 0, false, "Jute ropes, dead hang start"],           // 20
        ["Rope Hang", 3, HOLD, 20, 0, false, "Hang on the ropes, START to begin"],        // 21
        ["Deep Push-ups", 1, REPS, 10, 0, false, "Hands up on blocks, chest below hands"], // 22
        ["Weighted Calf Raise", 0, HEAVY, 12, 25, false, "Full stretch, pause at the top"], // 23
        ["Hanging Leg Raises", 2, REPS, 10, 0, false, "Hang from the bar, no swing"],     // 24
        ["KB Tib Raise", 0, RAMP, 10, 20, false, "Toes up to the shin, slow down"],       // 25
        ["KB Foot March", 0, RAMP, 10, 25, false, "Foot through the handle, knee high"],  // 26
        ["KB Windmill", 2, RAMP, 8, 15, false, "Bell overhead, eyes on it, hinge down"],  // 27
        ["KB Circles", 2, RAMP, 8, 65, false, "Pass it around your waist each way"],      // 28
        ["KB Overhead March", 2, RAMP, 8, 60, false, "Bell locked out overhead, march"],  // 29
        ["KB Side Dip", 2, RAMP, 8, 60, false, "Bell at your side, bend sideways"],       // 30
        ["DB Curl + Press", 1, HEAVY, 10, 20, false, "Curl up, press overhead, lower slow"], // 31
        ["Mtn Climber Push-ups", 1, REPS, 6, 0, false, "Knees in, then a push-up"],        // 32
        ["Arnold Press", 1, HEAVY, 10, 20, false, "Palms in, twist as you press"],         // 33
        ["Commandos", 1, REPS, 10, 0, false, "Forearms to hands and back, hips still"],   // 34
        ["DB Hammer Curls", 1, HEAVY, 12, 25, false, "Palms in, fast, no swing"],          // 35
        ["SA KB Step-ups", 4, RAMP, 10, 25, false, "Bell in one hand, drive up tall"],     // 36
        ["SA KB Bulgarian Split", 4, RAMP, 10, 25, false, "Back foot on the box, knee down"], // 37
        ["Single Leg Box Dips", 4, REPS, 8, 0, false, "Reps each leg, hands on the box"],  // 38
        ["Pike Crawl + Taps", 4, REPS, 5, 0, false, "Feet on box, walk out, 4 taps, back"], // 39
        ["Incline Push-ups", 4, REPS, 15, 0, false, "Hands on the box, chest to the edge"], // 40
        ["Burpee Box Jumps", 4, REPS, 10, 0, false, "Burpee, jump up, stand tall, step down"], // 41
        ["KB Challenge 1", 5, CHAL, 0, 25, false, "50-40-30-20-10, 2 rounds, beat round 1"], // 42
        ["KB Sumo Squats", HIDDEN, HEAVY, 50, 25, false, "50 reps"],                              // 43
        ["Russian KB Swings", HIDDEN, HEAVY, 40, 25, false, "40 reps"],                           // 44
        ["Goblet Reverse Lunges", HIDDEN, HEAVY, 30, 25, false, "30 reps"],                       // 45
        ["Alt KB Snatches", HIDDEN, HEAVY, 20, 25, false, "20 reps, switch hands"],               // 46
        ["Push-ups", HIDDEN, REPS, 10, 0, false, "10 reps"],                                     // 47
        ["KB Challenge 2", 5, CHAL, 0, 25, false, "Legs: 5 moves x 10, 4 rounds"],                // 48
        ["Walking Lunge + Kickback", HIDDEN, HEAVY, 10, 25, false, "10 each way"],                // 49
        ["Duck Walk", HIDDEN, HEAVY, 10, 25, false, "10 each way"],                               // 50
        ["Sumo Squat + RDL", HIDDEN, HEAVY, 10, 25, false, "10 of each"],                        // 51
        ["B Stance RDL", HIDDEN, HEAVY, 10, 25, false, "10 each way"],                            // 52
        ["Cossack Squat", HIDDEN, HEAVY, 10, 25, false, "10 each way"],                           // 53
        ["KB Challenge 3", 5, CHAL, 0, 25, false, "35 min EMOM, 40 on / 20 off"],                 // 54
        ["Invisible Chair Step-ups", HIDDEN, HEAVY, 40, 25, false, "40 sec"],                     // 55
        ["Sumo Squat to Jump Squat", HIDDEN, HEAVY, 40, 25, false, "40 sec"],                     // 56
        ["OH Front to Back Lunges", HIDDEN, HEAVY, 40, 25, false, "40 sec, alternate legs"],      // 57
        ["Single Leg Deadlifts", HIDDEN, HEAVY, 40, 25, false, "20 sec each leg"],                // 58
        ["Alt Lateral Low Lunges", HIDDEN, HEAVY, 40, 25, false, "40 sec"],                       // 59
        ["American KB Swings", HIDDEN, HEAVY, 40, 25, false, "40 sec"],                           // 60
        ["Single Leg Glute Bridges", HIDDEN, HEAVY, 40, 25, false, "20 sec each leg"],            // 61
        ["Wall Sit", 0, HOLD, 60, 0, false, "Thighs flat, back on the wall, START to begin"]      // 62 (user 12-31)
    ];

    function name(i as Number) as String { return (ALL[i] as Array)[0] as String; }
    function section(i as Number) as Number { return (ALL[i] as Array)[1] as Number; }
    function pattern(i as Number) as Number { return (ALL[i] as Array)[2] as Number; }
    function startReps(i as Number) as Number { return (ALL[i] as Array)[3] as Number; }
    function startLb(i as Number) as Number { return (ALL[i] as Array)[4] as Number; }
    function gym(i as Number) as Boolean { return (ALL[i] as Array)[5] as Boolean; }
    function cue(i as Number) as String { return (ALL[i] as Array)[6] as String; }

    // Weights offered in the weight menu: 5 lb steps from 5 up to 50 past the current weight.
    function weightChoices(cur as Number) as Array<Number> {
        var top = cur + 50;
        var out = [] as Array<Number>;
        for (var w = STEP_LB; w <= top; w += STEP_LB) { out.add(w); }
        return out;
    }

    function weighted(i as Number) as Boolean {
        var p = pattern(i);
        return p == HEAVY || p == ROLL || p == RAMP || p == CHAL;
    }

    // Right then left: each set logs two entries.
    function sided(i as Number) as Boolean {
        var p = pattern(i);
        return p == HAND || p == RAMP;
    }

    // Weight for set n (1-based): the same lb for every set (no automatic steps).
    function setLb(i as Number, lb as Number, n as Number) as Number {
        return lb;
    }

    // Log entries per move: per-hand moves log right and left separately.
    function entries(i as Number) as Number {
        return sided(i) ? SETS * 2 : SETS;
    }

    // Rest after entry n (0-based). None between right and left hand, longer for heavy sets.
    function restAfter(i as Number, n as Number) as Number {
        var p = pattern(i);
        if (sided(i) && n % 2 == 0) { return 0; }
        return p == HEAVY ? 90 : 60;
    }

    // Unit word under the big number.
    function unit(i as Number) as String {
        var p = pattern(i);
        if (p == ROLL) { return "rolls"; }
        if (p == HOLD) { return "sec"; }
        return "reps";
    }

    // Next time's [reps, lb] once all sets are logged. allHit = every entry reached the target;
    // fewest = the fewest reps (seconds) logged in any entry.
    function next(i as Number, target as Number, lb as Number, allHit as Boolean, fewest as Number) as Array<Number> {
        if (!allHit) { return [target, lb]; }
        var p = pattern(i);
        if (p == HEAVY || p == ROLL) { return [target, lb]; }
        if (p == HOLD) { return [target + HOLD_STEP, lb]; }
        if (p == HAND) { return [fewest + 1 > HAND_CAP ? HAND_CAP : fewest + 1, lb]; }
        return [fewest + 1, lb];
    }

    // Moves of a section, the last one used first, then list order.
    function order(sec as Number, last as Number) as Array<Number> {
        var out = [] as Array<Number>;
        var ok = last >= 0 && last < ALL.size() && section(last) == sec && pattern(last) != TEST;
        // the grip test always stays on top of the grip list
        for (var i = 0; i < ALL.size(); i++) {
            if (section(i) == sec && pattern(i) == TEST) { out.add(i); }
        }
        if (ok) { out.add(last); }
        for (var i = 0; i < ALL.size(); i++) {
            if (section(i) != sec || pattern(i) == TEST || (ok && i == last)) { continue; }
            out.add(i);
        }
        return out;
    }

    // Best of a hand's tries.
    function best(tries as Array<Number>) as Number {
        var b = 0;
        for (var i = 0; i < tries.size(); i++) { if (tries[i] > b) { b = tries[i]; } }
        return b;
    }

    // "112 (+3)" against last week's best (no change shown the first time).
    function trend(now as Number, before as Number) as String {
        if (before <= 0) { return now.toString(); }
        var d = now - before;
        return now + " (" + (d >= 0 ? "+" : "") + d + ")";
    }

    function chMoves(c as Number) as Array<Number> {
        if (c == 48) { return CH2; }
        if (c == 54) { return CH3; }
        return CH1;
    }
    function chRounds(c as Number) as Number { return c == 48 ? 4 : (c == 54 ? 5 : 2); }
    function chKind(c as Number) as Number { return c == 48 ? CH_CIRCUIT : (c == 54 ? CH_EMOM : CH_TIME); }
    function chRest(c as Number) as Number { return c == 48 ? 45 : (c == 54 ? 20 : 0); }
    function chWork(c as Number) as Number { return c == 54 ? 40 : 0; }

    // "6:12"
    function clock(s as Number) as String {
        return (s / 60) + ":" + (s % 60).format("%02d");
    }

    // "Beat round 1 by 0:14" / "0:10 slower than round 1"
    function beat(r1 as Number, r2 as Number) as String {
        if (r2 < r1) { return "Beat round 1 by " + clock(r1 - r2); }
        if (r2 == r1) { return "Tied round 1"; }
        return clock(r2 - r1) + " slower than round 1";
    }

    function testDue(lastDay as Number, today as Number) as Boolean {
        return lastDay <= 0 || today - lastDay >= TEST_DAYS;
    }
}
