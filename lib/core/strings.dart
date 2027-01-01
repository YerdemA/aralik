import 'season.dart';
import '../data/question.dart';
import 'mascot_look.dart';
import 'invite_link.dart';

/// Every user-facing Turkish string lives here.
abstract final class AppStrings {
  static const appName = 'Kabaca';
  static const tagline = '%90 emin olduğun aralığı ver.';

  /// [tagline] on two even lines, beside the home screen's profile button.
  static const taglineHome = '%90 emin olduğun\naralığı ver.';

  /// In Ramazan and bayram, in place of [taglineHome].
  static String ramadanDay(int day) => "Ramazan'ın\n$day. günü";
  static String eidDay(int day) =>
      'Bayramın kutlu olsun!\nRamazan Bayramı $day. gün';

  /// The lamps between the minarets on [day] of Ramazan, as the greeting
  /// gives way to sayings seen on real mahyas. Capitals drawn in
  /// widgets/season_art.dart, which needs every letter used here.
  static List<String> mahya(int day) => switch (day) {
    <= 5 => const ['HOŞ GELDİN', 'RAMAZAN'],
    <= 12 => const ['ON BİR AYIN', 'SULTANI'],
    <= 19 => const ['SEVELİM', 'SEVİLELİM'],
    <= 25 => const ['ORUÇ TUT', 'SIHHAT BUL'],
    26 => const ['KADİR GECEN', 'KUTLU OLSUN'],
    _ => const ['ELVEDA', 'RAMAZAN'],
  };

  static const ramadanSet = "Ramazan'ın 5 sorusu";
  static const ramadanSetHint = 'Bugüne özel, İslam kültüründen';
  static const ramadanSetPlay = "Ramazan setini oyna";
  static const ramadanSetDone = 'Ramazan seti';
  static String ramadanSetOf(int day) => "Ramazan'ın $day. günü";
  static const ramadanTomorrow =
      "Yarın Ramazan'ın 5 yeni sorusu seni bekliyor.";
  static const todayDoneShort = 'Günün seti';

  // Number formatting
  static const million = 'milyon';
  static const billion = 'milyar';
  static const beforeCommonEra = 'MÖ';

  // Home
  static const playToday = 'Günün setini oyna';
  static String continueToday(int done, int total) =>
      'Devam et ($done / $total)';
  static const todayDone = 'Bugünkü seti bitirdin';
  static const todayPlayedBefore = 'Bugün oynandı';
  static const todayPlayedBeforeHint =
      'Bugünün setini bu cihazda zaten oynadın. Yarın 5 yeni soru var.';
  static const comeBackTomorrow = 'Yarın 5 yeni soru seni bekliyor.';
  static const todayTitle = 'Bugünün 5 sorusu';
  static const todayHint = 'Herkes bugün aynı soruları çözüyor.';
  static String scoreOutOf(int points, int max) => '$points / $max';
  static String streakDays(int days) => '$days gün';
  static String streakPill(int days) => '$days gün seri';
  static const modeStart = 'Başla';
  static const modeMath = 'Matematik modu';
  static const categoryMath = 'Matematik';
  static const mathHomeHint = 'Temel ya da ileri, 60 sn';
  static const mathChoose = 'Hangi matematik?';
  static const mathRules =
      'Soru başına 60 saniye. Kafadan, kabaca tahmin et: aralık en fazla '
      '÷2 … ×2 açılır, isabetli tahmin çok puan getirir. Eksi puan yok.';
  static const mathBasic = 'Temel';
  static const mathBasicHint = 'Çarpma, kök, yüzde, faiz, olasılık, geometri…';
  static const mathAdvanced = 'İleri';
  static const mathAdvancedHint =
      'Trigonometri, limit, türev, integral, matris…';
  static const mathRoundLabel = 'Matematik turu';
  static const duelKindBank = 'Bilgi';
  static const duelKindMath = 'Matematik';
  static const duelKindBankHint = 'Bilgi soruları, soru başına 15 saniye.';
  static const duelKindMathHint =
      'Temel ve ileri matematik karışık, soru başına 30 saniye, eksi puan '
      'yok.';
  static const mathDuelTitle = 'Matematik düellosu';
  static const mathSource = 'Hesaplama';
  static String mathWorking(String working) => 'Çözüm: $working';
  static const mathCalibration = 'Matematik kalibrasyonu';
  static String mathAnsweredLine(int answered, int hits) =>
      '$answered soru cevaplandı, $hits isabet';
  static const duelModeBank = 'Bilgi düellosu';
  static const modeTournament = 'Turnuva modu';
  static const needsInternet = 'İnternet bağlantısı gerekir';
  static const noValue = '–';
  static const streak = 'Seri';
  static const lastScore = 'Son skor';
  static const calibration = 'Kalibrasyon';
  static const freePlay = 'Bir tur at';
  static const freePlayHint = '5 yeni soru, sınır yok';
  static const freePlayEmpty =
      'Şimdilik yeni soru kalmadı. Yarın yenileri açılır.';
  static const loadError = 'Sorular yüklenemedi. Tekrar dene.';
  static String roundTotal(int points, int max) => '$points / $max puan';
  static const stats = 'İstatistikler';
  static const settings = 'Ayarlar';
  static const profile = 'Profilin';
  static const playerProfile = 'Oyuncu profili';
  static const profileHide = 'Profilimi gizle';
  static const profileHideHint =
      'Diğer oyuncular yalnızca adını ve maskotunu görür.';
  static const profileHideFailed =
      'Değişiklik kaydedilemedi. İnternet bağlantını kontrol edip tekrar dene.';
  static const profileHidden = 'Bu oyuncunun profili gizli';
  static const profileNotShared =
      'Bu oyuncunun istatistikleri ve rozetleri henüz görünmüyor.';
  static const profileLoadError = 'Profil yüklenemedi.';
  static const profileGone = 'Bu oyuncu artık tabloda değil.';
  static const profileMore = 'Bildir ya da engelle';
  static const profileNoBadges = 'Henüz rozeti yok.';
  static const profileNoticeTitle = 'Profilin görünsün mü?';
  static const profileNoticeBody =
      'Artık tabloda adına dokunan oyuncular profilini açabilir: maskotunu, '
      'madalyalarını, rozetlerini ve istatistiklerini görür. İstemezsen '
      'gizle; o zaman yalnızca adın ve maskotun görünür. Bunu istediğin '
      'zaman profilinden değiştirebilirsin.';
  static const profileNoticeOk = 'Görünsün';
  static const hitRate = 'İsabet oranı';
  static String percent(int n) => '%$n';
  static const dayFirsts = 'Gün birinciliği';
  static const duelsPlayed = 'Düello';
  static const duelsWon = 'Kazanılan düello';
  static const tournamentsWon = 'Turnuva galibiyeti';
  static const profileHint =
      'Adın, maskotun, madalyaların, istatistiklerin ve rozetlerin';

  // Game
  static String questionProgress(int current, int total) =>
      'Soru $current / $total';
  static const yourGuess = 'En iyi tahminin';
  static const typeYourGuess = 'Tahminini yaz';
  static const editGuess = 'Tahmini değiştir';
  static const intervalLabel = '%90 emin olduğun aralık';
  static const intervalWidth = 'Aralığın genişliği';
  static const narrower = 'Dar';
  static const wider = 'Geniş';
  static String potentialPoints(int points) => 'İsabet edersen $points puan';
  static const lock = 'Kilitle';
  static const next = 'Devam';
  static const finish = 'Bitir';
  static const delete = 'Sil';
  static const quit = 'Çık';
  static String secondsLeft(int seconds) => '$seconds sn';
  static String timeLimitHint(int seconds) => 'Soru başına $seconds saniye.';

  // Generated questions
  static String distanceQuestion(String from, String to) =>
      '$from ile $to arası kuş uçuşu kaç kilometredir?';
  static const distanceFunFact =
      'Mesafe, iki şehrin Wikidata koordinatlarından hesaplandı.';
  static const kilometres = 'km';

  // Result
  static const hit = 'İsabet!';
  static const miss = 'Iska';
  static const nearMiss = 'Kıl payı ıska';
  static const timeUp = 'Süre doldu';
  static const autoLocked = 'Süre dolunca aralığın kendiliğinden kilitlendi.';
  static const noGuess = 'Tahmin yok';
  static const answer = 'Cevap';
  static const yourInterval = 'Aralığın';
  static const points = 'puan';
  static const source = 'Kaynak';
  static const daySummary = 'Günün özeti';
  static const roundSummary = 'Tur özeti';
  static const share = 'Paylaş';
  static const newRound = 'Yeni tur';
  static const backHome = 'Ana ekran';
  static const shareSubject = 'Kabaca skorum';
  static const shareImage = 'Görseli paylaş';
  static const shareTextOnly = 'Metni paylaş';
  static const shareCardScoreLabel = 'Bugünkü skorum';
  // A free-play round on the share card and text: no day, no "bugün".
  static const freeRoundLabel = 'Serbest tur';
  static const shareCardRoundLabel = 'Tur skorum';
  static const shareRoundFileName = 'kabaca-serbest-tur.png';
  static const shareCardInvite = 'Sen de dene: Kabaca';
  // Duel and tournament results, shared: the player speaks.
  static const shareMe = 'Ben';
  static const shareDuelWin = 'Kazandım!';
  static const shareDuelLoss = 'Kaybettim';
  static const shareDuelDraw = 'Berabere';
  static String shareTournamentRank(int rank) =>
      rank == 1 ? 'Birinci oldum!' : '$rank. oldum';
  static String shareTournamentOf(int players) => '$players oyunculu turnuvada';
  static const shareMatchStandings = 'Sıralama';
  static const shareDuelFileName = 'kabaca-duello.png';
  static const shareTournamentFileName = 'kabaca-turnuva.png';
  // The text sent with a share image: an invitation and the link only. The
  // image already shows the score, so the text never repeats it.
  static const siteUrl = 'https://kabaca.app';
  static const captionDay = 'Bugünün 5 sorusunda beni geçebilir misin?';
  static const captionRound = 'Aynı turda sen kaç puan alırdın?';
  static const captionMath = 'Kafadan hesapta beni geçebilir misin?';
  static const captionDuelWin = 'Sıradaki rakibim sen ol!';
  static const captionDuelLoss = 'Rövanşımı sen alır mısın?';
  static const captionDuelDraw = 'Bu eşitliği sen bozar mısın?';
  static const captionTournament = 'Bir sonraki turnuvaya sen de gel!';
  static const captionMonth = 'Gelecek ay sıralamada görüşelim mi?';
  // Share card moods: the player speaks, since the card is theirs to share.
  static const moodLegend = 'Efsane!';
  static const moodLegendLine = 'Aralıklarım tam isabet, kaslarım yerinde.';
  static const moodGreat = 'Harika!';
  static const moodGreatLine = 'Bugün sayılar benden yanaydı.';
  static const moodProud = 'Fena değil!';
  static const moodProudLine = 'Bıyık altından gülmeye değer.';
  static const moodUnsure = 'İdare eder.';
  static const moodUnsureLine = 'Bazen tuttu, bazen tutmadı.';
  static const moodDown = 'Bugün olmadı.';
  static const moodDownLine = 'Yarın 5 yeni soruyla rövanş.';
  static const moodGreatRoundLine = 'Sayılar benden yanaydı.';
  static const moodDownRound = 'Bu tur olmadı.';
  static const moodDownRoundLine = 'Bir tur daha atarım.';

