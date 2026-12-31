# HANDOFF
_Son güncelleme: 2026-12-26_

## Şu anki hedef
2.3.0 (32) yayında (27.12.2026, tam dağıtım).

## Son oturumda yapılanlar
- 26.12: AdMob ONAYLANDI ("Hazır"), telefonda ödüllü reklam açıldı (test cihazı: "Test Ad"). Gizlilik/hesap silme adresleri AdMob'da
  ve Play'de değişti, onaylandı (yeni: `ysafa.github.io/celestial-grid/...`). 2.1.1: kodla bölüm geri verme, küçük
  meydan okuma penceresi, günlük simgesi telefon saatiyle; 621 test. Test telefonu bu sürümde test reklamı görür
- Play'de herkese açık yorum/puan yok; testçilerin 5 yorumu (hepsi 5 yıldız) "Test geri bildirimleri"nde, gizli.
  Yeni yorum e-postaları açıldı. Testçi herkese açık yorum için testten ayrılmalı
- Üretim: 22 (2.1.0) onaylandı ve yayında (Play Store'da TR sayfa, 10+ indirme). Etiket `v2.1.0`
- AdMob: uygulama Play'e bağlandı (URL ile aranınca bulundu, paket adıyla bulunmadı). Doğrulama app-ads.txt
  bekliyor: `YSafa/YSafa.github.io` deposu açıldı (`app-ads.txt` + kısa sayfa, https://ysafa.github.io/app-ads.txt
  yayında), Play'de web sitesi https://ysafa.github.io yapıldı
- Telefon AdMob test cihazı (reklam kimliği ekrandan okundu). Telefondaki imza SHA-1 94:62…, SHA-256 24:7B:EA:26…
  Play Oyunlar + Firebase'de kayıtlı, Google Play bağlantısı 2.1.0'da çalışıyor. App Check: son 7 günde %98 doğrulanmış,
  %2 "invalid" → henüz Enforce edilmedi. Binario Pages derlemesi GitHub 503 yüzünden düştü, yeniden çalıştırıldı
- AdMob (24.12): app-ads.txt doğrulaması GEÇTİ, uygulama incelemesi ve hesap doğrulaması sürüyor (hesap üst sınırı
  ≈ 3 Ocak). Avrupa izin mesajı yayınlandı ("İzin vermeyin" bütün ülkelerde açık). Raporda 0 istek (telefondan istek gidiyor)
- 2.1.0+22 (`dist/CelestialGrid-2.1.0.aab`): günlük butonu sunucu cevabını bekliyor; bir
  telefonda bir gün bir deneme (profil değişince kilit); günlük sıralama ilk 100 + "Yardımcısız" rozeti; zor bölüm
  banner'ı yerine ilk seferde pencere, sonra ikon; Firebase'de bölüm sıralaması (`levelBoard`, ilk 25, sadece
  adlılar; kurallar + 2 dizin yüklendi, 40/40 emülatör testi); 84 dil; 616 test
- AdMob: uygulama (mağazada listelenmiyor olarak) + "Rewarded - star dust" + "Interstitial - after win" birimleri.
  Gerçek kimlikler sadece release'te, git dışı `lib/ad_ids.dart` + `android/admob.properties`; kimlikler git
  geçmişinden de silindi (force push). Kullanıcıya `dist/celestial-grid-ids.txt` verildi (Drive'a)
- Ödeme bilgileri girildi
- Play imza anahtarı döndürülmüştü (`94:62…`): yeni OAuth istemcisi + Play Oyunlar kimlik bilgisi, yayınlandı
- Türkçe mağaza girişi incelemeye gönderildi

## Sıradaki adım
0. Test listesinin kaldırılması 27.12'de onaylandı: arkadaşlar herkese açık yorum yazabilir
4. App Check → Enforce'tan ÖNCE: Firebase proje ayarlarına telefondaki imzanın SHA-256'sını ekle (Play Integrity
   bunu ister; şu an sadece izlemede, bir şey bozulmuyor), sonra istek grafiğine bak
5. İstersen TR ekran görüntüleri (Play ürün adlarının Türkçesi tamam)
6. Kullanıcı: IBAN deneme ödemesi gelince Ödeme profili'nde tutarı gir
- Güncelleme penceresi ancak 2.3.0'dan SONRAKİ sürümde görülür; yorum penceresi 3 gün + 15 çözüm bekler
- 2.1.2 (28) bitti, etiketli. Telefonda (USB) tamam: açılış, bulut kaydı, hızlı sıralama, paylaşılan görsel. Denenmedi:
  geçiş reklamı (kullanıcının hesabı reklamsız), yorum penceresi. `in_app_review` eski Kotlin eklentisi: derleme uyarısı
- 2.1.3 (29) bitti, etiketli: sakin mod. Telefonda denenmedi, APK derlenmedi
- 2.2.0 (30) yazıldı ve derlendi (`dist/`): düello + takvim. TELEFONDA DENENMEDİ (kablo takılı değildi), deneyince `v2.2.0`
  etiketle: sakin mod, takvim, düello gönder, bağlantı oyunu açıyor mu (kapalıyken ve açıkken; `adb shell pm
  get-app-links com.ysafa.binario` → verified olmalı). GBox için ayrı çözüm yok (kullanıcı kararı)
- 2.3.0 (32) yazıldı: takımyıldız yolculuğu. Telefonda (USB, 27.12) tamam: açılış, düello + bağlantı, takvim, gökyüzü, sakin mod.
  Kullanıcı isteğiyle yıldız uçuşu yavaşladı (1,8 sn) ve istatistiğe sakin mod sayısı eklendi: hızını onaylasın
- **2.3.0 (32) 27.12'de yayına girdi.** Yeni mağaza açıklaması ve 8'er görsel (EN + TR) aynı gün incelemeye gönderildi; bitmeden
  Play Console'da başka değişiklik gönderme (baştan başlar). Kullanıcı Play'den yeniden kurdu, düello bağlantısı
  Play sürümünde de oyunu açıyor
- Dahili testteki "BEN" listesinin işareti 27.12'de kaldırıldı: hiçbir test kanalında test kullanıcısı yok
7. Fikirler: daha fazla tema, arka planda süs; bölüm sıralaması 25'ten fazla; rozet sadece ipucuna baksın
   (sunucuda hints ayrı alan gerekir)

## Denenen ve işe yaramayanlar
- GBox'ta Google Play bağlantısı çalışmıyor (kullanıcı bildirdi) → bulut kaydı yok. saskin böyle oynuyor: ilerlemesi yine
  giderse sıralamadaki bölümüne bak, `make_codes.mjs --level N` ile yeni kod ver, yeni satır gelince eskisini sil
- AdMob'da mağazada olmayan (kapalı test) uygulama aranınca bulunmaz → "listelenmiyor" ekle, sonra bağla
- AdMob GDPR mesajında Yayınla, uygulama Play'e bağlanmadan pasifti (hesap doğrulaması gerekmiyor)
- Play Oyunlar skor tablosu sadece giriş yapanlara ve sayfa başı 25 kişi → bölüm sıralaması Firestore'da
- İkinci servis kendi `signInAnonymously` yaparsa günlük servisle yarışıp ikinci anonim hesap açar
- FutureBuilder'a verilen Future, dinlenmeden hata verirse test "unhandled" der → `..ignore()`
- Play Games `DEVELOPER_ERROR`: logda "Cert SHA1" satırı imzayı yazar; o SHA-1 kimlik bilgisinde olmalı. Play
  imza anahtarını döndürdü: 2.0.0 `94:62…` ile imzalı (Console'da görünmüyor) → ayrı OAuth istemcisi + kimlik bilgisi
- Play'den kurulan sürüm (Play imzası) ile USB'li sürüm (yükleme anahtarı) üst üste kurulmaz → önce kaldır
- `flutter build` "insufficient memory" → ağır programları kapat. androidx.core 1.19 → `compileSdk = 37`
- in_app_purchase `autoConsume` teslimattan ÖNCE tüketir → `autoConsume: false`, teslimattan sonra consumePurchase
- Font testi emojiyi bulamaz → çeviri/bildirim metinlerinde emoji yok. gen-l10n `=1` + `one` birlikte uyarı verir
- `adb logcat > dosya` PowerShell'de UTF-16 → `iconv -f utf-16 -t utf-8`
- `run_in_terminal`: `$env:`, pipe, ASCII dışı karakter kabul etmez. Sandbox'ta ağ yok (git push çalışıyor)
- Bash'te `node -e` içinde ters tırnak çalışır → heredoc'la betik dosyası. `python` yok, `py` var
- Dosyalar CRLF: sed/JS ile çok satırlı değiştirme tutmayabilir → Edit aracı
- Play Console: yazmak metni ikiler → `form_input`; 10 MB'a kadar dosya (görsel) `file_upload` ile
  yüklenir (öğe kitaplığını aç → `type="file"` ara), AAB büyük → kullanıcı yükler;
  sayfa tıklamada panoya yazabiliyor (kullanıcıyı uyar). `.../main-store-listing` adresi yok → `store-listings/default/edit`
- Ekran görüntüsünde kazanma panelindeki buton tembel listede çizilmez → menüden ilerle
- `dart format lib test` ilgisiz dosyaları biçimler → sadece değişen dosyalar

## Reklam gösterim oranı
- 28.12.2026'da incelendi, kod değişmedi. Ocak ortasında tekrar bak. Rakamlar Claude'un özel notunda (ad-show-rate);
  AdMob istatistiklerini bu depoya yazma (depo herkese açık)

## Disk temizliği (kullanıcı kararı, 28.12.2026)
- `build\windows` silindi (10 GB). Kullanıcı Windows'ta denemek istemiyor, istemeden yeniden oluşturma
- Oyun tamamen bitip güncelleme atılmayacağı zaman (kullanıcı söyleyince) silinebilir: `build` (8 GB; içinde yüklenmemiş
  `build/daily` bulmacası kalmadığına bak), `.dart_tool` (4,8 GB), `%USERPROFILE%\.gradle` (8,7 GB; önce başka Android
  projesi kullanıyor mu sor). O zamana kadar DOKUNMA: güncelleme derlemesini hızlandırıyorlar

## Sonraki sürüme girecekler (kullanıcı onayladı, 31.12.2026; sürüm çıkarılacağı zaman yazılacak)
- Tam ekran reklam kazanma ekranından ÖNCE gelsin (şu an "Sonraki"/Ana menü'ye basınca geliyor). AdMob "Next" düğmesinden
  önce çıkmasını öneriyor: support.google.com/admob/answer/6201350; Play beklenmedik reklamı yasaklıyor (answer/9857753)
  - İstek: sırası gelen (3.) bölüm başlarken; yüklenen reklam 1 saat geçerli, eskidiyse yenisini iste
  - Bölüm bitince ~1 sn bitmiş tahta (dokunma kapalı), sonra reklam, sonra kazanma ekranı. "Sonraki"den sonra reklam yok
  - Hazır değilse kazanma ekranı hemen açılır, reklam sonraki bölümün sonuna kalır
  - Aynı kalır: 3 bölümde bir, ilk 10 bölüm, takımyıldız biten bölüm ve reklamsız oyuncuda yok. "2x toz" teklifi reklamdan
    sonra kalır (`watchedRewarded` kuralı anlamını yitirir)
  - Testler (`ads_test`, `economy_ui_test`, `sky_ui_test`) ve CLAUDE.md'deki reklam satırları da değişecek. Kullanıcı
    reklamsız: telefonda reklamlı bir hesapla denenmeli

## Açık sorular
- BELKİ (karar yok, sonraki güncellemelerde düşünülecek): kazanma ekranındaki "2x toz" reklamına günlük sınır. Sayı belli
  değil (15 ya da 20 konuşuldu). Yapılırsa sınıra gelince düğme gizlensin. Kullanıcı istemeden ekleme, AdMob ayarını da değiştirme
- 31.12.2026'da kontrol edildi, değişiklik gerekmedi: paylaşma (günlük + düello) 84 dilde oyuncunun dilinde (sadece düello
  web sayfası TR/EN, öteki diller İngilizce görür).
- Arka plan müziği, başarımlar; az konuşulan dillerin çevirileri anadili konuşan biri tarafından kontrol edilmedi
