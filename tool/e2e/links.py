"""Opens invitation links in the installed app, like a messenger does: once
while the app is closed, once while it is open. On Android the app is also
killed while it has something to send. Fails if a screen does not show what it
should, and keeps a picture of every step.

  SERVER_URL=... ANON_KEY=... python3 tool/e2e/links.py android|ios APP FOLDER
"""
import json, os, pathlib, re, subprocess, sys, time, urllib.request, uuid
import xml.etree.ElementTree as ElementTree

ANDROID, IOS = "com.splitgenesis.split_genesis", "com.splitgenesis.splitGenesis"
HERE = pathlib.Path(__file__).parent


def run(*cmd, check=True):
    return subprocess.run(cmd, check=check, stdout=subprocess.PIPE).stdout


class Server:
    """Mia, who invites the person with the phone."""

    def __init__(self):
        self.url, self.key = os.environ["SERVER_URL"], os.environ["ANON_KEY"]
        self.token = self.key
        self.token = self.post("/auth/v1/signup", {})["access_token"]

    def post(self, path, body):
        headers = {"apikey": self.key, "Authorization": f"Bearer {self.token}", "Content-Type": "application/json"}
        request = urllib.request.Request(self.url + path, json.dumps(body).encode(), headers)
        with urllib.request.urlopen(request, timeout=20) as answer:
            return json.loads(answer.read() or "null")

    def call(self, name, **params):
        return self.post(f"/rest/v1/rpc/{name}", {f"p_{k}": v for k, v in params.items()})

    def group(self, name):
        """A group with two people and one expense; returns id and code."""
        id, mia, ben = (str(uuid.uuid4()) for _ in range(3))
        self.call("sg_create_group", group_id=id, member_id=mia)
        entries = [
            ("group", id, {"name": name, "currency": "EUR", "icon": "trip"}),
            ("member", mia, {"name": "Mia", "removed": False}),
            ("member", ben, {"name": "Ben", "removed": False}),
            ("expense", str(uuid.uuid4()), {
                "title": "Hotel", "category": "accommodation", "note": "", "date": "2026-12-20",
                "amount": 24000, "currency": "EUR", "rate": None, "payers": {mia: 24000},
                "mode": "equal", "inputs": {mia: 1, ben: 1}, "shares": {mia: 12000, ben: 12000},
                "refund": False, "recurring": None, "review": False,
            }),
        ]
        ops = [
            {"op_id": str(uuid.uuid4()), "type": t, "id": i, "base_version": 0, "payload": p, "deleted": False}
            for t, i, p in entries
        ]
        answers = self.call("sg_push", group_id=id, ops=ops)
        expect(all(a["status"] == "accepted" for a in answers), answers)
        return id, self.call("sg_create_invite", group_id=id, days=7)["code"]

    def amounts(self, id):
        """What every expense that is still there costs now."""
        latest = {}
        for c in self.call("sg_pull", group_id=id, after=0)["changes"]:
            if c["type"] == "expense":
                latest[c["id"]] = c
        return sorted(c["payload"]["amount"] for c in latest.values() if not c["deleted"])


def expect(true, what):
    if not true:
        raise AssertionError(what)


def until(what, done, seconds=60):
    end = time.time() + seconds
    while time.time() < end:
        found = done()
        if found:
            return found
        time.sleep(1)
    raise AssertionError(f"waited in vain: {what}")


class Phone:
    def __init__(self, folder):
        self.folder, self.count = pathlib.Path(folder), 0
        self.folder.mkdir(parents=True, exist_ok=True)

    def see(self, text, seconds=60):
        """Waits until this text is on the screen."""
        try:
            return until(text, lambda: self.find(text), seconds)
        except AssertionError:
            self.shot("failed")
            print("on the screen:", self.texts())
            raise

    def shot(self, name):
        self.count += 1
        path = self.folder / f"link-{self.count:02}-{name}.png"
        self.picture(path)
        print("picture", path, flush=True)
        return path


