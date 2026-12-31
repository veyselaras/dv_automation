# Kurulum ve kullanım (Türkçe)

Bu klasör (`tr/`) sadece senin için: ekran mesajlarının Türkçesi, rehber, günlük liste, sabah özeti (`ozet.txt`). Kanıt sayılan hiçbir dosya buna bağlı değildir. SVN'e koymak zorunda değilsin (bölüm 7).

## 1. Kurulum (VM'de)

```bash
git clone https://github.com/veyselaras/dv_automation ~/dv_automation
bash ~/dv_automation/selftest/run.sh       # script'ler bu makinede çalışıyor mu. Sonda "0 FAILED" görmelisin, gerçek projeye dokunmaz
cd /proje/yolu                             # projenin en üst klasörü: tasarım da testler de içinde
bash ~/dv_automation/tools/setup.sh .      # projeye kurar, sonra ayarları tek tek sorar. Çoğunda Enter yeter, sonda PROVA TAMAM görmelisin
```

`setup.sh` dört şey sorar: model sunucusu (bu makinedeki OpenCode ayarından kendisi bulur), tasarım ve testbench klasörleri (tasarım AI'a kapanır, **listeyi okumadan Enter'a basma**), testi başlattığın klasör ile komut, son olarak bir deneme derlemesi. Cevapları `opencode.json` ve `settings.sh` dosyalarına yazar. İstediğin zaman yeniden çalıştırabilirsin, eski cevapların hazır gelir. Klasör yazmadan başlatırsan bulduğu projeleri listeler, numarasını seçersin.

**Testlerinin çalıştığı terminalde başlat** (projeyi çeken komuttan sonra). Makefile'ın istediği bir değişken ya da komut o terminalde yoksa prova adını söyler, eksik dosyaların klasörünü sorar (örneğin VIP'lerin durduğu yer). Klasörü yazarsın; yolları hazır tanımlayan bir dosya varsa (başka projedeki `include.mk` gibi) kopyasını kullanır, kalanları kendisi bulup `paths.mk` dosyasına yazar. Sonradan aynısı: `tools/setup.sh --paths <klasör>`. Prova bir kez geçince terminalin değişkenleri `.dv_env` dosyasında saklanır, sonra başka terminalde, gece ve OpenChamber'da da derlenir. Bu dosyayı ve `paths.mk` dosyasını SVN'e koyma, senin makinene özeller.

Komutlar penceresiz çalışır: Questa'nın penceresini açan bir hedef (`sim_debug` gibi) gece birinin kapatmasını beklerdi. `setup.sh` Makefile'daki hedeflerin ne yaptığına bakar, sadece derleyeni ve penceresiz koşanı kendisi önerir.

Sanal makinede çalışıyorsan ana bilgisayarın diskine de bak: VM'in disk dosyası orada büyür, o disk dolunca VM durur ve açık dosyalar bozulabilir. En az 20 GB boş yer bırak. Script'ler VM'in kendi diskinde 2 GB'tan az yer kalınca durur (`settings.sh`: `MIN_FREE_MB`), ana bilgisayarın diskini göremezler.

Sonra:

```bash
# OpenCode'da: /find-settings        kalan ayarları Makefile'dan bulur (log'un yeri, dalga dosyası, VIP klasörü...)
tools/setup.sh --apply               # bulduklarını tek tek gösterir, evet dediğini yazar
tools/vip.sh index                   # VIP_DIRS doluysa bir kez: VIP dokümanlarını model için aranabilir yapar (bölüm 3)
```

Güncelleme: `cd ~/dv_automation && git pull`, sonra projede yine `bash ~/dv_automation/tools/setup.sh .`. Değiştirmediğin dosyalar yenilenir, senin değiştirdiğin dosya kalır (yenisi yanına `.new` diye konur), ayarların kalır. VM'e dosyaları tek tek taşıyabiliyorsan `dist/dv_update.sh` yeter: değişen her şey tek dosyada. Ev klasörüne koy, `bash ~/dv_update.sh /proje/yolu` yaz. Makinede hiç kurulum yoksa aynısını `dist/dv_install.sh` ile yap, onda bütün dosyalar var.

