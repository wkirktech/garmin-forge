import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

var gSession as Session? = null;

function session() as Session {
    if (gSession == null) { gSession = new Session(); }
    return gSession as Session;
}

class BonusApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        // 12-25: new start weights for KB Circles 65 / Overhead March 60 / Side Dip 60: drop any saved test weights once.
        if (Session.count("wv") < 1) {
            var ks = ["w28", "w29", "w30", "r28", "r29", "r30"];
            for (var k = 0; k < ks.size(); k++) { Application.Storage.deleteValue(ks[k] as String); }
            Application.Storage.setValue("wv", 1);
        }
        return [new MainMenu(), new MainDelegate()];
    }

    // Leaving without a choice (watch closes the app) keeps the sets: save what was logged.
    function onStop(state as Dictionary?) as Void {
        session().save();
    }
}

// ---- main menu: 4 sections + save ----

const ID_SAVE = 100;
const ID_RESUME = 101;
const ID_DISCARD = 102;

class MainMenu extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({ :title => "Forge" });
        for (var s = 0; s < Moves.SECTIONS.size(); s++) {
            addItem(new WatchUi.MenuItem(Moves.SECTIONS[s] as String, "", s, null));
        }
        addItem(new WatchUi.MenuItem("Save & finish", "", ID_SAVE, null));
    }

    // Sub-labels refresh every time the menu comes back on screen.
    function onShow() as Void {
        var b = session();
        for (var s = 0; s < Moves.SECTIONS.size(); s++) {
            var item = getItem(s);
            if (item != null) { (item as WatchUi.MenuItem).setSubLabel(sectionLine(s)); }
        }
        var sv = getItem(Moves.SECTIONS.size());
        if (sv != null) {
            (sv as WatchUi.MenuItem).setSubLabel(b.sets > 0 ? b.sets + " sets logged" : "Nothing logged yet");
        }
        Menu2.onShow();
    }

    // "2 done today" / grip: "Test due" first.
    static function sectionLine(s as Number) as String {
        var b = session();
        var done = 0;
        for (var i = 0; i < Moves.ALL.size(); i++) {
            if (Moves.section(i) == s && b.doneToday(i)) { done += 1; }
        }
        var out = done > 0 ? done + " done today" : "";
        if (s == Moves.GRIP && Moves.testDue(Session.count("gDay"), Session.today())) {
            out = "Test due" + (done > 0 ? "  ·  " + out : "");
        }
        return out;
    }
}

class MainDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Number;
        if (id == ID_SAVE) {
            session().save();
            System.exit();
        }
        WatchUi.pushView(new SectionMenu(id), new SectionDelegate(), WatchUi.SLIDE_LEFT);
    }

    // BACK with sets logged asks first, so a stray press never loses the workout.
    function onBack() as Void {
        if (!session().isRecording()) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }
        var m = new WatchUi.Menu2({ :title => session().sets + " sets" });
        m.addItem(new WatchUi.MenuItem("Save", "Save & finish", ID_SAVE, null));
        m.addItem(new WatchUi.MenuItem("Resume", "Keep going", ID_RESUME, null));
        m.addItem(new WatchUi.MenuItem("Discard", "Throw the sets away", ID_DISCARD, null));
        WatchUi.pushView(m, new ExitDelegate(), WatchUi.SLIDE_UP);
    }
}

class ExitDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Number;
        if (id == ID_RESUME) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }
        if (id == ID_SAVE) { session().save(); } else { session().discard(); }
        System.exit();
    }
}

// ---- a section: its moves, the last one used on top ----

class SectionMenu extends WatchUi.Menu2 {

    var sec as Number;

    function initialize(s as Number) {
        Menu2.initialize({ :title => Moves.SECTIONS[s] as String });
        sec = s;
        var ids = Moves.order(s, session().lastIn(s));
        for (var k = 0; k < ids.size(); k++) {
            var i = ids[k];
            addItem(new WatchUi.MenuItem(Moves.name(i), "", i, null));
        }
    }

    function onShow() as Void {
        for (var k = 0; k < Moves.ALL.size(); k++) {
            var at = findItemById(k);
            if (at < 0) { continue; }
            var item = getItem(at) as WatchUi.MenuItem;
            item.setSubLabel(line(k));
        }
        Menu2.onShow();
    }

    static function line(i as Number) as String {
        var b = session();
        var done = b.doneToday(i) ? "DONE  ·  " : "";
        var gym = Moves.gym(i) ? "  ·  gym" : "";
        if (Moves.pattern(i) == Moves.TEST) {
            var r = Session.count("gR");
            var due = Moves.testDue(Session.count("gDay"), Session.today());
            if (r <= 0) { return "Due  ·  first test"; }
            return (due ? "Due  ·  " : done) + "R " + r + "  L " + Session.count("gL");
        }
        return done + b.recipe(i) + gym;
    }
}

class SectionDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var i = item.getId() as Number;
        if (Moves.pattern(i) == Moves.CHAL) {
            session().begin(i);
            var c = new ChallengeView();
            WatchUi.pushView(c, new ChallengeDelegate(c), WatchUi.SLIDE_LEFT);
            return;
        }
        if (Moves.pattern(i) == Moves.TEST) {
            var t = new TestView();
            WatchUi.pushView(t, new TestDelegate(t), WatchUi.SLIDE_LEFT);
            return;
        }
        session().begin(i);
        var v = new SetView();
        WatchUi.pushView(v, new SetDelegate(v), WatchUi.SLIDE_LEFT);
    }
}