  // Leaderboard
  static const leaderboard = 'Günün liderleri';
  static String leaderboardPlayers(int n) => '$n oyuncu';
  static const leaderboardResets = 'Tablo her gün yeni sorularla sıfırlanır.';
  static const leaderboardEmpty = 'Henüz kimse yok. İlk sen ol!';
  static const leaderboardJoin = 'Tabloya katıl';
  static String leaderboardRestored(String nickname) =>
      'Bu cihazın tablodaki hesabı geri geldi. Kullanıcı adın: $nickname';
  static const leaderboardJoinTitle = 'Liderlere katıl';
  static String leaderboardJoinBody(String name) =>
      'Tabloda kullanıcı adın ($name) ve günlük puanın görünür. Adına '
      'dokunanlar profilini de açabilir: maskotun, madalyaların, rozetlerin '
      've istatistiklerin. İstersen profilinden gizleyebilirsin.';
  static const leaderboardNameTaken =
      'Bu ad tabloda başka bir oyuncuda. Yeni bir ad seçip '
      'tekrar katıl; beklemeden değiştirebilirsin.';
  static const leaderboardNameBlocked =
      'Bu ad tabloda kullanılamaz. Yeni bir ad seçip tekrar '
      'katıl; beklemeden değiştirebilirsin.';
  static const leaderboardFinishSet =
      'Günün setini bitirince puanın buraya eklenir.';
  static const leaderboardSendFailed = 'Puanın henüz gönderilemedi.';
  static const leaderboardOffline =
      'Bağlanılamadı. İnternetini kontrol et; sorun sürerse Ayarlar → '
      'Bağlantı testi.';
  static const leaderboardError = 'Bir sorun oldu. Biraz sonra tekrar dene.';
  static const leaderboardMissing =
      'Hesabın sunucuda bulunamadı. Yeniden katılabilirsin.';
  static String hitsOutOf(int hits, int total) => '$hits/$total isabet';
  static const you = 'Sen';
  static const retry = 'Tekrar dene';
  static const userNameLabel = 'Kullanıcı adı';
  static const nicknameHint = '3–16 harf ya da rakam';
  static const nicknameTooShort = 'En az 3 karakter olmalı.';
  static const nicknameTooLong = 'En fazla 16 karakter olabilir.';
  static const nicknameBadCharacters =
      'Harf, rakam, boşluk ve . _ - kullanabilirsin. En az bir harf olmalı.';
  static const nicknameTaken = 'Bu ad tabloda başka bir oyuncuda.';
  static const nicknameBlocked = 'Bu ad kullanılamaz.';
  static const rateLimited = 'Çok fazla deneme oldu. Biraz sonra tekrar dene.';
  static const renameRule = 'Kullanıcı adını 3 günde bir değiştirebilirsin.';
  static String renameWait(DateTime? at) =>
      at == null ? renameRule : '$renameRule Bir sonraki: ${dayLabel(at)}.';
  static const join = 'Katıl';
  static const save = 'Kaydet';
  static const cancel = 'Vazgeç';
  static String joinedAs(String name) => 'Hoş geldin, $name!';
  static const leaderboardSection = 'Liderlik tablosu';
  static const leaveLeaderboard = 'Tablodan ayrıl';
  static const leaveLeaderboardHint =
      'Puanların tablodan silinir, yenileri gönderilmez.';
  static const leaveConfirmTitle = 'Tablodan ayrılsın mı?';
  static const leaveConfirmBody =
      'Gönderdiğin puanlar sunucudan silinir ve yeni puan gönderilmez. '
      'Kullanıcı adın uygulamada kalır, düello ve turnuvada kullanmaya devam '
      'edersin. İstediğin zaman yeniden katılabilirsin; bu cihazdan '
      'gönderilmiş bir günün seti yeniden gönderilemez.';
  static const leave = 'Ayrıl';
  static const leftLeaderboard = 'Tablodan ayrıldın, puanların silindi.';
  static const leaderboardJoined = 'Tabloya katıldın';

  // The player's one name (Profilin)
  static const userNameSection = 'Kullanıcı adın';
  static const changeName = 'Adını değiştir';
  static const userNameUnset = 'Henüz seçmedin';
  static String userNameNextChange(DateTime at) =>
      'Bir sonraki değişiklik: ${dayLabel(at)}';
  static const userNameBody =
      'Liderlik tablosunda, düelloda ve turnuvada bu adla görünürsün. '
      'Adını 3 günde bir değiştirebilirsin.';
  static const userNameWelcomeTitle = 'Sana ne diyelim?';
  static const userNameWelcomeBody =
      'Düelloda, turnuvada ve liderlik tablosunda bu adla görünürsün. '
      'Sonra profilinden değiştirebilirsin.';
  static const userNameNeededTitle = 'Önce bir kullanıcı adı seç';
  static const userNameNeededBody =
      'Diğer oyuncular seni bu adla görür. Sonra profilinden '
      'değiştirebilirsin.';
  static const userNameJoins =
      'Kaydedince günün tablosuna da girersin: adın, maskotun, puanların ve '
      "profilin herkese görünür. İstersen profilini gizle ya da Ayarlar'dan "
      'tablodan ayrıl.';
  static const joinNameRefused =
      'Adın tabloda kullanılamıyor. Tabloya girmek için profilinden yeni bir '
      'ad seç.';
  static const joinPendingTitle = 'Tabloya gireceksin';
  static const joinPendingHint = 'Bağlantı kurulunca adınla eklenirsin.';
  static const joinCancel = 'Tabloya girme';
  static const joinCancelHint = 'Sunucuya hiçbir şey gönderilmez.';
  static const joinCancelled = 'Tabloya eklenmeyeceksin.';
  static const userNameLater = 'Şimdi değil';
  static String nameRestored(String name) =>
      'Bu telefondaki önceki hesabın geri geldi. Adın: $name. '
      'Değiştirmek istemezsen kaydetmen yeterli.';

  // Monthly ranked duels (core/ranked.dart).
  static const rankedRule =
      'Rastgele rakiple oynanan düellolar aylık sıralamaya sayılır. '
      'Herkes ayın başında 0 puanla başlar. Güçlü rakibi yenmek ve '
      'farkla kazanmak daha çok puan getirir. Rövanşlar da sayılır.';
  static const rankedJoinFirst =
      'Sıralamaya girmek için günün liderleri tablosuna katıl. '
      'Rakibin de katılmış olmalı.';
  static const rankedJoin = 'Tabloya katıl';
  static const rankedEmpty = 'Bu ay henüz rastgele rakiple düello oynanmadı.';
  static const rankedNotYet =
      'Bu ay henüz rastgele rakiple düello oynamadın. Bir rakip bul!';
  static const rankedLoadError = 'Sıralama yüklenemedi.';
  static const rankedPlayed = 'Düello';
  static const rankedWon = 'Galibiyet';
  static const rankedAverage = 'Ort. puan';
  static const rankedHitRate = 'İsabet';
  static const rankedRating = 'Puan';
  static const rankedPlace = 'Sıra';
  static String rankedPlayers(int n) => '$n oyuncu';
  static String rankedRecord(int won, int drawn, int lost) =>
      '$won G · $drawn B · $lost M';

  /// "+18", "−12", "±0": a duel's change of the monthly rating.
  static String rankedDelta(int delta) => delta > 0
      ? '+$delta'
      : delta < 0
      ? '−${-delta}'
      : '±0';
  static const rankedDeltaLabel = 'Sıralama puanı';
  // Why a duel did not count for the monthly table (the result screen).
  static const rankedNotJoined = 'Sıralamaya sayılmadı: tabloya katılmadın.';
  static const rankedOpponentNotJoined =
      'Sıralamaya sayılmadı: rakip tabloya katılmamış.';
  static const rankedFriendRoom = 'Arkadaş maçları sıralamaya sayılmaz.';
  static const rankedLobbyNotJoined =
      'Tabloya katılmadığın için düellolar sıralamaya sayılmıyor.';
  static const rankedNowLabel = 'Güncel sıralama puanın';

  // The leaderboard's tabs: today's board, the month's duels, the archive.
  static const leaderboardTitle = 'Liderlik tablosu';
  static const leaderboardTabDay = 'Günün liderleri';
  static const leaderboardTabDuel = 'Düello';
  static const leaderboardTabArchive = 'Arşiv';
  static const archiveDaysTitle = 'Son 7 günün liderleri';
  static const archiveDaysEmpty = 'Son 7 günde tabloya giren olmadı.';
  static String archiveDuelTitle(String month) => '$month · Düello ilk 3';
  static const archiveDuelEmpty = 'Bu tabloda kimse yoktu.';
  static const archiveLoadError = 'Arşiv yüklenemedi.';
  static String archivePoints(int n) => '$n puan';
  static String rankedPercent(int n) => '%$n';
  static String monthEndTitle(String month) => '$month bitti!';
  static String monthEndPlace(int rank, int players) =>
      '$players oyuncu arasında $rank. oldun';
  static String rankedModeTitle(bool math) =>
      math ? 'Matematik düellosu' : 'Bilgi düellosu';
  static const monthEndTop = "Ayın ilk 10'u";
  static const monthEndDownload = 'İndir';
  static const monthEndSaved = 'Görsel galeriye kaydedildi.';
  static const monthEndClose = 'Kapat';

  /// What the month-end card shows, for screen readers.
  static String monthEndLabel(
    String month,
    bool math,
    int rank,
    int rating,
    int played,
    int won,
  ) =>
      'Kabaca · $month · ${rankedModeTitle(math)}\n'
      '$rank. oldum · $rating puan\n'
      '$played düello, $won galibiyet';
  static String monthEndFileName(int month, bool math) =>
      'kabaca-${month ~/ 100}-${(month % 100).toString().padLeft(2, '0')}'
      '-${math ? 'matematik' : 'bilgi'}.png';

