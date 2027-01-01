---
layout: page
title: Gizlilik Politikası
lead: Kabaca hangi verileri nasıl kullanır? Kısa cevap, neredeyse hiçbirini.
description: Kabaca kişisel veri toplamaz. Oyun verileri cihazda kalır; istisnalar, kullanıcı adı seçersen girdiğin liderlik tablosu, düello ve turnuva, açarsan ilerleme yedeği ile Android'deki Google AdMob reklamlarıdır.
updated: 2 Ocak 2027
---

Kabaca, Yusuf Erdem Aykaç tarafından geliştirilen bir tahmin oyunudur. Bu politika uygulamanın hangi verileri nasıl kullandığını açıklar.

## Kısaca
- **Kişisel veri toplamayız.** Hesap, giriş ya da üçüncü taraf analiz ve takip aracı yoktur.
- **Android'de reklam var, Google AdMob ile.** Reklamları Google gösterir ve bunun için cihazından bazı bilgileri (reklam kimliği gibi) kendisi toplar. Biz bu bilgileri görmeyiz. iPhone sürümünde reklam yoktur. Ayrıntılar aşağıda.
- **Oyun verilerin cihazında kalır.** Skorların, serin, kalibrasyonun ve cevapladığın soruların listesi telefonunda saklanır. Liderlik tablosuna katılırsan rozetlerin ve özet istatistiklerin profilinde görünmek için sunucuya da gönderilir; profilini gizlersen gönderilmez. İlerleme yedeğini açarsan oyun verilerinin bir kopyası da sunucuda durur.
- **İstisnalar isteğe bağlı: liderlik tablosu, aylık düello sıralaması, düello, turnuva ve ilerleme yedeği.** Uygulamayı ad seçmeden de oynayabilirsin. 1.3.0 sürümünden itibaren yeni oyuncular bir kullanıcı adı seçip kaydettiklerinde tabloya da katılır; ad ekranı bunu kaydetmeden önce söyler. Katıldığında seçtiğin ad, maskotun, cevapların ve (tabloya katıldıysan) profilindeki bilgiler gönderilir. Katılmazsan ve yedeği açmazsan oyun verilerin gönderilmez.
- **İnternet yalnızca gerektiğinde.** Uygulama yeni soruları indirmek, (katıldıysan) liderlik tablosu, düello ya da turnuva ve (açtıysan) yedek için bağlanır.
{: .summary}

## İnternet bağlantısı
Uygulama yeni soru ve veri dosyalarını en fazla 6 saatte bir `yerdema.github.io` adresinden indirir. Bu, GitHub Pages üzerinde duran herkese açık, statik bir dosyadır. Bu istekte senin hakkında hiçbir bilgi göndermeyiz.

Her internet isteğinde olduğu gibi, sunucuyu işleten GitHub bağlantı sırasında IP adresini ve cihaz bilgisini teknik kayıtlarında tutabilir. Bu kayıtlara erişimimiz yoktur. Ayrıntılar için [GitHub Gizlilik Bildirimi](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement)'ne bakabilirsin.

İnternet yoksa uygulama, içindeki sorularla eksiksiz çalışmaya devam eder.

Telefonunun bağlı olduğu ağ bir vekil sunucu (proxy) kullanıyorsa, uygulama da bağlantılarını telefonun (Android ya da iOS) bu ayarı üzerinden kurar (bazı okul, kütüphane ve iş yeri ağları bunu ister). Bu ayar yalnızca bağlanmak için okunur; hiçbir yere gönderilmez.

**Bağlantı testi (Ayarlar → Bağlantı testi):** Yalnızca sen başlatırsan çalışır. Liderlik sunucusuna ve soru dosyalarının durduğu adrese birkaç deneme bağlantısı kurar, düello bağlantısını 15 saniye boyunca içeriksiz sinyallerle yoklar ve sonucu ekranda gösterir. Bu bağlantılarda senin hakkında hiçbir bilgi gönderilmez ve sunucuda hiçbir şey saklanmaz. "Sonucu kopyala" ile aldığın rapor yalnızca senin panonda durur; onu kimseye kendiliğinden göndermeyiz.

