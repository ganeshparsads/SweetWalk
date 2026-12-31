"""Looks at what a release is made of and says everything that's wrong with it. It names a thing, and never shows what it holds.

  inside.py settings            the helper's address and keys, the way the workflow has them
  inside.py built SweetWalk.app    the app, before Apple signs it
  inside.py signed SweetWalk.app   the app that Apple signed
  inside.py by-hand SweetWalk.app  an app that somebody archived on their own Mac (docs/releasing.md)
  inside.py final SweetWalk.app    an app for the App Store, before it's signed. built.sh asks for it when SWEETWALK_FINAL is set
  inside.py for-review SweetWalk.app  an app for the App Store the way Apple would get it
  inside.py words               everything a release could say, in the repo as it is now. npm test asks for it
"""
import json, os, plistlib, re, struct, subprocess, sys
from pathlib import Path

REPO, APP, WIDGETS, KNOCK = Path(__file__).resolve().parents[2], 'app.sweetwalk.ios', 'PlugIns/SweetWalkWidgets.appex', 'PlugIns/SweetWalkKnock.appex'
# Where the helper lives: the name of a public computer, without https://, a number or a slash.
HOST = re.compile(r'(?!.*\.(?:local|localhost|lan|home|internal|test|example|invalid)$)(?!(?:.*\.)?example\.)(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}')
KEY = re.compile(r'[A-Za-z0-9_-]{43}')
SETTINGS = {'SWEETWALK_HOME': HOST, 'SWEETWALK_KEY': KEY, 'SWEETWALK_RUNNER': HOST, 'SWEETWALK_RUNNER_KEY': KEY}
# Where the letters between friends lie. It may be missing, and then there are no friends in the app.
FRIENDS = 'SWEETWALK_FRIENDS'
# Where people can write to us. It may be missing too, and then the app says nothing about that.
MAIL = 'SWEETWALK_MAIL'
LETTERS = re.compile(rf'[A-Za-z0-9._+-]+@{HOST.pattern}')
# The ways back from Google's and Facebook's pages about signing in. Either may be missing, and then nobody signs in that way.
GOOGLE, FACEBOOK = 'SWEETWALK_GOOGLE', 'SWEETWALK_FACEBOOK'
BACKS = {GOOGLE: re.compile(r'com\.googleusercontent\.apps\.\d{6,20}-[a-z0-9]{10,64}'), FACEBOOK: re.compile(r'fb\d{5,20}')}
# What Apple sells in the app. It may be missing as well, and then there's nothing to buy in it and no board about money.
PLUS = 'SWEETWALK_PLUS'
GOODS = re.compile(rf'{re.escape(APP)}(?:\.[a-z0-9]+)+')
MAYBE = {FRIENDS: HOST, MAIL: LETTERS, **BACKS, PLUS: GOODS}
# The one address the app keeps for good, as somebody has decided it. It isn't in the repo, and naming it is what says that an app is for the App Store.
FINAL = 'SWEETWALK_FINAL'
# Addresses that a host gives away with an account. They're gone or somebody else's when the account is, and every copy of the app would go on asking there.
LENT = re.compile(r'(?:.*\.)?(?:workers\.dev|pages\.dev|trycloudflare\.com|onrender\.com|ngrok(?:-free)?\.(?:app|io|dev)|ts\.net|vercel\.app|netlify\.app|fly\.dev|herokuapp\.com|railway\.app)')
# What the app may do on a phone beyond what every app may. Apple adds these four itself.
RIGHTS = {'application-identifier', 'com.apple.developer.team-identifier', 'get-task-allow', 'beta-reports-active'}
# And these five come with friends: a link to our own address opens the app, their phones can ring this one, the part that opens what they've sent finds the names beside the bells in its own place in the keychain, somebody can sign in with Apple, and finished walks can go into Apple Health. They're in one file, and the app offers the last two only when it was signed with that.
LINKS, PUSH, PLACES, SIGN_IN, HEALTH, FILE = 'com.apple.developer.associated-domains', 'aps-environment', 'keychain-access-groups', 'com.apple.developer.applesignin', 'com.apple.developer.healthkit', 'SweetWalk/Friends.entitlements'
# Apple's number for the team, which comes before everything that's the team's. Nobody but Xcode knows it, and nothing here says it.
TEAM = '$(AppIdentifierPrefix)'
PROGRAM, OTHER_PROGRAMS = b'\xcf\xfa\xed\xfe', (b'\xce\xfa\xed\xfe', b'\xca\xfe\xba\xbe', b'\xbe\xba\xfe\xca', b'\xca\xfe\xba\xbf')
NOT_FOR_PHONES = {'.xcconfig', '.entitlements', '.p8', '.p12', '.pem', '.key', '.cer', '.env', '.xctest', '.swift', '.mjs', '.py', '.sh', '.yml'}
PRIVATE_ADDRESS = re.compile(rb'(?<![\d.])(?:10\.\d{1,3}|127\.\d{1,3}|192\.168|172\.(?:1[6-9]|2\d|3[01]))\.\d{1,3}\.\d{1,3}(?![\d.])')
# The two looks at an app for the App Store.
STORE = ('final', 'for-review')
# Apple takes no app that calls itself unfinished, and nobody should read what this one was called before. Swift keeps short words where a look at the program can't find them, so both the repo and the program are gone through.
UNFINISHED = re.compile(r'\b(?:betas?|tests?|testing|testers?|demos?|trials?|coming soon|samples?|hackathons?|detours?|de prueba|de muestra|demostraci(?:o|ó)n(?:es)?|próximamente)\b', re.I)
OUR_FILES = re.compile(r'(?:\S+ @ )?(?:ios/)?SweetWalk/[\w./-]+:?')
# Practice says that its money is for testing, because it has to. Those sentences are the only exception, one by one. The names are for programs, and no person reads them.
SAID = json.loads((REPO / 'ios/ci_scripts/words.json').read_text(encoding='utf-8'))
wrong = []