  // Mascot (Profilin → Maskotunu tasarla).
  static const mascotTitle = 'Maskotun';
  static const mascotEdit = 'Maskotunu tasarla';
  static const mascotBody =
      'Maskotunu 3 günde bir değiştirebilirsin. İlk seçim serbest.';
  static String mascotNextChange(DateTime at) =>
      'Bir sonraki değişiklik: ${dayLabel(at)}';
  static String mascotLocked(DateTime at) =>
      'Maskotunu ${dayLabel(at)} tarihinde değiştirebilirsin.';
  static const mascotSaved = 'Maskotun kaydedildi.';
  static const mascotConfirmTitle = 'Maskot kaydedilsin mi?';
  static const mascotConfirmBody =
      'Kaydettikten sonra 3 gün boyunca değiştiremezsin.';
  static const mascotGender = 'Cinsiyet';
  static const mascotSkin = 'Ten rengi';
  static const mascotHair = 'Saç';
  static const mascotHairColor = 'Saç rengi';
  static const mascotBeard = 'Sakal';
  static const mascotMoustache = 'Bıyık';
  static const mascotEyes = 'Gözler';
  static const mascotGlasses = 'Gözlük';
  static const mascotHat = 'Şapka';
  static const mascotGenderNames = ['Erkek', 'Kadın'];
  static const mascotSkinNames = ['Açık', 'Buğday', 'Esmer'];
  static const mascotBeardNames = [
    'Yok',
    'Gür',
    'Kısa',
    'Keçi',
    'Büyücü',
    'Örgülü',
    'Lüleli',
  ];
  static const mascotMoustacheNames = [
    'Yok',
    'Klasik',
    'İnce',
    'Burma',
    'Pala',
    'Sürreal',
    'Hilal',
  ];
  static const mascotHairNames = [
    'Kel',
    'Kıvırcık',
    'Uzun',
    'Topuz',
    'Dikenli',
    'Örgü',
    'Kabarık',
    'Mohikan',
  ];
  static const mascotHatNames = [
    'Yok',
    'Fes',
    'Kep',
    'Bere',
    'Kasket',
    'Kovboy',
    'Parti',
    'Aşçı',
    'Baret',
    'Korsan',
    'Defne',
    'Taç',
    'Koşu bandı',
    'Kurt',
    'Takke',
    'Hilal taç',
  ];
  static const mascotEyesNames = [
    'Nokta',
    'İri',
    'Sürmeli',
    'Uykulu',
    'Kararlı',
    'Yıldızlı',
  ];
  static const mascotGlassesNames = [
    'Yok',
    'Tel',
    'Kalın',
    'Okuma',
    'Pilot',
    'Monokl',
    'Kalp',
    '3 boyutlu',
    'Yıldız',
    'Göz bandı',
    'Piksel',
    'Gladyatör',
    'Nişangâh',
    'Hilal',
    'Şeker',
  ];
  static const mascotHairColorNames = [
    'Beyaz',
    'Siyah',
    'Kahve',
    'Sarı',
    'Kızıl',
    'Mavi',
    'Pembe',
    'Yeşil',
    'Mor',
  ];
  static const mascotOutfit = 'Kıyafet';
  static const mascotExtra = 'Aksesuar';
  static const mascotOutfitNames = [
    'Klasik',
    'Mavi',
    'Yeşil',
    'Siyah',
    'Çizgili',
    'Yıldızlı',
    'Forma',
    'Smokin',
    'Kaftan',
    'Zırh',
    'Formüllü',
    'Altın',
    'Mahya',
    'Bayramlık',
  ];
  static const mascotExtraNames = [
    'Yok',
    'Atkı',
    'Papyon',
    'Madalya',
    'Papağan',
    'Baykuş',
    'Altın zincir',
    'Satranç atı',
    'Kuyruklu yıldız',
    'Fener',
    'Ramazan davulu',
    'Horoz şekeri',
    'Balonlar',
  ];
  static String mascotFeatureTitle(MascotFeature f) => switch (f) {
    MascotFeature.gender => mascotGender,
    MascotFeature.skin => mascotSkin,
    MascotFeature.beard => mascotBeard,
    MascotFeature.moustache => mascotMoustache,
    MascotFeature.hair => mascotHair,
    MascotFeature.hat => mascotHat,
    MascotFeature.eyes => mascotEyes,
    MascotFeature.glasses => mascotGlasses,
    MascotFeature.hairColor => mascotHairColor,
    MascotFeature.outfit => mascotOutfit,
    MascotFeature.extra => mascotExtra,
  };
  static List<String> mascotOptionNames(MascotFeature f) => switch (f) {
    MascotFeature.gender => mascotGenderNames,
    MascotFeature.skin => mascotSkinNames,
    MascotFeature.beard => mascotBeardNames,
    MascotFeature.moustache => mascotMoustacheNames,
    MascotFeature.hair => mascotHairNames,
    MascotFeature.hat => mascotHatNames,
    MascotFeature.eyes => mascotEyesNames,
    MascotFeature.glasses => mascotGlassesNames,
    MascotFeature.hairColor => mascotHairColorNames,
    MascotFeature.outfit => mascotOutfitNames,
    MascotFeature.extra => mascotExtraNames,
  };

  // Parts to be earned (core/mascot_parts.dart).
  static String partsCount(int n, int total) => '$n / $total özel parça açık';

  /// Beside a feature's title: the options open now, of all of them.
  static String optionsCount(int n, int total) => '($n / $total)';
  static String optionsCountSpoken(int n, int total) =>
      '$total seçenekten $n tanesi açık';
  static const partLocked = 'kilitli';
  static const partOpen = 'Açıldı';
  static const partCardClose = 'Kapat';

  /// The event a part (or a badge) can be earned in.
  static String seasonOnly(Season season) => season == Season.eid
      ? 'Ramazan Bayramı’na özel'
      : 'Ramazan etkinliğine özel';
  static const partNew = 'Yeni';
  static const partTryEnd = 'Denemeyi bitir';
  static String partsNew(int n) => n == 1
      ? 'Maskotuna yeni bir parça açıldı!'
      : 'Maskotuna $n yeni parça açıldı!';
  static String partsMore(int n) => 've $n parça daha';
  static const partsWear = 'Maskotumda dene';

  // Calibration feedback
  static const calibrationTooNarrow = 'Aralıkların fazla dar.';
  static const calibrationTooWide = 'Daha cesur ol.';
  static const calibrationGood = 'Harika, tam kıvamında.';
  static const calibrationNoData =
      'Birkaç gün oyna, kalibrasyonun ortaya çıksın.';

  // Stats
  static const gamesPlayed = 'Oynanan gün';
  static const averageScore = 'Ortalama';
  static const bestDay = 'En iyi gün';
  static const longestStreak = 'En uzun seri';
  static const answeredCount = 'Cevaplanan';
  static const byCategory = 'Kategoriye göre';
  static const missDirection = 'Iskaların';
  static const statsEmpty = 'Henüz istatistik yok. İlk soruları oyna.';
  static String calibrationChartCaption(int blockSize) =>
      'Her sütun $blockSize soru. Kesikli çizgi %90 hedefi.';
  static String calibrationChartEmpty(int blockSize) =>
      'Grafik, ilk $blockSize sorudan sonra burada.';
  static String calibrationChartSemantics(String rates) =>
      'Son sütunların isabet oranları: $rates';
  static const missBiasHigh =
      'Iskalarının çoğunda tahminin fazla yüksekti. Aralığı aşağı da aç.';
  static const missBiasLow =
      'Iskalarının çoğunda tahminin fazla düşüktü. Aralığı yukarı da aç.';
  static const missBiasNone = 'Iskaların iki yöne dengeli dağılıyor.';
  static String categoryTally(String percent, int answered) =>
      '$percent · $answered soru';

  // Answer history (features/history).
  static const history = 'Cevapların';
  static const historyHint = 'Eski sorulara ve ıskalarına yeniden bak';
  static const historyAll = 'Hepsi';
  static const historyMisses = 'Yanlışlarım';
  static const historyEmpty =
      'Henüz kayıtlı cevap yok. Bundan sonra çözdüğün sorular burada birikir.';
  static const historyNoMisses = 'Hiç yanlışın yok. Böyle devam!';
  static String historyLimit(int n) => 'Son $n cevabın telefonunda saklanır.';
  static const historyModeDaily = 'Günün seti';
  static const historyModeFree = 'Serbest tur';
  static const historyModeMath = 'Matematik';
  static const historyModeDuel = 'Düello';
  static const historyModeTournament = 'Turnuva';
  static const historyModeRamadan = 'Ramazan seti';
  static const historyModePast = 'Geçmiş gün';
  // Sets of earlier days, played late (features/past).
  static const pastDays = 'Geçmiş günler';
  static String pastDaysLeft(int n) => 'Oynamadığın $n gün var';
  static const pastDaysAllDone = 'Oynamadığın gün kalmadı.';
  static const pastDaysRule =
      'Puanın burada görünür. Serini, sıralamayı ve günlük set rozetlerini '
      'değiştirmez.';
  static String pastPlay(DateTime date) => '${dayLabel(date)} setini oyna';
  static String pastContinue(DateTime date) =>
      '${dayLabel(date)} setine devam et';
  static const pastOnTime = 'Gününde oynadın';
  static const pastLate = 'Sonradan oynadın';
  static const pastOpen = 'Oynanabilir';
  static String pastSummary(DateTime date) => '${dayLabel(date)} özeti';
  static String pastShareLabel(DateTime date) => '${dayLabel(date)}, sonradan';
  static const reviewTitle = 'Soru ve cevabın';
  static const summaryReviewHint = 'Soruyu görmek için karesine dokun.';
  // Everyone's results on the day's summary ("Herkes ne dedi?").
  static const communityTitle = 'Herkes ne dedi?';
  static String communityBetter(int percent) =>
      'Oyuncuların %$percent kadarından iyisin.';
  static const communityLast = 'Bugün tablo zorlu, yarın yeni bir şans.';
  static String communityHardest(int question, int percent) =>
      'En çok ıskalanan $question. soru: isabet %$percent.';
  static String communityQuestion(int percent) =>
      'Tablodaki oyuncularda isabet: %$percent';
  static String communityPlayers(int n) => 'Tablodaki $n oyuncuya göre';
  // The streak shield earned on a streak's seventh day (core/rewards.dart).
  static const shieldUsed =
      'Dün oynamadın ama seri koruman devreye girdi. Serin sürüyor!';
  static const shieldReady =
      'Seri koruman hazır: bir gün kaçırırsan serin bozulmaz.';
  static const shieldSpent = 'Bu serinin korumasını kullandın.';
  static String shieldIn(int days) =>
      'Serinin 7. gününde bir seri koruması kazanırsın ($days gün kaldı).';
  // Achievements (core/achievements.dart).
  static const badges = 'Rozetler';
  static String badgesCount(int n, int total) => '$n / $total rozet';
  static String badgesNew(int n) =>
      n == 1 ? 'Yeni rozet kazandın!' : '$n yeni rozet kazandın!';
  static const badgesSeeAll = 'Tüm rozetler';
  static const badgesClose = 'Harika';
  static String badgesMore(int n) => 've $n rozet daha';
  static String badgeProgress(int value, int goal) => '$value / $goal';
  static const badgeEarned = 'Kazanıldı';
  // "Yılın Enleri" (core/year_awards.dart).
  static const awards = 'Yılın Enleri';
  static const awardsHint = 'Her 1 Ocak\'ta sekiz madalya sahibini bulur';
  static String awardsOwn(int n) => '$n madalyan var';
  static const awardsIntro = 'Yılın en iyileri belli oldu. Hepsini kutlarız!';
  static String awardsWon(List<String> titles) => titles.length == 1
      ? 'Tebrikler, ${titles.single} sensin! Bu madalya artık senin.'
      : 'Tebrikler, ${titles.length} madalya kazandın! Hepsi artık senin.';
  static const awardsUpcoming =
      'İlk madalyalar 1 Ocak\'ta sahibini bulacak. Günün sorularına ve '
      'rastgele rakiple düellolara tablodaki adınla katılman yeterli.';
  static const awardsLoadError = 'Yılın Enleri yüklenemedi.';
  static String awardMedal(String title, int times) =>
      times > 1 ? '$title madalyası, $times kez' : '$title madalyası';
  // Reporting a question.
  static const questionReport = 'Bu soruda hata var';
  static const questionReportTitle = 'Sorun ne?';
  static const questionReportAnswer = 'Cevap yanlış';
  static const questionReportUnclear = 'Soru anlaşılmıyor';
  static const questionReportOutdated = 'Bilgi güncel değil';
  static const questionReportTypo = 'Yazım hatası var';
  static const questionReportSent = 'Bildirildi, teşekkürler. İnceleyeceğiz.';
  // Categories
  static const categoryGeography = 'Coğrafya';
  static const categoryHistory = 'Tarih';
  static const categoryTurkey = 'Türkiye';
  static const categoryScience = 'Bilim';
  static const categorySports = 'Spor';
  static const categoryEveryday = 'Gündelik';
  static const categoryAnimals = 'Hayvanlar';
  static const categoryCompanies = 'Şirketler';
  static const categoryOttoman = 'Osmanlı';
  static const categoryArchitecture = 'Mimari';
  static const categoryArt = 'Sanat';
  static const categoryBody = 'İnsan vücudu';
  static const categoryFood = 'Mutfak';
  static const categoryTransport = 'Ulaşım';
  static const categorySpace = 'Uzay';
  static const categoryIslam = 'İslam kültürü';
  static const categoryOther = 'Diğer';

