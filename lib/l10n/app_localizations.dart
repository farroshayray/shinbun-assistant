import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';
import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
    Locale('ja'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Haitatsu Navi'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @area.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get area;

  /// No description provided for @route.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get route;

  /// No description provided for @sideLeft.
  ///
  /// In en, this message translates to:
  /// **'LEFT'**
  String get sideLeft;

  /// No description provided for @sideRight.
  ///
  /// In en, this message translates to:
  /// **'RIGHT'**
  String get sideRight;

  /// No description provided for @noPapers.
  ///
  /// In en, this message translates to:
  /// **'No newspapers yet'**
  String get noPapers;

  /// No description provided for @houseFallback.
  ///
  /// In en, this message translates to:
  /// **'House #{seq}'**
  String houseFallback(int seq);

  /// No description provided for @housesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No houses} =1{1 house} other{{count} houses}}'**
  String housesCount(int count);

  /// No description provided for @errLocationOff.
  ///
  /// In en, this message translates to:
  /// **'GPS is off. Turn on location on your phone.'**
  String get errLocationOff;

  /// No description provided for @errLocationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied.'**
  String get errLocationDenied;

  /// No description provided for @errCompress.
  ///
  /// In en, this message translates to:
  /// **'Failed to compress the photo.'**
  String get errCompress;

  /// No description provided for @errNotPmtiles.
  ///
  /// In en, this message translates to:
  /// **'The file must be a .pmtiles file.'**
  String get errNotPmtiles;

  /// No description provided for @errNotBackup.
  ///
  /// In en, this message translates to:
  /// **'This is not a Haitatsu Navi backup file.'**
  String get errNotBackup;

  /// No description provided for @errMapList.
  ///
  /// In en, this message translates to:
  /// **'Could not get the map list. Check your internet.'**
  String get errMapList;

  /// No description provided for @errFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String errFailed(String error);

  /// No description provided for @homeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No areas yet'**
  String get homeEmptyTitle;

  /// No description provided for @homeEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Create an area (e.g. your delivery zone), add a route, then record the houses you deliver to.'**
  String get homeEmptyBody;

  /// No description provided for @areaNew.
  ///
  /// In en, this message translates to:
  /// **'New area'**
  String get areaNew;

  /// No description provided for @areaHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Zone 3 / Chuo 2-chome'**
  String get areaHint;

  /// No description provided for @areaRename.
  ///
  /// In en, this message translates to:
  /// **'Rename area'**
  String get areaRename;

  /// No description provided for @areaDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete area \"{name}\" with all its houses and photos?'**
  String areaDeleteConfirm(String name);

  /// No description provided for @routeNewIn.
  ///
  /// In en, this message translates to:
  /// **'New route in {area}'**
  String routeNewIn(String area);

  /// No description provided for @routeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Morning'**
  String get routeHint;

  /// No description provided for @addRoute.
  ///
  /// In en, this message translates to:
  /// **'Add route'**
  String get addRoute;

  /// No description provided for @routeRename.
  ///
  /// In en, this message translates to:
  /// **'Rename route'**
  String get routeRename;

  /// No description provided for @routeClearTrack.
  ///
  /// In en, this message translates to:
  /// **'Delete GPS track'**
  String get routeClearTrack;

  /// No description provided for @routeClearTrackConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this route\'s GPS track? (Houses are kept.)'**
  String get routeClearTrackConfirm;

  /// No description provided for @routeDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete route'**
  String get routeDelete;

  /// No description provided for @routeDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete route \"{name}\" with all its houses and photos?'**
  String routeDeleteConfirm(String name);

  /// No description provided for @recordRoute.
  ///
  /// In en, this message translates to:
  /// **'Record route'**
  String get recordRoute;

  /// No description provided for @recordMore.
  ///
  /// In en, this message translates to:
  /// **'Record / add'**
  String get recordMore;

  /// No description provided for @startDelivery.
  ///
  /// In en, this message translates to:
  /// **'Start delivery'**
  String get startDelivery;

  /// No description provided for @cargo.
  ///
  /// In en, this message translates to:
  /// **'Load to bring'**
  String get cargo;

  /// No description provided for @routeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No houses yet'**
  String get routeEmptyTitle;

  /// No description provided for @routeEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Record route\", walk from the start point and tap \"+ House\" in front of each house.'**
  String get routeEmptyBody;

  /// No description provided for @reorderHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press and drag to change the order'**
  String get reorderHint;

  /// No description provided for @stopNew.
  ///
  /// In en, this message translates to:
  /// **'New house'**
  String get stopNew;

  /// No description provided for @stopEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit house #{seq}'**
  String stopEdit(int seq);

  /// No description provided for @stopDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this house and its photos?'**
  String get stopDeleteConfirm;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @photoSaved.
  ///
  /// In en, this message translates to:
  /// **'Photo saved ({size})'**
  String photoSaved(String size);

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @houseInfo.
  ///
  /// In en, this message translates to:
  /// **'House'**
  String get houseInfo;

  /// No description provided for @houseNo.
  ///
  /// In en, this message translates to:
  /// **'House number'**
  String get houseNo;

  /// No description provided for @namePlate.
  ///
  /// In en, this message translates to:
  /// **'Name plate (表札) — optional'**
  String get namePlate;

  /// No description provided for @sideQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which side is the house while walking?'**
  String get sideQuestion;

  /// No description provided for @sideAuto.
  ///
  /// In en, this message translates to:
  /// **'Detected from the phone direction — fix it if wrong.'**
  String get sideAuto;

  /// No description provided for @papers.
  ///
  /// In en, this message translates to:
  /// **'Newspapers'**
  String get papers;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note (e.g. blue mailbox, no delivery on Sunday)'**
  String get note;

  /// No description provided for @activeTitle.
  ///
  /// In en, this message translates to:
  /// **'Active (delivered)'**
  String get activeTitle;

  /// No description provided for @activeSub.
  ///
  /// In en, this message translates to:
  /// **'Turn off if the subscription is paused'**
  String get activeSub;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @noLocation.
  ///
  /// In en, this message translates to:
  /// **'No location yet'**
  String get noLocation;

  /// No description provided for @useMyPosition.
  ///
  /// In en, this message translates to:
  /// **'Use my position'**
  String get useMyPosition;

  /// No description provided for @needLocation.
  ///
  /// In en, this message translates to:
  /// **'No location yet. Tap \"Use my position\".'**
  String get needLocation;

  /// No description provided for @recordTitle.
  ///
  /// In en, this message translates to:
  /// **'Record: {name}'**
  String recordTitle(String name);

  /// No description provided for @setStart.
  ///
  /// In en, this message translates to:
  /// **'Set as start point'**
  String get setStart;

  /// No description provided for @startSaved.
  ///
  /// In en, this message translates to:
  /// **'Start point saved'**
  String get startSaved;

  /// No description provided for @pauseTrack.
  ///
  /// In en, this message translates to:
  /// **'Pause track recording'**
  String get pauseTrack;

  /// No description provided for @resumeTrack.
  ///
  /// In en, this message translates to:
  /// **'Resume track recording'**
  String get resumeTrack;

  /// No description provided for @waitingGps.
  ///
  /// In en, this message translates to:
  /// **'Waiting for GPS…'**
  String get waitingGps;

  /// No description provided for @gpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS ±{m} m'**
  String gpsAccuracy(int m);

  /// No description provided for @recording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recording;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @recordHint.
  ///
  /// In en, this message translates to:
  /// **'Stand in front of the house, point the phone at it, then tap + House.'**
  String get recordHint;

  /// No description provided for @addHouse.
  ///
  /// In en, this message translates to:
  /// **'+ House'**
  String get addHouse;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @delivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get delivery;

  /// No description provided for @autoAdvanceTip.
  ///
  /// In en, this message translates to:
  /// **'Auto-advance after passing a house'**
  String get autoAdvanceTip;

  /// No description provided for @autoOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-advance: ON'**
  String get autoOn;

  /// No description provided for @autoOff.
  ///
  /// In en, this message translates to:
  /// **'Auto-advance: OFF (tap Done)'**
  String get autoOff;

  /// No description provided for @toStart.
  ///
  /// In en, this message translates to:
  /// **'Head to the START point'**
  String get toStart;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @allDone.
  ///
  /// In en, this message translates to:
  /// **'All houses done.'**
  String get allDone;

  /// No description provided for @finishedTitle.
  ///
  /// In en, this message translates to:
  /// **'Finished! 🎉'**
  String get finishedTitle;

  /// No description provided for @deliveredCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 house delivered} other{{count} houses delivered}}'**
  String deliveredCount(int count);

  /// No description provided for @skippedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 skipped} other{{count} skipped}}'**
  String skippedCount(int count);

  /// No description provided for @goSkipped.
  ///
  /// In en, this message translates to:
  /// **'Go to skipped houses'**
  String get goSkipped;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @mapOnlineBanner.
  ///
  /// In en, this message translates to:
  /// **'No offline map yet — using the online map.'**
  String get mapOnlineBanner;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @searchingGps.
  ///
  /// In en, this message translates to:
  /// **'Finding your GPS position…'**
  String get searchingGps;

  /// No description provided for @gpsNotFound.
  ///
  /// In en, this message translates to:
  /// **'GPS position not found. Try outdoors.'**
  String get gpsNotFound;

  /// No description provided for @dlTitle.
  ///
  /// In en, this message translates to:
  /// **'Download map around you'**
  String get dlTitle;

  /// No description provided for @dlBody.
  ///
  /// In en, this message translates to:
  /// **'Position: {pos}\nInternet is needed only this once. Choose a range:'**
  String dlBody(String pos);

  /// No description provided for @dlRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius {km} km'**
  String dlRadius(int km);

  /// No description provided for @dlProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading map…'**
  String get dlProgress;

  /// No description provided for @preparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get preparing;

  /// No description provided for @tilesProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} tiles'**
  String tilesProgress(int done, int total);

  /// No description provided for @dlCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled (what was downloaded is kept)'**
  String get dlCancelled;

  /// No description provided for @dlAlready.
  ///
  /// In en, this message translates to:
  /// **'This area was already downloaded'**
  String get dlAlready;

  /// No description provided for @dlDone.
  ///
  /// In en, this message translates to:
  /// **'Map downloaded ({size}). Works offline now.'**
  String dlDone(String size);

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @langSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow phone'**
  String get langSystem;

  /// No description provided for @offlineMap.
  ///
  /// In en, this message translates to:
  /// **'Offline map'**
  String get offlineMap;

  /// No description provided for @tilesNone.
  ///
  /// In en, this message translates to:
  /// **'No downloaded map yet'**
  String get tilesNone;

  /// No description provided for @tilesInfo.
  ///
  /// In en, this message translates to:
  /// **'Downloaded: {count} tiles · {size}'**
  String tilesInfo(int count, String size);

  /// No description provided for @tilesHint.
  ///
  /// In en, this message translates to:
  /// **'Stand in your work area, then tap Download. Repeat elsewhere to add more areas.'**
  String get tilesHint;

  /// No description provided for @downloadAroundMe.
  ///
  /// In en, this message translates to:
  /// **'Download map around me'**
  String get downloadAroundMe;

  /// No description provided for @deleteTilesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloaded maps?'**
  String get deleteTilesConfirm;

  /// No description provided for @importAlt.
  ///
  /// In en, this message translates to:
  /// **'Other way: import a .pmtiles file from a PC'**
  String get importAlt;

  /// No description provided for @pmNone.
  ///
  /// In en, this message translates to:
  /// **'No .pmtiles file'**
  String get pmNone;

  /// No description provided for @pmInstalled.
  ///
  /// In en, this message translates to:
  /// **'Map file installed ({size})'**
  String pmInstalled(String size);

  /// No description provided for @pmHint.
  ///
  /// In en, this message translates to:
  /// **'If present, this file is used instead of the downloaded map.'**
  String get pmHint;

  /// No description provided for @importPm.
  ///
  /// In en, this message translates to:
  /// **'Import .pmtiles'**
  String get importPm;

  /// No description provided for @copyingMap.
  ///
  /// In en, this message translates to:
  /// **'Copying map…'**
  String get copyingMap;

  /// No description provided for @mapImported.
  ///
  /// In en, this message translates to:
  /// **'Map imported ({size})'**
  String mapImported(String size);

  /// No description provided for @deleteMapConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the map file?'**
  String get deleteMapConfirm;

  /// No description provided for @pmHowto.
  ///
  /// In en, this message translates to:
  /// **'Create the file on a PC with tools/make_map.ps1, copy it to the phone, then import it.'**
  String get pmHowto;

  /// No description provided for @paperTypes.
  ///
  /// In en, this message translates to:
  /// **'Newspaper types'**
  String get paperTypes;

  /// No description provided for @paperTypesHint.
  ///
  /// In en, this message translates to:
  /// **'Names are brand names, so they are not translated. Tap a color to change it.'**
  String get paperTypesHint;

  /// No description provided for @paperNew.
  ///
  /// In en, this message translates to:
  /// **'New newspaper'**
  String get paperNew;

  /// No description provided for @paperEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit newspaper'**
  String get paperEdit;

  /// No description provided for @paperName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get paperName;

  /// No description provided for @paperHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 読売 / 朝日 / スポーツ報知'**
  String get paperHint;

  /// No description provided for @paperColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get paperColor;

  /// No description provided for @paperDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? It is also removed from every house.'**
  String paperDeleteConfirm(String name);

  /// No description provided for @addPaper.
  ///
  /// In en, this message translates to:
  /// **'Add newspaper'**
  String get addPaper;

  /// No description provided for @addFromPreset.
  ///
  /// In en, this message translates to:
  /// **'From list'**
  String get addFromPreset;

  /// No description provided for @presetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Japanese newspapers'**
  String get presetsTitle;

  /// No description provided for @presetsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add ({count})'**
  String presetsAdd(int count);

  /// No description provided for @alreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'already added'**
  String get alreadyAdded;

  /// No description provided for @hue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get hue;

  /// No description provided for @saturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get saturation;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @photoStorage.
  ///
  /// In en, this message translates to:
  /// **'Photo storage'**
  String get photoStorage;

  /// No description provided for @photoInfo.
  ///
  /// In en, this message translates to:
  /// **'{count} photos · {size}'**
  String photoInfo(int count, String size);

  /// No description provided for @photoInfoSub.
  ///
  /// In en, this message translates to:
  /// **'Photos are compressed automatically (~1280 px, JPEG 70%) plus a thumbnail.'**
  String get photoInfoSub;

  /// No description provided for @recompressAll.
  ///
  /// In en, this message translates to:
  /// **'Recompress all photos'**
  String get recompressAll;

  /// No description provided for @recompressConfirm.
  ///
  /// In en, this message translates to:
  /// **'Recompress all photos to a smaller size (1024 px)? Quality drops slightly.'**
  String get recompressConfirm;

  /// No description provided for @compressing.
  ///
  /// In en, this message translates to:
  /// **'Compressing photos…'**
  String get compressing;

  /// No description provided for @recompressResult.
  ///
  /// In en, this message translates to:
  /// **'Saved {saved} ({now} now)'**
  String recompressResult(String saved, String now);

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export backup (.zip)'**
  String get exportBackup;

  /// No description provided for @exportSub.
  ///
  /// In en, this message translates to:
  /// **'Data and photos. Keep it on Drive or a PC.'**
  String get exportSub;

  /// No description provided for @creatingBackup.
  ///
  /// In en, this message translates to:
  /// **'Creating backup…'**
  String get creatingBackup;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get restore;

  /// No description provided for @restoreSub.
  ///
  /// In en, this message translates to:
  /// **'Replaces ALL data on this phone'**
  String get restoreSub;

  /// No description provided for @restoreConfirm.
  ///
  /// In en, this message translates to:
  /// **'All current data will be replaced by the backup. Continue?'**
  String get restoreConfirm;

  /// No description provided for @restoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get restoring;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'Data restored'**
  String get restored;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeColor.
  ///
  /// In en, this message translates to:
  /// **'Theme color'**
  String get themeColor;

  /// No description provided for @themeMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get themeMode;

  /// No description provided for @modeSystem.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get modeSystem;

  /// No description provided for @modeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get modeLight;

  /// No description provided for @modeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get modeDark;

  /// No description provided for @paletteAi.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get paletteAi;

  /// No description provided for @paletteAsayake.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get paletteAsayake;

  /// No description provided for @paletteMatcha.
  ///
  /// In en, this message translates to:
  /// **'Matcha'**
  String get paletteMatcha;

  /// No description provided for @paletteSumi.
  ///
  /// In en, this message translates to:
  /// **'Charcoal'**
  String get paletteSumi;

  /// No description provided for @paletteSakura.
  ///
  /// In en, this message translates to:
  /// **'Sakura'**
  String get paletteSakura;

  /// No description provided for @recommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get recommended;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingDay.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingDay;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @homeSummary.
  ///
  /// In en, this message translates to:
  /// **'{routes, plural, =1{1 area} other{{routes} areas}} · {houses, plural, =1{1 house} other{{houses} houses}}'**
  String homeSummary(int routes, int houses);

  /// No description provided for @papersTotal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 newspaper} other{{count} newspapers}} in total'**
  String papersTotal(int count);

  /// No description provided for @arrivedHere.
  ///
  /// In en, this message translates to:
  /// **'You\'re here!'**
  String get arrivedHere;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabCompanies.
  ///
  /// In en, this message translates to:
  /// **'Companies'**
  String get tabCompanies;

  /// No description provided for @tabMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get tabMap;

  /// No description provided for @tabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tabHistory;

  /// No description provided for @companies.
  ///
  /// In en, this message translates to:
  /// **'Companies'**
  String get companies;

  /// No description provided for @companyNew.
  ///
  /// In en, this message translates to:
  /// **'New company'**
  String get companyNew;

  /// No description provided for @companyHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Yomiuri Center Chuo'**
  String get companyHint;

  /// No description provided for @companiesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No companies yet'**
  String get companiesEmptyTitle;

  /// No description provided for @companiesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add the newspaper agency you work for. Each company has its own newspaper types and areas.'**
  String get companiesEmptyBody;

  /// No description provided for @addCompany.
  ///
  /// In en, this message translates to:
  /// **'Add company'**
  String get addCompany;

  /// No description provided for @editCompany.
  ///
  /// In en, this message translates to:
  /// **'Edit company'**
  String get editCompany;

  /// No description provided for @companyDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete company \"{name}\" with all its areas, houses and photos?'**
  String companyDeleteConfirm(String name);

  /// No description provided for @companyStats.
  ///
  /// In en, this message translates to:
  /// **'{areas, plural, =1{1 area} other{{areas} areas}} · {houses, plural, =1{1 house} other{{houses} houses}}'**
  String companyStats(int areas, int houses);

  /// No description provided for @areas.
  ///
  /// In en, this message translates to:
  /// **'Areas'**
  String get areas;

  /// No description provided for @addArea.
  ///
  /// In en, this message translates to:
  /// **'Add area'**
  String get addArea;

  /// No description provided for @areasEmpty.
  ///
  /// In en, this message translates to:
  /// **'No areas yet. Add an area, then record its houses.'**
  String get areasEmpty;

  /// No description provided for @companyName.
  ///
  /// In en, this message translates to:
  /// **'Company name'**
  String get companyName;

  /// No description provided for @companyNote.
  ///
  /// In en, this message translates to:
  /// **'Note (phone, address, …)'**
  String get companyNote;

  /// No description provided for @companyColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get companyColor;

  /// No description provided for @choosePapersTitle.
  ///
  /// In en, this message translates to:
  /// **'Which newspapers does this company deliver?'**
  String get choosePapersTitle;

  /// No description provided for @areaDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete area'**
  String get areaDelete;

  /// No description provided for @homeNoCompaniesTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Haitatsu Navi'**
  String get homeNoCompaniesTitle;

  /// No description provided for @homeNoCompaniesBody.
  ///
  /// In en, this message translates to:
  /// **'Start by adding the company you deliver for, then its areas.'**
  String get homeNoCompaniesBody;

  /// No description provided for @goCompanies.
  ///
  /// In en, this message translates to:
  /// **'Go to Companies'**
  String get goCompanies;

  /// No description provided for @homeNoAreasBody.
  ///
  /// In en, this message translates to:
  /// **'Add an area to your company and record its houses first.'**
  String get homeNoAreasBody;

  /// No description provided for @pickAreas.
  ///
  /// In en, this message translates to:
  /// **'Choose areas to deliver'**
  String get pickAreas;

  /// No description provided for @selectedCargo.
  ///
  /// In en, this message translates to:
  /// **'Load for the selected areas'**
  String get selectedCargo;

  /// No description provided for @startDeliveryN.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Choose areas} =1{Start delivery (1 area)} other{Start delivery ({count} areas)}}'**
  String startDeliveryN(int count);

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @planTitle.
  ///
  /// In en, this message translates to:
  /// **'Delivery route'**
  String get planTitle;

  /// No description provided for @planHint.
  ///
  /// In en, this message translates to:
  /// **'Order and direction were chosen automatically for the shortest connections. Drag to reorder, tap the arrow to reverse.'**
  String get planHint;

  /// No description provided for @forward.
  ///
  /// In en, this message translates to:
  /// **'As recorded'**
  String get forward;

  /// No description provided for @reversedSide.
  ///
  /// In en, this message translates to:
  /// **'Reversed · left ⇄ right swapped'**
  String get reversedSide;

  /// No description provided for @legToArea.
  ///
  /// In en, this message translates to:
  /// **'{dist} to here'**
  String legToArea(String dist);

  /// No description provided for @totalConnect.
  ///
  /// In en, this message translates to:
  /// **'Walking between areas: {dist}'**
  String totalConnect(String dist);

  /// No description provided for @reverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get reverse;

  /// No description provided for @calculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating the best route…'**
  String get calculating;

  /// No description provided for @newArea.
  ///
  /// In en, this message translates to:
  /// **'New area: {name}'**
  String newArea(String name);

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No deliveries yet'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Finished and unfinished deliveries will appear here.'**
  String get historyEmptyBody;

  /// No description provided for @deliverAgain.
  ///
  /// In en, this message translates to:
  /// **'Deliver again'**
  String get deliverAgain;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{m} min'**
  String minutes(int m);

  /// No description provided for @walked.
  ///
  /// In en, this message translates to:
  /// **'{dist} walked'**
  String walked(String dist);

  /// No description provided for @historyDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this record?'**
  String get historyDeleteConfirm;

  /// No description provided for @areaGone.
  ///
  /// In en, this message translates to:
  /// **'Some areas of this record no longer exist.'**
  String get areaGone;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search house number, name or note'**
  String get searchHint;

  /// No description provided for @allCompanies.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCompanies;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get noResults;

  /// No description provided for @paperRomaji.
  ///
  /// In en, this message translates to:
  /// **'Romaji (reading)'**
  String get paperRomaji;

  /// No description provided for @paperRomajiHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Yomiuri — filled automatically for known newspapers'**
  String get paperRomajiHint;

  /// No description provided for @papersManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get papersManage;

  /// No description provided for @papersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No newspaper types yet} =1{1 type} other{{count} types}}'**
  String papersCount(int count);

  /// No description provided for @papersPageHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a name to edit the name and romaji.'**
  String get papersPageHint;

  /// No description provided for @copiesShort.
  ///
  /// In en, this message translates to:
  /// **'{count} copies'**
  String copiesShort(int count);

  /// No description provided for @notRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded yet'**
  String get notRecorded;

  /// No description provided for @deliver.
  ///
  /// In en, this message translates to:
  /// **'Deliver'**
  String get deliver;

  /// No description provided for @statHouses.
  ///
  /// In en, this message translates to:
  /// **'houses'**
  String get statHouses;

  /// No description provided for @statCopies.
  ///
  /// In en, this message translates to:
  /// **'copies/day'**
  String get statCopies;

  /// No description provided for @compassCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Calibrate compass'**
  String get compassCalibrate;

  /// No description provided for @compassCalibrateBody.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s compass is inaccurate. Move the phone in a figure-8 a few times, and keep it away from cars, metal poles and magnetic cases.'**
  String get compassCalibrateBody;

  /// No description provided for @kindHouse.
  ///
  /// In en, this message translates to:
  /// **'House'**
  String get kindHouse;

  /// No description provided for @kindBuilding.
  ///
  /// In en, this message translates to:
  /// **'Apartment'**
  String get kindBuilding;

  /// No description provided for @buildingInfo.
  ///
  /// In en, this message translates to:
  /// **'Building'**
  String get buildingInfo;

  /// No description provided for @buildingName.
  ///
  /// In en, this message translates to:
  /// **'Building name (e.g. メゾン桜)'**
  String get buildingName;

  /// No description provided for @buildingAddress.
  ///
  /// In en, this message translates to:
  /// **'Address / number (番地)'**
  String get buildingAddress;

  /// No description provided for @dropMode.
  ///
  /// In en, this message translates to:
  /// **'How to deliver'**
  String get dropMode;

  /// No description provided for @dropMailbox.
  ///
  /// In en, this message translates to:
  /// **'Lobby mailboxes'**
  String get dropMailbox;

  /// No description provided for @dropDoor.
  ///
  /// In en, this message translates to:
  /// **'To each door'**
  String get dropDoor;

  /// No description provided for @rooms.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get rooms;

  /// No description provided for @roomsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No rooms} =1{1 room} other{{count} rooms}}'**
  String roomsCount(int count);

  /// No description provided for @roomNo.
  ///
  /// In en, this message translates to:
  /// **'Room no.'**
  String get roomNo;

  /// No description provided for @roomName.
  ///
  /// In en, this message translates to:
  /// **'Resident name (optional)'**
  String get roomName;

  /// No description provided for @addRoom.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addRoom;

  /// No description provided for @addRoomRange.
  ///
  /// In en, this message translates to:
  /// **'Add range'**
  String get addRoomRange;

  /// No description provided for @roomFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get roomFrom;

  /// No description provided for @roomTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get roomTo;

  /// No description provided for @roomRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid range (e.g. 101 to 108).'**
  String get roomRangeInvalid;

  /// No description provided for @roomsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rooms yet. Type a room number below and tap Add.'**
  String get roomsEmpty;

  /// No description provided for @quickAddHint.
  ///
  /// In en, this message translates to:
  /// **'The next number fills in automatically; newspapers are copied from the previous room.'**
  String get quickAddHint;

  /// No description provided for @editRoom.
  ///
  /// In en, this message translates to:
  /// **'Edit room'**
  String get editRoom;

  /// No description provided for @roomFallback.
  ///
  /// In en, this message translates to:
  /// **'Room #{n}'**
  String roomFallback(int n);

  /// No description provided for @buildingFallback.
  ///
  /// In en, this message translates to:
  /// **'Building #{seq}'**
  String buildingFallback(int seq);

  /// No description provided for @addBuilding.
  ///
  /// In en, this message translates to:
  /// **'+ Apartment'**
  String get addBuilding;

  /// No description provided for @nextRoom.
  ///
  /// In en, this message translates to:
  /// **'Next room'**
  String get nextRoom;

  /// No description provided for @roomsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 room left} other{{count} rooms left}}'**
  String roomsLeft(int count);

  /// No description provided for @roomDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this room?'**
  String get roomDeleteConfirm;

  /// No description provided for @exitDeliveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave delivery?'**
  String get exitDeliveryTitle;

  /// No description provided for @exitDeliveryBody.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} delivered. Your progress is saved as unfinished — continue it later from History or the area page.'**
  String exitDeliveryBody(int done, int total);

  /// No description provided for @exitNoProgress.
  ///
  /// In en, this message translates to:
  /// **'No house delivered yet. Nothing will be saved.'**
  String get exitNoProgress;

  /// No description provided for @exitSave.
  ///
  /// In en, this message translates to:
  /// **'Save & leave'**
  String get exitSave;

  /// No description provided for @exitDiscard.
  ///
  /// In en, this message translates to:
  /// **'Delete progress'**
  String get exitDiscard;

  /// No description provided for @exitDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this delivery\'s progress? It will not appear in History.'**
  String get exitDiscardConfirm;

  /// No description provided for @exitContinue.
  ///
  /// In en, this message translates to:
  /// **'Keep delivering'**
  String get exitContinue;

  /// No description provided for @exitLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get exitLeave;

  /// No description provided for @pipTip.
  ///
  /// In en, this message translates to:
  /// **'Floating window'**
  String get pipTip;

  /// No description provided for @exitFinishHere.
  ///
  /// In en, this message translates to:
  /// **'Finish here'**
  String get exitFinishHere;

  /// No description provided for @stopListTitle.
  ///
  /// In en, this message translates to:
  /// **'Stops on this route'**
  String get stopListTitle;

  /// No description provided for @stopListHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a stop to continue from there. Long-press to edit it.'**
  String get stopListHint;

  /// No description provided for @startFromTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue from no. {label}?'**
  String startFromTitle(String label);

  /// No description provided for @startFromBody.
  ///
  /// In en, this message translates to:
  /// **'If you already delivered up to here (e.g. after leaving by accident), mark the earlier stops as delivered.'**
  String get startFromBody;

  /// No description provided for @startFromMarkBefore.
  ///
  /// In en, this message translates to:
  /// **'Mark earlier as delivered'**
  String get startFromMarkBefore;

  /// No description provided for @startFromMoveOnly.
  ///
  /// In en, this message translates to:
  /// **'Only move here'**
  String get startFromMoveOnly;

  /// No description provided for @progressUpdated.
  ///
  /// In en, this message translates to:
  /// **'Progress: {done}/{total}'**
  String progressUpdated(int done, int total);

  /// No description provided for @unfinished.
  ///
  /// In en, this message translates to:
  /// **'Unfinished'**
  String get unfinished;

  /// No description provided for @unfinishedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unfinished progress'**
  String get unfinishedTitle;

  /// No description provided for @unfinishedHint.
  ///
  /// In en, this message translates to:
  /// **'Saved automatically. Up to 5 per area are kept.'**
  String get unfinishedHint;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get resume;

  /// No description provided for @resumeAsk.
  ///
  /// In en, this message translates to:
  /// **'You have unfinished progress here ({done}/{total}, {when}). Continue it?'**
  String resumeAsk(int done, int total, String when);

  /// No description provided for @resumeStartNew.
  ///
  /// In en, this message translates to:
  /// **'Start new'**
  String get resumeStartNew;

  /// No description provided for @resumeGone.
  ///
  /// In en, this message translates to:
  /// **'The areas of this progress no longer exist.'**
  String get resumeGone;

  /// No description provided for @unfinishedDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this unfinished progress?'**
  String get unfinishedDeleteConfirm;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all ({count})'**
  String seeAll(int count);

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @driveBackup.
  ///
  /// In en, this message translates to:
  /// **'Google Drive backup'**
  String get driveBackup;

  /// No description provided for @driveSub.
  ///
  /// In en, this message translates to:
  /// **'Back up & restore with your Google account'**
  String get driveSub;

  /// No description provided for @driveNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get driveNotSignedIn;

  /// No description provided for @driveNotConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in not set up yet'**
  String get driveNotConfiguredTitle;

  /// No description provided for @driveNotConfiguredBody.
  ///
  /// In en, this message translates to:
  /// **'This build has no Google Client ID yet. Fill it in lib/services/drive_config.dart (see README → Google Drive backup), then rebuild the app.'**
  String get driveNotConfiguredBody;

  /// No description provided for @driveSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep your data safe in Google Drive'**
  String get driveSignInTitle;

  /// No description provided for @driveSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get driveSignIn;

  /// No description provided for @driveSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in failed. Check your connection and the app setup.'**
  String get driveSignInFailed;

  /// No description provided for @driveSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get driveSignOut;

  /// No description provided for @driveSignOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Google? Backups already in Drive stay there.'**
  String get driveSignOutConfirm;

  /// No description provided for @driveIntro.
  ///
  /// In en, this message translates to:
  /// **'All data (companies, papers, areas, houses, rooms, photos, history) and all settings are backed up to your Google Drive, folder \"{folder}\". The app can only see the files it created. Offline maps are not included.'**
  String driveIntro(String folder);

  /// No description provided for @driveBackupNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get driveBackupNow;

  /// No description provided for @driveUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading backup…'**
  String get driveUploading;

  /// No description provided for @driveDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading & restoring…'**
  String get driveDownloading;

  /// No description provided for @driveBackupDone.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to Google Drive'**
  String get driveBackupDone;

  /// No description provided for @driveListTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups in Drive'**
  String get driveListTitle;

  /// No description provided for @driveEmpty.
  ///
  /// In en, this message translates to:
  /// **'No backups in Drive yet.'**
  String get driveEmpty;

  /// No description provided for @driveLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get driveLatest;

  /// No description provided for @driveRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get driveRestore;

  /// No description provided for @driveRestoreConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore the backup from {date}? All data & settings on this phone will be replaced.'**
  String driveRestoreConfirm(String date);

  /// No description provided for @driveDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the backup from {date} from Google Drive?'**
  String driveDeleteConfirm(String date);

  /// No description provided for @driveDeleteOld.
  ///
  /// In en, this message translates to:
  /// **'Delete old'**
  String get driveDeleteOld;

  /// No description provided for @driveDeleteOldConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} old backups? Only the latest one is kept.'**
  String driveDeleteOldConfirm(int count);

  /// No description provided for @driveDeleted.
  ///
  /// In en, this message translates to:
  /// **'Backup deleted'**
  String get driveDeleted;

  /// No description provided for @deleting.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deleting;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @zonesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} areas selected · route order'**
  String zonesSelected(int count);

  /// No description provided for @zoneGone.
  ///
  /// In en, this message translates to:
  /// **'deleted'**
  String get zoneGone;

  /// No description provided for @paletteHaitatsu.
  ///
  /// In en, this message translates to:
  /// **'Haitatsu (brand)'**
  String get paletteHaitatsu;

  /// No description provided for @editStop.
  ///
  /// In en, this message translates to:
  /// **'Edit this house'**
  String get editStop;

  /// No description provided for @navViewOn.
  ///
  /// In en, this message translates to:
  /// **'Navigation view (heading up)'**
  String get navViewOn;

  /// No description provided for @navViewOff.
  ///
  /// In en, this message translates to:
  /// **'Map view (north up)'**
  String get navViewOff;

  /// No description provided for @goStraight.
  ///
  /// In en, this message translates to:
  /// **'Go straight'**
  String get goStraight;

  /// No description provided for @turnLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn left'**
  String get turnLeft;

  /// No description provided for @turnRight.
  ///
  /// In en, this message translates to:
  /// **'Turn right'**
  String get turnRight;

  /// No description provided for @turnSlightLeft.
  ///
  /// In en, this message translates to:
  /// **'Bear left'**
  String get turnSlightLeft;

  /// No description provided for @turnSlightRight.
  ///
  /// In en, this message translates to:
  /// **'Bear right'**
  String get turnSlightRight;

  /// No description provided for @turnSharpLeft.
  ///
  /// In en, this message translates to:
  /// **'Sharp left'**
  String get turnSharpLeft;

  /// No description provided for @turnSharpRight.
  ///
  /// In en, this message translates to:
  /// **'Sharp right'**
  String get turnSharpRight;

  /// No description provided for @turnUturn.
  ///
  /// In en, this message translates to:
  /// **'Turn around'**
  String get turnUturn;

  /// No description provided for @arriveLeft.
  ///
  /// In en, this message translates to:
  /// **'House on the LEFT'**
  String get arriveLeft;

  /// No description provided for @arriveRight.
  ///
  /// In en, this message translates to:
  /// **'House on the RIGHT'**
  String get arriveRight;

  /// No description provided for @navTotal.
  ///
  /// In en, this message translates to:
  /// **'{dist} left'**
  String navTotal(String dist);

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @snapTrackTip.
  ///
  /// In en, this message translates to:
  /// **'Tidy route along roads'**
  String get snapTrackTip;

  /// No description provided for @snapTrackOn.
  ///
  /// In en, this message translates to:
  /// **'Route tidied to follow roads (original recording unchanged)'**
  String get snapTrackOn;

  /// No description provided for @snapTrackOff.
  ///
  /// In en, this message translates to:
  /// **'Showing the original recorded route'**
  String get snapTrackOff;

  /// No description provided for @snapTrackNoMap.
  ///
  /// In en, this message translates to:
  /// **'No offline map for this area: route can\'t be tidied'**
  String get snapTrackNoMap;

  /// No description provided for @photoBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get photoBrightness;

  /// No description provided for @photoBrightnessAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get photoBrightnessAuto;

  /// No description provided for @photoBrightnessOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get photoBrightnessOriginal;

  /// No description provided for @photoAutoLight.
  ///
  /// In en, this message translates to:
  /// **'Brighten dark photos automatically'**
  String get photoAutoLight;

  /// No description provided for @photoAutoLightSub.
  ///
  /// In en, this message translates to:
  /// **'Photos taken before dawn are shown brighter. The original photo files are not changed.'**
  String get photoAutoLightSub;

  /// No description provided for @splitHandleTip.
  ///
  /// In en, this message translates to:
  /// **'Drag to resize map / photo (double-tap to reset)'**
  String get splitHandleTip;

  /// No description provided for @pickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Set on map'**
  String get pickOnMap;

  /// No description provided for @pickOnMapHint.
  ///
  /// In en, this message translates to:
  /// **'Move the map so the pin is exactly on the house'**
  String get pickOnMapHint;

  /// No description provided for @movedFromOld.
  ///
  /// In en, this message translates to:
  /// **'Moved {d} from the old position'**
  String movedFromOld(String d);

  /// No description provided for @useThisLocation.
  ///
  /// In en, this message translates to:
  /// **'Use this location'**
  String get useThisLocation;

  /// No description provided for @addStopTip.
  ///
  /// In en, this message translates to:
  /// **'Add stop'**
  String get addStopTip;

  /// No description provided for @addStopBefore.
  ///
  /// In en, this message translates to:
  /// **'Insert a new stop before {name}'**
  String addStopBefore(String name);

  /// No description provided for @addStopFirst.
  ///
  /// In en, this message translates to:
  /// **'Insert a new stop before the first house'**
  String get addStopFirst;

  /// No description provided for @addStopEnd.
  ///
  /// In en, this message translates to:
  /// **'Add a new stop at the end of the route'**
  String get addStopEnd;

  /// No description provided for @addStopHint.
  ///
  /// In en, this message translates to:
  /// **'Location from current GPS (adjustable on the map). The new stop becomes the next target.'**
  String get addStopHint;

  /// No description provided for @addedBefore.
  ///
  /// In en, this message translates to:
  /// **'Stop added before {name}'**
  String addedBefore(String name);

  /// No description provided for @addedEnd.
  ///
  /// In en, this message translates to:
  /// **'Stop added at the end of the route'**
  String get addedEnd;

  /// No description provided for @customFields.
  ///
  /// In en, this message translates to:
  /// **'Extra fields'**
  String get customFields;

  /// No description provided for @customFieldsSub.
  ///
  /// In en, this message translates to:
  /// **'Your own fields for each house, e.g. how to fold the paper or where to put it'**
  String get customFieldsSub;

  /// No description provided for @customFieldAdd.
  ///
  /// In en, this message translates to:
  /// **'Add field'**
  String get customFieldAdd;

  /// No description provided for @customFieldNew.
  ///
  /// In en, this message translates to:
  /// **'New field'**
  String get customFieldNew;

  /// No description provided for @customFieldEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit field'**
  String get customFieldEdit;

  /// No description provided for @customFieldName.
  ///
  /// In en, this message translates to:
  /// **'Field name'**
  String get customFieldName;

  /// No description provided for @fieldKind.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get fieldKind;

  /// No description provided for @kindSingle.
  ///
  /// In en, this message translates to:
  /// **'Pick one'**
  String get kindSingle;

  /// No description provided for @kindSingleSub.
  ///
  /// In en, this message translates to:
  /// **'Only one choice, e.g. how to fold'**
  String get kindSingleSub;

  /// No description provided for @kindMulti.
  ///
  /// In en, this message translates to:
  /// **'Pick several'**
  String get kindMulti;

  /// No description provided for @kindMultiSub.
  ///
  /// In en, this message translates to:
  /// **'More than one allowed, without quantity'**
  String get kindMultiSub;

  /// No description provided for @kindQty.
  ///
  /// In en, this message translates to:
  /// **'Pick + quantity'**
  String get kindQty;

  /// No description provided for @kindQtySub.
  ///
  /// In en, this message translates to:
  /// **'Each choice has a quantity, like newspapers'**
  String get kindQtySub;

  /// No description provided for @kindText.
  ///
  /// In en, this message translates to:
  /// **'Free text'**
  String get kindText;

  /// No description provided for @kindTextSub.
  ///
  /// In en, this message translates to:
  /// **'Type anything, e.g. a mailbox code'**
  String get kindTextSub;

  /// No description provided for @kindLocked.
  ///
  /// In en, this message translates to:
  /// **'Already used, so it can\'t switch to or from free text'**
  String get kindLocked;

  /// No description provided for @fieldOptions.
  ///
  /// In en, this message translates to:
  /// **'Choices'**
  String get fieldOptions;

  /// No description provided for @optionAddHint.
  ///
  /// In en, this message translates to:
  /// **'Type a new choice, then Enter'**
  String get optionAddHint;

  /// No description provided for @optionRename.
  ///
  /// In en, this message translates to:
  /// **'Rename choice'**
  String get optionRename;

  /// No description provided for @noOptionsYet.
  ///
  /// In en, this message translates to:
  /// **'No choices yet'**
  String get noOptionsYet;

  /// No description provided for @fieldDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete field'**
  String get fieldDelete;

  /// No description provided for @templateStart.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get templateStart;

  /// No description provided for @templateBlank.
  ///
  /// In en, this message translates to:
  /// **'Blank'**
  String get templateBlank;

  /// No description provided for @templateFold.
  ///
  /// In en, this message translates to:
  /// **'Folding'**
  String get templateFold;

  /// No description provided for @foldV2.
  ///
  /// In en, this message translates to:
  /// **'Half fold (vertical)'**
  String get foldV2;

  /// No description provided for @foldH2.
  ///
  /// In en, this message translates to:
  /// **'Half fold (horizontal)'**
  String get foldH2;

  /// No description provided for @foldH3.
  ///
  /// In en, this message translates to:
  /// **'Tri-fold (horizontal)'**
  String get foldH3;

  /// No description provided for @foldRoll.
  ///
  /// In en, this message translates to:
  /// **'Rolled'**
  String get foldRoll;

  /// No description provided for @templateDrop.
  ///
  /// In en, this message translates to:
  /// **'Where to put it'**
  String get templateDrop;

  /// No description provided for @dropPost.
  ///
  /// In en, this message translates to:
  /// **'Mailbox'**
  String get dropPost;

  /// No description provided for @dropUnder.
  ///
  /// In en, this message translates to:
  /// **'Under the door'**
  String get dropUnder;

  /// No description provided for @dropFront.
  ///
  /// In en, this message translates to:
  /// **'In front of the door'**
  String get dropFront;

  /// No description provided for @noCustomFields.
  ///
  /// In en, this message translates to:
  /// **'No extra fields yet'**
  String get noCustomFields;

  /// No description provided for @fieldDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? It is filled in at {n} houses/rooms; those entries will be removed too.'**
  String fieldDeleteConfirm(String name, int n);

  /// No description provided for @optionsCount.
  ///
  /// In en, this message translates to:
  /// **'{n} choices'**
  String optionsCount(int n);

  /// No description provided for @slideHint.
  ///
  /// In en, this message translates to:
  /// **'Slide to the right to mark as done'**
  String get slideHint;

  /// No description provided for @holdToSkip.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to skip'**
  String get holdToSkip;

  /// No description provided for @holdToToggleRoom.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to mark this room'**
  String get holdToToggleRoom;

  /// No description provided for @nearbyHouses.
  ///
  /// In en, this message translates to:
  /// **'{n} houses nearby'**
  String nearbyHouses(int n);

  /// No description provided for @nearbyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nearby houses (within {m})'**
  String nearbyTitle(String m);

  /// No description provided for @officeLocation.
  ///
  /// In en, this message translates to:
  /// **'Office location'**
  String get officeLocation;

  /// No description provided for @officeNotSet.
  ///
  /// In en, this message translates to:
  /// **'Office not set. Set it to be guided back to the office after each area.'**
  String get officeNotSet;

  /// No description provided for @officeIsSet.
  ///
  /// In en, this message translates to:
  /// **'After each area, navigation goes back to the office'**
  String get officeIsSet;

  /// No description provided for @officeSetAction.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get officeSetAction;

  /// No description provided for @officeRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove office location'**
  String get officeRemove;

  /// No description provided for @officeSaved.
  ///
  /// In en, this message translates to:
  /// **'Office location saved'**
  String get officeSaved;

  /// No description provided for @toOffice.
  ///
  /// In en, this message translates to:
  /// **'Back to the office'**
  String get toOffice;

  /// No description provided for @officeLast.
  ///
  /// In en, this message translates to:
  /// **'Delivery finishes after this'**
  String get officeLast;

  /// No description provided for @officeArrived.
  ///
  /// In en, this message translates to:
  /// **'At the office'**
  String get officeArrived;

  /// No description provided for @slideContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get slideContinue;

  /// No description provided for @slideFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish delivery'**
  String get slideFinish;

  /// No description provided for @officeSlideHint.
  ///
  /// In en, this message translates to:
  /// **'Slide when ready to continue'**
  String get officeSlideHint;

  /// No description provided for @officeNext.
  ///
  /// In en, this message translates to:
  /// **'Next: {name}'**
  String officeNext(String name);

  /// No description provided for @areaDoneToOffice.
  ///
  /// In en, this message translates to:
  /// **'{name} done — head back to the office'**
  String areaDoneToOffice(String name);
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'id':
      return L10nId();
    case 'ja':
      return L10nJa();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
