"""Uses the real Android app on a phone or emulator, the way a person would, with the made-up sample account.

Needs: pip install uiautomator2, and one phone or emulator that allows `adb root` (it changes the clock).
Run:   python3 tool/phone_test.py path/to/app-release.apk results/ person   (or alarm)
"""
import datetime as dt, pathlib, re, subprocess, sys, time

import uiautomator2
from PIL import Image

APK, OUT = sys.argv[1], pathlib.Path(sys.argv[2])
APP = 'com.deltoid.deltoid'
OUT.mkdir(parents=True, exist_ok=True)
report, shots = [], 0


def adb(*a, t=90):
    return subprocess.run(['adb', *a], capture_output=True, text=True, timeout=t).stdout


def sh(cmd, t=90):
    return adb('shell', cmd, t=t)


def until(f, secs, every=1.0):
    end = time.time() + secs
    while time.time() < end:
        try:
            if r := f():
                return r
        except Exception as e:  # the phone may be restarting its test helper
            print('  ', type(e).__name__, str(e)[:120])
        time.sleep(every)
    return False


def note(ok, what, more=''):
    report.append(f"{'PASS' if ok else 'FAIL'}  {what}{'  ' + str(more) if more else ''}")
    print(report[-1], flush=True)
    return ok


def snap(name):
    global shots
    shots += 1
    (OUT / f'{shots:02d}-{name}.png').write_bytes(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True, timeout=60).stdout)
    try:
        (OUT / f'{shots:02d}-{name}.txt').write_text('\n'.join(n[0] for n in phone.seen() if n[0]))
    except Exception as e:
        print('   no words for this picture:', e)