def theirs(name): return name.replace('SWEETWALK', 'HELPER')


# Xcode may start this with a language in which our own files can't be read, so it's always said how they are written.
def text(file): return file.read_text(encoding='utf-8')


def settings():
    for setting, shape in [*SETTINGS.items(), *MAYBE.items()]:
        name = theirs(setting)
        value = os.environ.get(name, '')
        if not value and setting in MAYBE: continue
        if not value: wrong.append(f'{name} is missing in the workflow')
        elif not shape.fullmatch(value): wrong.append(f'{name} has to be ' + ({HOST: 'the name of a public computer and nothing else', LETTERS: 'one mail address and nothing else', BACKS[GOOGLE]: "the client number turned round, as Google shows it, and nothing else", BACKS[FACEBOOK]: "fb and the app's number at Facebook, and nothing else", GOODS: 'the name of something this app sells and nothing else'}.get(shape) or '43 letters, digits, - or _, the way the helper makes its keys'))
        elif shape is KEY:
            # A key that's written in the repo is no secret. The one the tests use is there.
            found = subprocess.run(['git', '-C', str(REPO), 'grep', '-qF', '-f', '-', os.environ['CI_COMMIT']], input=value.encode(), capture_output=True).returncode
            if found != 1: wrong.append(f"{name} is written in the repo, so it's no secret" if found == 0 else f"nobody could tell whether {name} is written in the repo")


def final():
    """The address for good, from Xcode's surroundings or from the settings of this copy, and nothing if nobody has said which one it is."""
    file = REPO / 'ios/Local.xcconfig'
    said = os.environ.get(FINAL, '') or ''.join(re.findall(rf'^{FINAL} *= *(\S+) *$', text(file), re.M)[-1:] if file.is_file() else [])
    if not said: wrong.append(f'nobody has said which address is the final one ({FINAL} in ios/Local.xcconfig)')
    elif not HOST.fullmatch(said): wrong.append(f'{FINAL} has to be the name of a public computer and nothing else')
    elif LENT.fullmatch(said): wrong.append(f"{FINAL} is an address that a host only lends us, so it can't be the final one")
    else: return said
    return None