Rocky Linux ya da RHEL: eksik olabilecek paketler için `sudo dnf install subversion tmux unzip poppler-utils`. Gerisi temel kurulumda var.

OpenCode V2 gerekir (`opencode --version`). V1 bu izin dosyalarını yok sayar, script'ler V1'de başlamaz.
`opencode.json` içinde dış modelleri ve paylaşımı kapatan satırları silme: onlar yoksa script'ler modele hiçbir şey göndermez. Sunucunun adresi iç ağ adresi değilse (10.x, 172.16-31.x, 192.168.x) `setup.sh` sorar, evet dersen adını `settings.sh` içinde `MODEL_HOST` satırına yazar.

### OpenChamber kullanıyorsan

OpenChamber, OpenCode'un tarayıcıdaki arayüzü. Projedeki komutları, rolleri ve izinleri aynen kullanır. Bir kez ayarla:

1. Settings > About: OpenCode sürümü 2.x olmalı. OpenChamber kendi içindeki OpenCode'u kullanabilir, terminaldeki `opencode --version` onu göstermez.
2. Settings > General > OpenChamber Tools: hepsini kapat. Açıkken her istekte modele yaklaşık 5.700 karakter fazladan talimat gidiyor.
3. `OPENCHAMBER_ENTERPRISE_MODE=1 openchamber` diye başlat: tünel, relay ve ağdan erişim kapanır.
4. `opencode.json` içinde `"default_agent": "drafter"` olsun (örnek dosyada var). Yoksa komutsuz yazdığın mesaj, RTL'i okuyup her dosyayı değiştirebilen `build` rolüne gider.

Sohbeti her zaman projenin içinde aç: proje seçilmeyen sohbette projenin `opencode.json` dosyası geçerli değildir. Onay, kabul, ret ve kilit komutlarını terminalde sen ver, script'ler bunları modelin kabuğunda çalıştırmaz. Sunucu ortak bir hesapla çalışıyorsa kendi terminalini kullan, yoksa kayda o hesabın adı geçer.

## 2. Testbench'e bağlama (bir kez)