  // Math mode: question texts (lib/core/math/math_problem.dart). Every
  // assumption the answer needs is in the text.
  static String mathMultiply(String expr) => '$expr kaçtır?';
  static String mathPower(String expr) => '$expr kaçtır?';
  static String mathSquareRoot(String n) => '√$n kaçtır?';
  static String mathCubeRoot(String n) => '∛$n (küpkök) kaçtır?';
  static String mathFactorial(int n) => '$n! (1 × 2 × … × $n) kaçtır?';
  static String mathHandshakes(int n) =>
      '$n kişilik bir grupta herkes herkesle bir kez tokalaşırsa kaç '
      'tokalaşma olur?';
  static String mathTeams(int n, int k) =>
      '$n kişilik bir sınıftan $k kişilik bir ekip kaç farklı şekilde '
      'seçilebilir?';
  static String mathLottery(int n, int k) =>
      '1 ile $n arasından $k farklı sayı seçilen bir piyangoda kaç farklı '
      'kupon vardır?';
  static String mathSumTo(String n) => '1 + 2 + 3 + … + $n toplamı kaçtır?';
  static String mathSumSquares(int n) =>
      '1² + 2² + 3² + … + $n² toplamı kaçtır?';
  static String mathDoubling(int rate) =>
      'Yıllık %$rate bileşik faizle para kaç yılda iki katına çıkar?';
  static String mathCompound(String principal, int rate, int years) =>
      '$principal TL, yıllık %$rate bileşik faizle $years yıl sonra kaç TL '
      'olur?';
  static String mathPercentOf(String x, int p) =>
      '$x sayısının %$p kadarı kaçtır?';
  static String mathRaiseThenCut(String x, int up, int down) =>
      '$x TL fiyatlı bir ürüne önce %$up zam, sonra %$down indirim '
      'yapılıyor. Son fiyat kaç TL?';
  static String mathMonthlyRise(int p) =>
      'Fiyatlar her ay %$p artarsa 12 ayda toplam yüzde kaç artar?';
  static String mathKmhToMs(int v) =>
      'Saatte $v km hız, saniyede kaç metredir?';
  static String mathDaysToMinutes(int days) => '$days gün kaç dakikadır?';
  static String mathMilesToKm(int miles) =>
      '$miles mil kaç kilometredir? (1 mil = 1,609344 km)';
  static String mathYearsToSeconds(int years) =>
      '$years yıl kaç saniyedir? (Yıl 365 gün)';
  static String mathLightDays(int days) =>
      'Işık saniyede 299.792,458 km yol alır. $days günde kaç milyar km '
      'yol alır?';
  static String mathCircleArea(int r) =>
      'Yarıçapı $r cm olan bir dairenin alanı kaç cm²?';
  static String mathSphereVolume(int d) =>
      'Çapı $d cm olan bir kürenin hacmi kaç cm³?';
  static String mathTriangleArea(int a, int b, int c) =>
      'Kenarları $a, $b ve $c cm olan bir üçgenin alanı kaç cm²?';
  static String mathAtLeastOneSix(int throws) =>
      'Hilesiz bir zar $throws kez atılıyor. En az bir kez 6 gelme '
      'olasılığı yüzde kaç?';
  static String mathSharedBirthday(int people) =>
      '$people kişilik bir grupta en az iki kişinin doğum gününün aynı '
      'olma olasılığı yüzde kaç? (Yıl 365 gün, her gün eşit olasılıklı)';
  static String mathMyBirthday(int people) =>
      '$people kişiden en az birinin senin doğum gününde doğmuş olma '
      'olasılığı yüzde kaç? (Yıl 365 gün, her gün eşit olasılıklı)';
  static String mathPrimes(String n) =>
      '1 ile $n arasında kaç asal sayı vardır?';
  static String mathPrimesWorking(String n, String count) =>
      'Eratosthenes kalburuyla 1…$n arası sayıldı: $count asal';
  static String mathDigits(String expr) => '$expr kaç basamaklı bir sayıdır?';
  static String mathFibonacci(int n) =>
      'Fibonacci dizisi 1, 1, 2, 3, 5, 8, 13, … diye gider. $n. terimi '
      'kaçtır?';
  static String mathFolding(int folds, String unit) =>
      '0,1 mm kalınlığındaki bir kâğıt $folds kez ikiye katlanabilseydi '
      'kalınlığı kaç $unit olurdu?';
  // Math mode, further on (lib/core/math/advanced.dart).
  static String mathLadder(int length, int angle) =>
      '$length m uzunluğundaki bir merdiven yerle $angle° açı yapacak '
      'şekilde duvara dayanıyor. Merdivenin üst ucu yerden kaç cm '
      'yüksekte?';
  static String mathShadow(int shadow, int angle) =>
      'Güneş ışınları yerle $angle° açı yaparken bir ağacın gölgesi '
      '$shadow m. Ağaç kaç m yüksekliğinde?';
  static String mathLawOfCosines(int a, int b, int angle) =>
      'Bir üçgenin iki kenarı $a cm ve $b cm, aralarındaki açı $angle°. '
      'Üçüncü kenar kaç cm?';
  static String mathProjectile(int speed, int angle) =>
      'Yerden saniyede $speed m hızla, yerle $angle° açı yapacak şekilde '
      'atılan bir top kaç m uzağa düşer? (g = 9,81 m/sn², hava direnci '
      'yok)';
  static String mathLimitAt(int a, String numerator, String denominator) =>
      'lim (x → $a) ($numerator) ÷ ($denominator) kaçtır?';
  static String mathLimitE(int k) => 'lim (n → ∞) (1 + $k/n)ⁿ kaçtır?';
  static String mathLimitCos(int k) =>
      'lim (x → 0) (1 − cos ${k}x) ÷ x² kaçtır? (x radyan)';
  static String mathDerivativeAt(String f, int x) =>
      'f(x) = $f ise f′($x) kaçtır?';
  static String mathIntegral(String expr) => '$expr kaçtır?';
  static String mathLog(String log, String n) => '$log $n kaçtır?';
  static String mathSolvePower(int base, String n) =>
      '$baseˣ = $n ise x kaçtır?';
  static String mathSolveTwoToTen(int e) => '2ˣ = 10 üzeri $e ise x kaçtır?';
  static String mathQuakeEnergy(String small, String big) =>
      'Deprem büyüklüğü 1 arttıkça açığa çıkan enerji 10^1,5 katına '
      'çıkar. $big büyüklüğündeki bir deprem, $small büyüklüğündekinden '
      'kaç kat fazla enerji açığa çıkarır?';
  static String mathBacteria(int every, int hours) =>
      'Bir bakteri her $every dakikada bir ikiye bölünüyor. Tek bir '
      'bakteriden $hours saatte kaç bakteri olur?';
  static String mathHalfLife(int grams, int half, int years) =>
      'Yarı ömrü $half yıl olan bir maddenin $grams gramından $years yıl '
      'sonra kaç mg kalır?';
  static String mathGrowthTimes(int rate, int times) =>
      'Nüfusu her yıl %$rate artan bir şehrin nüfusu kaç yılda $times '
      'katına çıkar?';
  static String mathArithmeticSum(String terms, int n) =>
      '$terms + … dizisinin ilk $n teriminin toplamı kaçtır?';
  static String mathSumCubes(int n) => '1³ + 2³ + 3³ + … + $n³ toplamı kaçtır?';
  static String mathGeometricSum(String terms, int n) =>
      '$terms + … dizisinin ilk $n teriminin toplamı kaçtır?';
  static String mathInfiniteSum(String terms) =>
      '$terms + … sonsuz toplamı kaçtır?';
  static String mathMean(String xs) => '$xs sayılarının ortalaması kaçtır?';
  static String mathStdDev(String xs) =>
      '$xs sayılarının standart sapması kaçtır? (Bölen 5)';
  static String mathNormalBelow(int mean, int sd, int cut) =>
      'Bir okuldaki boylar ortalaması $mean cm, standart sapması $sd cm '
      'olan normal dağılıma uyuyor. Rastgele seçilen bir öğrencinin '
      '$cut cm’den kısa olma olasılığı yüzde kaç?';
  static String mathDeterminant(String matrix) =>
      'Satırları $matrix olan matrisin determinantı kaçtır? (Satırlar ; '
      'ile ayrılmış)';
  static String mathModulus(String z) => '|$z| kaçtır?';
  static String mathArgument(String z) =>
      '$z sayısının argümanı, 0° ile 360° arasında kaç derecedir?';
  static String mathVectorLength(String v) => '$v vektörünün boyu kaçtır?';
  static String mathVectorAngle(String u, String v) =>
      '$u ve $v vektörleri arasındaki açı kaç derecedir?';
  static String mathTriangleVectors(String u, String v) =>
      'Kenarları $u ve $v vektörleri olan üçgenin alanı kaçtır?';
  static String mathLcm(String numbers) =>
      '$numbers sayılarının EKOK’u kaçtır?';
  static String mathDivisors(String n) =>
      '$n sayısının kaç tane pozitif böleni vardır?';
  static String mathDivisorsWorking(String n, int count) =>
      '$n asal çarpanlarına ayrılır, üslerin birer fazlası çarpılır: $count';
  static String mathTotient(String n) =>
      '1 ile $n arasında, $n ile aralarında asal kaç sayı vardır?';
  // Math mode, word problems (lib/core/math/applied.dart).
  static String mathMeeting(int d, int v1, int v2) =>
      'Aralarında $d km olan iki şehirden iki araç aynı anda birbirine '
      'doğru yola çıkıyor: biri saatte $v1 km, öbürü saatte $v2 km hızla. '
      'Kaç dakika sonra karşılaşırlar?';
  static String mathCatchUp(int v1, int head, int v2) =>
      'Bir araç saatte $v1 km hızla yola çıkıyor. $head dakika sonra aynı '
      'yerden ikinci bir araç saatte $v2 km hızla peşinden çıkıyor. İkinci '
      'araç kaç dakikada yetişir?';
  static String mathRoundTrip(int v1, int v2) =>
      'Bir sürücü bir yolu saatte $v1 km hızla gidip saatte $v2 km hızla '
      'dönüyor. Gidiş-dönüşteki ortalama hızı saatte kaç km?';
  static String mathWorkers(int w1, int days, int w2) =>
      '$w1 işçi bir duvarı $days günde örüyor. Aynı hızda çalışan $w2 işçi '
      'aynı duvarı kaç günde örer?';
  static String mathTwoTaps(int a, int b) =>
      'Bir havuzu A musluğu tek başına $a saatte, B musluğu $b saatte '
      'dolduruyor. İkisi birlikte boş havuzu kaç dakikada doldurur?';
  static String mathTapAndDrain(int a, int c) =>
      'Bir musluk boş havuzu $a saatte dolduruyor, dipteki delik dolu '
      'havuzu $c saatte boşaltıyor. Delik açıkken boş havuz kaç saatte '
      'dolar?';
  static String mathClockAngle(String time) =>
      'Saat $time iken akrep ile yelkovan arasındaki küçük açı kaç '
      'derecedir?';
  static String mathHandsMeet(String time) =>
      'Saat tam $time. Akrep ile yelkovan kaç dakika sonra ilk kez üst '
      'üste gelir?';
  static String mathSlowClock(int late) =>
      'Doğru ayarlanmış bir duvar saati her gün $late dakika geri kalıyor. '
      'Kaç gün sonra yeniden doğru saati gösterir? (12 saatlik kadran)';
  static String mathOutfits(int shirts, int trousers, int shoes) =>
      'Dolabında $shirts gömlek, $trousers pantolon ve $shoes çift '
      'ayakkabı var. Birer tane seçerek kaç farklı kombin yapabilirsin?';
  static String mathGridPaths(int east, int north) =>
      'Sokakları kareli bir şehirde $east blok doğuya ve $north blok '
      'kuzeye gideceksin. Yalnızca doğuya ya da kuzeye yürüyerek kaç '
      'farklı yoldan gidebilirsin?';
  static String mathAnagrams(String word) =>
      '$word kelimesinin bütün harfleri kullanılarak kaç farklı dizilim '
      'yazılabilir? (Anlamlı olması gerekmez.)';
  static String mathAnagramsWorking(int length, String answer) =>
      '$length! ÷ (tekrar eden her harfin sayısının faktöriyeli) = $answer';
  static String mathFreeFall(int h) =>
      '$h m yükseklikten bırakılan bir taş kaç saniyede yere düşer? '
      '(g = 9,81 m/sn², hava direnci yok)';
  static String mathKineticEnergy(String mass, int kmh) =>
      'Kütlesi $mass kg olan bir araba saatte $kmh km hızla gidiyor. '
      'Kinetik enerjisi kaç kJ?';
  static String mathPendulum(int length) =>
      'İp boyu $length m olan basit bir sarkacın bir tam salınımı kaç '
      'saniye sürer? (g = 9,81 m/sn², küçük açılarla)';
  static String mathDiceSum(int sum) =>
      'İki hilesiz zar birlikte atılıyor. Üst yüzlerin toplamının $sum '
      'olma olasılığı yüzde kaç?';
  static String mathCoinHeads(int n, int k) =>
      'Hilesiz bir para $n kez atılıyor. Tam $k kez yazı gelme olasılığı '
      'yüzde kaç?';
  static String mathAllFaces(int faces) =>
      '$faces yüzlü hilesiz bir zarın bütün yüzlerini en az birer kez '
      'görmek için zarı ortalama kaç kez atmak gerekir?';