def right_values(how):
    """What each setting has to be. For an app made by hand nobody knows the values, so only their shape counts."""
    version = re.search(r'^MARKETING_VERSION = (.+)$', text(REPO / 'ios/SweetWalk.xcconfig'), re.M)[1]
    if how in STORE:
        # All three lead to the one address, and somebody has to be there who can be written to.
        known = final(); front = re.compile(re.escape(known)) if known else HOST
        return {**right_values('by-hand'), 'SWEETWALK_HOME': front, 'SWEETWALK_RUNNER': front, FRIENDS: re.compile(f'(?:{front.pattern})?')}
    if how == 'by-hand': return {**SETTINGS, FRIENDS: re.compile(f'(?:{HOST.pattern})?'), 'SWEETWALK_RIGHTS': re.compile(f'(?:{re.escape(FILE)})?'), MAIL: re.compile(f'(?:{LETTERS.pattern})?'), **{s: re.compile(f'(?:{way.pattern})?') for s, way in BACKS.items()}, PLUS: re.compile(f'(?:{GOODS.pattern})?'), 'SWEETWALK_SHARED': 'YES', 'SWEETWALK_COMMIT': re.compile('[0-9a-f]*'), 'MARKETING_VERSION': version, 'CURRENT_PROJECT_VERSION': re.compile('[1-9][0-9]*')}
    return {**{s: os.environ[theirs(s)] for s in SETTINGS}, FRIENDS: os.environ.get(theirs(FRIENDS), ''), 'SWEETWALK_RIGHTS': FILE if os.environ.get(theirs(FRIENDS)) else '', MAIL: os.environ.get(theirs(MAIL), ''), **{s: os.environ.get(theirs(s), '') for s in BACKS}, PLUS: os.environ.get(theirs(PLUS), ''), 'SWEETWALK_SHARED': 'YES', 'SWEETWALK_COMMIT': os.environ['CI_COMMIT'], 'MARKETING_VERSION': version, 'CURRENT_PROJECT_VERSION': os.environ['CI_BUILD_NUMBER']}


def listed(folder, source, values):
    """The app's own list, Info.plist, says what XcodeGen wrote, with every setting in its place."""
    if not (folder / 'Info.plist').is_file():
        wrong.append(f'{folder.name} is missing')
        return {}
    have, want = plistlib.loads((folder / 'Info.plist').read_bytes()), plistlib.loads((REPO / 'ios' / source / 'Info.plist').read_bytes())
    for name, right in want.items():
        if isinstance(right, str): right = {f'$({k})': v for k, v in values.items()}.get(right, right)
        if isinstance(right, str) and right.startswith(TEAM): right = re.compile('[A-Z0-9]{10}\\.' + re.escape(right[len(TEAM):]))
        if name not in have: wrong.append(f'{folder.name} has no {name}')
        elif not (right.fullmatch(str(have[name])) if isinstance(right, re.Pattern) else have[name] == right): wrong.append(f"{folder.name}: {name} isn't what it has to be")
    # The words for the local network are only in a copy for trying things out, and whoever asks for more than the repo says gets questions from Apple.
    for name in have:
        if name.endswith('UsageDescription') and name not in want: wrong.append(f'{folder.name} asks for something that no release asks for: {name}')
    return have


def loaded(program):
    """What a phone loads of a program: its code and its words. The rest is names for a debugger, which Apple takes out later."""
    parts, at = [], 32
    for _ in range(struct.unpack_from('<I', program, 16)[0]):
        kind, size = struct.unpack_from('<II', program, at)
        if kind == 0x19 and program[at + 8:at + 24].rstrip(b'\0') != b'__LINKEDIT':
            start, length = struct.unpack_from('<QQ', program, at + 40)
            parts.append(program[start:start + length])
        at += size
    return b''.join(parts)