1. `tb/dv_common/dv_common_pkg.sv` derleme listene girer. Adres ve veri genişliğini, `bus_err_e` değerlerini projene göre değiştir. Derleme satırında `-timescale` yoksa ekle (ör. `-timescale 1ns/1ps`): pakette zaman birimi yazılı, sizinkilerde yazılı değilse simülatör uyarı ya da hata verebilir.
2. `generated_base_test.template.svh` ve `generated_test_pkg.template.sv` dosyalarını `.template` olmadan kopyala, TODO'ları doldur (`/write-wrapper`).
3. `+incdir`: `tb/dv_common`, `tests`, `prompt`. `prompt/constants.svh` dosyasını register dokümanından çıkar (`/reg-map`).
4. `prompt/tasks.svh` içinden, projende yazılmamış primitifi kullanan satırları sil. Kendi örneklerini koyunca `tests/examples/` altındaki üç dosyayı da sil, uydurma projeye aitler.
5. Derleme çıktısı (`work`) paylaşımlı klasörde değil, VM'in kendi diskinde olsun. Şu an nerede olduğunu `/find-settings` söyler.
6. Paket gönderen arayüzler: `tools/scan_vip.sh <vip klasörü> <mevcut subscriber>` VIP'nin alanlarını ve zaman fonksiyonlarını listeler. Sonra ya `/adapt-subscriber` (mevcut kod kalır, eksikleri kapanır) ya da `/write-adapter` ve `/write-subscriber` (yeni subscriber).
7. Mevcut checker'larının log'unda hangi requirement'ı kontrol ettiği yazmıyorsa: OpenCode'da `/add-req-ids <dosya>`, sonra terminalde `tools/req_ids.sh <dosya>`. Model sadece "bu mesaj hangi requirement'ın" listesini çıkarır, listeyi sen onaylarsın, mesajları script değiştirir: `` `uvm_error(get_full_name(), ...) `` satırı `[REQ-...] FAIL ...` diye basmaya başlar, geçen kontroller sayılır. Koşul, limit ve beklenen değer aynen kalır. Bir kez de kendi base test'inin `report_phase`'ine `dv_common_pkg::dv_counter::report();` satırını ekle: her requirement'ın sayıları log'un sonuna yazılır.
8. Mevcut testbench'inde Türkçe mesaj ve yorum var mı: `tools/lang_check.sh tb tests`. Bulduklarını çevir, log'a onlar da basıyor.
9. Bitince kilitle: `tools/lock.sh common "review <no>" tb/dv_common/*.sv* <base test>`

## 3. VIP dokümanları

Model VIP'yi bilmez. Dokümanların, kaynakların ve örneklerin yerini bir kez söylersin, gerisini kendi arar:

1. `settings.sh` içinde `VIP_DIRS`: klasörler, aralarında boşlukla. Bütün VIP kurulumunu veriyorsan `VIP_ONLY` satırına protokolleri yaz (ör. `axi4 uart common`), yoksa kullanmadığın protokoller de aramaya karışır.
2. `tools/install.sh --permissions`: model bu klasörleri sormadan okuyabilir. RTL yine kapalıdır, `VIP_DIRS` içine RTL yazarsan script'ler durur.
3. `tools/vip.sh index`: HTML, PDF ve metin dokümanlarını `vip_text/` altına metin olarak yazar, kaynaklardaki isimleri listeler. Bir bilgi hem HTML'de hem PDF'te varsa aramada HTML önce gelir. VIP sürümü değişince yeniden çalıştır, sadece değişeni işler.
4. OpenCode'da `/vip <soru>`. `/write-wrapper`, `/write-adapter` ve diğer taslak komutları gerektiğinde kendileri arar.

HTML için bir şey kurman gerekmez, PDF için `pdftotext` gerekir (paketin adı `poppler-utils`). Taranmış PDF ve içeriği tarayıcıda JavaScript ile yüklenen HTML okunamaz, script adını söyler. `vip_text/` firma dokümanının kopyasıdır: SVN'e ve dışarı koyma.

## 4. Kütüphane: tekrar eden arayüzler

Model iki oturum arasında hiçbir şey hatırlamaz. Hafıza, bütün projelerinin gördüğü ortak bir klasör; karşılaştırmayı script yapar.

1. `settings.sh` içinde `LIBRARY`: ortak klasör (ör. `/ortak/dv_library`), `PROJECT`: bu projenin adı. Boş bırakırsan her proje sıfırdan başlar.
2. Eski projeleri bir kez tanıt, böylece versiyonlar ilk günden bilinir. RS ve VP'nin CSV'si yeter, paketi oraya kurman gerekmez:
   `tools/library.sh import PROJE_A eski/rs.csv "<ID sütunu>" "<metin sütunu>" eski/vp.csv "<test sütunu>" "<requirement sütunu>" eski/tb/tests`
   VP ve test klasörü isteğe bağlı. Orada ID'lerin biçimi farklıysa başına `OLD_REQ_PATTERN='...'` yaz.
3. `tools/library.sh` hangi arayüzün kaç versiyonu olduğunu, `tools/library.sh show i2c` aralarındaki farkı gösterir. `rename i2c_2 i2c_smbus` ile kendi adını ver, `keep i2c_smbus eski/tb/i2c_subscriber.svh` ile o versiyonun subscriber'ını da sakla: `/write-subscriber` onu şablon alır.

Sonrası kendiliğinden olur: `accept.sh` kabul ettiğin her testi isteriyle birlikte saklar, `split_reqs.sh` yeni RS'i okuyunca hangi versiyon olduğunu ve farkları yazar.

| Yeni ister | Ne olur |
| --- | --- |
| Aynı metin | En az 2 başka yerde kabul edildiyse ve çevresindeki tanımlar da aynıysa test case ve test modele sorulmadan kütüphaneden gelir (sayı: `LIBRARY_APPLY`). Değilse model onları şablon alır |
| Değerleri farklı | Model kabul edilmiş testi şablon alır, farkları liste halinde görür. Eski projeden kalan değer uyarı verir |
| Benzer | Aynısı, anlamı ters çevirebilecek kelimeler de işaretlenir |
| `NEW` | Benzeri yok, model kendi yolunu dener. Koda `// Library   : NEW, not like any requirement seen before` yazılır, modelin kendi seçtiği yerlerde `// OWN SOLUTION: ...` olur. Taslakta, inceleme paketinde ve sabah özetinde de görürsün |

Onay, derleme, koşu ve inceleme dördünde de aynıdır. Kütüphanede birden çok projenin ister metni ve testi yan yana durur: verisi karışmaması gereken projelere ayrı klasör ver. Kayıtlarda testin geldiği projenin adı geçer: `PROJECT` satırına başka projenin kaydında görünebilecek bir ad yaz. Klasörü yedekle, dışarı koyma.

## 5. Teknikler: AI'ın hafızası

Teknik, ekibinizin tekrar tekrar kullandığı bir yoldur. Örnek: subscriber paketin son verisini görünce interface'teki `uart_end` sinyalini 1 yapar, test bunu bekler. Bir kez öğretirsin, sonra her oturumda bilir:

1. OpenCode'da kendi cümlenle anlat (Türkçe olabilir), kullanıldığı dosyaları ekle:
   `/learn uart'ta paketin son verisi gelince subscriber'da uart_end'i 1 yapıyoruz, test bunu bekliyor tb/uart_subscriber.svh tests/uart_basic.svh`
   Model kodu okur, o arayüze özel olanı ayırır ve kartı yazar: ne zaman gerekir, nasıl çalışır, hangi yere hangi kod girer, tuzakları neler.
2. Terminalde `tools/technique.sh approve <isim>`: kartı okur, `e` dersin. Onaylamadığın hiçbir şey kullanılmaz.
3. Gereken task'lar bu projede yoksa OpenCode'da `/use-technique <isim> <arayüz>`: eksik parçaları taslak yazar, sen yerine koyup kilitlersin.

Sonrasında bir şey yapman gerekmez:

- AI her oturumda hangi tekniğin hangi durum için olduğunu görür, uyanı açıp uygular. `/tc` onu test case'in `technique` alanına yazar; onaylarken görürsün, elle de yazabilirsin.
- Testin başında `// Technique : <isim>` durur. İnceleme paketi tekniği kimin onayladığını yazar, test onu gerçekten kullanmıyorsa uyarır.
- Kabul ve ret sonuçları karta eklenir: bir testte yapılan hata sonraki teste baştan söylenir.
- Model tekrar edecek başka bir yol görürse kendisi de kart yazar. Bekleyenleri sabah özeti ve `tools/technique.sh` gösterir.

Eski testlerinden topluca çıkarmak için `/scan-old`: en önemli 3 tekniğin kartını da yazar. `LIBRARY` doluysa teknikler bütün projelerinde ortaktır. Teknik yolu gösterir, değer vermez: limit ve beklenen sonuç yine requirement'tan gelir.

## 6. Hangi dosya ne yapar

| Dosya | Ne yapar |
| --- | --- |
| `approve.sh <tc>` | Requirement ile beklenen sonucu gösterir, onayını alır |
| `nightly.sh` | Onaylı test case'leri AI'a yazdırır, denetler, derler, 3 seed koşar. `--rerun <tc>` AI'sız yeniden ölçer, `--dry-run` ön kontrol |
| `check.sh <dosya>` | Yasak yapıları ve İngilizce olmayan metni bulur. `compile.sh`: derler, sadece hata satırlarını basar |
| `packet.sh <tc>` | İnceleme paketini çıkarır (nightly.sh kendisi çağırır) |
| `accept.sh <tc> [dk]`, `reject.sh <tc> <kod> "..." [dk]` | Kararını kaydeder. Açıklamayı İngilizce yaz, kayda giriyor |
| `tools/split_reqs.sh <rs.csv>` | RS'i okur: her requirement `req/<ID>.txt`, bütün satırlar (arayüz ve register tanımları da) `req/rows.tsv`. Sütun adı vermezsen ilk satırları gösterir |
| `tools/split_vp.sh <vp.csv>` | VP'yi okur, RS ile karşılaştırır: `vp/gaps.csv`. Testlerin metni `vp/<test>.txt` |
| `tools/draft.sh`, `yaml_check.sh` | RS'ten YAML. `--not-in-vp`: sadece VP'de olmayanlar, `--review-vp`: VP'deki test requirement'ını gerçekten doğruluyor mu |
| `tools/checker_test.sh "<checker>"` | Checker'ı tek başına sınar: uydurma paketleri ya da erişimleri doğrudan checker'a verir, DUT ve VIP yok. Doğru dizide susmalı, tek şeyi bozuk dizide hata vermeli. Listeyi `/test-checker` çıkarır, sen onaylarsın |
| `tools/lock.sh`, `independent.sh`, `official_run.sh` | Checker kilidi (scoreboard ve subscriber önce sınamayı geçmeli), bağımsız review kaydı, resmi koşu |
| `tools/req_log.sh` | Hangi log hangi requirement'ı kontrol etmiş: `log/req_log.csv`. `tools/req_log.sh <Req ID>` ekranda gösterir, `tools/req_log.sh <klasör>` eski regresyonunun log'larını okur |
| `tools/req_ids.sh <dosya>` | Mevcut checker'ın mesajlarına requirement ID'sini yazar (bölüm 2, madde 7) |
| `tools/triage.sh` | Kalan testleri ilk hatasına göre gruplar, `tools/triage.sh <klasör>` başka koşuların log'larını. `decide G1 rtl "..."` bulduğun sebebi saklar |
| `tools/trace.sh`, `weekly.sh` | Trace matrisi, VP'ye eklenecek satırlar (`vp/update.csv`), haftalık ölçüm |
| `tools/lang_check.sh [klasör]` | Kanıtta, testbench'te ya da log'da kalan Türkçeyi satırıyla gösterir. Argümansız: hepsi |
| `tools/vip.sh` | VIP dokümanlarını ve kaynaklarını aranabilir yapar: `index`, `find <kelime>`, `class <sınıf>`. Aynı aramayı elle sen de yapabilirsin |
| `tools/library.sh` | Projeler arası hafıza (bölüm 4): argümansız içindekiler, `show`, `compare` (`req/library.csv`), `import`, `remember`, `keep`, `rename` |
| `tools/technique.sh` | AI'ın bildiği teknikler (bölüm 5): argümansız liste ve onay bekleyenler, `approve`, `show`, `edit`, `forget` |
| `tools/scan_vip.sh` | VIP klasöründen transaction sınıflarını, zaman fonksiyonlarını ve zaman birimini çıkarır. Sadece okur |
| `tb/dv_common/base_packet_subscriber.svh` | Sabit paket: içerik, periyot, ilk paket, paket süresi. Projede sadece `setup()` yazılır |
| `tb/dv_common/packet_watchdog.svh` | Hiç gelmeyen paketi yakalar, mevcut subscriber'a da eklenir |
| `.opencode/` | 4 agent, 25 komut (hazır promptlar), `uvm-test` skill'i ve tekniklerin kopyası |
| `tr/rehber.md` | İçeride yapılacaklar sırayla, öneriler, 25 promptun metni |
| `tr/gunluk_kontrol_listesi.md` | Günlük akış, 1 sayfa |
| `prompt/tc_template.yaml` | Test case şablonu: alanlar, kim doldurur, biçim kuralları |
| `prompt/technique_template.md` | Teknik kartının biçimi ve dolu bir örnek (paketin son verisini bekleme) |
| `prompt/convert_template.sh` | Düzeni farklı CSV'yi çeviren script'in şablonu, `/csv-script` bunu kullanır |
| `prompt/example_tc.yaml`, `docs/sample_review_packet.md` | Örnek test case ve doldurulmuş inceleme paketi |

## 7. SVN

```bash
svn propset svn:ignore -F - . <<< $'build\ncode_drafts\nopencode.json\nvip_text\ntr'   # tr'yi depoya koyacaksan \ntr kısmını çıkar
svn add --depth empty log && svn propset svn:ignore '*' log    # klasör girer, içindekiler girmez
svn propset svn:ignore generated_list.svh tests                # nightly.sh sürekli yeniden yazar
svn propset svn:needs-lock '*' <kilitli checker dosyaları>     # çalışma kopyasında salt okunur olur
# günlük commit
svn add --force -q tc tests reviews req vp checker_locks.csv checker_tests
[ -f fail_decisions.csv ] && svn add --force -q fail_decisions.csv
[ -d techniques ] && svn add --force -q techniques              # LIBRARY boşsa teknikler burada durur
svn add --force -q log/accepted.csv log/independent_review.csv log/rejected.csv   # karar kayıtları
svn status | awk '/^!/ { print $2 }' | xargs -r svn rm -q
svn commit -m "tc_demo_001_01: REQ-DEMO-001 accepted"
```

Commit mesajları da kayıttır, İngilizce yaz.
`tr/` klasörünü başka bir makineye taşımazsan dil denetimi orada sadece Türkçe harfleri yakalar, kelime listesi (`tr/words.txt`) olmadan "deger", "beklenen" gibi kelimeleri kaçırır.
Resmi koşunun kanıtı `official/` altına yazılır, kendi arşiv kuralına göre sakla.
Gece koşusu için ayrı bir çalışma kopyası kullan: `nightly.sh` test listesini ve derleme klasörünü değiştirir, gündüz işinle çakışır.

## 8. Deneme projesi

`example_project/` uydurma bir zamanlayıcıdır. Gerçek projeden önce akışı bununla dene:

```bash
cp -r example_project ~/trial && bash tools/install.sh ~/trial && cd ~/trial
cp opencode.example.json opencode.json && vi opencode.json
tools/split_reqs.sh rs.csv ID Text
tools/split_vp.sh vp.csv Test Requirement      # VP'de bilerek hata var: eksik requirement, yanlış ID, eski metin
./approve.sh tc_demo_001_01 && ./nightly.sh
```

`tc_demo_001_02` bilerek hatalıdır: fail analizi ve ret akışını denemek için. `REQ-DEMO-005` bilerek belirsizdir: `/req-review` için.
`tc_demo_003_01`, `tc_demo_004_01` ve `tc_demo_006_01` checker bekler:

```bash
tools/lock.sh "sva a_irq" "trial" tb/demo_sva.sv
tools/checker_test.sh "scoreboard timer_sb"      # liste hazır: oku, onayla, checker tek başına sınanır
tools/checker_test.sh "subscriber status_sub"
tools/lock.sh "scoreboard timer_sb" "trial" tb/demo_env.svh
tools/lock.sh "subscriber status_sub" "trial" tb/demo_env.svh
```

## 9. Ne denendi, ne denenmedi

| Denendi | Denenmedi |
| --- | --- |
| Script'ler: sahte log ve sahte modelle 437 kontrol (bash 4.4, 5.1 ve 5.2; gawk 4.1, 5.1 ve 5.2, mawk, busybox awk). Rocky Linux 8 ve 9 yaşındaki grep, sed, find ve coreutils ile de aynı sonuç | Senin Makefile'ın, Questa 2020.1 ve 2025, gerçek Questa log'u |
| CSV okuma: 144 uydurma dosya Python'un okuyucusuyla karşılaştırıldı; 68 farklı ID yazımı (aralık, kısaltma, yazım hatası); 3000 requirement ve 6000 VP satırı | Senin RS ve VP dosyaların |
| SV dosyaları ve örnek testler: UVM 2020 ile gerçek simülasyon (Verilator), UVM 1.1d ve 1.2 ile hatasız derleme (slang) | QVIP bağlantısı, bash 4.2 ve 4.3, Rocky Linux'un kendisi |
| Checker sınaması, gerçek simülasyonla: örnek projenin scoreboard'u ve subscriber'ı 8 durumun 8'ini geçti. Bilerek bozduğum üç subscriber kaldı (üst limit geniş; maskelenmiş byte ve unutulmuş süre; yanlış sabit) | QVIP'nin kendi transaction'ını alan checker |
| Mevcut checker'a Req ID ekleme (`req_ids.sh`): iki açık kaynak UVM testbench'inin 1.062 dosyasında 3.919 mesaj, gerçek bir ayrıştırıcıyla karşılaştırma: mesajlar ve sayaç dışında kod aynı kaldı. 35 mesajlık, farklı yazım biçimlerinden oluşan bir sınıf 625 girdi kombinasyonuyla simüle edildi: hatalar ve çalışan satırlar aynı | Senin checker'ların |
| Fail gruplama: 880'er sebepli iki uydurma set, etiketsiz mesajlar. Hiçbir grupta iki farklı sebep çıkmadı. Script'ten sonra yazdığım sette 34 sebep önce birden çok gruba bölündü, düzeltince hiçbiri | Senin regresyon log'ların |
| Paket subscriber'ı: 29 durum (geç, erken, bozuk, eksik, fazla, hiç gelmeyen, reset ortasında, yanlış zaman birimi...) | Uzun periyotlu gerçek trafik |
| `vip.sh`: UVM 1.2'nin HTML referansına 25 soru (24'ünde doğru sayfa ilk üçte), 3 PDF kılavuz (140 sayfa), uydurma bir kılavuzun 9 farklı HTML düzeni (kayıp cümle yok, 108 aramanın hepsinde doğru sayfa ilk sırada), Doxygen ve Javadoc sınıf referansları | QVIP'nin gerçek dokümanları |
| Kütüphane: geliştirirken kullanmadığım 37 uydurma isterin 34'ünü doğru sınıfa koydu (kalan 3'ü benzerdi, yeni dedi); tek işareti, değeri ya da kelimesi farklı 25 çiftin hiçbirine yanlışlıkla aynı demedi; 500 ister, 2000 metne karşı 4-26 saniye. Üç proje art arda gerçek simülasyonla: üçüncünün testleri modele sorulmadan kütüphaneden geldi ve geçti | Senin projelerinin gerçek isterleri |
| Teknikler: paketin son verisini bekleme tekniği gerçek simülasyonda (6 bekleyişin 6'sı son byte ile aynı anda bitti, paketin ortasında reset olsa da; hiç gelmeyen paket hata verdi). Bu teknikle iki test, test case'ten kabule kadar: gerçek OpenCode 2.6.7, elle yazılmış model cevabı, gerçek simülasyon | DeepSeek'in doğru tekniği seçmesi, senin kodundan çıkacak kartlar |
| `scan_vip.sh`: UVM kütüphanesinin 328 sınıfı üzerinde gerçek bir ayrıştırıcıyla (slang) karşılaştırma | Gerçek VIP klasörü, şifreli dosyalar |
| Agent izinleri ve komutlar: gerçek OpenCode 2.6.7, sahte model sunucusu. Tarayıcıda OpenChamber 2.12.1 ile de | DeepSeek'in bu promptlara vereceği cevabın kalitesi |
| Dil denetimi: 425 bin satır açık kaynak SystemVerilog'da yanlış alarm yok | Senin projendeki register ve sinyal isimleri (Türkçe olan varsa `settings.sh` içinde `LANG_ALLOW`) |
| `VM_SSH` yolu: Linux'tan Linux'a gerçek SSH ile | `VM_SSH` yolu Windows'tan (WSL gerekir), `example_project/Makefile` içindeki Questa hedefleri |