  /// Terms explained under a math question (lib/core/math/math_terms.dart):
  /// what to look for in the text (a regular expression, case ignored) and
  /// the explanation. Short: they sit under the question while time runs.
  static const List<(String, ({String term, String meaning}))> mathTerms = [
    (
      'bileşik faiz',
      (
        term: 'Bileşik faiz',
        meaning:
            'Her yılın faizi ana paraya eklenir; ertesi yıl faiz bu '
            'büyümüş tutar üzerinden işler.',
      ),
    ),
    (
      'yarı ömrü',
      (
        term: 'Yarı ömür',
        meaning:
            'Maddenin yarısının bozunması için geçen süre. Her yarı ömürde '
            'kalan miktar yarıya iner.',
      ),
    ),
    (
      'aralarında asal',
      (
        term: 'Aralarında asal',
        meaning: '1’den başka ortak böleni olmayan sayılar (8 ile 15 gibi).',
      ),
    ),
    (
      'asal sayı',
      (
        term: 'Asal sayı',
        meaning:
            '1’den büyük, yalnızca 1’e ve kendisine bölünen sayı (2, 3, 5, '
            '7, 11…).',
      ),
    ),
    (
      'EKOK',
      (
        term: 'EKOK',
        meaning:
            'En küçük ortak kat: sayıların hepsine tam bölünen en küçük '
            'pozitif sayı.',
      ),
    ),
    (
      'standart sapma',
      (
        term: 'Standart sapma',
        meaning:
            'Sayıların ortalamadan ne kadar uzaklaştığı: farkların '
            'karelerinin ortalamasının karekökü.',
      ),
    ),
    (
      'normal dağılım',
      (
        term: 'Normal dağılım',
        meaning:
            'Ortalama çevresinde simetrik çan eğrisi; değerlerin yaklaşık '
            '%68’i ortalamaya bir standart sapmadan yakındır.',
      ),
    ),
    (
      'determinant',
      (
        term: 'Determinant',
        meaning:
            'Kare matristen hesaplanan tek sayı. [a b ; c d] için a × d − '
            'b × c.',
      ),
    ),
    (
      r'\|[^|]*i[^|]*\|',
      (
        term: '|z|',
        meaning:
            'Karmaşık sayının mutlak değeri: sayı düzleminde 0’a olan '
            'uzaklığı. i, karesi −1 olan sayıdır.',
      ),
    ),
    (
      'argümanı',
      (
        term: 'Argüman',
        meaning:
            'Karmaşık sayının, sayı düzleminde pozitif gerçek eksenle '
            'yaptığı açı. i, karesi −1 olan sayıdır.',
      ),
    ),
    (
      'vektör',
      (
        term: 'Vektör',
        meaning:
            'Yönü ve boyu olan ok. (3, 4) başlangıçtan 3 birim x, 4 birim y '
            'yönünde gider.',
      ),
    ),
    (
      r'lim \(',
      (
        term: 'Limit',
        meaning:
            'Değişken ok yönündeki değere yaklaştıkça ifadenin yaklaştığı '
            'sayı.',
      ),
    ),
    (
      'f′',
      (
        term: 'Türev',
        meaning:
            'f′(a): f fonksiyonunun a noktasındaki anlık değişim hızı, '
            'yani grafiğin oradaki eğimi.',
      ),
    ),
    (
      '∫',
      (
        term: 'İntegral',
        meaning:
            '∫ₐᵇ f(x) dx: f’nin grafiği ile x ekseni arasında, a’dan b’ye '
            'kalan alan.',
      ),
    ),
    (
      'log₂',
      (
        term: 'log₂',
        meaning: 'log₂ n: 2’nin kaçıncı kuvvetinin n ettiği (log₂ 8 = 3).',
      ),
    ),
    (
      'eˣ',
      (term: 'e', meaning: 'Yaklaşık 2,718 olan sabit sayı (Euler sayısı).'),
    ),
    (
      'radyan',
      (term: 'Radyan', meaning: 'Açı birimi: 180° = π ≈ 3,14 radyan.'),
    ),
    (
      'sonsuz toplam',
      (
        term: 'Sonsuz toplam',
        meaning: 'Terimler sonsuza dek eklendiğinde toplamın yaklaştığı sayı.',
      ),
    ),
    (
      'kinetik enerji',
      (
        term: 'Kinetik enerji',
        meaning:
            'Hareket enerjisi: ½ × kütle × hız². Hız m/sn, kütle kg ise '
            'sonuç joule (J); 1 kJ = 1.000 J.',
      ),
    ),
    (
      'sarka',
      (
        term: 'Sarkaç',
        meaning:
            'İpin ucuna asılı, ileri geri sallanan ağırlık. Bir tam salınım: '
            'gidip aynı yere geri gelmesi.',
      ),
    ),
    (
      'g = 9,81',
      (
        term: 'g',
        meaning:
            'Yer çekimi ivmesi: düşen bir cismin hızı her saniye 9,81 m/sn '
            'artar.',
      ),
    ),
    (
      'ortalama kaç',
      (
        term: 'Ortalama (beklenen değer)',
        meaning: 'Deney çok kez tekrarlansa sonuçların ortalaması.',
      ),
    ),
  ];

  static const mathByDefinition = 'türevin tanımı';
  static const mathSarrus = 'Sarrus kuralı';
  static const mathTimes = 'kat';
  static const mathYears = 'yıl';
  static const mathMinutes = 'dakika';
  static const mathHours = 'saat';
  static const mathDays = 'gün';
  static const mathSeconds = 'saniye';
  static const mathBillionKm = 'milyar km';

  // First-launch tour (lib/widgets/coach_tour.dart).
  static String tourCounter(int step, int count) => '$step / $count';
  static const tourNext = 'İleri';
  static const tourDone = 'Bitti';
  static const tourSkip = 'Tanıtımdan çık';
  static const tourReplay = 'Tanıtımı yeniden oynat';
  static const tourReplayHint = 'Ana ekranı ve ilk soruyu yeniden anlatır';
  static const tourWelcomeTitle = "Kabaca'ya hoş geldin";
  static const tourWelcome =
      'Sayısal sorulara tek bir sayıyla değil, %90 emin olduğun bir '
      'aralıkla cevap verirsin. Aralık cevabı içeriyorsa puan alırsın; '
      'aralığın ne kadar darsa o kadar çok. Kısaca etrafı gezelim.';
  static const tourDayTitle = 'Günün seti';
  static const tourDay =
      'Her gün herkes aynı 5 soruyu çözer. Her gün oynarsan serin (🔥) '
      'büyür.';
  static const tourDuelTitle = 'Düello';
  static const tourDuel =
      'Canlı bir rakiple ya da arkadaşınla aynı 5 soruyu aynı anda '
      'çözersin.';
  static const tourFreeTitle = 'Bir tur at';
  static const tourFree =
      'Günün seti bitince durma: sınırsız 5 soruluk turlar. Gördüğün '
      'sorular bir daha gelmez.';
  static const tourMathTitle = 'Matematik';
  static const tourMath =
      'Hesapla üretilen sorular, temel ya da ileri seviye. Kafadan, kabaca '
      'tahmin et; eksi puan yok.';
  static const tourCupTitle = 'Turnuva';
  static const tourCup =
      'Bir oda kur, kodu paylaş, arkadaşlarınla (3–8 kişi) aynı soruları '
      'birlikte çözün.';
  static const tourProfileTitle = 'Profilin';
  static const tourProfile =
      'Adın, maskotun, madalyaların ve rozetlerin burada. Oynadıkça '
      'maskotuna yeni parçalar açılır.';
  static const tourBoardTitle = 'Günün liderleri';
  static const tourBoard =
      'Kullanıcı adınla günün tablosunda yerini al. İlk üçe altın, gümüş, '
      'bronz. Bir oyuncuya dokun, profilini gör.';
  static const tourStatsTitle = 'İstatistikler';
  static const tourStats =
      'Kalibrasyonun burada: "%90 eminim" dediğinde gerçekten 10 sorunun '
      "9'unu tutturuyor musun?";
  static const tourSettingsTitle = 'Ayarlar';
  static const tourSettings =
      'Tema, sesler ve günlük hatırlatma. Bu tanıtımı da buradan yeniden '
      'izleyebilirsin.';
  static const tourQuestionTitle = 'Soru';
  static const tourQuestion =
      'Sayısal bir soru. Cevabı tam bilmen gerekmez: kabaca tahmin et.';
  static const tourClockTitle = 'Süre';
  static const tourClock =
      'Süre dolunca ekrandaki cevap kendiliğinden kilitlenir. Bu anlatım '
      'sürerken süre işlemez.';
  static const tourPadTitle = 'En iyi tahminin';
  static const tourPad = "Önce aklındaki tek sayıyı yaz, sonra Devam'a bas.";
  static const tourRangeTitle = 'Aralığın';
  static const tourRange =
      'Kaydırıcıyla aralığını aç ya da daralt. %90 emin olduğun aralığı '
      'ver: cevabı içerirse puan alırsın, ne kadar darsa o kadar çok.';
  static const tourLockTitle = 'Kilitle';
  static const tourLock =
      'Hazır olunca kilitle. Bilerek dar tutmak kazandırmaz: ıskalarsan '
      'puan gider.';

