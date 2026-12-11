BoothLab 1.1.1 beta - Discovery auto-detect build (11 Dec 2026)

Replace your BoothLab.exe with this one (keep config.json next to it). Only the Discovery
module inside changed; the plugin (BoothSwap.dlp) is the same.

What's new in this build
- Arenas AND characters are read from ALL your Discovery exports together, not just the
  one data folder. Arenas from one export and characters from another all show up in
  the lists. If the same ID is in two exports, your chosen data folder wins, then the newest.
- It keeps reading automatically: changing, adding or removing an arena or a character in
  ANY export (or making a new export) reloads BoothLab's lists the next time it reads the
  data. No re-pointing the folder. New export folders are picked up within ~2 minutes.
- If your data folder only has arenas (or only characters), the missing part is filled in
  from your other exports instead of showing empty.

Still in from before
- Finds your Discovery exports by itself (CharProfileTable.jsfb / ArenaData.jsfb / ENG.sdb
  in Documents, Desktop, Downloads, OneDrive, AppData, X:\Discovery ...).
- Names come from your chosen ENG.sdb first, then every other Discovery ENG.sdb found.
- Copied profiles (Nigel #731 made from Roman Reigns) show their own Discovery name, or
  "Roman Reigns copy (#731)" if no ENG.sdb has it.
- A newer date-stamped export of the same project (MyProject-20261211-101500) replaces the
  older one automatically.
- boothlab_discovery.log next to BoothLab.exe lists every export found and how many arenas
  and characters came from each one.

Do NOT click "Update now" in BoothLab: the official update replaces this build.
After picking commentators, click Save - BoothSwap.txt is only written on Save.