def lines():
    """Every line that the app is made of, with its file, and whether it's only for us: in ios/SweetWalk/Debug, or behind #if DEBUG anywhere else."""
    folders = [REPO / 'ios' / d for d in ('SweetWalk', 'Shared', 'SweetWalkWidgets', 'SweetWalkKnock', 'SweetWalkKit/Sources')]
    for d in folders:
        if not any(d.rglob('*.swift')): wrong.append(f"nobody could tell which parts are only for us, because {d.relative_to(REPO)} has none")
    for f in (f for d in folders for f in d.rglob('*.swift')):
        behind = []
        for line in text(f).splitlines():
            if way := re.match(r'\s*#(if|elseif|else|endif)\b\s*(\w*)\s*$', line) or re.match(r'\s*#(if|elseif)\b()', line):
                if way[1] in ('elseif', 'else', 'endif'): behind.pop()
                if way[1] != 'endif': behind.append(way[1] != 'else' and way[2] == 'DEBUG')
            else: yield f, line, any(behind) or f.parent.name == 'Debug'


def only_for_us():
    """The names of everything that no release may have in it."""
    kind = re.compile(r'(?:@?\w+(?:\([^)]*\))? )*(?:enum|struct|class|actor) (\w+)')
    return {found[1].encode() for _, line, ours in lines() if ours and (found := kind.match(line))}


def quoted(line):
    """What stands in quotation marks in a line of Swift, also inside another one. What's filled in later is a %."""
    found, inside, at = [], [], 0
    while at < len(line):
        c, here = line[at], inside[-1] if inside else None
        if isinstance(here, list):
            if c == '"': found.append(''.join(inside.pop()))
            elif line.startswith('\\(', at): here.append('%'); inside.append(0); at += 1
            else: here.append(line[at:at + 2] if c == '\\' else c); at += c == '\\'
        elif c == '"': inside.append([])
        elif here is None: at += len(line) if line.startswith('//', at) else 0
        elif c == ')' and not here: inside.pop()
        elif c in '()': inside[-1] += 1 if c == '(' else -1
        at += 1
    return found


def unfinished(said):
    """The word in it that no release says, if there's one."""
    said = re.sub(r'%\d', '%', said).strip()
    pieces = [piece.strip() for sentence in SAID['practice'] for piece in (sentence, *sentence.split('%'))]
    return None if said in SAID['names'] or said in pieces or OUR_FILES.fullmatch(said) else (found := UNFINISHED.search(said)) and found[0]


def values(it):
    """Everything a list says, however deep. Our own settings are looked at one by one elsewhere, and what they hold is never told."""
    if isinstance(it, dict): return [v for k, x in it.items() if not k.startswith('SweetWalk') for v in values(x)]
    return [v for x in it for v in values(x)] if isinstance(it, list) else [it] if isinstance(it, str) else []


def words():
    """Goes through everything a release could say, before there is one."""
    heard, long = set(), False
    for f, line, ours in lines():
        # A tool of ours in the same folder isn't part of the app.
        if ours or 'sweetwalk-' in f.parent.name: continue
        if line.count('"""') % 2: long = not long; continue
        for said in [line.strip()] if long else quoted(line):
            heard.add(re.sub(r'%\d', '%', said))
            if word := unfinished(said): wrong.append(f'{f.relative_to(REPO)} says "{word}", which sounds unfinished: "{said}"')
    for f in [*(REPO / 'ios').glob('SweetWalk*/Info.plist'), *(REPO / 'ios/SweetWalk').glob('*.lproj/*.strings'), REPO / 'shared/places.json']:
        # The names of lists are for iOS. In a list of words both sides are, up to the last of them.
        for said in values(plistlib.loads(f.read_bytes())) if f.suffix == '.plist' else quoted(text(f).replace('\n', ' ')):
            if word := unfinished(said): wrong.append(f'{f.relative_to(REPO)} says "{word}", which sounds unfinished: "{said}"')
    for gone in sorted({*SAID['practice'], *SAID['names']} - heard): wrong.append(f'ios/ci_scripts/words.json lets the app say "{gone}", and it doesn\'t any more')