class AndroidPhone(Phone):
    def __init__(self, folder, app):
        super().__init__(folder)
        run("adb", "uninstall", ANDROID, check=False)
        run("adb", "install", "-r", app)

    def picture(self, path):
        path.write_bytes(run("adb", "exec-out", "screencap", "-p"))

    def nodes(self):
        """What a screen reader gets to know."""
        answer = run("adb", "exec-out", "uiautomator", "dump", "/dev/tty", check=False).decode()
        end = answer.find("</hierarchy>")
        if end < 0:
            return []
        nodes = [
            (n.get("text") or n.get("content-desc"), n.get("bounds"))
            for n in ElementTree.fromstring(answer[answer.find("<?xml"):end] + "</hierarchy>").iter("node")
            if n.get("text") or n.get("content-desc")
        ]
        # On a slow computer the start screen of the emulator can hang, and its
        # message covers everything. One about our own app stays: it is a fault.
        hangs = next((text for text, _ in nodes if text.endswith("isn't responding")), None)
        if hangs and "Split Genesis" not in hangs:
            print("closed:", hangs, flush=True)
            self.touch(next(bounds for text, bounds in nodes if text == "Wait"))
            return []
        return nodes

    def texts(self):
        return [text for text, _ in self.nodes()]

    def find(self, text):
        nodes = self.nodes()
        exact = [n for n in nodes if n[0] == text]
        return next(iter(exact + [n for n in nodes if text in n[0]]), None)

    def tap(self, text):
        self.touch(self.see(text)[1])

    def touch(self, bounds):
        left, top, right, bottom = map(int, re.findall(r"\d+", bounds))
        run("adb", "shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))
        time.sleep(1)

    def link(self, code):
        run("adb", "shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", f"splitgenesis://join/{code}")

    def kill(self):
        run("adb", "shell", "am", "force-stop", ANDROID)

    def start(self):
        run("adb", "shell", "am", "start", "-W", "-n", f"{ANDROID}/.MainActivity")

    def online(self, on):
        for net in ("wifi", "data"):
            run("adb", "shell", "svc", net, "enable" if on else "disable")

    def look(self):
        """German, dark and large, set like in the settings of the phone."""
        run("adb", "shell", "cmd", "locale", "set-app-locales", ANDROID, "--user", "0", "--locales", "de-DE")
        run("adb", "shell", "cmd", "uimode", "night", "yes")
        run("adb", "shell", "settings", "put", "system", "font_scale", "1.8")


class Simulator(Phone):
    def __init__(self, folder, app):
        super().__init__(folder)
        run("xcrun", "simctl", "uninstall", "booted", IOS, check=False)
        run("xcrun", "simctl", "install", "booted", app)
        # The simulator would ask every time whether the link may open the app.
        run("xcrun", "simctl", "spawn", "booted", "defaults", "write", "com.apple.launchservices.schemeapproval",
            "com.apple.CoreSimulator.CoreSimulatorBridge-->splitgenesis", "-string", IOS)
        self.reader = self.folder.resolve() / "read"
        run("swiftc", "-O", str(HERE / "read.swift"), "-o", str(self.reader))

    def picture(self, path):
        run("xcrun", "simctl", "io", "booted", "screenshot", str(path))

    def texts(self):
        path = self.folder / "now.png"
        self.picture(path)
        return run(str(self.reader), str(path)).decode().splitlines()

    def find(self, text):
        return next((t for t in self.texts() if text in t), None)

    def link(self, code):
        run("xcrun", "simctl", "openurl", "booted", f"splitgenesis://join/{code}")

    def kill(self):
        run("xcrun", "simctl", "terminate", "booted", IOS, check=False)

    def start(self, *arguments):
        run("xcrun", "simctl", "launch", "booted", IOS, *arguments)

    def look(self):
        run("xcrun", "simctl", "ui", "booted", "appearance", "dark")
        run("xcrun", "simctl", "ui", "booted", "content_size", "accessibility-large")


def android(phone, mia):
    trip, code = mia.group("Lisbon")
    phone.link(code)
    phone.see("Join “Lisbon”?")
    phone.shot("closed-app")
    phone.tap("Join")
    phone.see("Who are you?")
    phone.shot("who-are-you")
    phone.tap("Ben")
    phone.see("You still pay €120.00")
    phone.shot("group")

    # Something entered without a network survives the end of the app.
    phone.online(False)
    phone.tap("Add expense")
    for digit in "42":
        phone.tap(digit)
    phone.shot("expense")
    phone.tap("Save €42.00")
    phone.see("You still pay €99.00")
    phone.kill()
    expect(mia.amounts(trip) == [24000], "nothing was sent while offline")
    phone.start()
    phone.see("Lisbon")
    phone.see("€99.00")
    phone.shot("restarted-offline")
    phone.online(True)
    until("the expense reaches the server", lambda: mia.amounts(trip) != [24000], 120)
    time.sleep(5)
    expect(mia.amounts(trip) == [4200, 24000], f"once and complete: {mia.amounts(trip)}")

    _, code = mia.group("Flat")
    run("adb", "shell", "input", "keyevent", "KEYCODE_HOME")
    phone.link(code)
    phone.see("Join “Flat”?")
    phone.shot("open-app")
    phone.link("ABCDEFGHJKMN")
    phone.see("This code does not exist")
    phone.shot("wrong-code")

    phone.kill()
    phone.look()
    phone.start()
    phone.see("Du zahlst insgesamt noch")
    phone.shot("german-dark-large")
    phone.tap("Lisbon")
    phone.see("Ausgabe eintragen")
    phone.shot("german-dark-large-group")
    phone.tap("Ausgabe eintragen")
    phone.see("Neue Ausgabe")
    phone.shot("german-dark-large-expense")


def ios(phone, mia):
    _, code = mia.group("Lisbon")
    phone.link(code)
    phone.see("Lisbon")
    phone.shot("closed-app")
    _, code = mia.group("Flat")
    phone.link(code)
    phone.see("Flat")
    phone.shot("open-app")
    phone.link("ABCDEFGHJKMN")
    phone.see("does not exist")
    phone.shot("wrong-code")
    phone.kill()
    phone.look()
    phone.start("-AppleLanguages", "(de)", "-AppleLocale", "de_DE")
    phone.see("Kosten teilen")
    phone.shot("german-dark-large")


system, app, folder = sys.argv[1:]
if system == "android":
    android(AndroidPhone(folder, app), Server())
else:
    ios(Simulator(folder, app), Server())
print("done")
