// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class L10nJa extends L10n {
  L10nJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => '配達ナビ';

  @override
  String get cancel => 'キャンセル';

  @override
  String get save => '保存';

  @override
  String get yes => 'はい';

  @override
  String get delete => '削除';

  @override
  String get rename => '名前を変更';

  @override
  String get close => '閉じる';

  @override
  String get settings => '設定';

  @override
  String get area => '区域';

  @override
  String get route => 'ルート';

  @override
  String get sideLeft => '左';

  @override
  String get sideRight => '右';

  @override
  String get noPapers => '新聞が未設定';

  @override
  String houseFallback(int seq) {
    return '$seq軒目';
  }

  @override
  String housesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count軒',
      zero: '家なし',
    );
    return '$_temp0';
  }

  @override
  String get errLocationOff => 'GPSがオフです。位置情報をオンにしてください。';

  @override
  String get errLocationDenied => '位置情報の許可がありません。';

  @override
  String get errCompress => '写真の圧縮に失敗しました。';

  @override
  String get errNotPmtiles => '.pmtiles ファイルを選んでください。';

  @override
  String get errNotBackup => '配達ナビのバックアップファイルではありません。';

  @override
  String get errMapList => '地図リストを取得できません。ネット接続を確認してください。';

  @override
  String errFailed(String error) {
    return '失敗しました: $error';
  }

  @override
  String get homeEmptyTitle => '区域がまだありません';

  @override
  String get homeEmptyBody => '区域を作り、ルートを追加して、配達する家を記録しましょう。';

  @override
  String get areaNew => '新しい区域';

  @override
  String get areaHint => '例: 3区 / 中央2丁目';

  @override
  String get areaRename => '区域名を変更';

  @override
  String areaDeleteConfirm(String name) {
    return '区域「$name」とその家・写真をすべて削除しますか？';
  }

  @override
  String routeNewIn(String area) {
    return '$area に新しいルート';
  }

  @override
  String get routeHint => '例: 朝刊';

  @override
  String get addRoute => 'ルート追加';

  @override
  String get routeRename => 'ルート名を変更';

  @override
  String get routeClearTrack => 'GPS軌跡を削除';

  @override
  String get routeClearTrackConfirm => 'このルートのGPS軌跡を削除しますか？（家は残ります）';

  @override
  String get routeDelete => 'ルートを削除';

  @override
  String routeDeleteConfirm(String name) {
    return 'ルート「$name」とその家・写真をすべて削除しますか？';
  }

  @override
  String get recordRoute => 'ルートを記録';

  @override
  String get recordMore => '記録・追加';

  @override
  String get startDelivery => '配達開始';

  @override
  String get cargo => '持っていく部数';

  @override
  String get routeEmptyTitle => '家がまだありません';

  @override
  String get routeEmptyBody => '「ルートを記録」を押し、スタート地点から歩いて、各家の前で「+ 家」を押してください。';

  @override
  String get reorderHint => '長押しでドラッグすると順番を変えられます';

  @override
  String get stopNew => '新しい家';

  @override
  String stopEdit(int seq) {
    return '$seq軒目を編集';
  }

  @override
  String get stopDeleteConfirm => 'この家と写真を削除しますか？';

  @override
  String get photos => '写真';

  @override
  String photoSaved(String size) {
    return '写真を保存しました（$size）';
  }

  @override
  String get takePhoto => '写真を撮る';

  @override
  String get houseInfo => '家の情報';

  @override
  String get houseNo => '番地・号';

  @override
  String get namePlate => '表札の名前（任意）';

  @override
  String get sideQuestion => '歩いているとき、家はどちら側？';

  @override
  String get sideAuto => 'スマホの向きから自動判定しました。違う場合は直してください。';

  @override
  String get papers => '新聞';

  @override
  String get note => 'メモ（例: 青いポスト、日曜休み）';

  @override
  String get activeTitle => '配達中';

  @override
  String get activeSub => '購読を一時停止している場合はオフ';

  @override
  String get location => '位置';

  @override
  String get noLocation => '位置が未設定';

  @override
  String get useMyPosition => '現在地を使う';

  @override
  String get needLocation => '位置が未設定です。「現在地を使う」を押してください。';

  @override
  String recordTitle(String name) {
    return '記録: $name';
  }

  @override
  String get setStart => 'スタート地点に設定';

  @override
  String get startSaved => 'スタート地点を保存しました';

  @override
  String get pauseTrack => '軌跡の記録を一時停止';

  @override
  String get resumeTrack => '軌跡の記録を再開';

  @override
  String get waitingGps => 'GPSを待っています…';

  @override
  String gpsAccuracy(int m) {
    return 'GPS ±$m m';
  }

  @override
  String get recording => '記録中';

  @override
  String get paused => '一時停止';

  @override
  String get recordHint => '家の前に立ち、スマホを家に向けてから「+ 家」を押してください。';

  @override
  String get addHouse => '+ 家';

  @override
  String get finish => '終了';

  @override
  String get delivery => '配達';

  @override
  String get autoAdvanceTip => '家を通り過ぎたら自動で次へ';

  @override
  String get autoOn => '自動で次へ: オン';

  @override
  String get autoOff => '自動で次へ: オフ（「完了」を押す）';

  @override
  String get toStart => 'スタート地点へ';

  @override
  String get start => '開始';

  @override
  String get allDone => 'すべての家が完了しました。';

  @override
  String get finishedTitle => 'お疲れさまでした！🎉';

  @override
  String deliveredCount(int count) {
    return '$count軒配達';
  }

  @override
  String skippedCount(int count) {
    return '$count軒スキップ';
  }

  @override
  String get goSkipped => 'スキップした家へ';

  @override
  String get previous => '前へ';

  @override
  String get skip => 'スキップ';

  @override
  String get done => '完了';

  @override
  String get mapOnlineBanner => 'オフライン地図がありません — オンライン地図を使用中。';

  @override
  String get download => 'ダウンロード';

  @override
  String get searchingGps => 'GPSで現在地を検索中…';

  @override
  String get gpsNotFound => '現在地が見つかりません。屋外で試してください。';

  @override
  String get dlTitle => '現在地周辺の地図をダウンロード';

  @override
  String dlBody(String pos) {
    return '現在地: $pos\nネット接続は今回だけ必要です。範囲を選んでください:';
  }

  @override
  String dlRadius(int km) {
    return '半径 $km km';
  }

  @override
  String get dlProgress => '地図をダウンロード中…';

  @override
  String get preparing => '準備中…';

  @override
  String tilesProgress(int done, int total) {
    return '$done / $total タイル';
  }

  @override
  String get dlCancelled => 'キャンセルしました（取得済みの分は保存されます）';

  @override
  String get dlAlready => 'この範囲はダウンロード済みです';

  @override
  String dlDone(String size) {
    return '地図をダウンロードしました（$size）。オフラインで使えます。';
  }

  @override
  String get language => '言語';

  @override
  String get langSystem => '端末の設定に従う';

  @override
  String get offlineMap => 'オフライン地図';

  @override
  String get tilesNone => 'ダウンロードした地図はありません';

  @override
  String tilesInfo(int count, String size) {
    return 'ダウンロード済み: $count タイル · $size';
  }

  @override
  String get tilesHint => '配達区域で「ダウンロード」を押してください。別の場所で繰り返すと範囲を追加できます。';

  @override
  String get downloadAroundMe => '現在地周辺の地図をダウンロード';

  @override
  String get deleteTilesConfirm => 'ダウンロードした地図をすべて削除しますか？';

  @override
  String get importAlt => '別の方法: PCから .pmtiles ファイルを取り込む';

  @override
  String get pmNone => '.pmtiles ファイルなし';

  @override
  String pmInstalled(String size) {
    return '地図ファイルあり（$size）';
  }

  @override
  String get pmHint => 'このファイルがある場合、ダウンロードした地図の代わりに使われます。';

  @override
  String get importPm => '.pmtiles を取り込む';

  @override
  String get copyingMap => '地図をコピー中…';

  @override
  String mapImported(String size) {
    return '地図を取り込みました（$size）';
  }

  @override
  String get deleteMapConfirm => '地図ファイルを削除しますか？';

  @override
  String get pmHowto =>
      'PCで tools/make_map.ps1 を使ってファイルを作り、スマホにコピーして取り込んでください。';

  @override
  String get paperTypes => '新聞の種類';

  @override
  String get paperTypesHint => '新聞名はブランド名なので翻訳されません。色をタップすると変更できます。';

  @override
  String get paperNew => '新聞を追加';

  @override
  String get paperEdit => '新聞を編集';

  @override
  String get paperName => '名前';

  @override
  String get paperHint => '例: 読売 / 朝日 / スポーツ報知';

  @override
  String get paperColor => '色';

  @override
  String paperDeleteConfirm(String name) {
    return '「$name」を削除しますか？すべての家からも外れます。';
  }

  @override
  String get addPaper => '新聞を追加';

  @override
  String get addFromPreset => '一覧から';

  @override
  String get presetsTitle => '日本の新聞';

  @override
  String presetsAdd(int count) {
    return '追加（$count）';
  }

  @override
  String get alreadyAdded => '追加済み';

  @override
  String get hue => '色相';

  @override
  String get saturation => '彩度';

  @override
  String get brightness => '明るさ';

  @override
  String get photoStorage => '写真の容量';

  @override
  String photoInfo(int count, String size) {
    return '写真 $count 枚 · $size';
  }

  @override
  String get photoInfoSub => '写真は自動で圧縮されます（約1280 px、JPEG 70%）＋サムネイル。';

  @override
  String get recompressAll => 'すべての写真を再圧縮';

  @override
  String get recompressConfirm => 'すべての写真をさらに小さく（1024 px）しますか？画質が少し下がります。';

  @override
  String get compressing => '写真を圧縮中…';

  @override
  String recompressResult(String saved, String now) {
    return '$saved 節約しました（現在 $now）';
  }

  @override
  String get backup => 'バックアップ';

  @override
  String get exportBackup => 'バックアップを書き出す (.zip)';

  @override
  String get exportSub => 'データと写真。Drive や PC に保存してください。';

  @override
  String get creatingBackup => 'バックアップを作成中…';

  @override
  String get backupSaved => 'バックアップを保存しました';

  @override
  String get restore => 'バックアップから復元';

  @override
  String get restoreSub => 'このスマホのデータがすべて置き換わります';

  @override
  String get restoreConfirm => '現在のデータはすべてバックアップの内容に置き換わります。続けますか？';

  @override
  String get restoring => '復元中…';

  @override
  String get restored => 'データを復元しました';

  @override
  String get appearance => '表示';

  @override
  String get themeColor => 'テーマカラー';

  @override
  String get themeMode => 'モード';

  @override
  String get modeSystem => '端末に従う';

  @override
  String get modeLight => 'ライト';

  @override
  String get modeDark => 'ダーク';

  @override
  String get paletteAi => '藍色';

  @override
  String get paletteAsayake => '朝焼け';

  @override
  String get paletteMatcha => '抹茶';

  @override
  String get paletteSumi => '墨';

  @override
  String get paletteSakura => '桜';

  @override
  String get recommended => 'おすすめ';

  @override
  String get greetingMorning => 'おはようございます';

  @override
  String get greetingDay => 'こんにちは';

  @override
  String get greetingEvening => 'こんばんは';

  @override
  String homeSummary(int routes, int houses) {
    return '$routes区域 · $houses軒';
  }

  @override
  String papersTotal(int count) {
    return '合計 $count 部';
  }

  @override
  String get arrivedHere => '到着しました！';

  @override
  String get tabHome => 'ホーム';

  @override
  String get tabCompanies => '販売店';

  @override
  String get tabMap => '地図';

  @override
  String get tabHistory => '履歴';

  @override
  String get companies => '販売店';

  @override
  String get companyNew => '新しい販売店';

  @override
  String get companyHint => '例: YC中央';

  @override
  String get companiesEmptyTitle => '販売店がまだありません';

  @override
  String get companiesEmptyBody => '勤務先の販売店を追加してください。販売店ごとに新聞の種類と区域を管理できます。';

  @override
  String get addCompany => '販売店を追加';

  @override
  String get editCompany => '販売店を編集';

  @override
  String companyDeleteConfirm(String name) {
    return '販売店「$name」とその区域・家・写真をすべて削除しますか？';
  }

  @override
  String companyStats(int areas, int houses) {
    return '$areas区域 · $houses軒';
  }

  @override
  String get areas => '区域';

  @override
  String get addArea => '区域を追加';

  @override
  String get areasEmpty => '区域がまだありません。区域を追加して家を記録しましょう。';

  @override
  String get companyName => '販売店名';

  @override
  String get companyNote => 'メモ（電話番号・住所など）';

  @override
  String get companyColor => '色';

  @override
  String get choosePapersTitle => 'この販売店が配達する新聞は？';

  @override
  String get areaDelete => '区域を削除';

  @override
  String get homeNoCompaniesTitle => '配達ナビへようこそ';

  @override
  String get homeNoCompaniesBody => 'まず配達している販売店を追加し、その区域を登録しましょう。';

  @override
  String get goCompanies => '販売店へ';

  @override
  String get homeNoAreasBody => '販売店に区域を追加して、家を記録してください。';

  @override
  String get pickAreas => '配達する区域を選択';

  @override
  String get selectedCargo => '選択した区域の部数';

  @override
  String startDeliveryN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '配達開始（$count区域）',
      zero: '区域を選択',
    );
    return '$_temp0';
  }

  @override
  String get recent => '最近';

  @override
  String get planTitle => '配達ルート';

  @override
  String get planHint => '区域間の移動が最短になるよう順番と向きを自動で決めました。ドラッグで並べ替え、矢印で向きを反転できます。';

  @override
  String get forward => '記録どおり';

  @override
  String get reversedSide => '逆順 · 左右が入れ替わります';

  @override
  String legToArea(String dist) {
    return 'ここまで $dist';
  }

  @override
  String totalConnect(String dist) {
    return '区域間の移動: $dist';
  }

  @override
  String get reverse => '逆にする';

  @override
  String get calculating => '最適ルートを計算中…';

  @override
  String newArea(String name) {
    return '次の区域: $name';
  }

  @override
  String get historyEmptyTitle => '配達履歴はまだありません';

  @override
  String get historyEmptyBody => '完了・未完了の配達がここに表示されます。';

  @override
  String get deliverAgain => 'もう一度配達';

  @override
  String minutes(int m) {
    return '$m分';
  }

  @override
  String walked(String dist) {
    return '移動 $dist';
  }

  @override
  String get historyDeleteConfirm => 'この記録を削除しますか？';

  @override
  String get areaGone => 'この記録の一部の区域は削除されています。';

  @override
  String get searchHint => '番地・名前・メモで検索';

  @override
  String get allCompanies => 'すべて';

  @override
  String get noResults => '見つかりません';

  @override
  String get paperRomaji => 'ローマ字（読み方）';

  @override
  String get paperRomajiHint => '例: Yomiuri — 既知の新聞は自動入力';

  @override
  String get papersManage => '管理';

  @override
  String papersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count種類',
      zero: '新聞の種類がありません',
    );
    return '$_temp0';
  }

  @override
  String get papersPageHint => '名前をタップで名前とローマ字を編集。';

  @override
  String copiesShort(int count) {
    return '$count部';
  }

  @override
  String get notRecorded => '未記録';

  @override
  String get deliver => '配達';

  @override
  String get statHouses => '軒';

  @override
  String get statCopies => '部/日';

  @override
  String get compassCalibrate => 'コンパスの調整';

  @override
  String get compassCalibrateBody =>
      'コンパスの精度が低下しています。スマホを8の字に数回動かしてください。車や鉄柱、磁石付きケースから離してください。';

  @override
  String get kindHouse => '戸建て';

  @override
  String get kindBuilding => '集合住宅';

  @override
  String get buildingInfo => '建物';

  @override
  String get buildingName => '建物名（例: メゾン桜）';

  @override
  String get buildingAddress => '番地';

  @override
  String get dropMode => '配達方法';

  @override
  String get dropMailbox => '集合ポスト';

  @override
  String get dropDoor => '各戸（ドアポスト）';

  @override
  String get rooms => '部屋';

  @override
  String roomsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count室',
      zero: '部屋なし',
    );
    return '$_temp0';
  }

  @override
  String get roomNo => '部屋番号';

  @override
  String get roomName => '居住者名（任意）';

  @override
  String get addRoom => '追加';

  @override
  String get addRoomRange => 'まとめて追加';

  @override
  String get roomFrom => 'から';

  @override
  String get roomTo => 'まで';

  @override
  String get roomRangeInvalid => '範囲が正しくありません（例: 101 から 108）。';

  @override
  String get roomsEmpty => '部屋がまだありません。下に部屋番号を入力して「追加」。';

  @override
  String get quickAddHint => '次の番号は自動入力。新聞は前の部屋からコピーされます。';

  @override
  String get editRoom => '部屋を編集';

  @override
  String roomFallback(int n) {
    return '部屋 #$n';
  }

  @override
  String buildingFallback(int seq) {
    return '建物 #$seq';
  }

  @override
  String get addBuilding => '＋ 集合住宅';

  @override
  String get nextRoom => '次の部屋';

  @override
  String roomsLeft(int count) {
    return '残り$count室';
  }

  @override
  String get roomDeleteConfirm => 'この部屋を削除しますか？';

  @override
  String get exitDeliveryTitle => '配達を終了しますか？';

  @override
  String exitDeliveryBody(int done, int total) {
    return '$total件中$done件配達済み。進捗は「未完了」として保存され、履歴や区域ページから再開できます。';
  }

  @override
  String get exitNoProgress => 'まだ配達していません。保存されるものはありません。';

  @override
  String get exitSave => '保存して終了';

  @override
  String get exitDiscard => '進捗を削除';

  @override
  String get exitDiscardConfirm => 'この配達の進捗を削除しますか？履歴には残りません。';

  @override
  String get exitContinue => '配達を続ける';

  @override
  String get exitLeave => '終了';

  @override
  String get pipTip => 'フローティング表示';

  @override
  String get exitFinishHere => 'ここで完了';

  @override
  String get stopListTitle => 'ルートの配達先一覧';

  @override
  String get stopListHint => 'タップするとそこから再開します。長押しで編集。';

  @override
  String startFromTitle(String label) {
    return '$label番から再開しますか？';
  }

  @override
  String get startFromBody => 'ここまで配達済みなら（誤って終了した場合など）、それより前を配達済みにできます。';

  @override
  String get startFromMarkBefore => '前を配達済みにする';

  @override
  String get startFromMoveOnly => '移動のみ';

  @override
  String progressUpdated(int done, int total) {
    return '進捗：$done/$total';
  }

  @override
  String get unfinished => '未完了';

  @override
  String get unfinishedTitle => '未完了の進捗';

  @override
  String get unfinishedHint => '自動保存。区域ごとに最大5件まで保存されます。';

  @override
  String get resume => '再開';

  @override
  String resumeAsk(int done, int total, String when) {
    return '未完了の進捗があります（$done/$total、$when）。再開しますか？';
  }

  @override
  String get resumeStartNew => '新しく開始';

  @override
  String get resumeGone => 'この進捗の区域はもうありません。';

  @override
  String get unfinishedDeleteConfirm => 'この未完了の進捗を削除しますか？';

  @override
  String seeAll(int count) {
    return 'すべて表示（$count）';
  }

  @override
  String get completed => '完了';

  @override
  String get driveBackup => 'Googleドライブにバックアップ';

  @override
  String get driveSub => 'Googleアカウントでバックアップ・復元';

  @override
  String get driveNotSignedIn => '未ログイン';

  @override
  String get driveNotConfiguredTitle => 'Googleログインが未設定です';

  @override
  String get driveNotConfiguredBody =>
      'このビルドにはGoogleクライアントIDがありません。lib/services/drive_config.dart に設定し（README参照）、アプリを再ビルドしてください。';

  @override
  String get driveSignInTitle => 'データをGoogleドライブに安全に保存';

  @override
  String get driveSignIn => 'Googleでログイン';

  @override
  String get driveSignInFailed => 'Googleログインに失敗しました。接続とアプリ設定を確認してください。';

  @override
  String get driveSignOut => 'ログアウト';

  @override
  String get driveSignOutConfirm => 'Googleからログアウトしますか？ドライブのバックアップは残ります。';

  @override
  String driveIntro(String folder) {
    return 'すべてのデータ（販売店・新聞・区域・家・部屋・写真・履歴）とすべての設定を、Googleドライブの「$folder」フォルダにバックアップします。アプリが見られるのは自分で作ったファイルだけです。オフライン地図は含まれません。';
  }

  @override
  String get driveBackupNow => '今すぐバックアップ';

  @override
  String get driveUploading => 'バックアップをアップロード中…';

  @override
  String get driveDownloading => 'ダウンロードして復元中…';

  @override
  String get driveBackupDone => 'Googleドライブに保存しました';

  @override
  String get driveListTitle => 'ドライブのバックアップ';

  @override
  String get driveEmpty => 'ドライブにバックアップはまだありません。';

  @override
  String get driveLatest => '最新';

  @override
  String get driveRestore => '復元';

  @override
  String driveRestoreConfirm(String date) {
    return '$date のバックアップを復元しますか？この端末のデータと設定はすべて置き換わります。';
  }

  @override
  String driveDeleteConfirm(String date) {
    return '$date のバックアップをGoogleドライブから削除しますか？';
  }

  @override
  String get driveDeleteOld => '古いものを削除';

  @override
  String driveDeleteOldConfirm(int count) {
    return '古いバックアップ$count件を削除しますか？最新の1件だけ残ります。';
  }

  @override
  String get driveDeleted => 'バックアップを削除しました';

  @override
  String get deleting => '削除中…';

  @override
  String get refresh => '再読み込み';

  @override
  String zonesSelected(int count) {
    return '$count区域を選択・ルート順';
  }

  @override
  String get zoneGone => '削除済み';

  @override
  String get paletteHaitatsu => '配達ナビ';

  @override
  String get editStop => 'この配達先を編集';

  @override
  String get navViewOn => 'ナビ表示（進行方向が上）';

  @override
  String get navViewOff => '地図表示（北が上）';

  @override
  String get goStraight => '直進';

  @override
  String get turnLeft => '左折';

  @override
  String get turnRight => '右折';

  @override
  String get turnSlightLeft => '斜め左';

  @override
  String get turnSlightRight => '斜め右';

  @override
  String get turnSharpLeft => '大きく左折';

  @override
  String get turnSharpRight => '大きく右折';

  @override
  String get turnUturn => 'Uターン';

  @override
  String get arriveLeft => '配達先は左側';

  @override
  String get arriveRight => '配達先は右側';

  @override
  String navTotal(String dist) {
    return '残り$dist';
  }

  @override
  String get zoomIn => '拡大';

  @override
  String get zoomOut => '縮小';

  @override
  String get snapTrackTip => 'ルートを道路に合わせる';

  @override
  String get snapTrackOn => 'ルートを道路に合わせて整えました（記録はそのまま）';

  @override
  String get snapTrackOff => '記録したままのルートを表示';

  @override
  String get snapTrackNoMap => 'この地域のオフライン地図がないため、ルートを整えられません';

  @override
  String get photoBrightness => '明るさ';

  @override
  String get photoBrightnessAuto => '自動';

  @override
  String get photoBrightnessOriginal => '元の明るさ';

  @override
  String get photoAutoLight => '暗い写真を自動で明るく';

  @override
  String get photoAutoLightSub => '早朝に撮った写真を明るく表示します。元の写真ファイルは変更されません。';

  @override
  String get splitHandleTip => 'ドラッグで地図/写真の大きさを調整（ダブルタップで元に戻す）';

  @override
  String get pickOnMap => '地図で設定';

  @override
  String get pickOnMapHint => 'ピンが家の位置に来るよう地図を動かしてください';

  @override
  String movedFromOld(String d) {
    return '元の位置から$d移動';
  }

  @override
  String get useThisLocation => 'この位置を使う';

  @override
  String get addStopTip => '地点を追加';

  @override
  String addStopBefore(String name) {
    return '$nameの前に新しい地点を追加';
  }

  @override
  String get addStopFirst => '最初の家の前に新しい地点を追加';

  @override
  String get addStopEnd => 'ルートの最後に新しい地点を追加';

  @override
  String get addStopHint => '位置は現在のGPS（地図で調整可）。追加した地点がすぐ次の目的地になります。';

  @override
  String addedBefore(String name) {
    return '$nameの前に地点を追加しました';
  }

  @override
  String get addedEnd => 'ルートの最後に地点を追加しました';

  @override
  String get customFields => '追加項目';

  @override
  String get customFieldsSub => '各家に自由に作れる項目（例：折り方・入れ方）';

  @override
  String get customFieldAdd => '項目を追加';

  @override
  String get customFieldNew => '新しい項目';

  @override
  String get customFieldEdit => '項目を編集';

  @override
  String get customFieldName => '項目名';

  @override
  String get fieldKind => '入力の種類';

  @override
  String get kindSingle => '1つ選ぶ';

  @override
  String get kindSingleSub => '1つだけ選ぶ（例：折り方）';

  @override
  String get kindMulti => '複数選ぶ';

  @override
  String get kindMultiSub => '複数選べる・数量なし';

  @override
  String get kindQty => '選択＋数量';

  @override
  String get kindQtySub => '新聞のように選択肢ごとに数量あり';

  @override
  String get kindText => '自由入力';

  @override
  String get kindTextSub => '自由に入力（例：ポストの番号）';

  @override
  String get kindLocked => '使用中のため、自由入力との切り替えはできません';

  @override
  String get fieldOptions => '選択肢';

  @override
  String get optionAddHint => '新しい選択肢を入力して Enter';

  @override
  String get optionRename => '選択肢の名前を変更';

  @override
  String get noOptionsYet => '選択肢がまだありません';

  @override
  String get fieldDelete => '項目を削除';

  @override
  String get templateStart => 'テンプレート';

  @override
  String get templateBlank => '空の項目';

  @override
  String get templateFold => '折り方';

  @override
  String get foldV2 => '縦二つ折り';

  @override
  String get foldH2 => '横二つ折り';

  @override
  String get foldH3 => '横三つ折り';

  @override
  String get foldRoll => '丸める';

  @override
  String get templateDrop => '入れ方';

  @override
  String get dropPost => 'ポスト';

  @override
  String get dropUnder => 'ドアの下';

  @override
  String get dropFront => 'ドアの前';

  @override
  String get noCustomFields => '追加項目はまだありません';

  @override
  String fieldDeleteConfirm(String name, int n) {
    return '「$name」を削除しますか？$n 件の家・部屋の入力も削除されます。';
  }

  @override
  String optionsCount(int n) {
    return '選択肢 $n';
  }

  @override
  String get slideHint => '右にスライドして完了';

  @override
  String get holdToSkip => '長押しでスキップ';

  @override
  String get holdToToggleRoom => '長押しでこの部屋を切り替え';

  @override
  String nearbyHouses(int n) {
    return '近くに$n軒';
  }

  @override
  String nearbyTitle(String m) {
    return '近くの家（$m以内）';
  }

  @override
  String get officeLocation => '営業所の場所';

  @override
  String get officeNotSet => '営業所が未設定です。設定すると区域ごとに営業所へ案内します。';

  @override
  String get officeIsSet => '区域が終わるたびに営業所へ案内します';

  @override
  String get officeSetAction => '設定';

  @override
  String get officeRemove => '営業所の場所を削除';

  @override
  String get officeSaved => '営業所の場所を保存しました';

  @override
  String get toOffice => '営業所へ戻る';

  @override
  String get officeLast => 'この後で配達終了';

  @override
  String get officeArrived => '営業所に到着';

  @override
  String get slideContinue => '次へ';

  @override
  String get slideFinish => '配達終了';

  @override
  String get officeSlideHint => '準備ができたらスライド';

  @override
  String officeNext(String name) {
    return '次：$name';
  }

  @override
  String areaDoneToOffice(String name) {
    return '$name 完了 — 営業所へ';
  }
}
