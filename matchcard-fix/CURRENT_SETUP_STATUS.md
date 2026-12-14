# Current setup status (WWE 2K26 + Gorilla Studio / Moving Renders)

Last updated: 2026-12-05. Read this first when picking the work up again.

## Game and Moving Renders
- Game build: `WWE2K26_x64.exe` TimeDateStamp `0x6AED7585` (6 Nov 2026), SizeOfImage `0x3C760000`.
- Moving Renders 4.30 does not know this build ("game version: UNKNOWN", "match of 0").
  Fix: `movingrenders-build-patch/` - 12 bytes replace the 24 Sep 2026 build-table entry:
  stamp/size above, wrestler slot list `0x4AC0530` (MatchCast "slots" - 4), objects `0x4A44DF0`
  (MatchCast "objects"). Patched fingerprint `5F5AEEFEBEF4E4DE`, original 4.30 `43061CF2C38C3B72`.
- `Install_MovingRenders_Fix.bat` patches in place: the game's `Plugins` copy AND Gorilla Studio's own
  `engine\plugin` copy (Studio `GorillaStudio_v1.0.4` copies its original back otherwise).
  Re-run it after any Studio update. After a game update, redo the patch with the new build's
  timestamp/size and the addresses from a fresh `MatchCast.log` ("characters: ... slots, objects").
- Slot-order fix (5 Dec): 4.30 read the first 8 entries of the game's character table as the match
  wrestlers. In this build that table also holds the referee/others and is not in slot order, so 1v1s
  counted as 3-4 and renders landed on the wrong side/centre. `mr_slot_patch.py` adds a 137-byte helper
  in the .text slack (rva 0xdc70) that maps slot -> character via the slot list (v1+4, 8-byte entries,
  count at v1+0x800, same as MatchCast) and redirects the 4 reads (rva b283, b504, b5be, b887).
  Full-fix fingerprint `C950F0914C85E90E`. The install .bat applies it to original or build-only files.
- Moving Renders also needs `sign-in: OK` (sign in with the ORIGINAL Gorilla Studio).