class Phone:
    def __init__(self):
        self.d = uiautomator2.connect()
        self.d.settings['wait_timeout'] = 1

    def seen(self):
        """What a screen reader would find: (words, middle x, middle y, on or off)."""
        out = []
        for m in re.finditer(r'<node [^>]*>', self.d.dump_hierarchy()):
            a = dict(re.findall(r'([\w-]+)="([^"]*)"', m[0]))
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', a['bounds']))
            out.append((f"{a.get('text', '')} {a.get('content-desc', '')}".replace('&#10;', ' ').replace('&amp;', '&').strip(), (x1 + x2) // 2, (y1 + y2) // 2, a.get('checked'), a.get('checkable')))
        return out

    def find(self, words, secs=12):
        return until(lambda: next((n for n in self.seen() if re.search(words, n[0])), None), secs)

    def tap(self, words, secs=12):
        for _ in range(5):  # scrolls down when it is not on the screen yet
            if n := self.find(words, secs):
                for _ in range(6):  # a page that is still moving would take the tap somewhere else
                    time.sleep(.4)
                    was, n = n, self.find(words, 3) or n
                    if was[1:3] == n[1:3]:
                        break
                if n[2] < height - 40:
                    sh(f'input tap {n[1]} {n[2]}')
                    time.sleep(1.5)
                    return n
            sh(f'input swipe {width // 2} {height * 3 // 4} {width // 2} {height // 3} 400')
            secs = 3
        return None


def allow(words):
    """Android ignores a tap while its question is still sliding in, so this looks whether the question went away."""
    for _ in range(4):
        time.sleep(1.5)
        if not phone.tap(words, 10) or not phone.find(words, 2):
            break
    return not phone.find(words, 1)


def start(*taps):
    """Opens the app afresh and taps through it. Android forgets a stopped app's alarms, so never use this while one is set."""
    sh('input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard')
    sh(f'am force-stop {APP}')
    sh(f'am start -W -n {APP}/.MainActivity')
    time.sleep(3)
    for words in taps:
        if not phone.tap(words, 20):
            snap('stuck')
            raise LookupError(f'nothing on the screen says "{words}"')


def clock(when):
    sh('settings put global auto_time 0')
    sh(f"date {when:%m%d%H%M%Y.%S}")
    time.sleep(1)


def running():
    return sh(f'pidof {APP}').strip()


def close():
    """Leaves the app and lets Android close it, as it does with apps nobody is using."""
    sh('input keyevent KEYCODE_HOME')
    return until(lambda: (sh(f'am kill {APP}'), not running())[1], 60, 3)


def ringing():
    """On the screen, or as a notification that sounds."""
    n = sh('dumpsys notification --noredact')
    return bool(re.search(rf'NotificationRecord\([^\n]*pkg={APP}', n))


def sounding(secs=0):
    """Who is making sound on the alarm volume, or nothing. A notification's sound is listed as started. Our own player starts by setting
    the speed, which Android lists as idle, so for that one this asks which app keeps the speaker awake."""
    def now():
        players = [l.strip() for l in sh('dumpsys audio').splitlines() if 'USAGE_ALARM' in l and 'AudioPlaybackConfiguration' in l]
        speaker = [l.strip() for l in sh('dumpsys power').splitlines() if 'AudioMix' in l]
        with open(OUT / 'sound.txt', 'a') as f:
            f.write(sh('date') + '\n'.join(l[:240] for l in players + speaker) + '\n\n')
        if any('state:started' in l for l in players):
            return 'the notification'
        if any(f'u/pid:{uid}/' in l for l in players) and any(re.search(rf'\b{uid}\b', l) for l in speaker):
            return 'the app itself'
        return None
    return until(now, secs, .3)


def awake():
    return 'mWakefulness=Awake' in sh('dumpsys power')


def front():
    return APP in ''.join(l for l in sh('dumpsys activity activities').splitlines() if 'ResumedActivity' in l)


def crashes():
    return [l for l in adb('logcat', '-d').splitlines() if 'FATAL EXCEPTION' in l or ' E AndroidRuntime' in l]


def planned():
    """What Android has set for the app, for the report."""
    lines = sh('dumpsys alarm').splitlines()
    return [' '.join(x.strip() for x in lines[i:i + 3])[:260] for i, l in enumerate(lines) if APP in l and 'RTC_WAKEUP' in l][:1]


def part(f):
    print(f'\n== {f.__doc__}', flush=True)
    try:
        f()
    except Exception as e:
        note(False, f.__doc__, f'{type(e).__name__}: {e}')
        snap('error')


# ---------------------------------------------------------------- the checks

def opens():
    """Opens, and a sample person can look around"""
    start('^Log in$')
    note(phone.tap('^Aarav', 20), 'the login page opens')
    note(phone.find('Hello, Aarav', 20), 'the sample athlete gets in')
    snap('today')
    start('^Your profile$', '^Premium')
    note(phone.find('Payments are not connected yet, so nothing is charged', 20) and not phone.find('Start Premium', 2), 'Premium is a free preview, with nothing to buy')
    snap('premium')


def camera():
    """The camera counter runs in the finished app"""
    sh('logcat -c')
    start('^Train$', '^Count reps', '^Squats$')
    note(phone.tap('Start the camera', 20), 'the counter page opens')
    note(phone.find('(?i)while using the app', 15) and allow('(?i)while using the app'), 'Android asks before the camera is used')
    note(until(lambda: not phone.find('Starting the camera', 1), 40) and not phone.find('cannot run|busy in another|No camera was', 1), 'the camera starts')
    # The camera of this phone plays a film of three drawings: a person who stands, squats, squats low and stands again.
    note(n := phone.find(r'^\d+° at the knee', 30), 'it follows the person', n and n[0])
    snap('camera')
    panel = Image.open(max(OUT.glob('*-camera.png'))).convert('RGB').crop((width // 5, height * 35 // 100, width * 4 // 5, height * 60 // 100))
    colours = len(panel.getcolors(1 << 24))
    note(colours > 100, 'the camera picture is on the screen', f'{colours} colours')
    time.sleep(12)
    snap('camera-later')
    note(running() and front(), 'it is still running')
    note(phone.tap('^Finish$', 5) and (n := phone.find(r'\d+ of \d+ with clean form', 10)), 'it counted the squats', n and n[0])
    snap('counted')
    log = adb('logcat', '-d')
    (OUT / 'log-camera.txt').write_text(log)
    note(m := re.search('Camera pictures arrive.*', log), 'its pictures reach the counter', m and m[0])
    note('FATAL EXCEPTION' not in log, 'nothing crashed')
    blocked = [l for l in log.splitlines() if 'cct' in l.lower()]
    (OUT / 'app-log.txt').write_text(adb('logcat', '-d', '-s', 'Deltoid', 'flutter', 'AndroidRuntime'))
    (OUT / 'usage-reports.txt').write_text('\n'.join(blocked) or 'No line about usage reports at all.')
    note(not [l for l in log.splitlines() if 'Making request to' in l or 'firebaselogging' in l], 'no usage report is sent to Google', f'{len(blocked)} lines about it')


def permits():
    """The alarm page says what the phone must allow"""
    start('^Wake-up alarm$')
    note(phone.find('It stops when you have done your reps', 20), 'the alarm page opens')
    switch = until(lambda: next((n for n in phone.seen() if n[4] == 'true'), None), 10)
    if not note(switch, 'there is a switch to turn it on'):
        return
    if switch[3] != 'true':
        sh(f'input tap {switch[1]} {switch[2]}')
    time.sleep(2)
    note(phone.find('more step', 10), 'it lists what is missing')
    snap('alarm-needs')
    note(phone.tap('Let it make a sound', 5), 'asking for notifications')
    note(phone.find('^Allow$', 10) and allow('^Allow$'), 'Android shows its own question')
    note(phone.tap('Let it ring on time', 5), 'asking for alarms')
    time.sleep(2)
    snap('android-settings')
    page = ' '.join(n[0] for n in phone.seen())
    note(re.search('(?i)alarms? (&|and) reminders', page), 'the right settings page opens')
    if s := next((n for n in phone.seen() if n[4] == 'true'), None):
        sh(f'input tap {s[1]} {s[2]}')
    time.sleep(1)
    sh('input keyevent KEYCODE_BACK')
    time.sleep(2)
    if not phone.find('It stops when you have done your reps', 5):
        sh(f'am start -n {APP}/.MainActivity')
    sh(f'appops set {APP} USE_FULL_SCREEN_INTENT allow')
    time.sleep(2)
    snap('alarm-ready')
    note(not phone.find('Let it (make|ring)', 3), 'the list empties once allowed')
    note('window=0 ' in ''.join(planned()), 'Android will ring it to the minute', planned())


def closed():
    """The alarm rings when the app is closed and the phone is asleep"""
    clock(day)
    time.sleep(3)  # a changed clock wakes the app for a moment, to plan its alarm again
    note(close(), 'Android closed the app')
    sh('input keyevent KEYCODE_SLEEP')
    time.sleep(3)
    note(not awake() and not running(), 'the screen is off and the app is not running', f'{sh("date").strip()}, next alarm {planned()}')
    note(until(lambda: ringing() or front(), 80), 'it rang by itself', sh('date').strip())
    note(until(awake, 10), 'it woke the screen')
    note(s := sounding(15), 'it makes a sound on the alarm volume', s)
    time.sleep(4)
    snap('ringing')
    note(front(), 'it opened on the lock screen')


def again():
    """Leaving does not stop it"""
    sh('input keyevent KEYCODE_HOME')
    note(until(lambda: not front(), 10), 'left the app')
    note(until(ringing, 80, 2), 'it rang again within a minute', sh('date').strip())
    note(s := sounding(10), 'and it sounds without the app being open', s)
    snap('ringing-again')


def reps():
    """Only the reps stop it"""
    sh(f'am start -n {APP}/.MainActivity')
    note(phone.tap('No camera', 20), 'the reps page is there')
    for _ in range(30):
        if not (n := phone.find('Tap once for each rep', 3)):
            break
        sh(f'input tap {n[1]} {n[2]}')
        time.sleep(1.2)
    note(phone.find('Good morning', 10), 'the reps are done')
    snap('done')
    time.sleep(3)
    note(not ringing() and not sounding(3), 'it is quiet')
    note(close(), 'closed again')
    time.sleep(70)
    note(not ringing() and not front(), 'and it stays quiet', f'next alarm {planned()}')


def restart():
    """It still rings after a restart, without opening the app"""
    global phone
    crash.extend(crashes())  # the log does not survive
    (OUT / 'log-before-restart.txt').write_text('\n'.join(adb('logcat', '-d').splitlines()[-6000:]))
    adb('reboot')
    time.sleep(15)
    adb('wait-for-device', t=240)
    until(lambda: sh('getprop sys.boot_completed').strip() == '1', 240, 3)
    adb('root')
    time.sleep(5)
    adb('wait-for-device')
    time.sleep(25)  # Android tells apps about the restart a little later
    note(not front(), 'restarted, and the app was not opened')
    note('window=0 ' in ''.join(planned()), 'Android has the alarm again', planned())
    sh('cmd alarm set-timezone Asia/Kolkata')  # this phone forgets it
    clock(day + dt.timedelta(days=1))
    sh('input keyevent KEYCODE_SLEEP')
    note(until(lambda: ringing() or front(), 90), 'it rang', sh('date').strip())
    note(s := sounding(15), 'it sounds', s)
    time.sleep(5)
    phone = Phone()
    snap('ringing-after-restart')


def watch():
    """Health Connect asks, and gives what was allowed"""
    clock((day + dt.timedelta(days=1)).replace(hour=12))  # in the first half hour the app opens on the alarm
    start('How did you sleep|^Check in')
    note(phone.tap('Fill in from your watch', 20), 'the check-in offers it')
    if phone.find('Get started', 8):
        phone.tap('^Get started$', 5)  # Google's own welcome, once per phone
    asks = phone.find('Deltoid', 10)
    snap('health-connect')
    kinds = set()
    for way in (.7, .3), (.7, .3), (.3, .7), (.3, .7):
        kinds |= {k for k in ('Sleep', 'Steps', 'Resting heart rate', 'Exercise', 'Distance') if any(re.search(f'^{k}', n[0]) for n in phone.seen())}
        sh(f'input swipe {width // 2} {int(height * way[0])} {width // 2} {int(height * way[1])} 500')
        time.sleep(1.5)
    note(asks and len(kinds) == 5, 'Android shows what Deltoid wants to read, and no more', sorted(kinds))
    phone.tap('(?i)allow all', 5)
    phone.tap('^Allow$', 5)
    note(phone.find('Your watch (has shared nothing new|filled in)', 20), 'back in Deltoid, it looked')
    snap('checkin')
    start('^Your profile$')
    note(phone.tap('Watch and health apps', 15), 'the profile has a way back to these settings')
    time.sleep(3)
    snap('health-settings')


adb('root')
time.sleep(4)
adb('wait-for-device')
sh('cmd alarm set-timezone Asia/Kolkata')
sh('settings put system screen_off_timeout 1800000')
sh('input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard')
adb('uninstall', APP)
print(adb('install', '-r', APK, t=300))
uid = re.search(r'(?:userId|appId)=(\d+)', sh(f'dumpsys package {APP}'))[1]
width, height = map(int, re.findall(r'(\d+)x(\d+)', sh('wm size'))[-1])
phone = Phone()
# The sample alarm is at 6:00 on weekdays. A Tuesday, so the day after a restart is a weekday too.
day = dt.datetime.now().replace(hour=5, minute=59, second=15, microsecond=0) + dt.timedelta(days=1)
while day.weekday() != 1:
    day += dt.timedelta(days=1)

crash = []
for f in {'person': (opens, camera, watch), 'alarm': (opens, permits, closed, again, reps, restart)}[sys.argv[3]]:
    part(f)

crash += crashes()
note(not [l for l in crash if APP in l], 'no crash at any time')
(OUT / 'crashes.txt').write_text('\n'.join(crash[:200]))
bad = sum(r.startswith('FAIL') for r in report)
(OUT / 'report.txt').write_text('\n'.join(report) + f'\n\n{len(report) - bad} passed, {bad} failed\n')
print(f'\n{len(report) - bad} passed, {bad} failed')
sys.exit(1 if bad else 0)
