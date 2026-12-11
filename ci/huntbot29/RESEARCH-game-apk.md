# Taking the game APK apart (2026-12-05)

## Download and unpack
Official ONEMT download page https://ros.onemt.com/download/ is a JS SPA; its bundle
(https://ros.onemt.com/ros/download-boot/js/app.40f78080.js) points at
http://download.revengeofsultans.com/ros/1.11.85.apk -> HTTP 200, Content-Type
application/vnd.android.package-archive, 1,261,619,072 bytes. Downloaded, unzipped, read-only.

Engine: Unity 2022.3.62f2 + il2cpp + XLua (Lua gameplay/UI) + Addressables.
- 11,315 entries under assets/, 10,074 asset bundles in assets/aa/, catalog.bin 8.8 MB
- assets/bin/Data/Managed/Metadata/global-metadata.dat 18 MB
- lib/arm64-v8a/libil2cpp.so 76 MB, libunity.so 19.7 MB, 9 classes.dex
- assets/aa/luascripts__*.bundle 65 MB (Lua layer)

## What the bundle names reveal (UnityPy 1.25.4, FALLBACK_UNITY_VERSION=2022.3.62f2)
luascripts bundle: 12,886 named objects, 12,876 of them MonoBehaviour.
Lua file names inside: UI_Lab_timer.lua, UI_Btn_small.lua, UI_Btn_normal.lua, UI_Lab_title.lua,
UI_Lab_reddot.lua, UI_Com_army.lua, UI_Com_skip.lua, UIScrollView.lua, Panel_gainViewProxy.lua,
UI_item_add115.lua. 643 Arabic string runs present.

Real UI class names found (sample):
- Alliance: AllianceBuildBuildingPanel/Proxy, AllianceBuildInfoPanel, AllianceBuildMainInfoPanel,
  AllianceCounterSysViewPanel/Proxy, AllianceDinnerDonatePanel/Proxy, AllianceDinnerGetWayPanel
- Daily/VIP: dailyAwardPassView(+Panel/Proxy), dailyAwardTreasureDetailView, dailyLoginView,
  dailySpecialView, exclusiveVipView(+Panel/Proxy), Com_vipSingle, Com_vipGiftSingle
- Recruit/wall/production: Com_recruitment, changeOpenRecruitmentNode, eventRecruitmentMaterialsView,
  Com_cityWall, cityBuildWall, Btn_wallBurnning, christmasTreeProductionView
- Gather: only gathering_activity_feast_model / gathering_activity_feast_reward (an event, not the
  plain gather button) - the plain gather button's real name is still unknown
- MainViewProxy, allianceMgr, MESSAGE_CHAT_OPEN_UI_ALLIANCE seen in strings

## Honest limits
The bundle is UnityFS-compressed and the Lua itself is XXTEA-encrypted (decryptXXTEA appears in the
metadata). The names above come from the object table, not from decompiled Lua. So we know the
screens exist and what they are called; we do not yet have the tap order.

## Emulator
Not run: no KVM, no emulator package, no system image in this sandbox. The game uses Google Play
Asset Delivery / Play Core and downloads assets on first launch, so a CI run needs a playstore
system image and time for the first asset download.