  // Settings
  static const appearance = 'Görünüm';
  static const theme = 'Tema';
  static const themeSystem = 'Sistem';
  static const themeLight = 'Açık';
  static const themeDark = 'Koyu';
  static const mathTheme = 'Matematik teması';
  static const mathThemeHint = 'Yalnızca matematik modunda görünür.';
  static const mathThemeChalkboard = 'Kara tahta';
  static const mathThemeNotebook = 'Kareli defter';
  static const mathThemeSand = 'Kumda geometri';
  static const soundEffects = 'Ses efektleri';
  static const soundEffectsHint = 'Telefon sessizdeyken çalmaz.';

  // The daily reminder (core/reminder.dart)
  static const reminderTitle = 'Günün sorularını çözdün mü?';
  static const reminderBody = 'Bugünün 5 sorusu seni bekliyor.';
  static String reminderLeft(int n) => 'Günün setinde $n sorun kaldı.';
  static String reminderStreak(int days) =>
      '$days günlük serini sürdürmek için bugünün 5 sorusu seni bekliyor.';
  static const reminderSection = 'Bildirimler';
  static const reminderSetting = 'Günün soruları hatırlatması';
  static const reminderSettingHint =
      'Günde bir kez, yalnızca o günün setini bitirmediysen gelir.';
  static const reminderTime = 'Hatırlatma saati';
  static const reminderHour = 'Saat';
  static const reminderMinute = 'Dakika';
  static const reminderTimeInvalid = 'Geçerli bir saat gir';
  static const reminderBlocked = 'Telefonun bildirimlere izin vermiyor';
  static const reminderBlockedHint = 'İzin vermek için dokun.';
  static const reminderOfferTitle = 'Yarın da hatırlatalım mı?';
  static String reminderOffer(String time) =>
      'Günün sorularını çözmediğin günlerde saat $time için tek bir bildirim '
      'kurarız. Saatini Ayarlar\'dan değiştirebilir ya da kapatabilirsin.';
  static const reminderOfferYes = 'Hatırlat';
  static const reminderOfferNo = 'Hayır, teşekkürler';

  /// `20:00` from minutes after midnight.
  static String clock(int minutes) =>
      '${'${minutes ~/ 60}'.padLeft(2, '0')}:'
      '${'${minutes % 60}'.padLeft(2, '0')}';

  static const howToPlay = 'Nasıl oynanır?';
  static const privacy = 'Gizlilik';
  static const about = 'Hakkında';
  static const duelBots = 'Düello botları';
  static const duelBotsHint =
      'Rastgele rakip araması uzun sürerse karşına bir bot çıkabilir. '
      'Botları, gerçekçi bir deneyim için kendine özgü karakterlerle '
      'tasarladık.';
  static const dataSources = 'Veri kaynakları ve lisanslar';
  static const dataSourcesHint = 'Soruların ve cevapların kaynakları';

  // Connection test (Ayarlar → Bağlantı testi)
  static const netTest = 'Bağlantı testi';
  static const netTestHint = 'Liderlik ya da düello bu ağda çalışmıyorsa';
  static const netTestIntro =
      'Kabaca sunucusuna bu ağdan nasıl ulaşıldığını adım adım dener. '
      'Yaklaşık 20 sn sürer.';
  static const netTestRun = 'Testi başlat';
  static const netTestAgain = 'Yeniden dene';
  static const netTestCopy = 'Sonucu kopyala';
  static const netTestCopied = 'Sonuç kopyalandı';
  static const netChecking = 'Deneniyor…';
  static const netCheckProxy = 'Vekil sunucu (proxy)';
  static const netCheckDns = 'Ad çözümleme (DNS)';
  static const netCheckDirect = 'Doğrudan bağlantı';
  static const netCheckHttps = 'Liderlik sunucusu';
  static const netCheckContent = 'Soru güncellemeleri';
  static const netCheckSni = 'Aynı sunucu, başka adla';
  static const netOtherNameOk = 'Bağlandı';
  static const netCertificate = 'Sertifikayı veren';
  static const netCheckSocket = 'Düello bağlantısı';
  static const netNoProxy = 'Yok';
  static String netAddresses(int v4, int v6) => '$v4 IPv4, $v6 IPv6 adres';
  static String netPongs(int answered, int sent, int longest) =>
      '$sent yoklamadan $answered yanıt, en uzun sessizlik $longest sn';
  static const netSocketUnsupported = 'Sunucu bu testi henüz desteklemiyor';
  static const netFailDns = 'Adres bulunamadı';
  static const netFailTimeout = 'Zaman aşımı';
  static const netFailRefused = 'Bağlantı reddedildi';
  static const netFailTls = 'Güvenli bağlantı kurulamadı';
  static const netFailBlocked = 'Araya başka bir şey girdi';
  static const netFailOther = 'Bilinmeyen hata';
  static const netVerdictOk = 'Bu ağda Kabaca sorunsuz çalışmalı.';
  static const netVerdictProxy =
      'Bu ağ bir vekil sunucu kullanıyor. Kabaca artık onun üzerinden '
      'bağlanıyor.';
  static const netVerdictDns =
      'Bu ağ Kabaca sunucusunun adresini vermiyor. Mobil veriyi dene.';
  static const netVerdictTls =
      'Bu ağ şifreli bağlantıları denetliyor, Kabaca bağlanamıyor. Mobil '
      'veriyi dene.';
  static const netVerdictBlocked =
      'Bu ağ Kabaca sunucusunu engelliyor ya da önce bir giriş sayfası '
      'istiyor. Mobil veriyi dene.';
  static const netVerdictName =
      'Bu ağ kabaca.app adını engelliyor (sunucunun kendisini değil). '
      'Liderlik ve düello için mobil veriyi dene.';
  static const netVerdictHttps =
      'Kabaca sunucusuna ulaşılamadı. İnternetini kontrol et ya da mobil '
      'veriyi dene.';
  static const netVerdictSocket =
      'Liderlik tablosu çalışır, ama bu ağ düello bağlantısını geçirmiyor. '
      'Düello için mobil veriyi dene.';
  static const netVerdictUnstable =
      'Bu ağda bağlantı kesik kesik. Düelloda kopmalar olabilir.';
  static const dataSourcesIntro =
      'Sorular ve cevapları aşağıdaki kaynaklara dayanır. Sonuç ekranında '
      'her cevabın görüldüğü sayfa ayrıca gösterilir.';
  static const openSourceLicenses = 'Açık kaynak lisansları';
  static const privacyPolicy = 'Gizlilik politikası';
  static const adPrivacy = 'Reklam gizlilik seçenekleri';
  static const adPrivacyHint = 'Kişiselleştirilmiş reklam iznini değiştir';

  // Rewarded ads (Android only).
  static const rewardNone =
      'Şu an izlenecek reklam yok, birazdan yeniden dene.';
  static const rewardClosed = 'Ödül için reklamı sonuna kadar izlemelisin.';
  static const waitSkip = 'Reklam izle, beklemeden değiştir';
  static const mascotWaitGone = 'Bekleme kalktı, maskotunu değiştirebilirsin.';
  static const nameWaitPending =
      'Reklam onayı henüz gelmedi. Birkaç saniye sonra yeniden kaydet.';
  static String streakSaveTitle(int days) =>
      '$days günlük serin bozulmak üzere';
  static const streakSaveBody =
      'Dün oynamadın. Kısa bir reklam izle, serin devam etsin. Ayda en fazla iki kez.';
  static const streakSaveButton = 'Reklam izle, seriyi koru';
  static const streakSaved = 'Serin korundu. Bugünün setini oynamayı unutma!';
  static const hintGet = 'Reklam izle, 1 ipucu hakkı al';
  static const hintReady =
      'İpucu hakkın hazır: setteki bir soruda kullanabilirsin.';
  static const hintGranted = 'İpucu hakkın hazır. Bir soruda "İpucu"ya dokun.';
  static const hintButton = 'İpucu';
  static const hintNote = 'İpucu alınan soru kalibrasyona sayılmaz.';
  static const license = 'Lisans';
  static const copyLink = 'Bağlantıyı kopyala';
  static const linkCopied = 'Bağlantı kopyalandı';
  static const privacyPolicyUrl =
      'https://yerdema.github.io/aralik/privacy-policy.html';

  // Report and block (names other players see)
  static const blockedPlayer = 'Engellenen oyuncu';
  static const reportName = 'Uygunsuz adı bildir';
  static const reportNameHint = 'İnceleyip gerekirse adı kaldırırız.';
  static const reportSent = 'Bildirildi, teşekkürler.';
  static const reportFailed = 'Bildirilemedi. İnternet bağlantını kontrol et.';
  static const blockPlayer = 'Engelle';
  static const blockPlayerHint = 'Bu ad sana bir daha gösterilmez.';
  static const unblockPlayer = 'Engeli kaldır';
  static const playerBlocked = 'Engellendi.';
  static const playerUnblocked = 'Engel kaldırıldı.';
  static const reportOrBlockOpponent = 'Rakibi bildir ya da engelle';
  static const blockedPlayers = 'Engellenen oyuncular';
  static String blockedPlayersHint(int n) =>
      n == 0 ? 'Kimseyi engellemedin' : '$n oyuncu';
  static const contact = 'İletişim';
  static const contactHint = 'Soru, öneri ve şikâyetler';
  static const contactUrl = 'https://github.com/YerdemA/aralik/issues';

  // Update notice
  static const updateTitle = 'Yeni sürüm var';
  static const updateBody =
      "Kabaca'nın yeni sürümü çıktı. Şimdi güncellemek ister misin?";
  static const updateNow = 'Güncelle';
  static const updateLater = 'Sonra';
  static const updateStoreMissing = 'Uygulama mağazası açılamadı.';

  // Duel
  static const duel = 'Düello';
  static const duelHomeHint = 'Canlı rakibe karşı 5 soru';
  static const duelTitle = 'Düello';
  static const duelIntro =
      'Aynı 5 soru, aynı anda. Kim daha iyi aralık verirse kazanır.';
  static const duelFindOpponent = 'Rakip bul';

