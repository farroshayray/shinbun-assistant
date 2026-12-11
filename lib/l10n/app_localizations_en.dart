// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Haitatsu Navi';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get yes => 'Yes';

  @override
  String get delete => 'Delete';

  @override
  String get rename => 'Rename';

  @override
  String get close => 'Close';

  @override
  String get settings => 'Settings';

  @override
  String get area => 'Area';

  @override
  String get route => 'Route';

  @override
  String get sideLeft => 'LEFT';

  @override
  String get sideRight => 'RIGHT';

  @override
  String get noPapers => 'No newspapers yet';

  @override
  String houseFallback(int seq) {
    return 'House #$seq';
  }

  @override
  String housesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count houses',
      one: '1 house',
      zero: 'No houses',
    );
    return '$_temp0';
  }

  @override
  String get errLocationOff => 'GPS is off. Turn on location on your phone.';

  @override
  String get errLocationDenied => 'Location permission denied.';

  @override
  String get errCompress => 'Failed to compress the photo.';

  @override
  String get errNotPmtiles => 'The file must be a .pmtiles file.';

  @override
  String get errNotBackup => 'This is not a Haitatsu Navi backup file.';

  @override
  String get errMapList => 'Could not get the map list. Check your internet.';

  @override
  String errFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get homeEmptyTitle => 'No areas yet';

  @override
  String get homeEmptyBody =>
      'Create an area (e.g. your delivery zone), add a route, then record the houses you deliver to.';

  @override
  String get areaNew => 'New area';

  @override
  String get areaHint => 'e.g. Zone 3 / Chuo 2-chome';

  @override
  String get areaRename => 'Rename area';

  @override
  String areaDeleteConfirm(String name) {
    return 'Delete area \"$name\" with all its houses and photos?';
  }

  @override
  String routeNewIn(String area) {
    return 'New route in $area';
  }

  @override
  String get routeHint => 'e.g. Morning';

  @override
  String get addRoute => 'Add route';

  @override
  String get routeRename => 'Rename route';

  @override
  String get routeClearTrack => 'Delete GPS track';

  @override
  String get routeClearTrackConfirm =>
      'Delete this route\'s GPS track? (Houses are kept.)';

  @override
  String get routeDelete => 'Delete route';

  @override
  String routeDeleteConfirm(String name) {
    return 'Delete route \"$name\" with all its houses and photos?';
  }

  @override
  String get recordRoute => 'Record route';

  @override
  String get recordMore => 'Record / add';

  @override
  String get startDelivery => 'Start delivery';

  @override
  String get cargo => 'Load to bring';

  @override
  String get routeEmptyTitle => 'No houses yet';

  @override
  String get routeEmptyBody =>
      'Tap \"Record route\", walk from the start point and tap \"+ House\" in front of each house.';

  @override
  String get reorderHint => 'Long-press and drag to change the order';

  @override
  String get stopNew => 'New house';

  @override
  String stopEdit(int seq) {
    return 'Edit house #$seq';
  }

  @override
  String get stopDeleteConfirm => 'Delete this house and its photos?';

  @override
  String get photos => 'Photos';

  @override
  String photoSaved(String size) {
    return 'Photo saved ($size)';
  }

  @override
  String get takePhoto => 'Take photo';

  @override
  String get houseInfo => 'House';

  @override
  String get houseNo => 'House number';

  @override
  String get namePlate => 'Name plate (表札) — optional';

  @override
  String get sideQuestion => 'Which side is the house while walking?';

  @override
  String get sideAuto => 'Detected from the phone direction — fix it if wrong.';

  @override
  String get papers => 'Newspapers';

  @override
  String get note => 'Note (e.g. blue mailbox, no delivery on Sunday)';

  @override
  String get activeTitle => 'Active (delivered)';

  @override
  String get activeSub => 'Turn off if the subscription is paused';

  @override
  String get location => 'Location';

  @override
  String get noLocation => 'No location yet';

  @override
  String get useMyPosition => 'Use my position';

  @override
  String get needLocation => 'No location yet. Tap \"Use my position\".';

  @override
  String recordTitle(String name) {
    return 'Record: $name';
  }

  @override
  String get setStart => 'Set as start point';

  @override
  String get startSaved => 'Start point saved';

  @override
  String get pauseTrack => 'Pause track recording';

  @override
  String get resumeTrack => 'Resume track recording';

  @override
  String get waitingGps => 'Waiting for GPS…';

  @override
  String gpsAccuracy(int m) {
    return 'GPS ±$m m';
  }

  @override
  String get recording => 'Recording';

  @override
  String get paused => 'Paused';

  @override
  String get recordHint =>
      'Stand in front of the house, point the phone at it, then tap + House.';

  @override
  String get addHouse => '+ House';

  @override
  String get finish => 'Finish';

  @override
  String get delivery => 'Delivery';

  @override
  String get autoAdvanceTip => 'Auto-advance after passing a house';

  @override
  String get autoOn => 'Auto-advance: ON';

  @override
  String get autoOff => 'Auto-advance: OFF (tap Done)';

  @override
  String get toStart => 'Head to the START point';

  @override
  String get start => 'Start';

  @override
  String get allDone => 'All houses done.';

  @override
  String get finishedTitle => 'Finished! 🎉';

  @override
  String deliveredCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count houses delivered',
      one: '1 house delivered',
    );
    return '$_temp0';
  }

  @override
  String skippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skipped',
      one: '1 skipped',
    );
    return '$_temp0';
  }

  @override
  String get goSkipped => 'Go to skipped houses';

  @override
  String get previous => 'Previous';

  @override
  String get skip => 'Skip';

  @override
  String get done => 'Done';

  @override
  String get mapOnlineBanner => 'No offline map yet — using the online map.';

  @override
  String get download => 'Download';

  @override
  String get searchingGps => 'Finding your GPS position…';

  @override
  String get gpsNotFound => 'GPS position not found. Try outdoors.';

  @override
  String get dlTitle => 'Download map around you';

  @override
  String dlBody(String pos) {
    return 'Position: $pos\nInternet is needed only this once. Choose a range:';
  }

  @override
  String dlRadius(int km) {
    return 'Radius $km km';
  }

  @override
  String get dlProgress => 'Downloading map…';

  @override
  String get preparing => 'Preparing…';

  @override
  String tilesProgress(int done, int total) {
    return '$done / $total tiles';
  }

  @override
  String get dlCancelled => 'Cancelled (what was downloaded is kept)';

  @override
  String get dlAlready => 'This area was already downloaded';

  @override
  String dlDone(String size) {
    return 'Map downloaded ($size). Works offline now.';
  }

  @override
  String get language => 'Language';

  @override
  String get langSystem => 'Follow phone';

  @override
  String get offlineMap => 'Offline map';

  @override
  String get tilesNone => 'No downloaded map yet';

  @override
  String tilesInfo(int count, String size) {
    return 'Downloaded: $count tiles · $size';
  }

  @override
  String get tilesHint =>
      'Stand in your work area, then tap Download. Repeat elsewhere to add more areas.';

  @override
  String get downloadAroundMe => 'Download map around me';

  @override
  String get deleteTilesConfirm => 'Delete all downloaded maps?';

  @override
  String get importAlt => 'Other way: import a .pmtiles file from a PC';

  @override
  String get pmNone => 'No .pmtiles file';

  @override
  String pmInstalled(String size) {
    return 'Map file installed ($size)';
  }

  @override
  String get pmHint =>
      'If present, this file is used instead of the downloaded map.';

  @override
  String get importPm => 'Import .pmtiles';

  @override
  String get copyingMap => 'Copying map…';

  @override
  String mapImported(String size) {
    return 'Map imported ($size)';
  }

  @override
  String get deleteMapConfirm => 'Delete the map file?';

  @override
  String get pmHowto =>
      'Create the file on a PC with tools/make_map.ps1, copy it to the phone, then import it.';

  @override
  String get paperTypes => 'Newspaper types';

  @override
  String get paperTypesHint =>
      'Names are brand names, so they are not translated. Tap a color to change it.';

  @override
  String get paperNew => 'New newspaper';

  @override
  String get paperEdit => 'Edit newspaper';

  @override
  String get paperName => 'Name';

  @override
  String get paperHint => 'e.g. 読売 / 朝日 / スポーツ報知';

  @override
  String get paperColor => 'Color';

  @override
  String paperDeleteConfirm(String name) {
    return 'Delete \"$name\"? It is also removed from every house.';
  }

  @override
  String get addPaper => 'Add newspaper';

  @override
  String get addFromPreset => 'From list';

  @override
  String get presetsTitle => 'Japanese newspapers';

  @override
  String presetsAdd(int count) {
    return 'Add ($count)';
  }

  @override
  String get alreadyAdded => 'already added';

  @override
  String get hue => 'Hue';

  @override
  String get saturation => 'Saturation';

  @override
  String get brightness => 'Brightness';

  @override
  String get photoStorage => 'Photo storage';

  @override
  String photoInfo(int count, String size) {
    return '$count photos · $size';
  }

  @override
  String get photoInfoSub =>
      'Photos are compressed automatically (~1280 px, JPEG 70%) plus a thumbnail.';

  @override
  String get recompressAll => 'Recompress all photos';

  @override
  String get recompressConfirm =>
      'Recompress all photos to a smaller size (1024 px)? Quality drops slightly.';

  @override
  String get compressing => 'Compressing photos…';

  @override
  String recompressResult(String saved, String now) {
    return 'Saved $saved ($now now)';
  }

  @override
  String get backup => 'Backup';

  @override
  String get exportBackup => 'Export backup (.zip)';

  @override
  String get exportSub => 'Data and photos. Keep it on Drive or a PC.';

  @override
  String get creatingBackup => 'Creating backup…';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get restore => 'Restore from backup';

  @override
  String get restoreSub => 'Replaces ALL data on this phone';

  @override
  String get restoreConfirm =>
      'All current data will be replaced by the backup. Continue?';

  @override
  String get restoring => 'Restoring…';

  @override
  String get restored => 'Data restored';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeColor => 'Theme color';

  @override
  String get themeMode => 'Mode';

  @override
  String get modeSystem => 'Phone';

  @override
  String get modeLight => 'Light';

  @override
  String get modeDark => 'Dark';

  @override
  String get paletteAi => 'Indigo';

  @override
  String get paletteAsayake => 'Sunrise';

  @override
  String get paletteMatcha => 'Matcha';

  @override
  String get paletteSumi => 'Charcoal';

  @override
  String get paletteSakura => 'Sakura';

  @override
  String get recommended => 'Recommended';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingDay => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String homeSummary(int routes, int houses) {
    String _temp0 = intl.Intl.pluralLogic(
      routes,
      locale: localeName,
      other: '$routes areas',
      one: '1 area',
    );
    String _temp1 = intl.Intl.pluralLogic(
      houses,
      locale: localeName,
      other: '$houses houses',
      one: '1 house',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String papersTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count newspapers',
      one: '1 newspaper',
    );
    return '$_temp0 in total';
  }

  @override
  String get arrivedHere => 'You\'re here!';

  @override
  String get tabHome => 'Home';

  @override
  String get tabCompanies => 'Companies';

  @override
  String get tabMap => 'Map';

  @override
  String get tabHistory => 'History';

  @override
  String get companies => 'Companies';

  @override
  String get companyNew => 'New company';

  @override
  String get companyHint => 'e.g. Yomiuri Center Chuo';

  @override
  String get companiesEmptyTitle => 'No companies yet';

  @override
  String get companiesEmptyBody =>
      'Add the newspaper agency you work for. Each company has its own newspaper types and areas.';

  @override
  String get addCompany => 'Add company';

  @override
  String get editCompany => 'Edit company';

  @override
  String companyDeleteConfirm(String name) {
    return 'Delete company \"$name\" with all its areas, houses and photos?';
  }

  @override
  String companyStats(int areas, int houses) {
    String _temp0 = intl.Intl.pluralLogic(
      areas,
      locale: localeName,
      other: '$areas areas',
      one: '1 area',
    );
    String _temp1 = intl.Intl.pluralLogic(
      houses,
      locale: localeName,
      other: '$houses houses',
      one: '1 house',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get areas => 'Areas';

  @override
  String get addArea => 'Add area';

  @override
  String get areasEmpty => 'No areas yet. Add an area, then record its houses.';

  @override
  String get companyName => 'Company name';

  @override
  String get companyNote => 'Note (phone, address, …)';

  @override
  String get companyColor => 'Color';

  @override
  String get choosePapersTitle => 'Which newspapers does this company deliver?';

  @override
  String get areaDelete => 'Delete area';

  @override
  String get homeNoCompaniesTitle => 'Welcome to Haitatsu Navi';

  @override
  String get homeNoCompaniesBody =>
      'Start by adding the company you deliver for, then its areas.';

  @override
  String get goCompanies => 'Go to Companies';

  @override
  String get homeNoAreasBody =>
      'Add an area to your company and record its houses first.';

  @override
  String get pickAreas => 'Choose areas to deliver';

  @override
  String get selectedCargo => 'Load for the selected areas';

  @override
  String startDeliveryN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Start delivery ($count areas)',
      one: 'Start delivery (1 area)',
      zero: 'Choose areas',
    );
    return '$_temp0';
  }

  @override
  String get recent => 'Recent';

  @override
  String get planTitle => 'Delivery route';

  @override
  String get planHint =>
      'Order and direction were chosen automatically for the shortest connections. Drag to reorder, tap the arrow to reverse.';

  @override
  String get forward => 'As recorded';

  @override
  String get reversedSide => 'Reversed · left ⇄ right swapped';

  @override
  String legToArea(String dist) {
    return '$dist to here';
  }

  @override
  String totalConnect(String dist) {
    return 'Walking between areas: $dist';
  }

  @override
  String get reverse => 'Reverse';

  @override
  String get calculating => 'Calculating the best route…';

  @override
  String newArea(String name) {
    return 'New area: $name';
  }

  @override
  String get historyEmptyTitle => 'No deliveries yet';

  @override
  String get historyEmptyBody =>
      'Finished and unfinished deliveries will appear here.';

  @override
  String get deliverAgain => 'Deliver again';

  @override
  String minutes(int m) {
    return '$m min';
  }

  @override
  String walked(String dist) {
    return '$dist walked';
  }

  @override
  String get historyDeleteConfirm => 'Delete this record?';

  @override
  String get areaGone => 'Some areas of this record no longer exist.';

  @override
  String get searchHint => 'Search house number, name or note';

  @override
  String get allCompanies => 'All';

  @override
  String get noResults => 'No results';

  @override
  String get paperRomaji => 'Romaji (reading)';

  @override
  String get paperRomajiHint =>
      'e.g. Yomiuri — filled automatically for known newspapers';

  @override
  String get papersManage => 'Manage';

  @override
  String papersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count types',
      one: '1 type',
      zero: 'No newspaper types yet',
    );
    return '$_temp0';
  }

  @override
  String get papersPageHint => 'Tap a name to edit the name and romaji.';

  @override
  String copiesShort(int count) {
    return '$count copies';
  }

  @override
  String get notRecorded => 'Not recorded yet';

  @override
  String get deliver => 'Deliver';

  @override
  String get statHouses => 'houses';

  @override
  String get statCopies => 'copies/day';

  @override
  String get compassCalibrate => 'Calibrate compass';

  @override
  String get compassCalibrateBody =>
      'The phone\'s compass is inaccurate. Move the phone in a figure-8 a few times, and keep it away from cars, metal poles and magnetic cases.';

  @override
  String get kindHouse => 'House';

  @override
  String get kindBuilding => 'Apartment';

  @override
  String get buildingInfo => 'Building';

  @override
  String get buildingName => 'Building name (e.g. メゾン桜)';

  @override
  String get buildingAddress => 'Address / number (番地)';

  @override
  String get dropMode => 'How to deliver';

  @override
  String get dropMailbox => 'Lobby mailboxes';

  @override
  String get dropDoor => 'To each door';

  @override
  String get rooms => 'Rooms';

  @override
  String roomsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rooms',
      one: '1 room',
      zero: 'No rooms',
    );
    return '$_temp0';
  }

  @override
  String get roomNo => 'Room no.';

  @override
  String get roomName => 'Resident name (optional)';

  @override
  String get addRoom => 'Add';

  @override
  String get addRoomRange => 'Add range';

  @override
  String get roomFrom => 'From';

  @override
  String get roomTo => 'To';

  @override
  String get roomRangeInvalid => 'Invalid range (e.g. 101 to 108).';

  @override
  String get roomsEmpty =>
      'No rooms yet. Type a room number below and tap Add.';

  @override
  String get quickAddHint =>
      'The next number fills in automatically; newspapers are copied from the previous room.';

  @override
  String get editRoom => 'Edit room';

  @override
  String roomFallback(int n) {
    return 'Room #$n';
  }

  @override
  String buildingFallback(int seq) {
    return 'Building #$seq';
  }

  @override
  String get addBuilding => '+ Apartment';

  @override
  String get nextRoom => 'Next room';

  @override
  String roomsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rooms left',
      one: '1 room left',
    );
    return '$_temp0';
  }

  @override
  String get roomDeleteConfirm => 'Delete this room?';

  @override
  String get exitDeliveryTitle => 'Leave delivery?';

  @override
  String exitDeliveryBody(int done, int total) {
    return '$done of $total delivered. Your progress is saved as unfinished — continue it later from History or the area page.';
  }

  @override
  String get exitNoProgress => 'No house delivered yet. Nothing will be saved.';

  @override
  String get exitSave => 'Save & leave';

  @override
  String get exitDiscard => 'Delete progress';

  @override
  String get exitDiscardConfirm =>
      'Delete this delivery\'s progress? It will not appear in History.';

  @override
  String get exitContinue => 'Keep delivering';

  @override
  String get exitLeave => 'Leave';

  @override
  String get pipTip => 'Floating window';

  @override
  String get exitFinishHere => 'Finish here';

  @override
  String get stopListTitle => 'Stops on this route';

  @override
  String get stopListHint =>
      'Tap a stop to continue from there. Long-press to edit it.';

  @override
  String startFromTitle(String label) {
    return 'Continue from no. $label?';
  }

  @override
  String get startFromBody =>
      'If you already delivered up to here (e.g. after leaving by accident), mark the earlier stops as delivered.';

  @override
  String get startFromMarkBefore => 'Mark earlier as delivered';

  @override
  String get startFromMoveOnly => 'Only move here';

  @override
  String progressUpdated(int done, int total) {
    return 'Progress: $done/$total';
  }

  @override
  String get unfinished => 'Unfinished';

  @override
  String get unfinishedTitle => 'Unfinished progress';

  @override
  String get unfinishedHint =>
      'Saved automatically. Up to 5 per area are kept.';

  @override
  String get resume => 'Continue';

  @override
  String resumeAsk(int done, int total, String when) {
    return 'You have unfinished progress here ($done/$total, $when). Continue it?';
  }

  @override
  String get resumeStartNew => 'Start new';

  @override
  String get resumeGone => 'The areas of this progress no longer exist.';

  @override
  String get unfinishedDeleteConfirm => 'Delete this unfinished progress?';

  @override
  String seeAll(int count) {
    return 'See all ($count)';
  }

  @override
  String get completed => 'Completed';

  @override
  String get driveBackup => 'Google Drive backup';

  @override
  String get driveSub => 'Back up & restore with your Google account';

  @override
  String get driveNotSignedIn => 'Not signed in';

  @override
  String get driveNotConfiguredTitle => 'Google sign-in not set up yet';

  @override
  String get driveNotConfiguredBody =>
      'This build has no Google Client ID yet. Fill it in lib/services/drive_config.dart (see README → Google Drive backup), then rebuild the app.';

  @override
  String get driveSignInTitle => 'Keep your data safe in Google Drive';

  @override
  String get driveSignIn => 'Sign in with Google';

  @override
  String get driveSignInFailed =>
      'Google sign-in failed. Check your connection and the app setup.';

  @override
  String get driveSignOut => 'Sign out';

  @override
  String get driveSignOutConfirm =>
      'Sign out of Google? Backups already in Drive stay there.';

  @override
  String driveIntro(String folder) {
    return 'All data (companies, papers, areas, houses, rooms, photos, history) and all settings are backed up to your Google Drive, folder \"$folder\". The app can only see the files it created. Offline maps are not included.';
  }

  @override
  String get driveBackupNow => 'Back up now';

  @override
  String get driveUploading => 'Uploading backup…';

  @override
  String get driveDownloading => 'Downloading & restoring…';

  @override
  String get driveBackupDone => 'Backup saved to Google Drive';

  @override
  String get driveListTitle => 'Backups in Drive';

  @override
  String get driveEmpty => 'No backups in Drive yet.';

  @override
  String get driveLatest => 'Latest';

  @override
  String get driveRestore => 'Restore';

  @override
  String driveRestoreConfirm(String date) {
    return 'Restore the backup from $date? All data & settings on this phone will be replaced.';
  }

  @override
  String driveDeleteConfirm(String date) {
    return 'Delete the backup from $date from Google Drive?';
  }

  @override
  String get driveDeleteOld => 'Delete old';

  @override
  String driveDeleteOldConfirm(int count) {
    return 'Delete $count old backups? Only the latest one is kept.';
  }

  @override
  String get driveDeleted => 'Backup deleted';

  @override
  String get deleting => 'Deleting…';

  @override
  String get refresh => 'Refresh';

  @override
  String zonesSelected(int count) {
    return '$count areas selected · route order';
  }

  @override
  String get zoneGone => 'deleted';

  @override
  String get paletteHaitatsu => 'Haitatsu (brand)';

  @override
  String get editStop => 'Edit this house';

  @override
  String get navViewOn => 'Navigation view (heading up)';

  @override
  String get navViewOff => 'Map view (north up)';

  @override
  String get goStraight => 'Go straight';

  @override
  String get turnLeft => 'Turn left';

  @override
  String get turnRight => 'Turn right';

  @override
  String get turnSlightLeft => 'Bear left';

  @override
  String get turnSlightRight => 'Bear right';

  @override
  String get turnSharpLeft => 'Sharp left';

  @override
  String get turnSharpRight => 'Sharp right';

  @override
  String get turnUturn => 'Turn around';

  @override
  String get arriveLeft => 'House on the LEFT';

  @override
  String get arriveRight => 'House on the RIGHT';

  @override
  String navTotal(String dist) {
    return '$dist left';
  }

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get snapTrackTip => 'Tidy route along roads';

  @override
  String get snapTrackOn =>
      'Route tidied to follow roads (original recording unchanged)';

  @override
  String get snapTrackOff => 'Showing the original recorded route';

  @override
  String get snapTrackNoMap =>
      'No offline map for this area: route can\'t be tidied';

  @override
  String get photoBrightness => 'Brightness';

  @override
  String get photoBrightnessAuto => 'Auto';

  @override
  String get photoBrightnessOriginal => 'Original';

  @override
  String get photoAutoLight => 'Brighten dark photos automatically';

  @override
  String get photoAutoLightSub =>
      'Photos taken before dawn are shown brighter. The original photo files are not changed.';

  @override
  String get splitHandleTip =>
      'Drag to resize map / photo (double-tap to reset)';

  @override
  String get pickOnMap => 'Set on map';

  @override
  String get pickOnMapHint => 'Move the map so the pin is exactly on the house';

  @override
  String movedFromOld(String d) {
    return 'Moved $d from the old position';
  }

  @override
  String get useThisLocation => 'Use this location';

  @override
  String get addStopTip => 'Add stop';

  @override
  String addStopBefore(String name) {
    return 'Insert a new stop before $name';
  }

  @override
  String get addStopFirst => 'Insert a new stop before the first house';

  @override
  String get addStopEnd => 'Add a new stop at the end of the route';

  @override
  String get addStopHint =>
      'Location from current GPS (adjustable on the map). The new stop becomes the next target.';

  @override
  String addedBefore(String name) {
    return 'Stop added before $name';
  }

  @override
  String get addedEnd => 'Stop added at the end of the route';

  @override
  String get customFields => 'Extra fields';

  @override
  String get customFieldsSub =>
      'Your own fields for each house, e.g. how to fold the paper or where to put it';

  @override
  String get customFieldAdd => 'Add field';

  @override
  String get customFieldNew => 'New field';

  @override
  String get customFieldEdit => 'Edit field';

  @override
  String get customFieldName => 'Field name';

  @override
  String get fieldKind => 'Type';

  @override
  String get kindSingle => 'Pick one';

  @override
  String get kindSingleSub => 'Only one choice, e.g. how to fold';

  @override
  String get kindMulti => 'Pick several';

  @override
  String get kindMultiSub => 'More than one allowed, without quantity';

  @override
  String get kindQty => 'Pick + quantity';

  @override
  String get kindQtySub => 'Each choice has a quantity, like newspapers';

  @override
  String get kindText => 'Free text';

  @override
  String get kindTextSub => 'Type anything, e.g. a mailbox code';

  @override
  String get kindLocked =>
      'Already used, so it can\'t switch to or from free text';

  @override
  String get fieldOptions => 'Choices';

  @override
  String get optionAddHint => 'Type a new choice, then Enter';

  @override
  String get optionRename => 'Rename choice';

  @override
  String get noOptionsYet => 'No choices yet';

  @override
  String get fieldDelete => 'Delete field';

  @override
  String get templateStart => 'Start from';

  @override
  String get templateBlank => 'Blank';

  @override
  String get templateFold => 'Folding';

  @override
  String get foldV2 => 'Half fold (vertical)';

  @override
  String get foldH2 => 'Half fold (horizontal)';

  @override
  String get foldH3 => 'Tri-fold (horizontal)';

  @override
  String get foldRoll => 'Rolled';

  @override
  String get templateDrop => 'Where to put it';

  @override
  String get dropPost => 'Mailbox';

  @override
  String get dropUnder => 'Under the door';

  @override
  String get dropFront => 'In front of the door';

  @override
  String get noCustomFields => 'No extra fields yet';

  @override
  String fieldDeleteConfirm(String name, int n) {
    return 'Delete \"$name\"? It is filled in at $n houses/rooms; those entries will be removed too.';
  }

  @override
  String optionsCount(int n) {
    return '$n choices';
  }

  @override
  String get slideHint => 'Slide to the right to mark as done';

  @override
  String get holdToSkip => 'Press and hold to skip';

  @override
  String get holdToToggleRoom => 'Press and hold to mark this room';

  @override
  String nearbyHouses(int n) {
    return '$n houses nearby';
  }

  @override
  String nearbyTitle(String m) {
    return 'Nearby houses (within $m)';
  }

  @override
  String get officeLocation => 'Office location';

  @override
  String get officeNotSet =>
      'Office not set. Set it to be guided back to the office after each area.';

  @override
  String get officeIsSet =>
      'After each area, navigation goes back to the office';

  @override
  String get officeSetAction => 'Set';

  @override
  String get officeRemove => 'Remove office location';

  @override
  String get officeSaved => 'Office location saved';

  @override
  String get toOffice => 'Back to the office';

  @override
  String get officeLast => 'Delivery finishes after this';

  @override
  String get officeArrived => 'At the office';

  @override
  String get slideContinue => 'Continue';

  @override
  String get slideFinish => 'Finish delivery';

  @override
  String get officeSlideHint => 'Slide when ready to continue';

  @override
  String officeNext(String name) {
    return 'Next: $name';
  }

  @override
  String areaDoneToOffice(String name) {
    return '$name done — head back to the office';
  }
}
