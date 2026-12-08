# ACTION_MAP.md

Every `data-act` value in the mock and the Dart handler that replaces it.

Source list:

```
grep -o 'data-act="[^"]*"' reference/reference-ui.html | sort -u
```

All of them are wired: `done` means a working handler exists in `lib/`.

| data-act | Mock handler | Calyx handler |
| --- | --- | --- |
| `agearlier` | `ACT.agearlier` | `NavController.setAgenda` |
| `agmore` | `ACT.agmore` | `NavController.setAgenda` |
| `back` | `ACT.back` | `NavController.closePage` |
| `backdate` | `ACT.backdate` | `AppActions.backdateSheet` |
| `bdsave` | `ACT.bdsave` | `AppActions.backdate` |
| `ccolor` | `ACT.ccolor` | `ComposerSheet` colour row |
| `cddel` | `ACT.cddel` | `AppActions.deleteCountdown` |
| `cdopen` | `ACT.cdopen` | `AppActions.openCountdown` |
| `cemoji` | `ACT.cemoji` | emoji grid |
| `cdate` | `ACT.cdate` | composer date quick chips |
| `cicon` | `ACT.cicon` | log icon picker |
| `clear` | `ACT.clear` | `AppActions.clearAll` |
| `closecmd` | `ACT.closecmd` | `NavController.setCommand(false)` |
| `closesheet` | `ACT.closesheet` | `NavController.closeSheet` |
| `cmd` | `ACT.cmd` | `NavController.setCommand(true)` |
| `cmdex` | `ACT.cmdex` | `CmdResults.onExample` |
| `cmdrun` | `ACT.cmdrun` | `CmdRow` → action `run` |
| `compose` | `ACT.compose` | `AppActions.compose` |
| `csave` | `ACT.csave` | `ComposerSheet._save` |
| `demo` | `ACT.demo` | `AppActions.loadDemo` (confirm sheet) |
| `fake` | `ACT.fake` | Backup / .ics export and import (`DataTransfer`) |
| `idel` | `ACT.idel` | `AppActions.deleteItem` |
| `iedit` | `ACT.iedit` | `AppActions.editItem` |
| `itoggle` | `ACT.itoggle` | `AppActions.setItemDone` |
| `logdel` | `ACT.logdel` | `AppActions.deleteLog` |
| `logmenu` | `ACT.logmenu` | `AppActions.openLogMenu` |
| `lognow` | `ACT.lognow` | `AppActions.logNow` |
| `logopen` | `ACT.logopen` | `AppActions.openLog` |
| `logt` | `ACT.logt` | `AppActions.changeTarget` |
| `mnext` | `ACT.mnext` | month header `shift(1)` |
| `mprev` | `ACT.mprev` | month header `shift(-1)` |
| `newcd` | `ACT.newcd` | `AppActions.newCountdown` |
| `newlog` | `ACT.newlog` | composer in log mode |
| `notifhealth` | `ACT.notifhealth` | `NotificationHealthSheet` (four real checks) |
| `occdel` | `ACT.occdel` | `AppActions.deleteEntry` (`LastEntryError`) |
| `open` | `ACT.open` | `AppActions.openItem` |
| `qaadd` | `ACT.qaadd` | `AppActions.quickAdd` |
| `seldate` | `ACT.seldate` | `NavController.setSelected` |
| `settings` | `ACT.settings` | `AppActions.openSettings` |
| `slot` | `ACT.slot` | week grid slot → composer |
| `subcheck` | `ACT.subcheck` | `AppActions.toggleSub` |
| `tab` | `ACT.tab` | `AppActions.goTab` / Dock |
| `tcheck` | `ACT.tcheck` | `AppActions.toggleTask` |
| `theme` | `ACT.theme` | `AppActions.setTheme` + theme reveal |
| `tgreduce` | `ACT.tgreduce` | `setPrefer(reduce)` |
| `toastact` | `ACT.toastact` | `ToastController.runUndo` |
| `todayjump` | `ACT.todayjump` | calendar "Today" |
| `welcome` | `ACT.welcome` | Settings → Replay welcome |
| `welcomego` | `ACT.welcomego` | `AppActions.markSeen` |
| `wnext` | `ACT.wnext` | week header `slide(1)` |
| `wprev` | `ACT.wprev` | week header `slide(-1)` |

`data-seg` groups go through `SegControl.onChanged` and the 190 ms content
swap: `calView`, `taskTab`, `trackTab`, `filter`, `ctype`, `cpri`, `haptics`,
`week`, `hour`, `density`, `alarm`, `snooze`.

The five permitted additions (PLAN.md 3.K): Account and sync rows, sign-in
sheet, Notification Health sheet, alarm ring screen, About text.