  /// The hidden opponent's name on the lobby's stage.
  static const duelRandom = 'Rastgele rakip';
  static const duelRandomHint = 'Bir rakiple hemen eşleş';
  static const duelRandomRanked = 'Aylık sıralamaya sayılır';
  static const duelFriend = 'Arkadaşınla';
  static const duelFriendHint = 'Oda kur ya da arkadaşının koduyla katıl';
  static const duelSearching = 'Rakip aranıyor…';
  static const duelSearchingHint = 'Biri aradığı anda düello başlar.';
  static String duelSearchElapsed(Duration d) =>
      'Bekleme ${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  static const duelTipTitle = 'Beklerken';

  /// Short notes shown while looking for an opponent, one every
  /// [duelTipEvery] (core/duel.dart). Rules of the game and well-known
  /// findings about estimating; no numbers that need a source.
  // Quick reactions (core/reaction.dart).
  static const reactionAngry = 'Sinirli';
  static const reactionLaugh = 'Kahkaha';
  static const reactionSad = 'Üzgün';
  static const reactionWow = 'Şaşkın';
  static const reactionEasy = 'Basitti!';
  static const reactionClose = 'Kıl payı!';
  static const reactionLucky = 'Çalışmadığım yerden!';
  static const reactionCongrats = 'Tebrikler!';
  static const reactionButton = 'Tepki gönder';
  static const reactionHint = 'Basılı tut, kaydır, bırak';

  static const duelTips = [
    "%90 emin olduğun aralıklar, 10 sorudan 9'unda cevabı içermeli. "
        'Kalibrasyonun bunu ölçer.',
    'Aralığın darsa puanın yüksek olur. Ama ıskalarsan eksiye düşebilirsin.',
    'Kıl payı ıskalar da puan alabilir. Uzak ıskalar eksi yazar.',
    'Kaydırıcının en geniş ucunda isabet her soruda 30 puan getirir.',
    'Puanlama dürüst %90 aralığını ödüllendirir. Bilerek dar aralık vermek '
        'uzun vadede kazandırmaz.',
    'İnsanlar "%90 eminim" dediği aralıklarda çoğu zaman çok daha az '
        'isabet eder. Aşırı özgüven en yaygın tahmin hatasıdır.',
    'Bilmediğin bir sayıyı bildiğin bir sayıyla karşılaştır. Yakın bir '
        'çapa, tahmini kolaylaştırır.',
    'Büyük bir sayıyı küçük parçalara böl, her parçayı ayrı tahmin et. '
        'Buna Fermi tahmini denir.',
    'Yıl sorularında aralık ± yıl olarak, büyüklüklerde kat olarak genişler.',
    'Yüzde sorularında aralık, tahminin 20 puan altına ve üstüne kadar '
        'açılabilir.',
    'Düelloda soru başına 15 saniyen var. Süre dolarsa ekrandaki aralık '
        'kendiliğinden kilitlenir.',
    'Düelloda iki aralık yan yana açılır. Toplam puanı yüksek olan kazanır.',
    'Önce en iyi tahminini yaz, sonra ne kadar emin olduğuna göre aralığı '
        'genişlet.',
    'Kalibrasyonunu İstatistikler sayfasında görebilirsin. Hedef %90 '
        'civarı.',
  ];
  static const duelFound = 'Rakip bulundu, bağlanıyor…';
  static const duelNoShow = 'Rakibin odaya gelmedi. Tekrar dene.';
  static const duelNameNeeded =
      'Oynamak için önce bir kullanıcı adı seç. Rakiplerin bu adı görür.';
  static const duelPickName = 'Kullanıcı adı seç';
  static const duelCreate = 'Oda kur';
  static const duelCodeLabel = 'Oda kodu';
  static const duelJoin = 'Katıl';
  static const duelBadCode = 'Kod 5 karakter olmalı.';
  static const duelWaiting = 'Arkadaşın bekleniyor…';
  static const duelWaitingHint =
      'Kodu arkadaşına gönder. Katıldığı anda düello başlar.';
  static const duelShareCode = 'Kodu paylaş';
  static String duelInvite(String code) =>
      "Kabaca'da düelloya var mısın? Bağlantıya dokun ya da Düello'da "
      '$code kodunu gir: ${inviteLink(InviteKind.duel, code)}';
  static String inviteUnavailable(String code) =>
      'Davet açılamadı, sunucuya ulaşılamıyor. Biraz sonra Düello ya da '
      'Turnuva ekranında $code kodunu gir.';
  static const duelConnecting = 'Bağlanıyor…';
  static const duelOpponentLocked = 'Rakibin kilitledi';
  static const duelOpponentThinking = 'Rakibin düşünüyor';
  static const duelWaitingOpponent = 'Kilitledin. Rakibin bekleniyor…';
  static const duelTimeUp = 'Süre doldu';
  static const duelAnswer = 'Cevap';
  static const duelYou = 'Sen';
  static const duelNoInterval = 'Aralık yok';
  static const duelHit = 'İsabet';
  static const duelMiss = 'Iska';
  static const duelUnavailable =
      'Düello şu an kullanılamıyor. Biraz sonra tekrar dene.';
  static const duelSeeResult = 'Sonucu gör';
  static const duelWaitingOther = 'Karşı taraf bekleniyor…';
  static String duelNextIn(int seconds) => seconds <= 0
      ? 'Sonraki soru geliyor…'
      : 'Sonraki soru $seconds sn içinde';
  static const duelWin = 'Kazandın!';
  static const duelLoss = 'Kaybettin';
  static const duelDraw = 'Berabere';
  static String duelMargin(int points) =>
      points == 0 ? 'Puanlar eşit' : 'Fark: $points puan';
  static const duelOpponentLeft = 'Rakibin ayrıldı.';
  static const reconnecting = 'Bağlantın koptu. Yeniden bağlanılıyor…';
  static const duelReconnectingHint =
      'Açık sorunun süresi işlemeye devam ediyor. Dönünce kaldığın yerden '
      'sürer.';
  static String duelOpponentAway(String name) => '$name bağlantısını kaybetti.';
  static String duelOpponentAwayHint(int seconds) =>
      'Sonraki soru onu bekliyor. $seconds sn içinde dönmezse düelloyu sen '
      'kazanırsın.';
  static String duelOpponentAwayQuestion(String name) =>
      '$name bağlantısını kaybetti. Soru sürüyor, cevabını ver.';
  static const tournamentReconnectingHint =
      'Oyun sürüyor. Dönünce kaldığı yerden katılırsın.';
  static const duelPlayAgain = 'Yeni düello';
  static const duelRematch = 'Rövanş';
  static const duelRematchSent = 'Rövanş isteği gönderildi';
  static const duelRematchCancel = 'Vazgeç';
  static String duelRematchOffer(String name) => '$name rövanş istiyor!';
  static const duelRematchAccept = 'Kabul et';
  static const duelRematchDecline = 'Reddet';
  static const duelRematchStarting = 'Rövanş başlıyor…';
  static String duelRematchDeclined(String name) => '$name rövanş istemedi.';
  static String duelRematchGone(String name) => '$name ayrıldı.';
  static const duelRematchExpired = 'Rövanş için süre doldu.';
  static const duelRematchNoQuestions = 'Rövanş için yeni soru kalmadı.';
  static const duelHome = 'Ana ekran';
  static const duelQuitTitle = 'Düellodan çıkılsın mı?';
  static const duelQuitBody =
      'Düello boyunca toplam 45 saniye uzak kalabilirsin; bu sürede ana '
      'ekrandan dönebilirsin. Açık sorunun süresi bu sırada işler. '
      'Dönmezsen rakibin kazanır. Teslim olursan düello hemen biter.';
  static const duelStay = 'Kal';
  static const duelResign = 'Teslim ol';

  // Going back to a match left behind (home screen)
  static const pendingDuelTitle = 'Devam eden bir düellon var';
  static String pendingDuelBody(String code, int seconds) =>
      'Oda $code · bağlanmak ister misin? $seconds sn içinde '
      'dönmezsen rakibin kazanır.';
  static const pendingTournamentTitle = 'Devam eden bir turnuvan var';
  static String pendingTournamentBody(String code) =>
      'Oda $code · oyun sürüyor, bağlanırsan kaldığı yerden katılırsın.';
  static const pendingJoin = 'Bağlan';
  static const pendingLeaveTournament = 'Bırak';
  static const duelEnded = 'Bu düello sona erdi.';
  static const tournamentEnded = 'Bu turnuva maçı sona erdi.';
  static const pendingDuelExpired = 'Yarım kalan düellonun dönüş süresi doldu.';
  static const duelOffline =
      'Bağlanılamadı. Sorun sürerse Ayarlar → Bağlantı testi.';
  static const duelServerError = 'Oda açılamadı. Biraz sonra tekrar dene.';
  static const duelMissingQuestions =
      'Bu düellonun soruları uygulamanda yok. Uygulamayı güncelle.';
  static String duelErrorText(String code) => switch (code) {
    'no_room' || 'expired' => 'Bu kodla açık bir oda yok.',
    'room_full' || 'room_closed' => 'Bu odada düello başlamış.',
    'invalid_name' => nicknameBadCharacters,
    'blocked_name' => 'Bu ad kullanılamaz.',
    'version' => 'Düello için uygulamayı güncelle.',
    'connection_lost' => 'Bağlantı koptu.',
    'rejoin_over' => 'Bu maç bitti.',
    'no_opponent' => 'Şu an rakip bulunamadı. Biraz sonra tekrar dene.',
    'offline' => duelOffline,
    'unavailable' => duelUnavailable,
    _ => 'Bir sorun oldu. Biraz sonra tekrar dene.',
  };

  // Tournament
  static const tournament = 'Turnuva';
  static const tournamentHomeHint = '3–8 kişi, aynı sorular';
  static const tournamentIntro =
      'Arkadaşlarınla aynı anda aynı soruları çöz. En az 3, en fazla 8 kişi.';
  static const tournamentCreate = 'Turnuva kur';
  static const tournamentNew = 'Yeni turnuva';
  static const tournamentNewHint = 'Oda aç, kodu arkadaşlarına gönder';
  static const tournamentJoinTitle = 'Kodla katıl';
  static const tournamentJoinHint = 'Arkadaşın kurduysa kodunu yaz';
  static const tournamentRoomCode = 'Oda kodu';
  static String tournamentPlayers(int n, int max) => 'Oyuncular $n / $max';
  static const tournamentHost = 'Kurucu';

  /// Under a lobby player whose app went to the background.
  static const tournamentAway = 'Uygulamadan çıktı, dönmesi bekleniyor';

  /// Under a lobby player who has not left the last standings yet.
  static const tournamentReviewing = 'Sonuç ekranında';

