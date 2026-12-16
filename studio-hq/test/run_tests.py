"""Studio HQ verification: local (localStorage) path + fake db path.
Run: python3 run_tests.py   (from anywhere)"""
import json, os, sys
from pathlib import Path
from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
PAGE = (HERE.parent / "index.html").as_uri()
TUNING_FILE = HERE.parents[1] / "godot" / "data" / "tuning.json"
TUNING_TEXT = TUNING_FILE.read_text()
TUNING = json.loads(TUNING_TEXT)
ROUTES = ["goals", "questions", "levels", "names", "notes", "workspace", "admin-panel", "framework", "reference", "storyboard", "prototyping"]
results, errors = [], []


def check(name, ok, detail=""):
    results.append((name, bool(ok), detail))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""))


def keys_shape(o):
    if isinstance(o, dict):
        return {k: keys_shape(v) for k, v in o.items()}
    if isinstance(o, list):
        return ["list", len(o)]
    return type(o).__name__ if not isinstance(o, (int, float)) or isinstance(o, bool) else "num"


def hook(page, tag):
    page.on("console", lambda m: m.type == "error" and errors.append(f"{tag} console: {m.text}"))
    page.on("pageerror", lambda e: errors.append(f"{tag} pageerror: {e}"))


FAKE = r"""
(() => {
  const deepFreeze = o => { if (o && typeof o === 'object') { Object.values(o).forEach(deepFreeze); Object.freeze(o); } return o; };
  const store = {
    tasks: {'gd-2': {dept:'gd', text:'Stored: tune spikes', done:true, order:20}, 'zz-1': {dept:'eng', text:'Stored custom task', done:false, order:999}},
    storyboard: {'sb1': {title:'Stored tunnel title', caption:'From db', beat:'Approach', order:10, art:'tunnel'}},
    tuning: {current: {values: {m60: {damage: 50}}}},
    playtests: {'pt-x': {date:'2026-12-01', build:'db-build', good:'brass', bad:'none', verdict:'Keep it', created:1}},
  };
  const L = {}; window.__writes = []; window.__dl = [];
  const snap = c => ({docs: Object.entries(store[c] || {}).map(([id, d]) => ({id, data: () => deepFreeze(JSON.parse(JSON.stringify(d)))})), metadata: {fromCache: false}});
  const emit = c => setTimeout(() => (L[c] || []).forEach(cb => cb(snap(c))), 10);
  const fakeDb = {
    collection(c) { return { onSnapshot(cb, err) { (L[c] = L[c] || []).push(cb); setTimeout(() => cb(snap(c)), 60); return () => {}; } }; },
    doc(path) { const [c, id] = path.split('/'); return {
      set: async o => { window.__writes.push(['set', path, JSON.parse(JSON.stringify(o))]); (store[c] = store[c] || {})[id] = JSON.parse(JSON.stringify(o)); emit(c); },
      delete: async () => { window.__writes.push(['delete', path]); if (store[c]) delete store[c][id]; emit(c); } }; }
  };
  const fakeDl = { save: async ({filename, data}) => { window.__dl.push({filename, data}); return true; } };
  window.claude = { use: async n => n === 'db' ? fakeDb : n === 'downloads' ? fakeDl : null };
})();
"""

