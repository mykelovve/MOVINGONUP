# BoothLab Discovery support (startup script, runs before main).
# - Finds Discovery exports by itself (CharProfileTable.jsfb / ArenaData.jsfb / ENG.sdb) and saves one
#   as BoothLab's data folder when none is set.
# - Arenas AND characters are merged from every Discovery export found: the data folder first, then the
#   others newest first (an id already read keeps its first entry). Re-exports and new exports are
#   picked up automatically (export list refreshed every 2 minutes, file dates checked every read).
# - Names come from the chosen folder's ENG.sdb first, then every other Discovery ENG.sdb found.
# - A profile copied from a base character (e.g. a commentary Nigel made from Roman Reigns) uses its
#   own Discovery name; if that name is in no ENG.sdb it shows "<base> copy (#id)", never the base name.
import os, sys, json, time, re, threading
from nucleo import lectores

CUSTOM_KEY_START = 0xFFFF0000
_original_parts = lectores.bakeme_partes
_original_propsset = lectores.lee_propsset
_original_roster = lectores.lee_roster
_original_abre_sdb = lectores.abre_sdb
_original_arenas = lectores.lee_arenas
_LOG = []

def _log(msg):
    _LOG.append(msg)
    try:
        with open(os.path.join(_here(), 'boothlab_discovery.log'), 'a', encoding='utf-8') as fh:
            fh.write(time.strftime('%Y-%m-%d %H:%M:%S ') + msg + '\n')
    except OSError:
        pass

