# ACTION_MAP.md

Every `data-act` value React/HTML mock handler and the Dart handler that
replaces it. Completed in Phase 3 (this file already tracks the current
status: `done` = wired, `sheet` = UI present, repository path lands in Phase 3).

Generated source list:

```
grep -o 'data-act="[^"]*"' reference/reference-ui.html | sort -u
```

| data-act | Mock handler | Calyx handler | Status |
| --- | --- | --- | --- |
| `agearlier` | `ACT.agearlier` | `NavController.setAgenda` (agenda_view.dart) | done |
| `agmore` | `ACT.agmore` | `NavController.setAgenda` | done |
| `back` | `ACT.back` | `NavController.closePage` | done |
| `backdate` | `ACT.backdate` | `AppActions.backdateSheet` | done |
| `bdsave` | `ACT.bdsave` | `AppActions.backdate` + `updateEntry` | done |
| `ccolor` | `ACT.ccolor` | composer colour row | done |
| `cddel` | `ACT.cddel` | `AppActions.deleteCountdown` | done |
| `cdopen` | `ACT.cdopen` | `AppActions.openCountdown` | done |
| `cemoji` | `ACT.cemoji` | composer / countdown emoji grid | done |
| `cdate` | `ACT.cdate` | composer date chips | done |
| `cicon` | `ACT.cicon` | log icon picker | done |
| `clear` | `ACT.clear` | `AppActions.clearAll` | done |
| `closecmd` | `ACT.closecmd` | `NavController.setCommand(false)` | done |
| `closesheet` | `ACT.closesheet` | `NavController.closeSheet` | done |
| `cmd` | `ACT.cmd` | `NavController.setCommand(true)` | done |
| `cmdex` | `ACT.cmdex` | `CmdResults.onExample` | done |
| `cmdrun` | `ACT.cmdrun` | `CmdRow` → action `run` | done |
| `compose` | `ACT.compose` | `AppActions.compose` | done |
| `csave` | `ACT.csave` | `ComposerSheet._save` | done |
| `demo` | `ACT.demo` | `AppActions.loadDemo` (confirm sheet) | done |
| `fake` | `ACT.fake` | export/import toasts (Phase 3: file pickers) | sheet |
| `idel` | `ACT.idel` | `AppActions.deleteItem` | done |
| `iedit` | `ACT.iedit` | `AppActions.editItem` | done |
| `itoggle` | `ACT.itoggle` | `AppActions.setItemDone` | done |
| `logdel` | `ACT.logdel` | `AppActions.deleteLog` | done |
| `logmenu` | `ACT.logmenu` | `AppActions.openLogMenu` | done |
| `lognow` | `ACT.lognow` | `AppActions.logNow` | done |
| `logopen` | `ACT.logopen` | `AppActions.openLog` | done |
| `logt` | `ACT.logt` | `AppActions.changeTarget` | done |
| `mnext` | `ACT.mnext` | month header → `shift(1)` | done |
| `mprev` | `ACT.mprev` | month header → `shift(-1)` | done |
| `newcd` | `ACT.newcd` | `AppActions.newCountdown` | done |
| `newlog` | `ACT.newlog` | `NavController.openSheet(logCreate)` | done |
| `notifhealth` | `ACT.notifhealth` | `AppActions.openHealth` | done |
| `occdel` | `ACT.occdel` | `AppActions.deleteEntry` (LastEntryError toast) | done |
| `open` | `ACT.open` | `AppActions.openItem` | done |
| `qaadd` | `ACT.qaadd` | `AppActions.quickAdd` | done |
| `seldate` | `ACT.seldate` | `NavController.setSelected` | done |
| `settings` | `ACT.settings` | `AppActions.openSettings` | done |
| `slot` | `ACT.slot` | week grid slot → composer | done |
| `subcheck` | `ACT.subcheck` | `AppActions.toggleSub` | done |
| `tab` | `ACT.tab` | `AppActions.goTab` / Dock | done |
| `tcheck` | `ACT.tcheck` | `AppActions.toggleTask` | done |
| `theme` | `ACT.theme` | `AppActions.setTheme` + theme reveal | done |
| `tgreduce` | `ACT.tgreduce` | `AppActions.setPrefer(reduce)` | done |
| `toastact` | `ACT.toastact` | `ToastController.runUndo` | done |
| `todayjump` | `ACT.todayjump` | calendar "Today" button | done |
| `welcome` | `ACT.welcome` | Settings → Replay welcome | done |
| `welcomego` | `ACT.welcomego` | `AppActions.markSeen` | done |
| `wnext` | `ACT.wnext` | week header → `slide(1)` | done |
| `wprev` | `ACT.wprev` | week header → `slide(-1)` | done |

`data-seg` groups are handled by `SegControl.onChanged` plus the delayed
content swap (190 ms): `calView`, `taskTab`, `trackTab`, `filter`, `ctype`,
`cpri`, `haptics`, `week`, `hour`, `density`, `alarm`, `snooze`.

The five permitted additions (PLAN.md 3.K) are implemented in
`account_sync_section.dart`, `sign_in_sheet.dart`,
`notification_health_sheet.dart`, `alarm_ring_screen.dart` (Phase 4) and the
About text in `settings_page.dart`.