with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])

    # ---------- screenshots + overflow, local path ----------
    for (w, h, tag) in [(1280, 900, "desktop"), (390, 844, "mobile")]:
        ctx = b.new_context(viewport={"width": w, "height": h})
        pg = ctx.new_page(); hook(pg, tag)
        pg.goto(PAGE); pg.wait_for_timeout(600)
        for r in ROUTES:
            pg.evaluate(f"location.hash = '#{r}'"); pg.wait_for_timeout(250)
            vis = pg.evaluate(f"!document.querySelector('[data-view=\"{r}\"]').hidden")
            over = pg.evaluate("document.documentElement.scrollWidth - window.innerWidth")
            check(f"{tag} #{r} visible", vis)
            check(f"{tag} #{r} no horizontal overflow", over <= 0, f"overflow={over}px")
            pg.screenshot(path=str(HERE / f"{tag}-{r}.png"), full_page=True)
        # smallest font + tap targets
        small = pg.evaluate("""() => { let min = 99, who = ''; document.querySelectorAll('body *').forEach(e => {
            if (!e.offsetParent && e.tagName !== 'BODY') return; const t = [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim());
            if (!t) return; const f = parseFloat(getComputedStyle(e).fontSize); if (f < min) { min = f; who = e.tagName + '.' + e.className; } }); return [min, who]; }""")
        check(f"{tag} smallest visible text >= 13px", small[0] >= 13, f"{small}")
        ctx.close()

    # check every section for min font across all routes and tap targets on mobile
    ctx = b.new_context(viewport={"width": 390, "height": 844}); pg = ctx.new_page(); hook(pg, "mobile-a11y")
    pg.goto(PAGE); pg.wait_for_timeout(400)
    worst, taps = [], []
    for r in ROUTES:
        pg.evaluate(f"location.hash = '#{r}'"); pg.wait_for_timeout(150)
        worst.append(pg.evaluate("""() => { let min = 99, who=''; document.querySelectorAll('body *').forEach(e => { if (!e.getClientRects().length) return;
            const t = [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()); if (!t) return;
            const f = parseFloat(getComputedStyle(e).fontSize); if (f < min) {min = f; who = e.tagName + '.' + e.className + ':' + e.textContent.slice(0,20);} }); return [min, who]; }"""))
        taps += pg.evaluate("""() => [...document.querySelectorAll('button, a[href], select, input:not([type=checkbox]):not([type=range]), textarea, .chk')].filter(e => e.getClientRects().length && (e.classList.contains('chk') || !e.closest('.chk')))
            .map(e => { const r = e.getBoundingClientRect(); return [e.tagName + '.' + e.className, Math.round(r.width), Math.round(r.height)]; }).filter(x => x[1] < 44 || x[2] < 44)""")
    check("all sections smallest text >= 13px (390w)", all(x[0] >= 13 for x in worst), str(min(worst)))
    check("tap targets >= 44px (390w)", not taps, str(taps[:5]))
    ctx.close()

    # ---------- interactions, local fallback path ----------
    ctx = b.new_context(viewport={"width": 1280, "height": 900}, permissions=["clipboard-read", "clipboard-write"])
    pg = ctx.new_page(); hook(pg, "local")
    pg.goto(PAGE + "#workspace"); pg.wait_for_timeout(500)
    check("local: banner 'Saving on this device only'", pg.inner_text("#banner").strip() == "Saving on this device only" and pg.is_visible("#banner"))
    pct0 = pg.inner_text(".overall b")
    gd0 = pg.inner_text('[data-key="dept-gd"] .pct')
    pg.check('[data-act="toggle"][data-id="gd-2"]'); pg.wait_for_timeout(100)
    pct1 = pg.inner_text(".overall b"); gd1 = pg.inner_text('[data-key="dept-gd"] .pct')
    check("tick task updates overall + dept progress", pct0 != pct1 and gd0 != gd1, f"overall {pct0}->{pct1}, gd {gd0}->{gd1}")
    # add / edit / delete task, status, note
    pg.fill('[data-form="task"][data-dept="eng"] input', "Write <b>escape</b> test & more")
    pg.press('[data-form="task"][data-dept="eng"] input', "Enter"); pg.wait_for_timeout(100)
    eng_tasks = pg.locator('[data-key="dept-eng"] .task').count()
    check("add task", eng_tasks == 7 and pg.locator('[data-key="dept-eng"] .tt', has_text="Write <b>escape</b> test & more").count() == 1, f"eng tasks={eng_tasks}")
    pg.click('[data-act="edit-task"][data-id="eng-6"]'); pg.wait_for_timeout(50)
    pg.fill('[data-act="task-text"][data-id="eng-6"]', "4-player co-op sync (edited)"); pg.press('[data-act="task-text"][data-id="eng-6"]', "Enter"); pg.wait_for_timeout(100)
    check("edit task", pg.locator('[data-key="dept-eng"] .tt', has_text="(edited)").count() == 1)
    pg.click('[data-act="del-task"][data-id="eng-5"]'); pg.wait_for_timeout(100)
    check("delete seed task", pg.locator('[data-act="toggle"][data-id="eng-5"]').count() == 0)
    pg.select_option('[data-act="status"][data-id="art"]', "Blocked"); pg.wait_for_timeout(50)
    check("status change", "s-block" in pg.get_attribute('[data-key="dept-art"]', "class"))
    pg.fill('[data-act="note"][data-id="lvl"]', "Bridge room as finale?"); pg.locator('[data-act="note"][data-id="lvl"]').blur(); pg.wait_for_timeout(50)

    # tuning: default export must equal the file byte-for-byte
    pg.evaluate("location.hash='#admin-panel'"); pg.wait_for_timeout(200)
    pg.click('[data-act="copy"]'); pg.wait_for_timeout(200)
    clip0 = pg.evaluate("navigator.clipboard.readText()")
    check("Copy JSON with defaults == godot/data/tuning.json byte-for-byte", clip0 == TUNING_TEXT, f"len {len(clip0)} vs {len(TUNING_TEXT)}")
    rng = '#tn-m60-fire_rate_rpm'
    pg.fill(rng, "750"); pg.wait_for_timeout(100)
    num = pg.input_value('[data-act="tune"][data-path="m60.fire_rate_rpm"][type="number"]')
    cls = pg.get_attribute('[data-key="tn-m60-fire_rate_rpm"]', "class")
    check("slider moves value + highlight", num == "750" and "changed" in cls, f"num={num} cls={cls}")
    pg.fill('[data-act="tune"][data-path="combo.max_mult"][type="number"]', "25"); pg.press('[data-act="tune"][data-path="combo.max_mult"][type="number"]', "Tab"); pg.wait_for_timeout(100)
    pg.fill('#tn-aura-per_kill_extend_s', "0.45"); pg.wait_for_timeout(100)
    check("changed count shown", "3 values changed" in pg.inner_text("#tcount").lower(), pg.inner_text("#tcount"))
    pg.click('[data-act="copy"]'); pg.wait_for_timeout(200)
    clip = pg.evaluate("navigator.clipboard.readText()")
    try:
        cj = json.loads(clip); parsed = True
    except Exception as e:
        cj, parsed = {}, False
    check("Copy JSON parses", parsed)
    check("Copy JSON same keys/shape as tuning.json", keys_shape(cj) == keys_shape(TUNING))
    check("Copy JSON keeps _about + version", cj.get("_about") == TUNING["_about"] and cj.get("version") == 1)
    check("Copy JSON carries edits", cj["m60"]["fire_rate_rpm"] == 750 and cj["combo"]["max_mult"] == 25 and cj["aura"]["per_kill_extend_s"] == 0.45)
    check("Download button hidden with no downloads capability", not pg.is_visible("#dlbtn"))
    pg.click('[data-act="tune-reset"][data-path="aura.per_kill_extend_s"]'); pg.wait_for_timeout(100)
    check("reset one value", "2 values changed" in pg.inner_text("#tcount").lower(), pg.inner_text("#tcount"))
    pg.screenshot(path=str(HERE / "desktop-admin-panel-edited.png"))

    # storyboard
    pg.evaluate("location.hash='#storyboard'"); pg.wait_for_timeout(200)
    n0 = pg.locator(".panel").count()
    pg.click('[data-act="sb-add"]'); pg.wait_for_timeout(100)
    focused_title = pg.evaluate("document.activeElement.dataset.act")
    pg.keyboard.press("Control+A"); pg.keyboard.type("Lizard on the PA"); pg.keyboard.press("Enter"); pg.wait_for_timeout(100)
    n1 = pg.locator(".panel").count()
    check("add storyboard panel", n1 == n0 + 1 and focused_title == "sb-title", f"{n0}->{n1}, focus={focused_title}")
    titles = lambda: pg.eval_on_selector_all('[data-act="sb-title"]', "els => els.map(e => e.value)")
    last_id = pg.eval_on_selector_all('[data-act="sb-title"]', "els => els[els.length-1].dataset.id")
    pg.click(f'[data-act="sb-up"][data-id="{last_id}"]'); pg.wait_for_timeout(100)
    t = titles()
    check("reorder panel up", t[-2] == "Lizard on the PA" and t[-1] == "Finale cavern and PA reveal", str(t[-2:]))
    pg.click('[data-act="sb-down"][data-id="sb1"]'); pg.wait_for_timeout(100)
    t = titles()
    check("reorder panel down", t[0] == "Release room: flank loop" and t[1] == "Service tunnel: teach wave", str(t[:2]))
    pg.fill('[data-act="sb-caption"][data-id="sb3"]', "Edited caption <script>x</script>"); pg.locator('[data-act="sb-caption"][data-id="sb3"]').blur()
    pg.select_option('[data-act="sb-beat"][data-id="sb3"]', "Reveal"); pg.wait_for_timeout(100)
    pg.click('[data-act="sb-del"][data-id="sb5"]'); pg.wait_for_timeout(100)
    check("delete storyboard panel", pg.locator(".panel").count() == n1 - 1 and "Curved pipe" not in titles())
    pg.click('#toast [data-act="undo"]'); pg.wait_for_timeout(100)
    check("undo delete restores panel", "Curved pipe" in titles())
    pg.click('[data-act="sb-del"][data-id="sb5"]'); pg.wait_for_timeout(100)

    # framework + milestones + playtest
    pg.evaluate("location.hash='#framework'"); pg.wait_for_timeout(100)
    pg.check('[data-act="fw"][data-id="fw1"]')
    pg.evaluate("location.hash='#prototyping'"); pg.wait_for_timeout(100)
    pg.check('[data-act="ms-check"][data-id="m0"][data-c="c0"]'); pg.select_option('[data-act="ms-status"][data-id="m1"]', "Needs fixes")
    pg.fill('#ptform [name="build"]', "m0-greybox-01"); pg.fill('#ptform [name="good"]', "Brass everywhere"); pg.fill('#ptform [name="bad"]', "Spread too tight")
    pg.select_option('#ptform [name="verdict"]', "Tweak it"); pg.click('#ptform button[type="submit"]'); pg.wait_for_timeout(100)
    pg.fill('#ptform [name="build"]', "m0-greybox-02"); pg.fill('#ptform [name="good"]', "Second entry"); pg.click('#ptform button[type="submit"]'); pg.wait_for_timeout(100)
    builds = pg.eval_on_selector_all(".pt .chip", "els => els.map(e => e.textContent)")
    date0 = pg.inner_text(".pt .pt-h b")
    local_date = pg.evaluate("(() => { const d = new Date(); return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0'); })()")
    check("playtest added, newest first, local date", builds == ["m0-greybox-02", "m0-greybox-01"] and date0 == local_date, f"{builds} {date0}")
    pg.screenshot(path=str(HERE / "desktop-prototyping-edited.png"), full_page=True)

    # goals, questions, names
    pg.evaluate("location.hash='#goals'"); pg.wait_for_timeout(150)
    check("goals: tagline in header", pg.inner_text(".tagline").strip() == "Big guns, big dudes, big fun.")
    st0 = pg.inner_text('[data-key="goal-audio"] .state')
    pg.check('[data-act="mvp"][data-id="audio"][data-c="0"]'); pg.wait_for_timeout(100)
    check("goals: ticking an MVP item updates the goal state", pg.inner_text('[data-key="goal-audio"] .state') != st0 and "1/2" in pg.inner_text('[data-key="goal-audio"] .state'), pg.inner_text('[data-key="goal-audio"] .state'))
    pg.uncheck('[data-act="mvp"][data-id="weapons"][data-c="0"]'); pg.wait_for_timeout(100)
    pg.evaluate("location.hash='#questions'"); pg.wait_for_timeout(100)
    pg.fill('[data-act="q-decision"][data-id="steroids"]', "Damage reduction per stage"); pg.locator('[data-act="q-decision"][data-id="steroids"]').blur(); pg.wait_for_timeout(100)
    check("questions: decision marks it answered", "Answered" in pg.inner_text('[data-key="q-steroids"] .state'))
    pg.evaluate("location.hash='#names'"); pg.wait_for_timeout(100)
    n_all = pg.locator('[data-act="name"]').count()
    check("names: table lists 100+ names", n_all >= 100, str(n_all))
    pg.fill('[data-act="name"][data-id="l_coll"]', "Particle Panic"); pg.press('[data-act="name"][data-id="l_coll"]', "Enter"); pg.wait_for_timeout(100)
    check("names: rename counted", "1 renamed" in pg.inner_text("#ncount"), pg.inner_text("#ncount"))
    pg.fill('#nq', "collider"); pg.wait_for_timeout(100)
    n_f = pg.locator('[data-act="name"]').count()
    check("names: search filters rows", 0 < n_f < n_all, str(n_f))
    pg.fill('#nq', ""); pg.select_option('#ncat', "Juice stage"); pg.wait_for_timeout(100)
    check("names: category filter", pg.locator('[data-act="name"]').count() == 5)
    pg.select_option('#ncat', ""); pg.wait_for_timeout(50)
    pg.click('[data-act="names-json"]'); pg.wait_for_timeout(200)
    nj = json.loads(pg.evaluate("navigator.clipboard.readText()"))
    check("names: renames JSON export", nj["renames"] == [{"category": "Level", "current": "The Collider", "new": "Particle Panic", "where": "Level select"}], str(nj["renames"]))
    pg.click('[data-act="names-csv"]'); pg.wait_for_timeout(200)
    csv = pg.evaluate("navigator.clipboard.readText()")
    check("names: CSV export has every row", csv.startswith("category,current_name,new_name,where\n") and csv.count("\n") == n_all + 1 and "Level,The Collider,Particle Panic,Level select" in csv)
    pg.screenshot(path=str(HERE / "desktop-names-edited.png"), full_page=False)

    # reload: localStorage restore
    pg.reload(); pg.wait_for_timeout(500)
    pg.evaluate("location.hash='#workspace'"); pg.wait_for_timeout(100)
    r_ok = {
        "task tick": pg.is_checked('[data-act="toggle"][data-id="gd-2"]'),
        "added task": pg.locator('.tt', has_text="Write <b>escape</b> test & more").count() == 1,
        "edited task": pg.locator('.tt', has_text="(edited)").count() == 1,
        "deleted task": pg.locator('[data-id="eng-5"]').count() == 0,
        "status": "s-block" in pg.get_attribute('[data-key="dept-art"]', "class"),
        "note": pg.input_value('[data-act="note"][data-id="lvl"]') == "Bridge room as finale?",
        "tuning": pg.input_value('[data-act="tune"][data-path="m60.fire_rate_rpm"][type="number"]') == "750" and pg.input_value('[data-act="tune"][data-path="combo.max_mult"][type="number"]') == "25",
        "storyboard order": titles()[:2] == ["Release room: flank loop", "Service tunnel: teach wave"] and "Lizard on the PA" in titles() and "Curved pipe" not in titles(),
        "caption": pg.input_value('[data-act="sb-caption"][data-id="sb3"]') == "Edited caption <script>x</script>",
        "framework": pg.is_checked('[data-act="fw"][data-id="fw1"]'),
        "milestone": pg.is_checked('[data-act="ms-check"][data-id="m0"][data-c="c0"]') and pg.input_value('[data-act="ms-status"][data-id="m1"]') == "Needs fixes",
        "playtests": pg.eval_on_selector_all(".pt .chip", "els => els.map(e => e.textContent)") == ["m0-greybox-02", "m0-greybox-01"],
        "mvp ticks": pg.is_checked('[data-act="mvp"][data-id="audio"][data-c="0"]') and not pg.is_checked('[data-act="mvp"][data-id="weapons"][data-c="0"]'),
        "decision": pg.input_value('[data-act="q-decision"][data-id="steroids"]') == "Damage reduction per stage",
        "rename": pg.input_value('[data-act="name"][data-id="l_coll"]') == "Particle Panic",
    }
    for k, v in r_ok.items():
        check(f"reload restores (localStorage): {k}", v)
    check("no injected markup from stored text", pg.evaluate("document.querySelectorAll('.tt b, script:not(:last-of-type)').length") == 0)
    pg.screenshot(path=str(HERE / "desktop-workspace-after-reload.png"), full_page=True)
    ctx.close()

    # ---------- copy refusal path ----------
    ctx = b.new_context(viewport={"width": 390, "height": 844}); pg = ctx.new_page(); hook(pg, "copy-refused")
    pg.add_init_script("Object.defineProperty(navigator, 'clipboard', {value: {writeText: () => Promise.reject(new Error('denied'))}, configurable: true})")
    pg.goto(PAGE + "#admin-panel"); pg.wait_for_timeout(300)
    pg.click('[data-act="copy"]'); pg.wait_for_timeout(200)
    shown = pg.is_visible("#json-out"); val = pg.input_value("#json-out")
    check("Copy refused -> JSON shown in textarea", shown and json.loads(val) == TUNING)
    pg.screenshot(path=str(HERE / "mobile-admin-copy-fallback.png"))
    ctx.close()

    # ---------- fake db path ----------
    ctx = b.new_context(viewport={"width": 1280, "height": 900}); pg = ctx.new_page(); hook(pg, "db")
    pg.add_init_script(FAKE)
    pg.goto(PAGE + "#workspace"); pg.wait_for_timeout(1500)
    check("db: zero writes on load", pg.evaluate("window.__writes.length") == 0, str(pg.evaluate("window.__writes")))
    check("db: no 'device only' banner", not pg.is_visible("#banner"))
    check("db: sync pill shows saved", "saved" in pg.inner_text("#sync").lower(), pg.inner_text("#sync"))
    check("db: snapshot renders stored task (stored wins over seed)", pg.locator('.tt', has_text="Stored: tune spikes").count() == 1 and pg.is_checked('[data-act="toggle"][data-id="gd-2"]'))
    check("db: snapshot renders custom stored task", pg.locator('.tt', has_text="Stored custom task").count() == 1)
    check("db: seed tasks still shown", pg.locator('[data-act="toggle"][data-id="gd-1"]').count() == 1)
    check("db: localStorage untouched", pg.evaluate("Object.keys(localStorage).length") == 0)
    pg.evaluate("location.hash='#admin-panel'"); pg.wait_for_timeout(100)
    check("db: stored tuning override rendered", pg.input_value('[data-act="tune"][data-path="m60.damage"][type="number"]') == "50" and "changed" in pg.get_attribute('[data-key="tn-m60-damage"]', "class"))
    check("db: Download button visible", pg.is_visible("#dlbtn"))
    pg.evaluate("location.hash='#storyboard'"); pg.wait_for_timeout(100)
    check("db: stored storyboard rendered", pg.input_value('[data-act="sb-title"][data-id="sb1"]') == "Stored tunnel title")
    pg.evaluate("location.hash='#prototyping'"); pg.wait_for_timeout(100)
    check("db: stored playtest rendered", pg.locator(".pt .chip", has_text="db-build").count() == 1)
    # edits -> writes
    pg.evaluate("location.hash='#workspace'"); pg.wait_for_timeout(100)
    pg.check('[data-act="toggle"][data-id="qa-1"]'); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")
    check("db: one edit -> exactly one write with model shape", len(w) == 1 and w[0][1] == "tasks/qa-1" and set(w[0][2].keys()) == {"dept", "text", "done", "order"} and w[0][2]["done"] is True, str(w))
    pg.select_option('[data-act="status"][data-id="qa"]', "On track"); pg.wait_for_timeout(150)  # same value: no write
    check("db: unchanged value -> no write", len(pg.evaluate("window.__writes")) == 1)
    pg.select_option('[data-act="status"][data-id="qa"]', "At risk"); pg.wait_for_timeout(150)
    w = pg.evaluate("window.__writes")
    check("db: dept write {status, note}", w[-1][1] == "depts/qa" and w[-1][2] == {"status": "At risk", "note": ""}, str(w[-1]))
    pg.evaluate("location.hash='#admin-panel'"); pg.wait_for_timeout(100)
    pg.fill('#tn-waves-max_alive', "60"); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")
    check("db: tuning write is tuning/current {values: overrides only}", w[-1][1] == "tuning/current" and w[-1][2] == {"values": {"m60": {"damage": 50}, "waves": {"max_alive": 60}}}, str(w[-1]))
    pg.click("#dlbtn"); pg.wait_for_timeout(200)
    d = pg.evaluate("window.__dl")
    ok = len(d) == 1 and d[0]["filename"] == "tuning.json"
    dj = json.loads(d[0]["data"]) if ok else {}
    check("db: Download saves tuning.json with same schema + edits", ok and keys_shape(dj) == keys_shape(TUNING) and dj["waves"]["max_alive"] == 60 and dj["m60"]["damage"] == 50, pg.inner_text("#tmsg"))
    pg.evaluate("location.hash='#storyboard'"); pg.wait_for_timeout(100)
    before = len(pg.evaluate("window.__writes"))
    pg.click('[data-act="sb-down"][data-id="sb1"]'); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")[before:]
    check("db: reorder writes only the 2 swapped panels", len(w) == 2 and {x[1] for x in w} == {"storyboard/sb1", "storyboard/sb2"}, str([x[1] for x in w]))
    pg.click('[data-act="sb-del"][data-id="sb6"]'); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")[-1]
    check("db: deleting a seed panel writes a tombstone", w[1] == "storyboard/sb6" and w[2].get("deleted") is True, str(w))
    pg.evaluate("location.hash='#prototyping'"); pg.wait_for_timeout(100)
    pg.fill('#ptform [name="good"]', "db entry"); pg.click('#ptform button[type="submit"]'); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")[-1]
    check("db: playtest write shape", w[1].startswith("playtests/") and set(w[2].keys()) == {"date", "build", "good", "bad", "verdict", "created"}, str(w))
    pg.click('[data-act="pt-del"][data-id="pt-x"]'); pg.wait_for_timeout(200)
    w = pg.evaluate("window.__writes")[-1]
    check("db: deleting a stored custom item calls delete()", w == ["delete", "playtests/pt-x"], str(w))
    pg.screenshot(path=str(HERE / "desktop-db-prototyping.png"), full_page=True)
    ctx.close()

    # ---------- null db (signed out) ----------
    ctx = b.new_context(viewport={"width": 1280, "height": 900}); pg = ctx.new_page(); hook(pg, "nulldb")
    pg.add_init_script("window.claude = {use: async () => null};")
    pg.goto(PAGE); pg.wait_for_timeout(400)
    check("null db -> device-only banner, Download hidden", pg.is_visible("#banner") and not pg.evaluate("!document.getElementById('dlbtn').hidden"))
    ctx.close()

    # ---------- dark theme screenshots ----------
    for (w, h, tag) in [(1280, 900, "desktop"), (390, 844, "mobile")]:
        ctx = b.new_context(viewport={"width": w, "height": h}, color_scheme="dark"); pg = ctx.new_page(); hook(pg, "dark")
        pg.goto(PAGE + "#workspace"); pg.wait_for_timeout(400)
        pg.screenshot(path=str(HERE / f"{tag}-dark-workspace.png"))
        pg.evaluate("location.hash='#storyboard'"); pg.wait_for_timeout(200)
        pg.screenshot(path=str(HERE / f"{tag}-dark-storyboard.png"))
        ctx.close()
    b.close()

fails = [r for r in results if not r[1]]
print(f"\n{len(results) - len(fails)}/{len(results)} checks passed; console/page errors: {len(errors)}")
for e in errors:
    print("  ERR", e)
for f in fails:
    print("  FAIL", f[0], f[2])
sys.exit(1 if fails or errors else 0)