def _here():
    if getattr(sys, 'frozen', False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(os.path.abspath(__file__))

def _first(root, *options):
    for parts in options:
        p = os.path.join(root, *parts)
        if os.path.isfile(p):
            return p
    return None

def _files(root):
    return {
        'roster': _first(root, ('CharProfileTable.jsfb',), ('Roster', 'CharProfileTable.jsfb')),
        'arenas': _first(root, ('ArenaData.jsfb',), ('Arena', 'ArenaData.jsfb')),
        'sdb': _first(root, ('ENG.sdb',), ('Sdb', 'ENG.sdb')),
    }

# ---------- finding Discovery exports ----------
_SKIP = {'windows', 'program files', 'program files (x86)', 'programdata', '$recycle.bin', 'node_modules',
         '.git', 'appdata\\local\\temp', 'steamapps', 'packages', 'microsoft', 'google', 'mozilla', 'nvidia corporation'}
_FOUND = None
_FOUND_AT = 0.0
_REFRESHING = False

def _search_roots():
    home = os.path.expanduser('~')
    roots = [os.path.join(home, d) for d in ('Documents', 'Desktop', 'Downloads', 'OneDrive', 'Videos')]
    for env in ('LOCALAPPDATA', 'APPDATA'):
        if os.environ.get(env):
            roots.append(os.environ[env])
    for drive in 'CDEFGH':
        for d in ('Discovery', 'Modding', 'Mods', 'WWE2K26', 'WWE 2K26 Mods'):
            roots.append('%s:\\%s' % (drive, d))
    return [r for r in roots if os.path.isdir(r)]

def find_exports(max_depth=6, budget_s=8.0):
    """Folders holding Discovery character data, newest first."""
    global _FOUND, _FOUND_AT, _REFRESHING
    if _FOUND is not None:
        if time.time() - _FOUND_AT >= 120 and not _REFRESHING:
            # refresh in the background; keep answering with the list we have
            _REFRESHING = True
            def _bg():
                global _FOUND, _FOUND_AT, _REFRESHING
                try:
                    _FOUND_AT = time.time()
                    _FOUND = _scan(max_depth, budget_s)
                finally:
                    _REFRESHING = False
            threading.Thread(target=_bg, daemon=True).start()
        return _FOUND
    _FOUND = _scan(max_depth, budget_s)
    _FOUND_AT = time.time()
    return _FOUND

def _scan(max_depth, budget_s):
    t0 = time.time(); hits = {}
    for root in _search_roots():
        base_depth = root.rstrip('\\/').count(os.sep)
        for cur, dirs, files in os.walk(root):
            if time.time() - t0 > budget_s:
                break
            low = cur.lower()
            if any(s in low for s in ('\\appdata\\local\\temp', '\\node_modules', '\\.git')):
                dirs[:] = []; continue
            if cur.count(os.sep) - base_depth >= max_depth:
                dirs[:] = []
            dirs[:] = [d for d in dirs if d.lower() not in _SKIP]
            names = set(f.lower() for f in files)
            if 'charprofiletable.jsfb' in names or 'arenadata.jsfb' in names or 'eng.sdb' in names:
                parent = os.path.dirname(cur)
                top = parent if os.path.basename(cur).lower() in ('roster', 'arena', 'sdb') else cur
                f = _files(top)
                if f['roster'] or f['arenas']:
                    stamp = max(os.path.getmtime(p) for p in f.values() if p)
                    hits[top] = (stamp, f)
    found = [(k, v[1]) for k, v in sorted(hits.items(), key=lambda kv: -kv[1][0])]
    _log('found %d Discovery export(s): %s' % (len(found), '; '.join(k for k, _ in found[:6])))
    return found

def _config_path():
    return os.path.join(_here(), 'config.json')

_STAMP = re.compile(r'[-_ ]?\d{8}[-_]\d{6}$')

def _project(folder):
    return _STAMP.sub('', os.path.basename(folder.rstrip('\\/'))).casefold()

def _data_mtime(folder):
    f = _files(folder)
    times = [os.path.getmtime(p) for p in f.values() if p]
    return max(times) if times else 0.0

def _newer_same_project(cur):
    """A newer export of the same Discovery project (name without its date stamp)."""
    best, best_t = None, _data_mtime(cur)
    for top, f in find_exports():
        if os.path.normcase(top) != os.path.normcase(cur) and _project(top) == _project(cur) and f['roster']:
            t = _data_mtime(top)
            if t > best_t:
                best, best_t = top, t
    return best

def _save_folder(cfg, folder, why):
    cfg['bakeme'] = folder
    try:
        with open(_config_path(), 'w', encoding='utf-8') as fh:
            json.dump(cfg, fh, indent=2)
        _log('data folder set to %s (%s)' % (folder, why))
    except OSError as e:
        _log('could not save config.json: %s' % e)

# BoothLab re-reads the data only when the folder's date changes; a re-export rewrites files in
# Roster\ and Sdb\ without changing it. Report the newest data file's date for data folders.
_real_getmtime = os.path.getmtime
def _getmtime(path):
    t = _real_getmtime(path)
    try:
        if os.path.isdir(path) and (_files(path)['roster'] or _files(path)['arenas']):
            t = max([t, _data_mtime(path)] + [_data_mtime(top) for top, _ in find_exports()])
    except OSError:
        pass
    return t
os.path.getmtime = _getmtime

def _autoset_folder():
    try:
        with open(_config_path(), encoding='utf-8') as fh:
            cfg = json.load(fh)
    except (OSError, ValueError):
        cfg = {}
    cur = cfg.get('bakeme')
    if cur and os.path.isdir(cur) and (_files(cur)['roster'] or _files(cur)['arenas']):
        newer = _newer_same_project(cur)
        if newer:
            _save_folder(cfg, newer, 'newer export of the same project')
        return
    found = find_exports()
    if not found:
        _log('no Discovery arena or character data found; choose the folder in Settings')
        return
    both = [e for e in found if e[1]['roster'] and e[1]['arenas']]
    _save_folder(cfg, (both or found)[0][0], 'newest Discovery export found')

# ---------- reading ----------
def _arena_source_parts(root):
    newer = _newer_same_project(root) if root and os.path.isdir(root) else None
    if newer:
        _log('reading %s instead of the older %s' % (newer, root))
        root = newer
    parts = _original_parts(root)
    for key, path in _files(root).items():
        if path:
            parts[key] = path
    if not parts.get('roster') or not parts.get('sdb') or not parts.get('arenas'):
        for top, f in find_exports():
            for key in ('roster', 'arenas', 'sdb'):
                if not parts.get(key) and f.get(key):
                    parts[key] = f[key]
                    _log('%s taken from %s' % (key, top))
    return parts

def _read_seat_propset(ruta, datos=None):
    if os.path.basename(ruta).casefold() == 'propspositions.jsfb':
        raise lectores.Malo("PropsPositions.jsfb lists prop references. Select the arena's actual PropsSet .jsfb for seat coordinates.")
    return _original_propsset(ruta, datos)

class _MultiSdb(object):
    """The chosen ENG.sdb first, then every other Discovery ENG.sdb (newest first)."""
    def __init__(self, first):
        self.dbs = [first]
        seen = set()
        for _, f in find_exports():
            p = f.get('sdb')
            if p and p not in seen:
                seen.add(p)
                try:
                    db = _original_abre_sdb(p)
                    if db is not first:
                        self.dbs.append(db)
                except Exception as e:
                    _log("couldn't read %s: %s" % (p, e))
    def text(self, k):
        for db in self.dbs:
            try:
                t = db.text(k)
            except Exception:
                t = None
            if t and not t.startswith('DUMMY_'):
                return t
        return None
    def __getattr__(self, name):
        return getattr(self.dbs[0], name)

def _abre_sdb(ruta):
    return _MultiSdb(_original_abre_sdb(ruta))

def _read_roster_with_custom_names(path, db=None):
    roster = _original_roster(path, db)
    if db is None:
        return roster
    table = lectores._abre(path, 'Char')
    copies = 0; fixed = 0
    for row in table.tablas(table.raiz, 0):
        slot = table.escalar(row, 0, '<H')
        profile = table.tabla(row, 1)
        if slot is None or slot not in roster or profile is None:
            continue
        custom_key = table.escalar(profile, 7, '<I', 0) or 0
        display_key = table.escalar(profile, 8, '<I', 0) or 0
        if custom_key < CUSTOM_KEY_START or display_key >= CUSTOM_KEY_START:
            continue
        # a Discovery profile still pointing at a base-game display name
        name = lectores._texto(db, custom_key)
        if name and name != 'NON PLAYABLE CHARACTER':
            roster[slot][0] = name; fixed += 1
        else:
            base = roster[slot][0] or 'character'
            roster[slot][0] = '%s copy (#%d)' % (base, slot); copies += 1
    _log('roster %s: %d Discovery names used, %d copies without a name in any ENG.sdb' % (path, fixed, copies))
    return roster

def _others(path, key):
    """The same kind of file in every other Discovery export, newest first."""
    me = os.path.normcase(os.path.abspath(path))
    out = []
    for top, f in find_exports():
        p = f.get(key)
        if p and os.path.normcase(os.path.abspath(p)) != me:
            out.append(p)
    return out

def _merged_arenas(path, db=None):
    arenas = _original_arenas(path, db)
    added = 0
    for other in _others(path, 'arenas'):
        try:
            more = _original_arenas(other, db)
        except Exception as e:
            _log("couldn't read %s: %s" % (other, e)); continue
        for aid, a in more.items():
            if aid not in arenas:
                arenas[aid] = a; added += 1
            elif not arenas[aid].get('name') and a.get('name'):
                arenas[aid]['name'] = a['name']
    _log('arenas: %d from %s, %d more from other Discovery exports' % (len(arenas) - added, path, added))
    return arenas

def _merged_roster(path, db=None):
    roster = _read_roster_with_custom_names(path, db)
    added = 0
    for other in _others(path, 'roster'):
        try:
            more = _read_roster_with_custom_names(other, db)
        except Exception as e:
            _log("couldn't read %s: %s" % (other, e)); continue
        for cid, c in more.items():
            if cid not in roster:
                roster[cid] = c; added += 1
            elif not roster[cid][0] and c[0]:
                roster[cid][0] = c[0]
    _log('characters: %d from %s, %d more from other Discovery exports' % (len(roster) - added, path, added))
    return roster

lectores.bakeme_partes = _arena_source_parts
lectores.lee_arenas = _merged_arenas
lectores.lee_propsset = _read_seat_propset
lectores.abre_sdb = _abre_sdb
lectores.lee_roster = _merged_roster
try:
    _autoset_folder()
except Exception as e:
    _log('auto-detect failed: %s' % e)