## Match cards
- Working bake: `TITAVUSREVATCHCARD-<date>.cak` from the user's Discovery project `TITAVUSREVATCHCARD`
  (196 cards, all 8-type / 32 slots) + `aew2026-extended/AllOut_AllInDay_for_TITAVUSREVATCHCARD.zip`
  (All Out 2026, All In 2026 NIGHT rebuilt from Titavius' current card, All In DAY = NIGHT copies).
- Bake name must sort AFTER `titavius_*` (CakeHook mounts alphabetically; the later mod wins).
  A bake named `Movingrendersarenas-...` loaded before Titavius and lost; one baked as a new project
  was refused by the game. Keep exactly ONE card bake in `mods`.
- Tools: `tools/patch_layouts.py`, `tools/audit_layouts.py` (8 types: base 4 with a template card,
  then `3on3`,`6man`, then `1on2`,`1on3`).

## Mods that the game refuses (CakeHook retries them every 8 s for ~3.5 min -> matchup stalls)
`discovery_characters_alternates.cak`, `discovery_characters_TNA_past.cak`, `Rev24_NXT_2026.cak`
(+1 more on 4 Dec). Keep them and older duplicate bakes in `mods_off`.

## Plugins
- MatchCast: user runs the patched Nov 17 build (fingerprint `FE5B32EA12B5E66B...`), compatible.
  SkipIntro has no effect in it; FastBoot still works.
- BoothLab/BoothSwap 0.44: froze matchups only in the AEW arenas listed in `BoothSwap.txt`
  (800-849). Kept out; next step = `Plugins\boothswap.log` from a freezing run.
- StreamerFX 0.2.29: ported to the 6 Nov build (sent 5 Dec, not committed): its 12-entry hook table
  (.data rva 0x1e018, stride 0x30) +0x820, create_ib +0x830, all 16-byte checks verified against the
  user's exe. Patched fingerprint 7C08436D40A66CF1 (original 7C0192CEEB97FEF4).
- revap_plug.dlp (decrypts Rev's REVCAK01 caks via file-API hooks + Okinover runtime exe) and
  revap_studio.dlp (IAT-hooks Bink, arena videos/lighting): not yet tested cleanly with Moving Renders.
- UIExtended.asi: arena/character select extension (Arenas.ini, Character.ini), hooks
  onStartMatch, no Bink. Not yet ruled in or out for the AEW freeze.
- Rename to disable = name must END in `.off` (`x.off.dlp` still loads).

- AltBelts 2.1.4 beta: inactive on the 6 Nov build. Build table in .rdata: 2 entries of 0xC0 at rva 0x36480
  (exe file size qword, name ptr, 21 game addresses, +0xB8 stamp, +0xBC PE checksum) + 2 entries of 0x2C8 at
  rva 0x36600 (size key + 88 addresses). Builds known: 2026-10-07 (6AB5B298) and 2026-10-28 (6AD18546).
  No byte signatures, so a port needs the 28 Oct exe to map ~110 addresses (or the author's update).
- AltBelts 1.3 beta (older copy, 9 Dec): builds up to 2026-10-07 only; entry = size, name, 20 addresses
  (same first 20 as 2.1.4). 4 hooks carry prologue signatures (resolver/match/scene/props, entry offsets
  16/24/32/40). Found in the 6 Nov exe: resolver 0x140e2a0f0 (call site +0x210c ok), match 0x140a79e50,
  scene 0x140a95320, props 0x140a96080. Unverified: return-address checks (+0x30/+0x38), code range
  (+0x40/+0x48) and 12 globals (+0x50..+0xa8) -> still needs the 28 Oct exe to port safely.
- BoothSwap: 731 and 921 (like 538/720) never load -> every arena using them freezes at the matchup.
  9 Dec BoothSwap.txt: those seats set to '-' (game's own), Collision 801 tests Nigel 701.

## Helper scripts (in `movingrenders-build-patch/`)
`Install_MovingRenders_Fix.bat`, `Plugin_Test_Switch.bat` (move plugins out/in one at a time),
`Check_For_Claude.bat` (read-only report to the Desktop).

## Open items
- User to sign in (status showed `sign-in: OFF` on 4 Dec) and clean the duplicates/refused mods.
- BoothSwap log; UIExtended's ini files; StreamerFX port test (log should say ACTIVE); Rev plugins clean test.
- Studio: last shipped build 1.7.39 (saved Discovery taunt library) - on top of the older Studio base;
  if the user's Studio was updated, port the fixes onto the new DLL before installing.

## Crash 11 Dec 2026 (arena 800, match load)
- MatchCast crash handler: AV at exe+0xFE1CEC reading 0x8F7DBFFBC7, ~3.5 s after BoothSwap logged
  the commentators spawned (BoothSwap.txt was absent, so BoothSwap changed nothing).
- exe+0xFE1CE1 `call [rbx+8]` (object factory of a type descriptor) returned a garbage non-null
  pointer; +0xFE1CEC reads its vtable. Caller exe+0xD920C1 loops over a component list
  (r15+0xA0) creating each by type id. Called from match/scene setup (exe+0x1386A49 vcall +0x28).
- All 16 frames are in the game exe; no plugin frames. Points at bad/conflicting asset data
  for something in that match (wrestler/attire/arena), not a plugin hook.
- New since the last good run: AJ STYLES PACK-20261210 (loaded alongside the older
  AJ STYLES PACK-20261111 export), jeff hardy pack-20261210, GFX2K26_7-20261209.

## Black screen after entrance / after match (from ~9 Dec 2026)
- Not plugins: still black with only mod_menu, Gorilla_Finder, CakeHook, BloodOverhaul on.
  Re-baking discovery_data brings it back. Crowd audio continues; MatchCast F1 menu still draws.
- MatchCast event log: entrance cutscene 426 ends, the second entrance never starts.
- Discovery data changes: 9 Dec 01:49 every CreateShow table saved (Create-a-Show);
  9 Dec 03:40 ArenaData + SpecialArenasData + MatchUpScreenAsset + CutsceneArenaChangeList +
  CommentatorBooths (arena save); 10 Dec 03:40-03:54 Belts, Props, MatchCreator, NameplateAnimeData.
- CreateShow tables are keyed by arena/show id. TransitionMenuAssetData has no row for ids that
  have rows in all 7 other show tables: 34, 201, 202, 301, 602, 629, 643, 675, 676, 800 (AEW
  Dynamite 2026), 809, 810 (All In London), 890 (WM27), 943 (WM42 N2). Unconfirmed as the cause.
- fbdump.py / rows.py: generic FlatBuffers (.jsfb) dumpers used for this.

## Crash 11 Dec 18:49 (CrashLogger, characters-only setup)
- AV at exe+0x27CE133 on a worker thread 81 s after start. FlatBuffers read: table (RSI) field 8
  (vtable +0x14, table +0x1C) holds uoffset 0xFFFFFFFF -> sub-table pointer = field + 0xFFFFFFFF.
- Function sits among material/shader parameter names (g_fHairMeshPrm*, g_dyeHack, g_roughMult,
  g_fLineJit*): a model's material data. No discovery_data .jsfb has that pattern -> likely inside a
  character mod's .cak. Next: read table bytes / path from the .dmp.

## Crash A repeat — 12 Dec 20:11:48 (CrashLogger 1.0 report, empty .dmp)
- Same address exe+0xFE1CEC, same stack as 10 Dec, 334 s after launch, main thread (match setup).
- Type descriptor exe+0x46CC240 = {id 0x2A1, factory 0x1411CCB20, 0x1446CC150}. Sibling factories
  (0x294 -> 0x11D1370, 0x284 -> 0x11C9790) are plain allocators (alloc 0xE0 / 0x330 bytes from the
  pool at [0x4A537A0]+0x38B40). Factory 0x2A1 itself starts with a jmp into the protected/obfuscated region.
- Returned pointer 0x21CB4901BE2 is unaligned -> allocator handed back a corrupted block = heap
  corruption from earlier, not a bad asset read at this spot. Crash B (bad FlatBuffers offset) fits the same picture.
- New plugin this run: revap_studio.dlp. Next test: plugins off except CakeHook/mod_menu/Gorilla_Finder, stock match.
- 12 Dec 20:26:04 (761.8 s): Crash A AGAIN, identical stack/registers (RDX=0x2A1, RCX=0xE62, R9=0x731),
  bad ptr 0x21EF8DB1011 (odd). Always the same type 0x2A1 whose factory is in the protected region ->
  deterministic, more like anti-tamper reacting to patched game code than random heap damage.
  Still CrashLogger 1.0. Same plugin set incl. revap_studio.dlp.

## Crash C — 13 Dec 12:10:02 (CrashLogger 1.2, 158 s in, main thread)
- exe+0x1A2A9E6 `cmp dword [rcx+8],-1`: loop over 121 (0x79) slots of the big global manager at
  [exe+0x4D890D0] (4236 code refs; +0x102 active flag, +0x78 slot table). Slot 0 holds 0xA541D0480,
  which is no longer mapped -> use-after-free (object destroyed, slot not cleared).
- Caller exe+0x23E7D34 is a state machine (state at +0x58, sets 7 after) -> scene transition.
- All plugins still loaded (BoothSwap absent this run). Plugins-off test still not done.
- 13 Dec 23:05:13 (150 s): Crash A 4th time, identical (type 0x2A1, ptr 0xB0C8BC47C7 odd). All plugins still on.
