# Screen map from the game's own names (2026-12-05)

Source: object table of `assets/aa/luascripts__*.bundle` (12,876 MonoBehaviour names) and the
Addressables catalog (`assets/aa/catalog.bin`, 25,930 bundle addresses, UI under `ui/views/<View>/`
and `ui/gcomponent/<...>`). APK 1.11.85, Unity 2022.3.62f2.

## Alliance
Views: AllianceMainView, AllianceMemberView, AllianceManageView, AllianceBuildView,
AllianceScienceView, AllianceShopView, AllianceWarehouseView, AllianceStoreHouseView,
AllianceWarView, AllianceStrongPointView, AllianceMobilizationView, AlliancePetView,
AllianceGroupMailView, AllianceHuntView, AllianceCreateView, AllianceActiveView.
Named buttons/panels: Btn_allianceHelp (the help-all button, by name), AllianceDinnerDonatePanel/Proxy
(donation), AllianceDinnerGetWayPanel, AllianceBuildBuildingPanel/Proxy, AllianceBuildInfoPanel,
AllianceBuildMainInfoPanel, AllianceBuildMainArmyPanel, AllianceCounterSysViewPanel/Proxy,
allianceActiveGiftView, allianceActiveRandRewardView, allianceActiveRankView, allianceActiveLogView.

## Daily / VIP / gifts / quests
Views: QuestView, CommonTaskActivity, taskRushActivity, vipCenterView, svipCenterView, LoginView,
NewYearSignIn, ThirtyDaySign2021, RamadanSign2023, DashainGifting, SnowmanGift, SultanCoinGift,
NebulaRegionSign.
Panels: dailyAwardPassView (+Panel/Proxy), dailyAwardTreasureDetailView, dailyLoginView,
dailySpecialView, exclusiveVipView (+Panel/Proxy), Com_vipSingle, Com_vipGiftSingle.

## Gather  -- BUTTON NAME UNKNOWN
Views: WorldMap, WorldMapUI, WorldMapMass (world map and marches).
Related names: collectMapCtrl, collectMapAuxiliary, atlantisResourceMap, Com_collectTab,
CommonSelectResourceBoxPanel/Proxy, commonSelectSingleResource, commonResourcesMenu.
NOT the gather button: gathering_activity_feast_model / gathering_activity_feast_reward are an event.
collectSalary* are alliance salary, not gathering.
Do not use any of these as the gather template until a capture shows which control is really tapped.

## Production / recruit / wall
Views: CityInfoView, CityWallView, BuildViewCommon, BuildWarHall, BuildWatchTower, BuildEmbassy,
BuildMedicalTent, BuildDrillGround, BuildMaterialWorkshop, BuildResurrectionTree, SmithyView,
soldiersCampView, TroopsChange, resourceBuy.
Panels: Com_recruitment, changeOpenRecruitmentNode, eventRecruitmentMaterialsView, Com_cityWall,
cityBuildWall, Btn_wallBurnning, christmasTreeProductionView.

## Shield  -- NAME UNKNOWN
Everything with "shield" in it is chat name/word filtering: chatShieldSettingView,
local_shieldedname_ar/_arab, local_shieldedwords_*. Candidates for city protection:
divine_protection_config/_view/_show/_pool/_accrued, divineProtectionRead. Unconfirmed.

## Hero
NewHeroView, HeroJourney, HeroWeapon, HeroPaean, heroTrial, HeroNewTrial, HeroJail.

## Where the crops actually live
The APK ships only catalog.bin and the Lua bundle under assets/aa. Every UI sprite is its own
Addressables bundle listed in the catalog (ui/views/..., ui/gcomponent/..., e.g.
uiallianceflag_0.png_<hash>.bundle) and downloads at runtime from the CDN named in the metadata:
http://kohupdate.onemtservers.com/hd_res/DownloadData/android
So the index gives names and bundle addresses, not pixels. Pixels come from a capture (his phone or
an emulator run) or from those bundles.