def sentences(program):
    """Whatever a program could say that has one of those words in it. Swift ends each sentence with a nought, and what isn't one can't be printed."""
    found, program = set(), program + b'\0'
    for word in re.finditer(UNFINISHED.pattern.encode(), program, re.I):
        said = program[program.rfind(b'\0', 0, word.start()) + 1:program.find(b'\0', word.end())].decode('utf-8', 'replace')
        if said.isprintable(): found.add(said)
    return found


def words_inside(app):
    """The same in an app that's built: its programs, its lists and what lies beside them."""
    for f in sorted(f for f in app.rglob('*') if f.is_file()):
        name, data = str(f.relative_to(app)), f.read_bytes()
        if data[:4] == PROGRAM: said = sentences(loaded(data))
        elif f.suffix in ('.plist', '.strings'): said = values(plistlib.loads(data))
        elif f.suffix == '.json': said = [data.decode()]
        else: continue
        for word in sorted({w for s in said if (w := unfinished(s))}): wrong.append(f'{name} says "{word}", and only practice may say anything like that (ios/ci_scripts/words.json)')


def contents(app):
    ours = only_for_us()
    tests_key, programs = json.loads(text(REPO / 'shared/sealed.json'))['key'].encode(), set()
    for f in sorted(f for f in app.rglob('*') if f.is_file()):
        name, data = str(f.relative_to(app)), f.read_bytes()
        if f.suffix in NOT_FOR_PHONES or f.name in NOT_FOR_PHONES: wrong.append(f"{name} doesn't belong on a phone")
        if tests_key in data: wrong.append(f"{name} has the tests' key in it")
        if data[:4] in OTHER_PROGRAMS: wrong.append(f"{name} isn't made for an iPhone")
        words = data
        if data[:4] == PROGRAM:
            programs.add(name)
            words = loaded(data)
            for part in sorted(ours):
                if re.search(rb'\b' + part + rb'\b', words): wrong.append(f'{name} has {part.decode()} in it, which is only for us')
        if PRIVATE_ADDRESS.search(words): wrong.append(f'{name} has the address of a computer on a private network in it')
        if b'/Users/' in words: wrong.append(f"{name} has a folder of somebody's Mac in it")
    if programs != {'SweetWalk', f'{WIDGETS}/SweetWalkWidgets', f'{KNOCK}/SweetWalkKnock'}: wrong.append(f"it has to have three programs, the app, its widget and what opens a friend's knock, and it has {len(programs)}: {', '.join(sorted(programs))}")
    if not (app / 'places.json').is_file(): wrong.append('places.json is missing')