  /// To the host while someone still looks at the standings.
  static const tournamentWaitReviewing =
      'Herkes odaya dönünce başlatabilirsin.';
  static const tournamentQuestions = 'Soru sayısı';
  static String tournamentQuestionCount(int n) => '$n soru';
  static const tournamentStart = 'Başlat';
  static String tournamentNeedPlayers(int min) =>
      'Başlatmak için en az $min oyuncu gerekli.';
  static const tournamentWaitHost = 'Kurucunun başlatması bekleniyor…';
  static const tournamentKick = 'Odadan çıkar';
  static String tournamentKickTitle(String name) =>
      '$name odadan çıkarılsın mı?';
  static const tournamentKickBody = 'Bu odaya tekrar giremez.';
  static const tournamentKicked = 'Kurucu seni odadan çıkardı.';
  static String tournamentInvite(String code) =>
      "Kabaca turnuvasına gel! Bağlantıya dokun ya da Turnuva'da $code "
      'kodunu gir: ${inviteLink(InviteKind.tournament, code)}';
  static const tournamentLocked = 'Kilitledin. Diğerleri bekleniyor…';
  static String tournamentLockedCount(int n, int of) => '$n / $of kilitledi';
  static const tournamentSeeStandings = 'Sonuçları gör';
  static const tournamentStandings = 'Sonuçlar';
  static String tournamentHits(int hits, int of) => '$hits / $of isabet';
  static const tournamentLeft = 'ayrıldı';
  static const tournamentBackToRoom = 'Odaya dön';
  static const tournamentQuitTitle = 'Turnuvadan çıkılsın mı?';
  static const tournamentQuitBody =
      'Kaçırdığın sorulardan taban puan alırsın, listede kalırsın. Maç '
      'bitene kadar ana ekrandan geri dönebilirsin.';
  static String tournamentErrorText(String code) => switch (code) {
    'no_room' || 'expired' => 'Bu kodla açık bir oda yok.',
    'in_progress' => 'Bu odada turnuva sürüyor. Bitince tekrar dene.',
    'room_full' => 'Oda dolu.',
    'name_taken' => "Odada bu adla biri var. Adını profilinden değiştir.",
    'kicked' => 'Kurucu seni bu odadan çıkardığı için tekrar katılamazsın.',
    'rejoin_over' => 'Turnuva bitti; sonuçlar odadakilerde.',
    'too_few' => tournamentNeedPlayers(3),
    'reviewing' => tournamentWaitReviewing,
    _ => duelErrorText(code),
  };

  // Onboarding
  static const onboarding1 =
      'Her gün 5 sayısal soru. Tek bir sayı değil, bir aralık tahmin et.';
  static const onboarding2 =
      'Aralığın cevabı içeriyorsa puan alırsın. Dar aralık daha çok puan getirir.';
  static const onboarding3 =
      '%90 emin olduğun aralığı ver. Uzun vadede 10 sorunun 9\'unu tutturmalısın.';
  static const start = 'Başla';

  // Backup and moving to another phone (features/backup).
  static const backupSection = 'Yedek ve taşıma';
  static const backupTitle = 'İlerlemeni yedekle';
  static const backupOffHint =
      'Telefonun değişirse serin, rozetlerin ve maskot parçaların kaybolmasın.';
  static const backupOnTitle = 'İlerlemen yedekleniyor';
  static String backupSavedAt(DateTime at) =>
      'Son yedek: ${dayLabel(at)} ${clock(at.hour * 60 + at.minute)}';
  static const backupWaiting =
      'İlk yedek internet bağlantısı gelince alınacak.';
  static const backupBehind =
      'Son oynadıkların henüz yedekte değil, internet gelince eklenecek.';
  static const backupBody =
      'Serin, rozetlerin, maskot parçaların, Ramazan setlerin ve istatistiklerin '
      'sunucumuzda yedeklenir. Yeni telefonunda bir kod yazınca kaldığın yerden '
      'devam edersin. iPhone ile Android arasında da çalışır.';
  static const backupPrivacy =
      'Yedekte oyun verin, son cevapların ve ayarların bulunur. E-posta ya da '
      'telefon numarası istenmez. Yedeği istediğin an silebilirsin.';
  static const backupAskTitle = 'İlerlemeni yedekleyelim mi?';
  static const backupTurnOn = 'Yedekle';
  static const backupNotNow = 'Şimdi değil';
  static const backupCodeTitle = 'Taşıma kodun';
  static const backupCodeHint =
      'Bu kodu sakla: telefonun kaybolursa ilerlemeni yalnızca bununla geri '
      'alırsın. Kimseyle paylaşma, kodu giren ilerlemeni kendi telefonuna taşır.';
  static const backupCodeCopied = 'Kod kopyalandı.';
  static const backupCodeCopy = 'Kopyala';
  static const backupCodeSave = 'Görsel olarak kaydet';
  static const backupCodeSaved = 'Kod galeriye kaydedildi.';
  static const backupCodeFileName = 'kabaca-tasima-kodu.png';
  static const backupCodeImageHint =
      'Yeni telefonda Ayarlar\'ı aç, Yedek ve taşıma bölümünde '
      'İlerlemem var\'a dokun.';
  static const backupCodeRenew = 'Kodu yenile';
  static const backupCodeRenewHint = 'Eski kod hemen geçersiz olur.';
  static const backupCodeRenewed = 'Kod yenilendi. Yeni kodu kaydet.';
  static const backupDelete = 'Yedeği sil';
  static const backupDeleteHint =
      'Sunucudaki kopya ve kod silinir, bu telefondaki ilerlemen kalır.';
  static const backupDeleteTitle = 'Yedek silinsin mi?';
  static const backupDeleteBody =
      'Kodun geçersiz olur. Telefonun kaybolursa ilerlemen geri gelmez.';
  static const backupDeleted = 'Yedek silindi.';
  static const transferTitle = 'İlerlemem var';
  static const transferHint = 'Başka telefondaki ilerlemeni buraya taşı.';
  static const transferBody =
      'Eski telefonunda Ayarlar\'ın Yedek ve taşıma bölümündeki ya da daha önce '
      'kaydettiğin 12 karakterlik kodu yaz.';
  static const transferCodeLabel = 'Taşıma kodu';
  static const transferCodeWrong =
      'Kod 12 harf ve rakamdan oluşur. 0, O, 1 ve I kullanılmaz.';
  static const transferFind = 'Devam';
  static const transferFound = 'Bu ilerleme bulundu';
  static const transferHere = 'Bu telefonda daha önce bir ilerlemen vardı';
  static const transferUnnamed = 'Adsız oyuncu';
  static String transferStreak(int days) => '$days günlük seri';
  static String transferDays(int days) => '$days gün oynanmış';
  static String transferBadges(int n) => '$n rozet';
  static const transferMerges =
      'Bu telefonda oynadıkların silinmez, ikisi birleşir. Aynı gün iki kez sayılmaz.';
  static const transferCloses = 'İlerlemen eski telefonda kapanır.';
  static String transferEndsAccount(String own, String moved) =>
      'Bu telefondaki “$own” hesabı, tablo puanları ve düello sıralamasıyla '
      'birlikte silinir. Bundan sonra “$moved” adıyla oynarsın.';
  static const transferConfirm = 'Bu telefona taşı';
  static const transferRestore = 'Geri yükle';
  static const transferOther = 'Başka kod gir';
  static const transferDone = 'İlerlemen bu telefonda';
  static const transferDoneBody =
      'Kodun yenilendi, eski kod artık çalışmaz. Yeni kodu şimdi kaydet.';
  static const transferDamaged =
      'Yedeğin bir bölümü okunamadı. Okunabilen kısım geldi.';
  static const transferArrived = 'İlerlemen bu telefona taşındı.';
  static const transferStartNew = 'Yeni başla';
  static const movedTitle = 'İlerlemen başka telefona taşındı';
  static const movedBody =
      'Taşıma kodun başka bir telefonda kullanıldı. İlerlemen artık orada sürüyor. '
      'Bu telefonu başkasına vereceksen önce fabrika ayarlarına döndür.';
  static const movedUndoHint =
      'Bunu sen yapmadıysan taşımadan sonraki 7 gün içinde geri alabilirsin. '
      'O zaman diğer telefonda kapanır ve kodun yenilenir.';
  static const movedUndo = 'Bunu ben yapmadım, geri al';
  static const movedStartOver = 'Bu telefonda yeni başla';
  static const movedStartOverTitle = 'Sıfırdan başlansın mı?';
  static const movedStartOverBody =
      'Bu telefondaki kopya silinir. Diğer telefondaki ilerlemen etkilenmez.';
  static const copiedTitle = 'Yeni bir telefondasın';
  static const copiedBody =
      'İlerlemen telefonunun yedeğiyle buraya kopyalanmış, ama hâlâ eski '
      'telefonuna bağlı. Buradan devam edelim mi? Edersen eski telefonda kapanır.';
  static const copiedTake = 'Buradan devam et';
  static const copiedLater = 'Sonra sor';
  static const backupOffline =
      'Sunucuya ulaşılamadı. İnternetini kontrol edip yeniden dene.';
  static const backupNoBackup = 'Bu kodla bir yedek bulunamadı.';
  static const backupCodeUsed =
      'Bu kod kullanılmış. Güncel kod, ilerlemenin taşındığı telefonda yazıyor.';
  static const backupUpdateApp =
      'Bu yedek uygulamanın daha yeni bir sürümünden. Önce uygulamayı güncelle.';
  static const backupMoveLimit =
      'Bu ilerleme son 30 günde çok kez taşındı. Birkaç gün sonra yeniden dene.';
  static const backupRateLimited =
      'Çok fazla deneme yapıldı. Biraz bekleyip yeniden dene.';
  static const backupUndoOver = 'Geri alma süresi doldu.';
  static const backupServer = 'Bir sorun oldu. Biraz sonra yeniden dene.';
}

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

const _weekdays = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

/// "Kasım" for [month] 1–12.
String monthName(int month) => _months[month - 1];

/// "4 Kasım": names a daily set in the share text, card and leaderboard.
String dayLabel(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// "Aralık 2026", over a calendar month.
String monthLabel(DateTime date) => '${_months[date.month - 1]} ${date.year}';

/// "Pzt", "Sal", …: the calendar's columns, from Monday.
const weekdayShort = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

/// "4 Kasım Çarşamba", on today's card.
String dayLabelWithWeekday(DateTime date) =>
    '${dayLabel(date)} ${_weekdays[date.weekday - 1]}';

/// Display name of a question category.
String categoryName(QuestionCategory c) => switch (c) {
  QuestionCategory.geography => AppStrings.categoryGeography,
  QuestionCategory.history => AppStrings.categoryHistory,
  QuestionCategory.turkey => AppStrings.categoryTurkey,
  QuestionCategory.science => AppStrings.categoryScience,
  QuestionCategory.sports => AppStrings.categorySports,
  QuestionCategory.everyday => AppStrings.categoryEveryday,
  QuestionCategory.animals => AppStrings.categoryAnimals,
  QuestionCategory.companies => AppStrings.categoryCompanies,
  QuestionCategory.ottoman => AppStrings.categoryOttoman,
  QuestionCategory.architecture => AppStrings.categoryArchitecture,
  QuestionCategory.art => AppStrings.categoryArt,
  QuestionCategory.body => AppStrings.categoryBody,
  QuestionCategory.food => AppStrings.categoryFood,
  QuestionCategory.transport => AppStrings.categoryTransport,
  QuestionCategory.space => AppStrings.categorySpace,
  QuestionCategory.islam => AppStrings.categoryIslam,
  QuestionCategory.math => AppStrings.categoryMath,
  QuestionCategory.other => AppStrings.categoryOther,
};