## Günün liderleri (isteğe bağlı)
Günün liderleri tablosuna katılmak isteğe bağlıdır: kullanıcı adı seçmeden günün setini, serbest turları ve matematik modunu oynayabilirsin. **1.3.0 sürümünden itibaren, ilk kez kullanıcı adı seçip kaydettiğinde tabloya da katılırsın.** Ad ekranı, kaydetmeden önce adının, maskotunun, puanlarının ve profilinin diğer oyunculara görüneceğini söyler; ayrıca bir izin sorulmaz. O sırada internet yoksa uygulama bağlantı kurulunca katılır; bundan Ayarlar → Liderlik tablosu bölümünden vazgeçebilirsin. Adını daha önce seçmiş ama tabloya katılmamış oyuncular kendiliğinden eklenmez, tablodan ayrılan da yeniden eklenmez; ikisi de isterse tablo ekranından katılır. Katılmak için yalnızca seçtiğin **kullanıcı adı** gerekir; e-posta, telefon numarası, gerçek isim ya da giriş istenmez. Uygulamada tek bir kullanıcı adın vardır: tabloda, düelloda ve turnuvada aynı ad görünür. Bu ad, sunucuya gönderilene kadar yalnızca telefonunda durur.

Katıldığında şunlar Cloudflare üzerinde çalışan sunucumuza gönderilir ve saklanır:
- **Kullanıcı adın** (tablodaki takma adın),
- Uygulamanın ürettiği **rastgele bir kimlik** ve gizli bir anahtar (anahtarın yalnızca özeti saklanır), hesabın senin olduğunu kanıtlamak için,
- Bitirdiğin her günlük set için **5 cevabın (aralıkların)**, bunlardan hesaplanan **puanın, isabet sayın ve hangi sorularda isabet ettiğin**, gönderim zamanı ve tasarladıysan **maskotunun görünümü** (9 haneli kod).
- Uygulamanın hangi mağazadan geldiği (**App Store ya da Google Play**) ve uygulama sürümü. Hataları bulmak ve iki uygulamanın kullanımını toplu olarak görmek içindir.
- Kullanıcı adını en son ne zaman değiştirdiğin. Ad 3 günde bir değiştirilebilir; bu, adların kötüye kullanılmasını önlemek içindir.
- **Cihazının tek yönlü özeti.** Android'de, Android'in her uygulamaya ayrı verdiği cihaz kimliğinden; iPhone'da, uygulamanın ilk kez gerektiğinde ürettiği ve telefonun anahtar zincirinde (Keychain) yalnızca o cihazda sakladığı rastgele bir kimlikten telefonunda üretilen bir özet (hash). Kimliğin kendisi telefondan çıkmaz; sunucu bu özeti bir kez daha özetleyerek saklar. Amacı hileyi önlemek: her cihazda tek hesap olur ve aynı günün puanı ikinci kez gönderilemez. Uygulamayı silip yeniden kurduğunda ya da verilerini temizlediğinde hesabın bu sayede geri gelir.

Bu yüzden uygulama, telefonunda tabloya katılmış bir hesap bulamadığında günde en fazla bir kez aynı özeti sunucuya sorar: "Bu cihazın hesabı var mı, bugünün setini gönderdi mi?" Cevaba göre hesabın geri gelir ve aynı günün seti yeniden oynanamaz. Tabloya hiç katılmamış bir cihaz için bu sorgudan sunucuda hiçbir şey saklanmaz.

Takma adın ve günlük puanın, o günün tablosunda diğer oyunculara görünür. Bir günü birinci bitirirsen adın, maskotun ve o günün puanı 7 gün boyunca tablonun **Arşiv** sekmesinde de görünür. Cevapların (aralıkların) kimseye gösterilmez; yalnızca puanı hesaplamak için kullanılır.

**Herkes ne dedi?** Günün özetinde, tablodaki oyuncuların o günkü puan dağılımı ve her sorudaki isabet oranı **adsız ve toplu** olarak gösterilir. Bu sayılar en az 10 oyuncu olunca hesaplanır. Uygulama bunları sunucudan indirir ve karşılaştırmayı telefonunda yapar; tabloya katılmadıysan puanın gönderilmez.

Hileyi ayıklamak için olağanüstü yüksek günlük puanlar (500 üzerinden 470 ve üstü) sunucuda "incelenecek" diye işaretlenir. Geliştirici bu puanlara bakabilir ve hile olduğu açık bir hesabı tablodan gizleyebilir; gizlenen hesap tabloyu kendisi görmeye devam eder, başka oyunculara görünmez. Bu işaret de puanla birlikte silinir.

