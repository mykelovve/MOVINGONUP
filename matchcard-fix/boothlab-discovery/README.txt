BoothLab 1.1.1 beta - Discovery auto-detect build (5 Dec 2026)

Replace your BoothLab.exe with this one (keep config.json next to it). Only the Discovery
module inside changed; the plugin (BoothSwap.dlp) is the same.

What's new
- Finds your Discovery export by itself (CharProfileTable.jsfb / ArenaData.jsfb / ENG.sdb
  in Documents, Desktop, Downloads, OneDrive, AppData, X:\Discovery ...). If no data folder
  is set, or the set one has no character data, the newest export found is used and saved.
- Names are read from your chosen ENG.sdb first, then every other Discovery ENG.sdb found.
- A profile copied from another character (your commentary Nigel #731 was made from
  Roman Reigns) now shows its own Discovery name. If that name is in no ENG.sdb it shows
  "Roman Reigns copy (#731)" instead of pretending to be Roman Reigns.
- Follows your changes: a re-export (new or removed characters) is picked up the next time
  BoothLab reads the data, and a newer date-stamped export of the same project
  (MyProject-20261205-101500) replaces the older one automatically.
- boothlab_discovery.log next to BoothLab.exe says which folders and ENG.sdb it used.

Do NOT click "Update now" in BoothLab: the official update replaces this build.
After picking commentators, click Save - BoothSwap.txt is only written on Save.