def signature(folder, bundle, place=None, friends=''):
    """`place` is where the app says it leaves the names beside the bells, and `friends` where their letters go. Only the app has those."""
    is_app = place is not None
    def sign(*ask): return subprocess.run(['codesign', *ask, str(folder)], capture_output=True)
    # What codesign says names the team and a person, so none of it is repeated.
    if sign('--verify', '--deep', '--strict').returncode: wrong.append(f"{folder.name}: the signature doesn't fit what's inside")
    said = sign('-d', '--entitlements', '-', '--xml').stdout
    rights = plistlib.loads(said) if said else {}
    team = rights.get('com.apple.developer.team-identifier')
    if friends:
        if rights.pop(LINKS, None) != [f'applinks:{friends}']: wrong.append(f"{folder.name} isn't the app that a friend's link to our own address opens")
        if rights.pop(PUSH, None) != 'production': wrong.append(f"{folder.name} can't be rung by a friend's phone, because Apple's service for that doesn't know it")
        # Its own comes first, because that's where the key for friends has always been.
        if rights.pop(PLACES, None) != [f'{team}.{APP}', f'{team}.{APP}.knock'] or place != f'{team}.{APP}.knock': wrong.append(f"{folder.name} doesn't leave the names beside the bells where only the part that opens a knock finds them")
        if rights.pop(SIGN_IN, None) != ['Default']: wrong.append(f'{folder.name} offers to sign somebody in with Apple, and may not ask Apple for that')
        # Asking for Health without this right ends the app.
        if rights.pop(HEALTH, None) is not True: wrong.append(f'{folder.name} offers to put walks into Apple Health, and may not')
    for extra in sorted(set(rights) - RIGHTS): wrong.append(f'{folder.name} may do something new: {extra}')
    if rights.get('get-task-allow'): wrong.append(f'{folder.name} is signed for a developer and not for testers')
    if not team or rights.get('application-identifier') != f'{team}.{bundle}': wrong.append(f'{folder.name} is signed as another app')
    if is_app and rights.get('beta-reports-active') is not True: wrong.append(f"{folder.name} isn't signed for TestFlight")


def app(how, path):
    values = right_values(how)
    have = listed(path, 'SweetWalk', {**values, 'DEVELOPMENT_LANGUAGE': 'en', 'EXECUTABLE_NAME': 'SweetWalk', 'PRODUCT_BUNDLE_IDENTIFIER': APP})
    listed(path / WIDGETS, 'SweetWalkWidgets', {**values, 'DEVELOPMENT_LANGUAGE': 'en', 'EXECUTABLE_NAME': 'SweetWalkWidgets', 'PRODUCT_BUNDLE_IDENTIFIER': f'{APP}.widgets'})
    listed(path / KNOCK, 'SweetWalkKnock', {**values, 'DEVELOPMENT_LANGUAGE': 'en', 'EXECUTABLE_NAME': 'SweetWalkKnock', 'PRODUCT_BUNDLE_IDENTIFIER': f'{APP}.knock'})
    if have.get('DTPlatformName') != 'iphoneos': wrong.append(f"{path.name} isn't made for an iPhone")
    # By hand nobody knows whether it should have friends. If it does, it has the rights as well.
    if bool(have.get('SweetWalkFriends')) != bool(have.get('SweetWalkRights')): wrong.append(f'{path.name} has friends without the rights that go with them, or the rights without friends')
    contents(path)
    if how in STORE and not have.get('SweetWalkMail'): wrong.append(f'{path.name} has no address where people can write to us ({MAIL}), and Apple wants one')
    if how in STORE: words_inside(path)
    if how not in ('signed', 'for-review'): return
    signature(path, APP, have.get('SweetWalkKnock', ''), os.environ.get(theirs(FRIENDS), '') if how == 'signed' else have.get('SweetWalkFriends', ''))
    signature(path / WIDGETS, f'{APP}.widgets')
    signature(path / KNOCK, f'{APP}.knock')
    # Apple writes this into a build that can never leave the team, and shows it as Internal in TestFlight.
    inside = have.get('TFInternalTestingOnly')
    if how == 'for-review' and inside: wrong.append(f'{path.name} is marked for internal testers only, so Apple would never take it for the App Store')
    if how == 'signed' and inside is not True: wrong.append(f"{path.name} isn't marked for internal testers only, so the workflow prepares it for more than that")


if __name__ == '__main__':
    how = sys.argv[1]
    if how not in ('settings', 'words', 'built', 'signed', 'by-hand', *STORE): sys.exit(__doc__)
    try: settings() if how == 'settings' else words() if how == 'words' else app(how, Path(sys.argv[2]))
    # What went wrong could quote a value, so only its kind is told.
    except Exception as e: wrong.append(f"nobody could look at all of it, because of a {type(e).__name__}")
    for line in wrong: print(f'error: {line}.', file=sys.stderr)
    sys.exit(1 if wrong else 0)