Aynı cihazdan çok sayıda hesap açılmasını önlemek için, katılma isteğinin geldiği IP adresinin tek yönlü özeti (hash) en fazla 24 saat saklanır. IP adresinin kendisi saklanmaz. Sunucuyu işleten Cloudflare, her internet isteğinde olduğu gibi bağlantı bilgilerini kendi teknik kayıtlarında tutabilir; ayrıntılar için [Cloudflare Gizlilik Politikası](https://www.cloudflare.com/privacypolicy/)'na bakabilirsin.

Geliştirici bu verileri bir yönetim panelinde görür: tabloyu yönetmek, hileyi ve uygunsuz adları ayıklamak ve oyunu geliştirmek için toplu sayılara (günde kaç kişi oynadı, kaçı geri döndü gibi) bakmak üzere. Veriler satılmaz, reklam için kullanılmaz, başka şirketlerle paylaşılmaz. Uygunsuz bir ad geliştirici tarafından yasaklanabilir ya da nötr bir adla değiştirilebilir; bu işlemlerin kaydı en fazla 180 gün tutulur ve tablodan ayrıldığında adınla ilgili kayıtlar silinir.

**Tablodan ayrılmak ve verilerini silmek için:** Ayarlar → Liderlik tablosu → Tablodan ayrıl. Sunucudaki hesabın (takma adın ve cihaz özetinle bağı), gönderdiğin tüm puanlar, aylık düello sıralamasındaki satırların ve profilin hemen silinir. Kullanıcı adın telefonunda kalır; düello ve turnuvada kullanılmaya devam eder, yeniden katılırsan tabloya yine bu adla girersin (ad o arada başkası tarafından alınmadıysa). Yalnızca cihaz özetinin hangi günler için puan gönderdiği bilgisi, adınla bağlantısız olarak en fazla 3 gün kalır; böylece aynı gün yeniden katılıp puan gönderilemez. Uygulamayı kaldırmışsan yeniden kurup tabloya katıldığında hesabın geri gelir, oradan ayrılabilirsin; istersen silinmesini aşağıdaki iletişim adresinden de isteyebilirsin.
{: .callout}

## Düello ve turnuva
Düello (bilgi ya da matematik düellosu; arkadaşınla ya da rastgele bir rakiple) ya da turnuva (3–8 kişilik oda) oynadığında, aynı sunucudaki odaya şunlar gönderilir: seçtiğin **kullanıcı adın**, tasarladıysan **maskotunun görünümü** (seçtiğin saç, gözlük, şapka gibi özellikleri anlatan kısa bir kod), uygulamadaki soru sayısı ve kilitlediğin **aralıklar**. Hesap ya da kimlik gerekmez. Maskotun rakiplerine kendi tasarladığın hâliyle gösterilir.

Rakip ararken de yalnızca kullanıcı adın ve soru sayısı gider. Adın ve aralıkların yalnızca o odadaki oyunculara gösterilir: düelloda rakibine, turnuvada odadaki herkese.

Bağlantın koparsa kaldığın yerden devam edebilmen için oda sana rastgele, tek kullanımlık bir **geri dönüş anahtarı** verir; bu anahtar yalnızca o odada ve oyun sürerken işe yarar. Uygulamayı kapatırsan geri dönebilmen için oda kodu ve bu anahtar telefonunda, yalnızca dönüş süresi bitene kadar saklanır. Bağlantının hâlâ açık olduğunu anlamak için uygulama birkaç saniyede bir odaya içeriksiz bir sinyal gönderir. Turnuvada kurucunun odadan çıkardığı oyuncunun adı, aynı odaya yeniden girmesin diye oda açık kaldıkça tutulur.

Düello bittiğinde ikiniz de isterseniz aynı odada **rövanş** oynanır; bunun için yeni bir şey gönderilmez, yalnızca "rövanş istiyorum" ya da "istemiyorum" bilgisi rakibine iletilir. Maç sırasında bir **hazır tepki** (8 sabit yüz ya da kısa mesajdan biri; yazı yazılamaz) seçersen, yalnızca seçtiğin tepkinin kimliği odadaki diğer oyunculara iletilir ve saklanmaz. Matematik düellosunun soruları cihazlarda ve sunucuda hesapla üretilir; aynı veriler (adın ve aralıkların) kullanılır.

Oda bittikten (ya da boş kaldıktan) en geç birkaç dakika sonra sunucudan tamamen silinir. Düello ya da turnuva verisi, aşağıdaki aylık sıralama dışında saklanmaz. Yalnızca günde kaç oda açıldığı ve kaç kez rakip arandığı, kimseyle ilişkilendirilemeyen toplam sayılar olarak (mağazaya göre) tutulur. Oynamazsan hiçbir şey gönderilmez.

Odaların kötüye kullanılmasını (örneğin binlerce oda açılmasını) önlemek için oda açma ve odaya bağlanma istekleri IP adresi başına dakikalık bir sınırla sayılır. Bu sayımı Cloudflare kısa süreliğine yapar; IP adresini biz saklamayız.

## Aylık düello sıralaması (isteğe bağlı)
Günün liderleri tablosuna katıldıysan, **rastgele bir rakiple** oynadığın düellolar aylık sıralamaya sayılır (rakibin de katılmışsa). Bunun için uygulama, rakip bulunduğunda odaya tablodaki rastgele kimliğini ve gizli anahtarını da gönderir; sunucu anahtarı, saklı özetiyle karşılaştırıp hesabın senin olduğunu doğrular. Aynı odada oynanan rövanşlar da sayılır. Arkadaşınla oda koduyla oynadığın düellolar sayılmaz, onlarda bu bilgiler gönderilmez.

Her ay ve düello türü (bilgi, matematik) için hesabına bağlı olarak şunlar saklanır: **sıralama puanın**, oynadığın, kazandığın ve berabere bitirdiğin düello sayısı, maç puanlarının toplamı (ortalama için), isabet ve cevap sayın, maskotunun görünümü ve son güncelleme zamanı. Tek tek maçlar, rakiplerin ve aralıkların saklanmaz.

Kullanıcı adın, maskotun ve bu sayılar o ayın sıralamasında diğer oyunculara görünür. Ayı bir tabloda ilk üçte bitirirsen adın, maskotun ve sıralama puanın sonraki ay boyunca Arşiv sekmesinde de görünür. Ay bitince biten ayın tablosu ve sana ait özet kart bir kez gösterilir; kartı istersen telefonuna kaydeder ya da paylaşırsın (bu yalnızca telefonunda olur). Sunucu içinde bulunulan yılın aylarını (Yılın Enleri'ni belirlemek için) ve bir önceki ayı tutar; daha eski aylar otomatik silinir. Uygulamada yalnızca bu ay ve bir önceki ay görünür. **Tablodan ayrıldığında** sıralama verilerin de hemen silinir.

## Yılın Enleri (isteğe bağlı)
Günün liderleri tablosuna katıldıysan, her yıl 1 Ocak'ta biten yılın günlük puanlarından ve sıralamaya sayılan düellolarından sekiz dalda birer oyuncu seçilir (en çok düello kazanan, en çok gün birinci olan gibi). Bunun için senden yeni bir şey istenmez. Bir dalı kazanırsan **kullanıcı adın, maskotun ve o daldaki sayın** (örneğin galibiyet sayın) uygulamayı kullanan herkese gösterilir ve madalyan sonraki yıllarda da görünür kalır. Madalyaların telefonunda da saklanır. **Tablodan ayrıldığında** sunucudaki ve telefonundaki madalyaların hemen silinir.

## Oyuncu profili (isteğe bağlı)
Günün liderleri tablosuna katıldıysan, tabloda adına dokunan herkes profilini açabilir. Profilinde şunlar görünür:
- **kullanıcı adın, maskotun, Yılın Enleri madalyaların ve kaç günü birinci bitirdiğin** (sunucuda zaten bulunan bilgiler),
- **rozetlerin ve özet istatistiklerin:** oynadığın gün sayısı, en uzun serin, ortalama ve en iyi günlük puanın, cevap ve isabet sayın, oynadığın ve kazandığın düello sayısı, kazandığın turnuva sayısı.

Rozetlerin ve bu sayılar telefonunda tutulduğu için, değiştikçe uygulama tarafından sunucuya gönderilir ve hesabına bağlı olarak saklanır; sunucuda yalnızca son hâlleri durur. Hangi soruya ne cevap verdiğin profil için gönderilmez ve kimseye gösterilmez (ilerleme yedeğini açtıysan son cevapların yalnızca yedeğinde bulunur). Tabloya bu özellikten önce katıldıysan uygulama sana önce sorar; sen seçim yapana kadar rozetlerin ve istatistiklerin gönderilmez.

**Profilini gizlemek için:** Ana ekranda maskotuna dokun → Profilimi gizle. Gizlediğinde diğer oyuncular profilinde yalnızca adını, maskotunu ve profilinin gizli olduğunu görür; sunucudaki rozetlerin ve istatistiklerin hemen silinir, yenileri gönderilmez. Günün tablosu, aylık sıralama, Arşiv ve Yılın Enleri listelerindeki satırların görünmeye devam eder. **Tablodan ayrıldığında** profilin tamamen silinir.

Profillerin toplu olarak kopyalanmasını önlemek için profil açma istekleri de IP adresi başına dakikalık bir sınırla sayılır. Bu sayımı Cloudflare kısa süreliğine yapar; IP adresini biz saklamayız.

## İlerleme yedeği ve telefon değiştirme (isteğe bağlı)
Bu bölüm, yedek özelliği bulunan uygulama sürümleri için geçerlidir. Yedek sen açmadan başlamaz. Uygulama bir kez "İlerlemeni yedekleyelim mi?" diye sorar; sonradan Ayarlar → Yedek ve taşıma bölümünden açabilirsin. Amacı, telefonun değiştiğinde ya da kaybolduğunda ilerlemeni geri verebilmektir. E-posta, telefon numarası ya da giriş istenmez.

Açtığında şunlar Cloudflare üzerinde çalışan sunucumuza gönderilir ve saklanır; ilerlemen değiştikçe yenilenir ve sunucuda yalnızca son hâli durur:
- **Oyun ilerlemen:** oynadığın günler ve o günlerin sonuçları, serin ve korumaların, rozetlerin, maskot parçaların, etkinlik setlerin, cevap ve isabet sayıların, gördüğün soruların listesi, **son 500 cevabın** (hangi soruya ne dediğin), düello ve turnuva sayıların.
- **Adın, maskotun, engellediğin adlar ve ayarların** (tema, ses, hatırlatma saati gibi).
- Kod girildiğinde gösterilen kısa özet (adın, serin, oynadığın gün ve rozet sayısı) ile yedeğin zamanı.
- Uygulamanın ürettiği **rastgele bir kimlik**, bir **gizli anahtar** ve 12 karakterlik **taşıma kodu**. Anahtarın ve kodun kendisi sunucuda saklanmaz, yalnızca tek yönlü özetleri saklanır.
- Yukarıda anlatılan **cihazının tek yönlü özeti** ve tabloya katıldıysan hesabınla bağı.

Yedeğin kimseye gösterilmez, puan ya da sıralama hesaplamakta kullanılmaz, satılmaz ve başka şirketlerle paylaşılmaz. Veriler sunucuya şifreli bağlantıyla (HTTPS) gider.

**Taşıma kodu:** Kodu giren kişi önce kısa özetini görür, onaylarsa ilerlemeni (tabloya katıldıysan hesabınla birlikte) kendi telefonuna taşır. Bu yüzden kodunu kimseyle paylaşma. İlerlemen aynı anda tek telefonda yaşar: taşınınca eski telefonda kapanır ve kod yenilenir. Taşımayı sen yapmadıysan eski telefonundan 7 gün içinde geri alabilirsin. Yeni telefonda daha önce açılmış bir tablo hesabı varsa o hesap ve puanları silinir; uygulama bunu onaydan önce söyler.

**Cihaz sorgusu:** İlerlemenin hangi telefonda sürdüğünü anlamak için, yedeği açtıysan ya da tabloya katıldıysan uygulama açılışta cihaz özetini sunucuya gönderir. Telefonda hiç ilerleme yoksa ya da "İlerlemem var" ekranını açarsan, o cihazın bir yedeği olup olmadığı da aynı özetle sorulur. Yedeği olmayan bir cihaz için bu sorgudan sunucuda hiçbir şey saklanmaz.

Kötüye kullanımı önlemek için yeni yedek açılırken IP adresinin tek yönlü özeti en fazla 24 saat, taşımaların zamanı en fazla 30 gün saklanır. IP adresinin kendisi saklanmaz.

**Yedeği silmek için:** Ayarlar → Yedek ve taşıma → Yedeği sil. Sunucudaki kopya ve kod hemen silinir, telefonundaki ilerlemen kalır. Tablodan ayrılmak yedeği silmez, ikisi ayrıdır. 24 ay boyunca hiç kullanılmayan yedek kendiliğinden silinir.
{: .callout}

## Bildirme ve engelleme
Tabloda, düelloda ya da turnuvada gördüğün başka bir oyuncunun adına dokunarak onu **bildirebilir** ya da **engelleyebilirsin** (tabloda profili açılır, bu seçenekler sağ üstteki menüdedir).

- **Bildir:** Sunucuya yalnızca bildirilen ad, nerede görüldüğü (tablo, düello, turnuva) ve uygulamanın mağazası ile sürümü gider. Aynı kişinin aynı adı iki kez saymaması için IP adresinin tek yönlü özeti en fazla 30 gün saklanır; IP adresinin kendisi saklanmaz, senin adın gönderilmez. Birkaç farklı kişinin bildirdiği bir ad, geliştirici inceleyene kadar tabloda gizlenir. Uygunsuz bulunan ad kaldırılır ve tabloda, düelloda ve turnuvada bir daha kullanılamaz.
- **Bu soruda hata var:** Bir cevabın altındaki bu düğmeyle bir soruyu bildirirsen sunucuya yalnızca sorunun kimliği, seçtiğin neden (dört hazır seçenekten biri) ve uygulamanın mağazası ile sürümü gider. Aynı kişinin aynı soruyu iki kez saymaması için IP adresinin tek yönlü özeti en fazla 30 gün saklanır; adın ve cevabın gönderilmez.
- **Kötüye kullanım:** Sürekli asılsız bildirim gönderen bir kaynağın bildirimleri yok sayılabilir. Bunun için o tek yönlü özet, bu karar kaldırılana kadar saklanır.
- **Engelle:** Yalnızca telefonunda tutulur; engellediğin ad sana "Engellenen oyuncu" olarak gösterilir. Ayarlar → Engellenen oyuncular'dan engeli kaldırabilirsin.

## Reklamlar (yalnızca Android)
Android sürümünde reklam vardır. Reklamları **Google AdMob** gösterir. Reklamlar günün setinde, düelloda ve turnuvada hiç çıkmaz:
- "Bir tur at" ya da matematik turları arasında, yeni bir tura geçerken ara sıra tam ekran bir reklam çıkar. Bu reklam en fazla 3 turda bir, en az 5 dakika arayla ve günde en fazla 6 kez gösterilir. Uygulamayı ilk açtığın gün hiç gösterilmez.
- Gün ve tur özeti ekranlarının altında küçük bir reklam şeridi (banner) bulunur.

Reklam gösterebilmek için Google'ın uygulamaya eklenmiş yazılımı, cihazından şu bilgileri doğrudan Google'a gönderir: **reklam kimliği** (Android'in reklamlar için verdiği, Android ayarlarından sıfırlayabileceğin ya da silebileceğin kimlik), **IP adresi**, cihaz ve uygulama bilgileri (model, işletim sistemi sürümü, dil) ve reklamlarla etkileşimin (reklamın gösterilmesi, reklama dokunma). Google bu bilgileri reklam göstermek, reklamları ölçmek ve kötüye kullanımı önlemek için kullanır. Bu bilgiler bize gelmez. Biz AdMob'dan yalnızca kimseyle ilişkilendirilemeyen toplam sayıları (kaç reklam gösterildi, ne kadar gelir oluştu) görürüz.

**İzin:** Avrupa Ekonomik Alanı'nda, İngiltere'de ve İsviçre'de Google'ın izin penceresi uygulamayı ilk açtığında bir kez çıkar. Burada kişiselleştirilmiş reklama izin verebilir ya da reddedebilirsin. Kararını sonradan Ayarlar → Reklam gizlilik seçenekleri'nden değiştirebilirsin. Bu ülkelerin dışında Google, reklamları cihazındaki reklam ayarlarına göre kişiselleştirebilir. Kişiselleştirilmiş reklamı Android ayarlarında Gizlilik → Reklamlar bölümünden kapatabilir ya da reklam kimliğini silebilirsin. Uygulama, reklamların içeriğini genel izleyiciye uygun reklamlarla (en fazla "ebeveyn rehberliği" düzeyi) sınırlar.

Google'ın bu verileri nasıl kullandığını [Google'ın iş ortaklarının sitelerini ya da uygulamalarını kullandığınızda Google'ın verileri nasıl kullandığı](https://policies.google.com/technologies/partner-sites) ve [Google Gizlilik Politikası](https://policies.google.com/privacy) sayfalarında okuyabilirsin.

## Telefonunda kalanlar
Son 500 cevabın ("Cevapların" ekranı için), seri korumanın durumu, matematik modundaki cevapların ayrı bir kalibrasyon olarak, tanıtımı görüp görmediğin bilgisi, engellediğin adlar, ayarların (hatırlatma saatin dahil) ve tam ekran reklamların ne zaman gösterildiği (sıklık sınırı için) ilerleme yedeğini açmadıysan yalnızca telefonunda saklanır. Tam ekran reklam kayıtları yedeğe de girmez. Rozetlerin, oyun istatistiklerin, oynadığın düello ve turnuva sayısı da tabloya katılmadıysan ya da profilini gizlediysen, yedeği de açmadıysan telefonundan çıkmaz (bkz. Oyuncu profili).

**Günün soruları hatırlatması:** Günün setini bitirmediysen günde bir kez gelen bildirimi telefonunun kendisi kurar. Bunun için sunucuya hiçbir şey gönderilmez. Saatini Ayarlar'dan değiştirebilir ya da kapatabilirsin.

## Web sitesi
[kabaca.app](https://kabaca.app) oyunu tanıtan statik bir sayfadır: çerez, analiz ya da takip aracı kullanmaz, form içermez. Seçtiğin dil (TR / EN) yalnızca tarayıcında hatırlanır. Sayfayı Cloudflare sunar; bağlantı bilgileri için yukarıdaki Cloudflare politikası geçerlidir.

## Paylaşım
"Paylaş" düğmesine bastığında skor kartın, senin seçtiğin uygulamaya (örneğin bir mesajlaşma uygulamasına) telefonunun paylaşım penceresi üzerinden gönderilir. Bu yalnızca sen istediğinde olur ve içerik yalnızca skorun, kısa bir davet cümlesi ve kabaca.app bağlantısıdır.

## Verilerin silinmesi
Cihazındaki tüm oyun verilerini (kullanıcı adın dahil) silmek için uygulamayı kaldırman ya da Android ayarlarından uygulamanın verilerini temizlemen yeterlidir. iPhone'da cihaz özetinin kaynağı olan rastgele kimlik, uygulama kaldırılsa da anahtar zincirinde kalır; yalnızca o cihazda tabloya katıldığında ya da yedeği açtığında kullanılır, tek başına seninle ilişkilendirilemez. Liderlik tablosuna katıldıysan, önce Ayarlar → Liderlik tablosu → Tablodan ayrıl ile sunucudaki verini sil. İlerleme yedeğini açtıysan onu da Ayarlar → Yedek ve taşıma → Yedeği sil ile sil; uygulamayı kaldırmak yedeği silmez.

## Çocuklar
Uygulama hiçbir yaş grubundan kişisel veri istemez ve çocuklara yönelik değildir. Kullanıcı adı seçerken gerçek adını kullanmamanı öneririz. Android'deki reklamlar yukarıda anlatıldığı gibi Google tarafından gösterilir.

## Veri kaynakları
Soruların cevapları açık lisanslı kaynaklardan gelir. Kaynakların ve lisanslarının listesi:
[Veri kaynakları ve lisanslar](attributions.md). Aynı liste uygulamada Ayarlar → Veri kaynakları ve
lisanslar ekranında da yer alır.

## Değişiklikler
Bu politika değişirse güncel hâli bu sayfada yayınlanır.

## İletişim
Soru ve önerilerin için: [github.com/YerdemA/aralik/issues](https://github.com/YerdemA/aralik/issues)
