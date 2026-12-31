# DV otomasyonu: içeride yapılacaklar ve hazır promptlar

30 Aralık 2026

Paket uydurma bir projede, elle yazılmış model cevaplarıyla baştan sona çalıştı; DeepSeek’in kendisiyle denenmedi. Senin projene bağlanması için şirket içinde 17 iş var. İç bilgi isteyen her işin promptu pakette OpenCode komutu olarak hazır, metinleri bu dosyanın ikinci yarısında.

## Ne ne yapar

1. `tools/split_reqs.sh`, `split_vp.sh`: RS ve VP’yi okur, aradaki farkları listeler (vp/gaps.csv)
2. `tools/draft.sh`: AI test case taslağını RS’ten yazar, VP yol gösterir
3. `approve.sh`: Beklenen sonucu requirement’la karşılaştırır, onaylarsın
4. `nightly.sh`: gece, hepsini sırayla çalıştırır
   - AI testi yazar: Sadece o test dosyasını yazabilir, RTL’i göremez
   - Script ölçer: Yasakları ve dili denetler, derler, 3 seed koşar
   - `packet.sh`: Kanıtı inceleme paketinde toplar (reviews/)
5. `accept.sh`: Paketi okur, 4 maddeyi işaretler, kabul edersin
6. `tools/independent.sh`: Testi onaylamamış başka biri inceler, kaydı tutulur
7. `tools/official_run.sh`: Bitenleri baseline’da koşar, kanıtı saklar (official/)

- Checker kilitli değilse bekler: tc/waiting_checker. Checker’ı yazar, dener, tools/lock.sh ile kilitlersin.
- Geçmezse ya da reddedersen: tc/fail, tc/not_compiled, tc/missing, tc/forbidden. /analyze-fail sebepleri sıralar, reject.sh sebebine göre AI’a ya da taslağa geri gönderir. İkinci rette testi elle yazarsın.

Test case’in durumu, içinde durduğu `tc/` klasörüdür: `ls tc/review` incelemeni bekleyenleri gösterir. OpenCode’daki 25 hazır komutun ne yaptığı bu dosyanın ikinci yarısında.

### Diğer script’ler

| Dosya | Ne yapar |
| --- | --- |
| `settings.sh` | Projeye özel her şey burada: derleme komutu, klasörler, seed’ler, limitler |
| `check.sh` | Testte `force`, backdoor, hiyerarşik erişim gibi yasakları ve Türkçe metni arar |
| `compile.sh` | Derler, sadece hata satırlarını basar. Test yazan AI’ın çalıştırabildiği tek komut |
| `tools/yaml_check.sh` | Test case’in alanlarını, requirement metnini, VP’deki testini ve dilini denetler |
| `tools/checker_test.sh` | Checker’ı kilitlemeden önce tek başına sınar: doğru pakette susuyor mu, bozuk pakette hata veriyor mu |
| `tools/lock.sh` | Sınamayı geçen checker’ı kilitler. Kilitli dosya değişirse gece koşusu başlamaz |
| `tools/lang_check.sh` | Testbench’te, log’da ve kayıtlarda kalan Türkçeyi bulur |
| `tools/fail_digest.sh` | Kalan testin hatasını, log’unu ve kodunu tek çıktıda toplar, `/analyze-fail` bunu kullanır |
| `tools/triage.sh` | Kalan testleri ilk hatalarına göre gruplar, bulduğun sebebi saklar |
| `tools/req_log.sh` | Hangi log hangi requirement’ı kontrol etmiş, tek listede toplar (`log/req_log.csv`) |
| `tools/req_ids.sh` | Mevcut checker’ın mesajlarına Req ID yazar, koşullarına dokunmaz |
| `tools/vip.sh` | VIP dokümanlarını ve kaynaklarını AI’ın arayabileceği hale getirir, aramayı da yapar |
| `tools/library.sh` | Projeler arası test hafızası: kabul ettiğin testleri isterleriyle saklar, yeni isteri oradakilerle karşılaştırır |
| `tools/technique.sh` | AI’ın teknik hafızası: yazdığı kartı denetler, sen onaylayınca her oturuma açar |
| `tools/scan_vip.sh` | VIP sınıflarını, zaman fonksiyonlarını ve zaman birimini listeler |
| `tools/scan_old.sh` | Eski testlerin envanterini çıkarır |
| `tools/trace.sh` | VP’ye eklenecek satırları (`vp/update.csv`) ve bütün matrisi çıkarır: requirement, VP, test case, test, sonuç (`log/trace.csv`) |
| `tools/weekly.sh` | Haftalık ret oranını, ret sebeplerini ve test başına süreyi yazar |
| `tools/setup.sh` | Paketi projeye kurar ya da günceller. Sonra ayarları tek tek sorar: model, klasörler, komutlar, deneme derlemesi |
| `tools/install.sh` | `setup.sh` kurulumu buna yaptırır. `--permissions` ile RTL klasörlerini AI’a kapatır, VIP klasörlerini okumaya açar |

### AI’ın dört rolü

Komutlar doğru rolü kendisi seçer. `settings.sh` içindeki `RTL_DIRS` klasörlerini hiçbiri okuyamaz.

| Rol | Ne yapar | Nereye yazabilir |
| --- | --- | --- |
| `analyst` | Requirement’tan test case taslağı ve checker için sınama listesi çıkarır, belirsiz yerleri soru olarak yazar | `tc/draft/`, `checker_tests/draft/` |
| `test-writer` | Onaylı test case’ten testi yazar ve derler | `tests/generated/` |
| `auditor` | Şüpheli yerleri satır numarasıyla listeler, karar vermez | Hiçbir yere |
| `drafter` | Wrapper, adapter ve checker taslağı yazar, mevcut teste eksik requirement’ı ekler. Tekrar kullanılacak bir yol görürse teknik kartı yazar. Sen düzeltip yerine koyarsın | `code_drafts/` |

### AI neyi nereden biliyor

Model projeni ve VIP’ni kendiliğinden bilmez. Her komut, o işe gereken bilgiyi dosyalardan alıp önüne koyar:

| Bilgi | Nereden gelir |
| --- | --- |
| Ne test edilecek | RS’teki metin (`req/<ID>.txt`) ve VP’deki test (`vp/<test>.txt`), komut ikisini de ekler |
| Test neyi çağırabilir | `prompt/tasks.svh` ve `prompt/constants.svh` |
| Test nasıl yazılır | `tests/examples/` altındaki temiz örnekler ve `uvm-test` skill’i |
| Projede VIP nasıl kullanılıyor | Komuta verdiğin çalışan dosyalar: env, sequence, subscriber |
| VIP’nin kendisi | `VIP_DIRS` klasörlerindeki doküman, kaynak ve örnekler. `drafter` ve `auditor` işine göre kendisi arar |
| Daha önce benzeri yapıldı mı | Kütüphane. Karşılaştırmayı script yapar, kabul edilmiş testi şablon olarak ekler |
| Ekibiniz bunu nasıl yapıyor | Teknikler. Hangisinin ne zaman gerektiğini her oturumda görür, uyanı açıp uygular |
| RTL | Göremez. Beklenen değer RS’ten çıkmalı |

VIP’yi bir kez gösterirsin:

1. `settings.sh` içindeki `VIP_DIRS` satırına doküman, kaynak ve örnek klasörlerini yaz. Bütün kurulumu veriyorsan `VIP_ONLY` ile kullandığın protokolleri seç (ör. `axi4 uart common`).
2. `tools/install.sh --permissions` klasörleri okumaya açar. `VIP_DIRS` içinde RTL varsa açmaz.
3. `tools/vip.sh index` HTML, PDF ve metinleri `vip_text/` altına çevirir, kaynaklardaki isimleri listeler. Bir bilgi hem HTML’de hem PDF’te varsa aramada HTML önce gelir. VIP sürümü değişince tekrarla.

Sonrasında merak ettiğini `/vip <soru>` ile sorarsın. `/write-wrapper`, `/write-adapter` ve diğer taslak komutları gerektiğinde kendileri arar, `/analyze-fail` VIP hatasının ne demek olduğuna bakar. Güvenme sırası: projede çalışan kod, kurulu VIP’nin kaynağı, doküman.

Modelden her ismin yanına dosya ve satırı ya da sayfayı yazması, bulamadığını `NOT FOUND` diye listelemesi isteniyor. Yanında kaynak olmayan isme güvenme.

HTML için bir şey kurman gerekmez, PDF için `pdftotext` gerekir (paketin adı `poppler-utils`). Taranmış PDF ve içeriği tarayıcıda JavaScript ile yüklenen HTML okunamaz, script adını yazar. `vip_text/` firma dokümanının kopyasıdır: SVN’e koyma, dışarı çıkarma.

### Tekrar eden arayüzler: kütüphane

Model iki oturum arasında hiçbir şey hatırlamaz. Hafıza bu yüzden bütün projelerinin gördüğü ortak bir klasör: kabul ettiğin her test, isteriyle birlikte oraya yazılır. Yeni projenin RS’i okununca script her isteri oradakilerle kelime kelime karşılaştırır ve arayüzün hangi versiyon olduğunu söyler, ör. `bu i2c_3 versiyonu`.

| Yeni ister | Ne olur |
| --- | --- |
| Aynı metin | En az 2 başka yerde kabul edildiyse ve çevresindeki tanımlar da aynıysa test case ve test modele sorulmadan gelir. Değilse model onları şablon alır |
| Değerleri farklı | Model kabul edilmiş testi şablon alır, farkları liste halinde görür (`100 -> 400 khz`). Eski projeden kalan değer uyarı verir |
| Benzer | Aynısı. Anlamı ters çevirebilecek kelimeler (`input`, `before`, `not`) ayrıca işaretlenir |
| NEW | Benzeri yok, model kendi yolunu dener. Koda `// Library   : NEW, not like any requirement seen before` yazılır, modelin kendi seçtiği yerlerde `// OWN SOLUTION:` satırı olur. İnceleme paketi ve sabah özeti de uyarır |

Onayın, koşu ve inceleme dördünde de aynı kalır. Kurulumu bir kez:

1. `settings.sh` içinde `LIBRARY` satırına ortak klasörü, `PROJECT` satırına projenin adını yaz.
2. Eski projeleri tanıt, RS ve VP’nin CSV’si yeter: `tools/library.sh import PROJE_A rs.csv "<ID sütunu>" "<metin sütunu>" vp.csv "<test sütunu>" "<requirement sütunu>"`. I2C’nin 4-5 versiyonu böylece ilk günden bilinir.
3. `tools/library.sh show i2c` versiyonların farkını gösterir. `rename i2c_2 i2c_smbus` kendi adını verir, `keep i2c_smbus <subscriber dosyası>` o versiyonun subscriber’ını saklar, `/write-subscriber` onu şablon alır.

Kütüphanede birkaç projenin ister metni ve testi yan yana durur. Verisi karışmaması gereken projelere ayrı klasör ver. Kayıtlarda testin geldiği projenin adı geçer: `PROJECT` satırına başka projenin kaydında görünebilecek bir ad yaz.

### Teknikler: AI’ın hafızası

Teknik, ekibinizin tekrar tekrar kullandığı bir yoldur. Örnek: subscriber paketin son verisini görünce interface’teki `uart_end` sinyalini 1 yapar, test bunu bekler. Bir kez öğretirsin, AI sonra her oturumda bilir:

1. OpenCode’da kendi cümlenle anlat, kullanıldığı dosyaları ekle: `/learn uart'ta paketin son verisi gelince subscriber'da uart_end'i 1 yapıyoruz, test bunu bekliyor <subscriber dosyası> <test dosyası>`. Model kodu okur ve kartı yazar: ne zaman gerekir, nasıl çalışır, hangi yere hangi kod girer, tuzakları neler.
2. Terminalde `tools/technique.sh approve <isim>`: kartı okur, `e` dersin. Onaylamadığın hiçbir şey kullanılmaz.
3. Gereken task’lar projede yoksa `/use-technique <isim> <arayüz>` eksik parçaları taslak yazar, sen yerine koyup kilitlersin.

Sonrası kendiliğinden:

| Ne zaman | Ne olur |
| --- | --- |
| Test case taslağı çıkarken | `/tc` uyan tekniği `technique` alanına yazar, onaylarken görürsün. Elle de yazabilirsin |
| Gece test yazılırken | Model tekniği koduyla ve tuzaklarıyla alır. Testin başında `// Technique : packet-end-flag` durur |
| İncelerken | Paket tekniği kimin onayladığını yazar, test onu gerçekten kullanmıyorsa uyarır |
| Kabul ya da ret verince | Sonuç karta eklenir: bir testte yapılan hata sonraki teste baştan söylenir |
| AI yeni bir yol görünce | Kartı kendisi yazar. Onay bekleyenleri sabah özeti ve `tools/technique.sh` gösterir |

Bu örneğin dolu kartı pakette duruyor: `prompt/technique_template.md`. En kolay düşülen tuzak, beklemeden önce sinyali temizlememek: bir önceki paketten 1 kalır ve test hiç beklemeden geçer.

`LIBRARY` doluysa teknikler bütün projelerinde ortaktır. Eski testlerinden toplu çıkarmak için `/scan-old` en önemli 3 tekniğin kartını da yazar. Teknik yolu gösterir, değer vermez: limit ve beklenen sonuç yine requirement’tan gelir.

### Testbench ortak katmanı

Her arayüzün subscriber’ını ya da scoreboard’unu yine siz yazarsınız, ortak katman (`tb/dv_common/`) onların yerine geçmez. İki sebeple var: script, testin gerçekten kontrol yaptığını log’daki sayıdan anlar; AI da testi, VIP’yi bilmeden hazır task’larla yazar.

| Dosya | Ne yapar | Gerekli mi |
| --- | --- | --- |
| `dv_counter.svh` | Her requirement’ın kaç kez kontrol edildiğini log’a yazar. “Geçti” kararı bu sayıya ve UVM özetine bakar | Evet |
| `req_macros.svh` | Mevcut checker’ın mesajına Req ID koyar, geçen ve kalan kontrolleri sayar | Mevcut checker’larda. Satırları `tools/req_ids.sh` yazar |
| `dv_test_api.svh` | Testin çağırdığı hazır task’lar: `bus_write`, `check_reg`, `check_irq`, `wait_checks` | Evet. AI testi sadece bunlarla yazar |
| `generated_base_test.template.svh` | Wrapper: o task’ları senin VIP’ne bağlayan tek yer | Evet. Proje başına bir kez sen doldurursun |
| `packet_watchdog.svh` | Hiç gelmeyen paketi yakalar. Paket gelmezse `write()` çağrılmaz, subscriber hata veremez | Paket gönderen arayüzlerde, birkaç satır |
| `dv_checker_test.svh` | Checker’a uydurma paket ve erişim verir, DUT devrede olmaz | Evet. Kilitten önceki sınama bununla yapılır |
| `base_packet_subscriber.svh` | Sabit paketin içeriğini, periyodunu ve süresini kontrol eder, projede sadece `setup()` yazılır | Hayır. Yeni subscriber yazarken kolaylık |
| `base_scoreboard.svh` | Beklenenle geleni karşılaştırır, projede sadece `predict()` yazılır | Hayır. Yeni scoreboard yazarken kolaylık |
| `dv_adapter.svh` | VIP’nin transaction’ını ortak tipe çevirir | Sadece bu son iki hazır sınıfı kullanırsan |

Çalışan bir subscriber’a gereken satırları `/adapt-subscriber <dosya> <REQ...>` ekler. Örneği mevcut subscriber bölümünde.

## Hangi log neyi kontrol etmiş

Her kontrol satırı requirement ID’siyle başlar. Log’un başında hangi requirement için koştuğu, sonunda neyi kaç kez kontrol ettiği yazar. `##` ile başlayan satırları script ekler, geri kalanı simülasyonun çıktısıdır.

```text
## Test case   : tc_demo_006_01
## Requirements: REQ-DEMO-006
UVM_INFO  ... [DV_SB] [REQ-DEMO-001] PASS timer_sb: dir=BUS_READ addr=0x4 data=0x8034 resp=RESP_OK
UVM_ERROR ... [DV_PACKET] [REQ-DEMO-006] FAIL status_sub: period expected=1.900..2.100us actual=2.110us
## Result      : FAIL (UVM_ERROR=1)
##   checked: REQ-DEMO-006 by status_sub, 62 check(s), 1 failed
##   checked: REQ-DEMO-001 by timer_sb, 100 check(s), 0 failed (not the subject of this test case)
```

`log/req_log.csv` bütün log’ları tek tabloda toplar ve her gece yenilenir: requirement, log, test, seed, checker, kontrol sayısı, kalan, log’daki satır. Hiçbir log’da kontrol edilmeyen requirement `NO LOG` diye görünür. Resmi koşunun listesi log’larının yanında durur.

- `tools/req_log.sh REQ-DEMO-006`: bu requirement’ı kontrol eden log’lar
- `tools/req_log.sh tc_demo_006_01`: bu testin kontrol ettiği requirement’lar
- `tools/req_log.sh <log klasörü>`: eski regresyonunun log’ları. Sayı satırı olmayan log’da ID geçen mesajları sayar

### Mevcut checker’larda Req ID

Mesajında `get_full_name()` olan ama Req ID olmayan checker’a ID’leri script yazar. Model sadece hangi mesajın hangi requirement’a ait olduğunu önerir, kararı sen verirsin. Koşul, limit ve beklenen değer aynen kalır.

1. OpenCode’da `/add-req-ids <dosya> <REQ...>`. ID’leri bilmiyorsan boş bırak, script RS’ten en yakınlarını bulur.
2. Terminalde `tools/req_ids.sh <dosya>`. Her kontrolü requirement metninin altında gösterir, onaylarsan mesajları değiştirir.
3. Bir kez: kendi base test’inin `report_phase`’ine `dv_common_pkg::dv_counter::report();` satırını ekle. Sayılar log’un sonuna böyle yazılır.

```systemverilog
// before
if (t.data !== exp) `uvm_error(get_full_name(), "wrong data")
// after
if (t.data !== exp) `req_error("REQ-DEMO-006", get_full_name(), "wrong data") else `req_passed("REQ-DEMO-006")
```

Geçtiğinde hiç mesaj basmayan checker’ın kaç kontrol yaptığı da böylece log’da görünür.

## Dil: kanıt İngilizce, ekran Türkçe

Script’lerin, testbench ortak katmanının ve AI’ın dosyaya yazdığı her şey İngilizce. Türkçe iki yerde var: ekranda sana çıkan mesajlar ve `tr/` klasörü.

| Nerede | Dil |
| --- | --- |
| Log, test kodu, testbench ortak katmanı | İngilizce |
| Test case, inceleme paketi, ret, kabul ve kilit kayıtları, resmi koşu | İngilizce |
| Klasör, dosya ve komut isimleri, promptlar | İngilizce |
| Terminal mesajları, sabah özeti (`tr/ozet.txt`) | Türkçe |
| OpenCode’da modelin sana verdiği cevap | Türkçe |

- İçinde Türkçe yorum ya da mesaj olan test simülasyona girmez. `reject.sh`, `lock.sh` ve inceleme paketi notlarını sen de İngilizce yaz, script Türkçesini kabul etmez.
- Türkçe harf kullanmadan yazılanı da yakalar (“deger”, “beklenen”). Kişi adları serbest. Türkçe register ya da sinyal adınız varsa `settings.sh` içinde `LANG_ALLOW` satırına ekle.
- Mevcut testbench’in ve eski testlerin de log’a yazıyor. `tools/lang_check.sh tb tests` kalan Türkçeyi dosya ve satır numarasıyla gösterir. Çevirmeden kilitleme.
- Requirement metni ve VP’deki test adları kelimesi kelimesine kopyalanır. Türkçelerse kanıtta da Türkçe kalırlar, `split_reqs.sh` kaç satır olduğunu yazar.
- `tr/` klasörünü SVN’e koymak zorunda değilsin ama makinende kalsın: denetimin kelime listesi orada. `UI_LANG='en'` yaparsan ekran mesajları da İngilizce olur.

## İçeride yapılacaklar, sırayla

| # | İş | Nasıl | Bitti sayılır |
| --- | --- | --- | --- |
| 1 | Paketi VM’de dene | `bash selftest/run.sh` | Son satırda “0 FAILED” yazıyor |
| 2 | OpenCode V2’yi VM’e kur, DeepSeek’e bağla | Aşağıdaki OpenCode bölümü | `opencode run --standalone "merhaba"` cevap veriyor |
| 3 | Projeye kur, ayarla | `bash ~/dv_automation/tools/setup.sh <proje klasörü>`, sorduklarına cevap ver | Klasör listesini okudun, sonda `PROVA TAMAM` yazdı |
| 4 | RS ve VP’yi okut, farklara bak | `/csv-columns rs.csv vp.csv`, sonra verdiği satır ve komutlar | `vp/gaps.csv` satırlarına baktın |
| 5 | Ayarları bul, VIP’yi göster | `/find-settings`, sonra `tools/setup.sh --apply` ve `tools/vip.sh index` | `[VERIFY]` satırlarının hepsi kontrol edildi, `tools/vip.sh find <kelime>` sayfa buluyor |
| 6 | Eski projeleri kütüphaneye al | `LIBRARY` ve `PROJECT` satırları, sonra eski proje başına bir `tools/library.sh import` | `tools/library.sh` I2C’nin bütün versiyonlarını listeliyor |
| 7 | Register haritasını çıkar | `/reg-map <register dokümanı>` | Register sayısı dokümanla aynı, dosya `prompt/constants.svh` oldu |
| 8 | Eski testleri tara | `/scan-old <klasör>` | Örnek adayları ve eksik task listesi çıktı |
| 9 | Testbench’teki Türkçe mesajları çevir | `tools/lang_check.sh tb` | “Türkçe metin yok” yazdı |
| 10 | QVIP wrapper’ını yaz | `/write-wrapper <çalışan eski dosyalar>` | Yaz-oku denemesi dalgada doğru, `lock.sh common` yapıldı |
| 11 | Mevcut checker’ların mesajlarına Req ID ekle | `/add-req-ids <dosya>`, sonra `tools/req_ids.sh <dosya>` | `tools/req_log.sh <log klasörü>` o log’lardaki requirement’ları listeliyor |
| 12 | Adapter, subscriber ve scoreboard’u yaz | `/write-adapter`, `/adapt-subscriber` ya da `/write-subscriber`, `/write-predict`, sonra `/test-checker` | Checker sınaması geçti, eski bir testte karşılaştırma sayısı 0’dan büyük, kilitlendi |
| 13 | Örnek testleri hazırla | `/make-example <eski test> <Req ID>` | `tests/examples` altında farklı türde 3-5 temiz test var |
| 14 | Tekniklerinizi öğret | `/learn <nasıl yaptığınız> <dosyalar>`, sonra `tools/technique.sh approve` | `tools/technique.sh` hepsini gösteriyor |
| 15 | Prova yap | `./nightly.sh --dry-run` | `PROVA TAMAM` yazdı |
| 16 | Test case’leri (YAML) çıkar | “RS ve VP’den YAML’a” bölümü | Pilot için 3 onaylı test case var |
| 17 | Pilot, gündüz | `./nightly.sh tc_a tc_b tc_c` | Eski elle yazılmış testle sonuç aynı ya da farkın sebebi belli |

`setup.sh` çoğu cevabı kendisi bulur, Enter yeter. Tek istisna klasör listesi, onu okumadan geçme: “Testbench” altında kalan bir tasarım klasörünü AI okuyabilir.

`setup.sh` komutunu testlerinin çalıştığı terminalde başlat, projeyi çeken komuttan sonra. Makefile’ın istediği bir değişken ya da dosya eksikse prova adını söyler ve klasörünü sorar (örneğin VIP’lerin durduğu yer); eksik yolları kendisi bulup `paths.mk` dosyasına yazar. Prova bir kez geçince terminalin değişkenleri `.dv_env` dosyasında saklanır; sonra başka terminalde, gece ve OpenChamber’da da derlenir. Bu iki dosyayı SVN’e koyma.

Script’lerin komutu Questa’nın penceresini açmamalı, yoksa gece her testte birinin kapatmasını bekler. `setup.sh` Makefile’daki hedeflere bakar, sadece derleyeni ve penceresiz koşanı kendisi önerir.

Sanal makinede ana bilgisayarın diskinde de en az 20 GB boş yer bırak. VM’in disk dosyası orada büyür; o disk dolunca VM durur, açık dosyalar bozulabilir.

Paketi güncellemek için `git -C ~/dv_automation pull`, sonra 3. satırdaki komutu tekrar çalıştır. Ayarların ve kendi değiştirdiğin dosyalar kalır, gerisi yenilenir.

Pilot temizse geceye 10 test bırak (`NIGHT_LIMIT` zaten 10).

## RS ve VP’den YAML’a

Beklenen sonuç sadece RS’ten çıkar. VP testin adımlarını ve adını verir ama eksik ya da hatalı olabilir: ikisi çelişirse RS geçerli sayılır, fark sana soru olarak yazılır. Metinleri model değil script taşır.

CSV’lerin içeriğini sadece içerideki script ve DeepSeek görür. `opencode.json` dış modele ya da paylaşıma açıksa script’ler durur, hiçbir metin göndermez.

```bash
# 1. Excel'de iki listeyi de "CSV UTF-8" olarak kaydet (rs.csv, vp.csv), proje klasörüne koy
# 2. OpenCode'da: /csv-columns rs.csv vp.csv     -> settings.sh satırını ve aşağıdaki iki komutu verir
tools/split_reqs.sh rs.csv "ID" "Text"           # requirement'lar -> req/<ID>.txt, tanım satırları -> req/rows.tsv
tools/split_vp.sh vp.csv "Test" "Requirement"    # VP'yi RS ile karşılaştırır -> vp/gaps.csv

# 3. Test yazmadan önce sorunları topla (ikisi de gece bırakılabilir)
tools/draft.sh --review-reqs                     # belirsiz requirement'lar -> log/req_review.csv
tools/draft.sh --review-vp                       # VP'deki test requirement'ı gerçekten doğruluyor mu -> vp/review.csv

# 4. Taslak çıkar
tools/draft.sh --not-in-vp                       # önce VP'de olmayanlar
tools/draft.sh --limit 10                        # sonra test case'i olmayan ilk 10 requirement

# 5. Denetle ve onayla
tools/yaml_check.sh                              # eksik alan, değişmiş metin, VP'de olmayan test adı, dil
./approve.sh tc_demo_003_01                      # requirement ile beklenen sonucu yan yana gösterir

# 6. VP'yi tamamla
tools/trace.sh                                   # VP'ye eklenecek satırlar -> vp/update.csv
```

| `vp/gaps.csv` satırı | Ne demek | Ne yaparsın |
| --- | --- | --- |
| `NOT IN VP` | RS’te var, VP’de yok | `draft.sh` test case’i RS’ten çıkarır. Mevcut teste eklemek istersen `/extend-test` |
| `NOT IN RS` | VP’deki ID RS’te yok | ID’yi VP’de düzelt, benzeri varsa script önerir |
| `TEXT DIFFERS` | VP’deki requirement metni RS’tekinden farklı | VP’yi düzelt, test de eski değeri ölçüyor olabilir |
| `NOT READ` | Hücredeki ID tam okunamadı | VP’de ID’leri tam yaz |
| `NO REQUIREMENT` | Testin altında requirement yok | VP’ye ekle, satır test değilse geç |
| `WRITTEN DIFFERENTLY`, `EXPANDED` | Script ID’yi düzeltti ya da “001..005” gibi bir aralığı açtı | Bir kez göz at |

- Model her çağrıda tek requirement görür. Yanında RS’teki ilgili tanım satırları ve VP’deki testin metni olur.
- Test case, RS’in başka bir satırından değer kullanırsa (ör. register adresi) satırı `RS row 14` diye gösterir. Metnini script kopyalar; o satır RS’te değişirse etkilenen test case’i yazar.
- `vp_test` alanı test case’i VP’deki teste bağlar. Hiçbiri uymazsa `NEW <ad>` olur.
- Açık sorularda `VP DIFFERENCE` görürsen RS’e bak, VP’yi düzelt, alanı boşalt, sonra onayla.
- 4 ile 5 arasında her taslak için OpenCode’da `/tc-audit <tc>` çalıştır: dayanağı olmayan beklenen sonucu gösterir.
- Analiz ya da inspection ile doğrulanan requirement’ları `settings.sh` içindeki `NO_TEST` ayırır. Satırını `/csv-columns` verir.
- RS ya da VP güncellenince aynı komutu yeni dosyayla çalıştır. Değişen requirement’ları ve etkilenen test case’leri yazar.
- Listenin düzeni çok farklıysa (X’li matris, test adı sadece başlık satırında) `/csv-script <dosya>` çevirici script’i içerideki AI’a yazdırır. CSV’yi modele elle düzelttirme, metni değiştirebilir.
- YAML’ı kendi script’in üretecekse şablon `prompt/tc_template.yaml`. Çıkanı `tools/yaml_check.sh` ile denetle: metin RS ile aynı mı, VP’de o test var mı.

## Sabit paket gönderen arayüzler

VIP’nin paketi yakalayıp subscriber’ın içeriği ve süreyi kontrol etmesi doğru yapı, değişmiyor. Zayıf yeri şu: `write()` sadece paket gelince çağrılır. Paket hiç gelmezse hiçbir kontrol çalışmaz ve test geçer. Kodunuzu görmedim; aşağıdakilerden hangilerinin sizde olduğunu `/adapt-subscriber` söyler.

| Açık | Pakette karşılığı |
| --- | --- |
| Paket hiç gelmiyor ya da yarıda kesiliyor | `packet_watchdog` süre dolunca hata verir |
| Kuyrukta beklenen paket kalıyor ya da fazla paket geliyor | İkisi de hata |
| Veride X var, karşılaştırma `!=` ile yapılmış: hata kaçabiliyor | Karşılaştırma `!==` ile |
| VIP’nin zaman birimi sizinkinden farklı: süreler 1000 kat yanlış | Birim adapter’da bir kez yazılır, yanlışsa ilk pakette test durur |
| Test bir paket görüp bitiyor, periyot hiç ölçülmüyor | Periyodu ölçmeyen test geçmiş sayılmaz |

Çalışan projede birinci yolu, yeni projede ikinciyi seç.

### 1. Mevcut subscriber kalsın

`/adapt-subscriber <dosya> <REQ...>` açıkları satır numarasıyla yazar, eksik satırları ekler ve mesajları İngilizceye çevirir. Eklenenler şuna benzer:

```systemverilog
// build_phase: longest first packet, period, packet duration (plain numbers in microseconds)
watchdog = packet_watchdog::type_id::create("watchdog", this);
watchdog.configure_us("REQ-DEMO-006", get_name(), 2.1, 2.1, 0.2);

// first line of write()
watchdog.packet_seen();

// write(): the message names the requirement and the check is counted
if (!content_ok) `req_error("REQ-DEMO-006", get_full_name(), "wrong content") else `req_passed("REQ-DEMO-006")

// check_phase
if (expected_q.size() != 0) `req_error("REQ-DEMO-006", get_full_name(), "an expected packet never came")
```

Eski testler reset’i kendileri veriyorsa reset bitince `watchdog.activate()` çağır. Unutursan ve paket de gelmezse test sonunda hata alırsın.

### 2. Yeni subscriber

Önce `/write-adapter <vip klasörü> <dosya>`, sonra `/write-subscriber <ad> <REQ...>`. Karşılaştırma, periyot, reset ve sayma ortak sınıfta. Projede sadece bu yazılır:

```systemverilog
virtual function void setup();
  word_t packet[$];
  packet = {32'hA5, 32'h01, 32'h3C, 32'hE2};
  add_packet("REQ-DEMO-006", packet);
  period_us("REQ-DEMO-006", 1.9, 2.1);        // from the start of one packet to the start of the next
  first_packet_us("REQ-DEMO-006", 2.1);       // from the end of reset to the start of the first packet
  duration_us("REQ-DEMO-007", 0.0, 0.2);      // from the start to the end of the packet
endfunction
```

Enable bitiyle açılan arayüz, aynı hatta farklı periyotlu paketler ve sayaç gibi değişen alanlar da destekleniyor, nasıl yapılacağı `base_packet_subscriber.svh` dosyasının başında yazıyor.

### VIP klasörü

`tools/scan_vip.sh <vip klasörü> <subscriber dosyası>` kullandığınız VIP sınıflarının alanlarını, baş ve son fonksiyonlarını, zaman birimini ve bağlı olduğu port’u listeler. `/write-adapter` bunu kendisi çalıştırır. Şifreli dosyayı açamaz, şifreli olduğunu yazar.

QVIP’nin port’u transaction’ı kendi tipinde değil `mvc_sequence_item_base` tipinde yayınlayabiliyor ([AXI QVIP örneği](https://verificationacademy.com/forums/t/how-do-i-connect-my-analysis-export-in-my-scoreboard-to-the-trans-ap-analysis-port-in-the-axi-qvip-agent/30645)). Adapter bu yüzden `$cast` kullanır, tutmazsa testi durdurur.

## Checker’ı kilitlemeden önce sına

Hiçbir hatayı fark etmeyen checker bütün testleri geçirir. Bu yüzden kilitten önce checker’a doğrudan uydurma paketler ya da bus erişimleri verilir, DUT ve VIP devrede olmaz. Requirement’a uyan dizide susmalı, tek şeyi bozuk dizide hata vermeli.

1. OpenCode’da `/test-checker status_sub REQ-DEMO-006 REQ-DEMO-007`: model sınama listesini sadece requirement metninden çıkarır, checker’ın kodunu göremez.
2. Terminalde `tools/checker_test.sh "subscriber status_sub"`: listeyi requirement’ın yanında gösterir, onaylarsın. Sonrasında model yok, testi script yazar, derler ve koşar.
3. `tools/lock.sh`: sınamayı geçen dosyayı kilitler. Dosya sonradan değişirse yeniden sınanır.

```text
case: period just above the upper limit
req: REQ-DEMO-006
expect: error
why: 2 us +5 % is 2.1 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.11 us | lasts 0.15 us
```

Script limitleri metinden kendisi de hesaplar, bir limitin içi ve dışı denenmemişse uyarır. Bilerek bozduğum üç subscriber’ın üçü de bu sınamada kaldı: birinin üst limiti geniş, birinin byte’ı maskelenmiş ve süresi unutulmuş, birinin sabiti yanlıştı.

- VIP’nin kendi transaction’ını alan checker için bir kez küçük bir sınıf yazarsın (`CHECKER_BASE`). Nasıl olduğu `tb/dv_common/dv_checker_test.svh` dosyasının başında yazıyor.
- Tek başına sınanamayan checker’ı `tools/lock.sh --untested "<checker>" "<neden>" <dosya>` ile kilitlersin. Sınanmadığı kayda ve inceleme paketine yazılır.

## Kalan testler sebebe göre gruplu

Sabah özetinin sonunda kalan testler ilk hatalarına göre gruplanır: tek sebepten kalan on teste on kez bakmazsın. Mesajda etiket gerekmez, UVM her satıra dosyayı ve component’in tam adını zaten yazar. Sadece `UVM_ERROR`, `UVM_FATAL` ve simülatör hataları sayılır.

```text
G1: 4 test, 11 koşu | uvm_test_top.env.i2c_sub (i2c_sub.svh)
    period is 2.31 us, limit 2.10 us
    testler: tc_i2c_003_01 tc_i2c_003_02 tc_i2c_007_01 tc_i2c_009_01
    buna bak: tc_i2c_003_01 seed 2, log/tc_i2c_003_01/seed_2.log
```

- `tools/triage.sh decide G1 rtl "SCL divider is wrong, DR-12"`: bulduğun sebebi saklar. Aynı hata tekrar gelince yanında çıkar, testi geçirmez.
- `tools/triage.sh <log klasörü>`: eski regresyonunun log’larını da gruplar, bir hazırlık istemez.

## OpenCode VM’in içinde dursun

VM’in içine al: derleme, dosyalar ve izinler aynı makinede olur, SSH ve paylaşımlı klasör derdi kalmaz. Tek şart VM’in DeepSeek sunucusuna erişmesi. Erişemiyorsa dışarıda bırak, proje klasörünü iki taraftan da görünür yap ve `settings.sh` içindeki `VM_SSH` satırını doldur. O durumda OpenCode’u WSL içinde çalıştır, script’ler bash ister. SSH yolunu Linux’tan Linux’a denedim, Windows’tan denemedim.

VM’in Linux sürümü eski olsa da OpenCode çalışmalı: 2.6.7 sürümü [RHEL 7 çekirdeği ve glibc 2.17 ile yetinen](https://bun.sh/docs/installation) Bun 1.4.4 ile derlenmiş. RHEL 7’de denemedim, `opencode --version` cevap veriyorsa sorun yok.

Rocky Linux için ayrı bir ayar yok. Eksik olabilecek paketler: `sudo dnf install subversion tmux unzip poppler-utils`. Script’ler Rocky 8 ve 9 ile aynı yaştaki bash, gawk ve GNU araçlarıyla 437 kontrolün hepsini geçti; Rocky’nin kendisinde denemedim.

```bash
# İnternetli makinede: tek dosyalık program, yaklaşık 130 MB
npm pack @opencode/cli-linux-x64

# VM'de
tar xzf opencode-cli-linux-x64-*.tgz && mkdir -p ~/bin && cp package/bin/opencode ~/bin/
~/bin/opencode --version          # 2.x olmalı
curl http://MODEL-SUNUCUSU:8000/v1/models
```

Model ayarını `tools/setup.sh` yapar: VM’deki OpenCode ayarında bir model sunucusu varsa onu bulup `opencode.json` dosyasına yazar, yoksa adresini ve model adını sorar. Elle yazacaksan örneği `opencode.example.json`.

Dış modelleri ve paylaşımı kapatan satırları silme. Script’ler modele metin göndermeden önce bu dosyaya bakar: o satırlar yoksa ya da sunucunun adresi iç ağ adresi değilse (10.x, 172.16-31.x, 192.168.x) durur. Kendi sunucun başka bir adresteyse adını `settings.sh` içinde `MODEL_HOST` satırına yaz.

OpenCode 2.6.7 ile sahte bir model sunucusu kurup şunları denedim:

| Davranış | Pakette ne yaptım | Sana düşen |
| --- | --- | --- |
| V2, proje dışındaki klasörlere [varsayılan olarak izin veriyor](https://opencode.ai/docs/migrate-v1/) | Agent’larda her şey kapalı başlıyor, tek tek açılıyor | Yeni agent yazarsan ilk satır `"*"` için `deny` olsun |
| `read` yasağı `grep` aracını kapsamıyor: RTL okuması kapalıyken grep, RTL satırını gösterdi | Hiçbir agent’ta grep yok | `RTL_DIRS` değişirse `tools/install.sh --permissions` |
| İzin, dosyanın kendisine değil yoluna bakıyor: denemede kapalı bir RTL dosyası, projedeki bir link üzerinden okundu | RTL’e giden linkler de kapatılıyor, liste her AI çağrısından önce yenileniyor | RTL’in kopyasını başka klasöre koyarsan `RTL_DIRS` satırına ekle |
| Yıldızlı shell izni (`tools/x.sh *` gibi) çıktı yönlendirmeyi engellemiyor: denemede model RTL dosyasının üstüne yazdı | Shell izni dört komutla sınırlı: `./compile.sh`, `tools/vip.sh find`, `tools/vip.sh class` ve `tools/technique.sh where`. İçinde `>` ya da `<` olan komut ayrıca yasak. 45 kaçış denemesinin hepsi reddedildi | Yıldızlı izin eklersen o iki yasak satırını da ekle |
| `opencode run "/tc ..."` komutu açmıyor, metni tam yetkili `build` agent’ına yolluyor | Toplu işleri script açıp doğru agent’a veriyor | Eğik çizgili komutları sadece arayüzde kullan |
| Shell aracı 2 dakikada komutu arka plana atıyor | Agent, derlemeyi 10 dakika süreyle çağırıyor | Bir şey yok |
| V1, `permissions` listesini değil `permission` alanını kullanıyor | `nightly.sh` V1 görürse başlamıyor | VM’e V2 kur |
| SVN projesinde [`/undo` dosyayı geri getirmiyor](https://opencode.ai/docs/snapshots/), Git istiyor | - | Altyapı promptlarından önce commit et |
| Politika yokken dış sağlayıcıların modelleri de listeleniyor | `opencode.example.json` sadece yerel modele izin veriyor, paylaşımı kapatıyor. Script’ler bunu denetliyor | Aynı `policies` bloğunu VM’de `/etc/opencode/opencode.json` dosyasına koy, [proje ayarı bunu ezemez](https://opencode.ai/docs/policies/) |
| Açılışta `models.opencode.ai` adresine bağlanmayı deniyor | Engelliyken sorunsuz çalıştı | VM internete açıksa bilgi güvenliğine sor |

### OpenChamber

OpenChamber, OpenCode’un tarayıcıdaki arayüzü. Projedeki komutları, rolleri ve izinleri aynen kullanır. 2.12.1 sürümüyle denedim: komutlar `/` listesinde çıkıyor ve doğru role gidiyor, arkasından yazdığın mesaj da aynı rolde kalıyor.

Bir kez ayarla:

1. Settings > About: OpenCode sürümü 2.x olmalı. OpenChamber kendi içindeki OpenCode’u kullanabilir, terminaldeki `opencode --version` onu göstermez.
2. Settings > General > OpenChamber Tools: hepsini kapat. Açıkken her istekte modele yaklaşık 5.700 karakter fazladan talimat gidiyor, sistem promptu iki katına çıkıyor.
3. `OPENCHAMBER_ENTERPRISE_MODE=1 openchamber` diye başlat: tünel, relay ve ağdan erişim kapanır.
4. `opencode.json` içinde `"default_agent": "drafter"` olsun (örnek dosyada var). Yoksa komutsuz yazdığın mesaj, RTL’i okuyup her dosyayı değiştirebilen `build` rolüne gider.

Kullanırken:

- Sohbeti projenin içinde aç. Proje seçilmeyen sohbette projenin `opencode.json` dosyası geçerli değil: denemede varsayılan model internetteki bir modeldi.
- Onay, kabul, ret ve kilit komutlarını terminalde sen ver. Script’ler bunları modelin kabuğunda çalıştırmaz.
- OpenChamber’ın kendi terminali de olur. Sunucu ortak bir hesapla çalışıyorsa olmaz: kayda o hesabın adı geçer.
- Gece koşusu yine `nightly.sh`. OpenChamber’ın zamanlanmış görevleri testi ölçmez.

## Süreci iyileştirmek için öneriler

En çok kazandıran en üstte.

1. **Önce requirement’ı temizle, sonra test yaz.** Belirsiz requirement, sana R1-R3 reti olarak geri döner. `draft.sh --review-reqs` bütün listeyi bir gecede tarar, soruları tek seferde gönderirsin. DAL A/B’de sınır ve anormal koşulların requirement olarak yazılması zaten bekleniyor ([AC 20-152A](https://www.faa.gov/documentLibrary/media/Advisory_Circular/AC_20-152A.pdf), CD-8).
2. **Basit register testlerini AI’a tek tek yazdırma.** Reset değerini, okuma-yazmayı ve bitleri bütün register’lar için tek test dolaşabilir. RAL olan projede UVM’in hazır sequence’lerini kullan: `uvm_reg_hw_reset_seq`, `uvm_reg_bit_bash_seq`. RAL olmayan projede `tests/examples/example_register_table.svh` var: register başına bir satır eklersin, karışan adresleri de yakalar. AI’ın yazdığı testler RAL’a bağlı değil, iki tür projede de aynı kalır.
3. **Darboğaz incelemeye kayacak, ona göre ayarla.** Yazmak ucuzlayınca `review` klasörü birikir. `QUEUE_LIMIT` (15) dolunca gece yeni test yazılmaz. Başlangıçta günde 6-8 paketten fazlasını inceleme, gerçek sayıyı `weekly.sh` ile bul.
4. **Script’lerin de birer doğrulama aracı.** “Geçti” kararını artık `nightly.sh` veriyor. Çıktısı bağımsız değerlendirilmeyen doğrulama aracı, [DAL A/B’de kalifikasyon gerektirebilir](https://semiengineering.com/what-you-need-to-know-about-qualifying-tools-for-do-254-programs). İki yol var: resmi koşuda bağımsız kişi her log’un UVM özetine kendisi bakar, ya da `selftest/run.sh` kalifikasyon testine genişletilir. Hangisi olacağını pilottan önce sertifikasyon sorumlunla kararlaştır (AC 20-152A, CD-10).
5. **AI kullanımını plana yaz.** AI taslak yazar, onay ve kabul sende, bağımsız review başka kişide. İnceleme paketi her testi yazan modeli ve skill sürümünü kaydediyor, denetimde bunu gösterirsin.
6. **Coverage’ı resmi koşuya ekle.** Geçen test neyin denendiğini gösterir, neyin hiç denenmediğini göstermez. DAL A/B’de elemental analysis için code coverage kullanıyorsan kriterleri planda tanımlı olmalı (CD-9). Gece koşusuna koyma, akışı yavaşlatır.
7. **Questa 2025 geçişini pilotla aynı anda yapma.** [2024.3 sürüm notuna](https://cdrdv2.intel.com/v1/dl/getContent/848210) göre 2025.1’de RHEL 7 desteğinin kalkacağı yazıyor, lisans için de `SALT_LICENSE_SERVER` öneriliyor. Önce VM’in işletim sistemini ve QVIP sürümünün uyumunu kontrol et. Geçerken `official_run.sh` komutunu iki sürümde aynı seed’lerle çalıştırıp `results.csv` dosyalarını karşılaştır: geçti/kaldı aynı olmalı, rastgele değerler farklı çıkabilir.
8. **Gece için ayrı çalışma kopyası kullan.** `nightly.sh` test listesini ve derleme klasörünü değiştirir, gündüz işinle çakışır.

## Hata enjeksiyonu çıkınca kalan risk

Kalan risk şu: check çalışır ama yanlış şeyi ölçer, kimse fark etmez. Bunu en güçlü yakalayan adım hata enjeksiyonuydu. Paket bir kısmını başka yolla kapatıyor:

- 0 karşılaştırma yapan, başka requirement’ı ölçen, onayladığın checker’ı hiç çalıştırmayan ya da periyot gibi ayarlı bir ölçümü hiç yapmayan test geçmiş sayılmıyor.
- Koşula bağlı check, Req ID’siz check ve rastgele değer kullanmayan test, paketin başında uyarı olarak çıkıyor.

Subscriber ve scoreboard’da bunu kilitten önceki sınama kapatıyor: checker’a bilerek bozuk paket ve erişim verilir, hepsini yakalamalı. Testin kendi `check_*` satırları ve SVA bu sınamaya girmez. Şüphelendiğin testte beklenen değeri bir kez bilerek yanlış ver, test kalmalı.

R7 kodu, paketteki 7. bölüm ve listedeki “enjekte edilen hata yakalandı” maddesi bu yüzden yok.

## Kaynaklar

- OpenCode V2 dokümanı: [izinler](https://opencode.ai/docs/permissions/), [agent’lar](https://opencode.ai/docs/agents/), [komutlar](https://opencode.ai/docs/commands/), [skill’ler](https://opencode.ai/docs/skills/), [V1’den geçiş](https://opencode.ai/docs/migrate-v1/), [politikalar](https://opencode.ai/docs/policies/), [snapshot](https://opencode.ai/docs/snapshots/), [sağlayıcılar](https://opencode.ai/docs/providers/)
- FAA [AC 20-152A](https://www.faa.gov/documentLibrary/media/Advisory_Circular/AC_20-152A.pdf): CD-6, CD-8, CD-9, CD-10
- DO-254 araç değerlendirmesi: [Semiconductor Engineering](https://semiengineering.com/what-you-need-to-know-about-qualifying-tools-for-do-254-programs)
- Questa [2024.3 sürüm notu](https://cdrdv2.intel.com/v1/dl/getContent/848210) (Intel FPGA Edition)
- QVIP port tipi: [Verification Academy](https://verificationacademy.com/forums/t/how-do-i-connect-my-analysis-export-in-my-scoreboard-to-the-trans-ap-analysis-port-in-the-axi-qvip-agent/30645)

# Promptlar

Prompt yazmana gerek yok: hepsi pakette OpenCode komutu. Proje klasöründe `opencode` aç, `/new` ile temiz oturum başlat, komutu yaz. Doğru agent’ı ve izinlerini komut kendisi seçer. Promptlar İngilizce, çünkü yazdıkları dosyalar İngilizce olmalı; model sana cevabı Türkçe verir.

| Komut | Ne zaman | Ne çıkar |
| --- | --- | --- |
| `/csv-columns <rs.csv> <vp.csv>` | CSV’leri çıkarınca, bir kez | Sütunlar ve listeleri okutan komutlar |
| `/csv-script <dosya> <düzeni>` | Listenin düzeni farklıysa ya da çevirici hata yaptıysa | `code_drafts/` altında çevirici script |
| `/vp-review <VP testi>` | VP okunduktan sonra | VP testinin doğrulamadığı ya da farklı yazdığı yerler |
| `/extend-test <test dosyası> <REQ...>` | VP’de olmayan requirement’ı mevcut teste eklerken | Testin genişletilmiş kopyası, VP’ye yazılacak satır |
| `/req-review <REQ>` | YAML’dan önce | Belirsiz yerler ve sorulacak soru |
| `/tc <REQ>` | Requirement temizse | `tc/draft/` altında YAML |
| `/tc-audit <tc>` | Onaydan önce | Dayanaksız ve eksik satırlar |
| `/find-settings` | Kurulumda bir kez | `settings.sh` için satırlar |
| `/reg-map <dosya>` | Kurulumda, register dokümanı değişince | `code_drafts/constants.svh` |
| `/scan-old <klasör>` | Kurulumda bir kez | Eski test envanteri, örnek adayları, en önemli 3 tekniğin kartı |
| `/vip <soru>` | VIP’yle ilgili soru olunca | Cevap, doküman sayfası ve kaynak satırıyla |
| `/write-wrapper <dosyalar>` | Kurulumda bir kez | `code_drafts/generated_base_test.svh` |
| `/write-adapter <vip klasörü> <dosya>` | Arayüz başına bir kez | `code_drafts/` altında adapter |
| `/make-example <eski test> <REQ>` | Test türü başına bir kez | `code_drafts/example_<konu>.svh` |
| `/learn <nasıl yaptığınız> <dosyalar>` | AI’a bir yolunuzu öğretirken | `code_drafts/techniques/` altında teknik kartı |
| `/use-technique <isim> <arayüz> <dosyalar>` | Tekniğin task’ları projede yoksa | Eksik parçalar, her birinin gireceği dosya ve satırla |
| `/adapt-subscriber <dosya> <REQ...>` | Mevcut subscriber’ı bağlarken | Açık listesi ve düzeltilmiş taslak |
| `/add-req-ids <dosya> <REQ...>` | Mevcut checker’ın log’unda Req ID yoksa | Hangi mesaj hangi requirement’a ait, script’in kullanacağı liste |
| `/write-subscriber <ad> <REQ...>` | Sabit ya da periyodik paket için yeni subscriber gerekince | Paket subscriber’ı taslağı |
| `/write-predict <ad> <REQ...>` | Yeni scoreboard gerekince | `code_drafts/<ad>.svh` |
| `/write-sva <ad> <REQ>` | Süreli requirement’ta | `code_drafts/<ad>.sv` |
| `/test-checker <ad> <REQ...>` | Checker yerine konunca, kilitlemeden önce | `checker_tests/draft/` altında sınama listesi |
| `/analyze-fail <tc>` | Test kalınca | Olası sebepler, kanıtıyla |
| `/write-defect <tc>` | RTL bug’ı kararından sonra | İngilizce defect metni |
| `/summarize-rejects` | Haftada bir | Skill’e eklenecek kural önerisi |

- `code_drafts/` altına yazılan kod taslaktır. Okur, düzeltir, yerine taşır, `tools/lock.sh` ile kilitlersin.
- `/reg-map` için register tablosunu CSV olarak kaydet. Tablo PDF ya da Word’deyse önce Excel’e aktar.
- Aşağıdaki metinlerde `!` ile başlayan satırı OpenCode kendisi çalıştırır ve çıktısını oraya koyar.
- Promptu başka bir DeepSeek arayüzüne yapıştıracaksan `$1`, `$2` ve `$ARGUMENTS` yerine kendi değerini yaz, `!` satırındaki komutun çıktısını kendin yapıştır. Mesajın başına o komutun agent dosyasındaki metni de ekle (`.opencode/agents/`).

## RS ve VP

### /csv-columns

````text
Two lists were exported from Excel or DOORS: the requirement specification (RS: all interfaces and requirements) and the verification procedure (VP: which test covers which requirement). Find out how they are built, so that the scripts can read them. Do not write a file and do not summarize the content.

First rows of the RS, file `$1`:

!`tools/split_reqs.sh "$1"`

First rows of the VP, file `$2`:

!`tools/split_vp.sh "$2"`

The number in square brackets is the number of the column. An empty cell is not shown.

1. RS: which column has the ID of the requirement, which one has its text? If one cell has the ID and then the text, it is the same column twice. If headings and notes have an ID, too, and a column says which rows are requirements, add `"<column>=<value>"` as the last argument, for example `"Type=Requirement"`.
2. `REQ_PATTERN`: a regular expression for `grep -E` that matches every ID you see and nothing else. The value now: `REQ-[A-Za-z0-9_-]+`. Look at the IDs in both lists: do they have the same form?
3. VP: which column has the name of the test, which one has the IDs of the requirements?
4. Layout of the VP:
   - A: one row per requirement, per test or per step. The name of the test is in every row or only in the first one. A cell can hold several IDs, or several tests (one per line).
   - B: the requirement cell is filled only in the first of several rows that have different tests: add `--fill`.
   - C: there is no test column because the whole file is one test: `"=NAME OF THE TEST"` instead of the test column.
   - D: everything else, for example a matrix with X marks, or the name of the test is only in a heading row.
   For the RS: D if the ID and the text are not in the same row.
5. RS: is there a column with the verification method (test, analysis, inspection, review)? If yes, which of the values you see are not a test?

Format of the answer, nothing else:
```
REQ_PATTERN='...'                                          (for settings.sh, only if it is different)
NO_TEST='^<header of the method column>: (<value>|<value>)' (for settings.sh, only if there is such a column)
tools/split_reqs.sh <file> "<ID column>" "<text column>"
tools/split_vp.sh <file> "<test column>" "<requirement column>"
```
Give a column by its name in the header, or by its number if there is no header. For layout D write `SCRIPT NEEDED: /csv-script <file>` instead of the command and say in one sentence why.
If you are not sure about something write one line that starts with "Not sure:". If the rows do not show enough say which rows you need to see.

Answer in Turkish.
````

### /csv-script

```text
The list `$1` was exported from Excel or DOORS and has a layout that `tools/split_reqs.sh` or `tools/split_vp.sh` cannot read directly. Write the script `code_drafts/convert_<name of the list>.sh` that turns it into the simple form below. What I know about the layout, or what is wrong with an earlier version of the script: $2

If `code_drafts/convert_<name of the list>.sh` is there already, read it and correct it instead of starting again.

First rows:

!`tools/split_vp.sh "$1"`

If you need more rows read the file `$1` in parts.

# Simple form
- RS: header `ID;Text;` and then the other columns. One row per requirement. Headings, interface and register definitions and notes stay as rows with an empty ID, in the same order: the requirements refer to them.
- VP: header `Test;Requirement;` and then the other columns, such as the steps and the expected result. One row per test and requirement, or per test and step. The name of the test is in every row.

# How to write it
Read `prompt/convert_template.sh` first. It is a working example for a VP in which the name of the test is only in a heading row. Copy it and change only the part between the two marked lines, and the comment at the top. The reading of the list (quotes, line breaks inside a cell, encoding) is done by `csv_table` there, do not write it again.

# Rules
- Only bash and awk, no Python. The awk part must also run with mawk: no gawk functions such as `gensub` or `match` with 3 arguments.
- Every text is copied word for word. Nothing is shortened, corrected, translated or filled in by guessing.
- No row disappears silently: call `left_out(<reason>)` for each row that is not written.
- Comments and messages are in English.

At the end write: the command that runs the script, the `tools/split_...` command that reads the output, and 3 rows I should compare with the original list by hand.

Answer in Turkish.
```

### /vp-review

```text
Compare one test of the verification procedure (VP) with the requirements that are listed under it. The requirement specification (RS) is the source of truth; the VP can be incomplete or wrong. Do not write a file.

!`tools/draft.sh --show-vp "$ARGUMENTS"`

For EVERY requirement listed under the test:
1. Take the requirement text of the RS apart: condition, value, limit, time, state after reset. A sentence can hold several demands, look at each one.
2. Find the words in the steps and expected results of the VP that create this condition and that measure this result.
3. Compare the numbers, names and units one by one.
4. If the VP has only names and no steps, but files of the existing tests are given at the end, read those files and compare with the code instead. Write `file:line` in place of the words.

Format: one line per requirement, nothing else. Keep the capital words and the | separators.
<result>|<Req ID>|<the words in the VP that verify it, or: not in the VP>|<what is missing or different, one sentence>|<the step or check to add, one sentence>
Result is one of:
- COVERED: every demand of the requirement has a step and a measurable expected result. The last two parts stay empty.
- PARTIAL: some demands have no step or no expected result
- NOT COVERED: the requirement is listed, but no step has to do with it
- DIFFERENT: the VP has another value, time, name or condition than the RS
- NO STEPS: the VP gives only the name of the test and there is no code to look at

A copy of the requirement text in the VP is not a step. "The behavior is checked" without a value is not an expected result. If you are not sure, it is not COVERED.

Answer in Turkish.
```

### /extend-test

````text
The requirements below are in the RS but are not verified by the existing test yet. Add them to the test `$1`: write the extended copy to `code_drafts/` with the same file name. The original file is not changed.

!`tools/draft.sh --show $2`

1. Read `$1` and the base class and helper tasks it uses. See how it writes and reads registers, how it waits, how it checks and how it reports a mismatch.
2. For each requirement decide what to add: condition, stimulus, check. The expected value comes ONLY from the RS text above, never from the RTL, from the existing test or from a value read from the DUT.
3. Put each addition where the state it needs is there, and leave the state behind it as the following steps expect it. If this is not possible, add it at the end, or say that a separate test is better and why.
4. Copy the whole file. Do not change, move or delete an existing line, not even a mistake: list a mistake in the report. Put the new lines between these comments:
```systemverilog
// DV-ADD begin REQ-DEMO-005: <what is verified, one sentence>
// DV-ADD end REQ-DEMO-005
```

Rules:
- Use only tasks, macros, fields and register names that you saw in a file, with `// source: file:line` behind the first use. If something is missing do not make it up, write `NOT FOUND:` in the report.
- Every check gives a message with the Req ID when it fails, in the same way as the existing checks. A check never depends on an `if` that can skip it.
- No force, no backdoor. If a requirement cannot be reached without it, do not write it, say so in the report.
- A part of the requirement that is ambiguous is not filled in by guessing: leave it out and write the question.
- New comments and messages are in English and ASCII.

Report at the end:
1. Table: Req ID | lines added | how it is verified | expected value and the words of the RS it comes from
2. What is not covered and why, and open questions
3. The rows to add to the VP, in English, ready to paste: `<name of the test>;<Req ID>;<steps>;<expected result>`

Answer in Turkish.
````

## Requirement’tan YAML’a

### /req-review

```text
Review the requirement below with the eyes of the engineer who will write its test. Do not write a file, do not suggest corrections.

!`tools/draft.sh --show $1`

Look for the answers to these questions ONLY in the text of the requirement and in the other rows of the RS above. If the answer is in none of them, that is a problem:
1. Is the trigger complete: which signal or register, which value, which mode?
2. Is the expected result measurable: which output, which value?
3. If a time is needed, is it given, with its unit and the moment it starts from? For periodic sending: is there a tolerance, is the period measured from start to start, when does the first one begin?
4. Are the boundary values and the case outside the range defined?
5. Is it clear what happens while the condition is absent or when it goes away?
6. Is the behavior during and after reset clear?
7. Is there a word with two meanings, such as "suitable", "sufficient", "if necessary", "normal", "etc.", "fast"?
8. Does one sentence contain several independent demands?

Skip a question that has nothing to do with the requirement (for example 6 for a text that is not about reset). A detail that does not really prevent writing the test is not a problem.

Format: one line per problem, nothing else. Keep the words PROBLEM and CLEAN and the | separators.
PROBLEM|<Req ID>|<question no>|<the words in the text, or: not in the text>|<a question to the owner of the requirement, one sentence>
If there is no problem:
CLEAN|<Req ID>|||

Answer in Turkish.
```

### /tc

````text
Draft the test cases for the requirement below.

!`tools/draft.sh --show-tc $1`

# Sources
- RS (requirement specification): the only source of the expected result. First comes the text of the requirement. A value that is not in it, but in one of the other RS rows above (register address, bit, message format), may be used: name the row behind it, `(RS row 14)`. A script then copies the text of that row into the file.
- VP (verification procedure): shows how the test is done today. Use its order of steps, setup and names for `stimulus`. The VP can be incomplete or wrong:
  - It says something else than the RS (value, time, condition): follow the RS and write in `open_questions`: `VP DIFFERENCE: the VP says ..., the RS says ...`
  - It leaves out a condition or a limit of the requirement: write a test case for it anyway.
  - The requirement is not in the VP: derive the test cases from the RS alone, just as completely.
  - An expected result that is only in the VP and has no words in the RS is not used. Write it as a question: `ONLY IN THE VP: ...`
- Library (only if there is a part "Library: known from earlier projects?" above): what was accepted for the same or a similar requirement in another project.
  - KNOWN: use the accepted test cases as the template and change what follows from the differences. A value of the old project that is not in this RS must not stay.
  - NEW: there is no template. Work it out your own way, and do not copy a pattern that does not fit.
  - It is no source of the expected result either: every line in `expected` rests on words of this RS.

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the RS or that can be read in two ways.
3. Decide on the test cases. Each test case tries one thing:
   - normal case: the condition is created, the behavior is measured
   - boundary: if the text has a number, range or time, the lower limit, the upper limit and just outside
   - without the condition: if the text says what happens then
   - wrong input: if the text mentions a wrong or undefined case
   Most requirements need 1 to 4 test cases. Do not try the same thing twice.
4. Write each test case to its own file. Use the file names given above in order, do not overwrite an existing file.

# Format of the file: names and order of the fields exactly like this
```yaml
req: $1
req_text: |
  (copy the text of the requirement word for word)
vp_test: '(name of the test in the VP)'
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
technique: ''
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`. A script adds the field `library`, do not write it.

# The vp_test field
- The requirement is listed under a test in the VP: the name of that test, exactly as it is written above.
- It is not in the VP, but one of the tests there uses the same interface and the same setup: the name of that test. The requirement will be added to it. If the names above are not enough to decide, read the files of 1 or 2 tests.
- No test fits: `'NEW <short name>'`.
- No VP was read: `''`.

# The technique field
A technique is a way this team does a step that comes back. The ones that exist, and when to use them:

!`tools/technique.sh list`

If one fits a step of the stimulus, load the skill `technique-<name>`, write the step so that it can be done that way, and write its name into the field. The person who approves sees it, and the test is written that way. Most test cases need none: then `''`. Never a name that is not in this list.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` and the name in `vp_test` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the RS. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names, the VP test of each and the number of open questions in each.

Answer in Turkish.
````

### /tc-audit

```text
Compare the drafted test case below with the requirement text in it (`req_text`; lines that start with `[RS row ...]` are other rows of the RS that the test case uses). You did not write this draft, you look for its mistakes. Do not write a file.

!`tools/draft.sh --tc $1`

In this order:
1. For EVERY line in `expected`, quote the words of `req_text` it rests on. If there are no words to quote: UNSUPPORTED. A value that is only in the VP is UNSUPPORTED, too.
2. For EVERY condition, value and time in the requirement, show the line that tries it. If there is none: MISSING.
3. Do the steps in `stimulus` really create the condition? If not: NOT CREATED, and why.
4. A point that is ambiguous in the requirement but is not in `open_questions`: QUESTION.
5. If the field `technique` is filled: load the skill `technique-<name>`. Is this the situation it is for, and does the stimulus have the steps it needs? If not: NOT CREATED, and why.
6. If the VP test is shown at the end: does it say something else than `req_text` (value, time, condition), and is that not in `open_questions`: VP DIFFERENCE.

Format of the answer:
| Type | Where | Quote or what is missing | What to do |
| --- | --- | --- | --- |
Type: SUPPORTED, UNSUPPORTED, MISSING, NOT CREATED, QUESTION, VP DIFFERENCE. The ones with a problem first.
After the table one line: the number of lines with a problem. Do not write a sentence that decides, such as "can be approved".

Answer in Turkish.
```

## Kurulum

### /find-settings

```text
Find the right value in this project for the settings marked [VERIFY] in `settings.sh`. Do not change `settings.sh`: I take your values over one by one.

Read first: `settings.sh` (RUN_CMD shows in which folder a test is started), the `Makefile` in that folder, the files it includes, the script called by the `sim_debug` target, the `.do`, `.tcl` and `.f` files.

What to find:
1. RUN_CMD: which make variable is connected to `-sv_seed` in the `vsim` call? If there is none, a seed cannot be given today: write which line needs what.
2. SIM_LOG: does the simulation log go to the screen, or to a file with `-l` or `-logfile`? If it is a file, write its path with @TEST@ and @SEED@.
3. WAVE_FILE: path of the `-wlf` file or of the default wave file.
4. RTL_DIRS and TB_DIRS: folders of the files in the compile list. OLD_TESTS: the folders among them with the test classes.
5. HIERARCHY: name of the top testbench module, name of the DUT instance in it, and name of the env variable in the base test.
6. Does `make sim_debug` without TEST_NAME only compile, or does it also run a default test?
7. In which folder is the `work` library created?
8. VIP_DIRS: where is the VIP installed? Look for include directories outside the project, for `-mvchome` in the `vsim` call, for `MvcHome` in `modelsim.ini`, and for the environment variables behind them. Name the folders with documents, sources and examples of the protocols this project uses, as far as you can see them with `glob`.

Paths are relative to the folder of `settings.sh`, commands are run from there.

Write the values into the file `code_drafts/settings.txt`, one line for each setting you found, in exactly this form, without a quote inside the value:
`WAVE_FILE='sim/rundir/vsim.wlf'  # source: sim/rundir/Makefile:12`
Do not write a value you did not see in a file.

Your answer: `NOT FOUND: <setting>` for the others, and one sentence each for 1, 6 and 7. The last line is the next step, for the terminal: `tools/setup.sh --apply`

Answer in Turkish.
```

### /reg-map

````text
Create the file `code_drafts/constants.svh` from the register table in `$1`. Tests take addresses and bits only from this file.

Format:
```systemverilog
// Source: <file>, <version or date of the document, if it is in the file>
localparam addr_t ADDR_CONTROL   = 32'h0;   // RW, reset=0x0
localparam data_t BIT_CONTROL_EN = 32'h1;   // [0]
```

Rules:
- Take the address, bit range, access type and reset value from the table as they are. Do not look at the RTL.
- If the address is base + offset show both in the comment: `// 0x4000 + 0x08`
- Calculate the mask of a field from its bit range: [7:4] -> 32'h0000_00F0.
- If a cell of the table is empty or not readable write the line as a comment: `// NOT FOUND: <register> <field> <what is missing>`
- Names are in capital letters, ASCII, with the same words as in the table.
- If the table is long read it piece by piece and complete the file piece by piece.

When you are done count and report: number of registers in the table, number of ADDR_ lines in the file, registers that use the same address, bit fields that overlap. If the two numbers differ list what is missing.

Answer in Turkish.
````

### /scan-old

```text
Below is the inventory of the old tests, made by a script. The numbers are right, do not count again.

!`tools/scan_old.sh $1`

Write the file `code_drafts/old_test_inventory.md` from this inventory. If you need to be sure read the test file in question, do not read all of them.

1. **Repeated operations.** Group the tasks and sequences that are called most and map them to `prompt/tasks.svh`. Table: old usage | how many times | task that covers it | proposed signature if none does. Propose at most 5 new tasks, each one must occur in at least 5 tests.
2. **Candidates for examples.** 3 to 5 tests without force, backdoor or hierarchical access, shorter than 150 lines, that try a single requirement. They should be of different kinds: register, interrupt, error response, timing, data path, constant packet. Table: test | kind | why it is suitable.
3. **Requirement mapping.** Tests that contain a Req ID. Table: Req ID | old test | file:line. List the tests without a Req ID separately, do not map them by guessing.
4. **Tests with a risk.** Those that use force or backdoor: test | line | what it seems to be used for.
5. **Tests that are not in English.** From the column "lines not in English": test | number of lines.
6. **Techniques.** Ways of doing things that occur in several tests and that a new test would need, too: how a test waits for something the testbench has seen, how the end of a packet is found, how a test and a subscriber work together. For the 3 most important ones that are not among your `technique-...` skills yet write a file as described in your instructions (`code_drafts/techniques/<name>.md`). Table: technique | tests that use it | file:line of the best example.

When you are done write the number of rows in each section and the commands `tools/technique.sh approve <name>` for the new techniques, no other explanation.

Answer in Turkish.
```

### /vip

```text
Question about the VIP: $ARGUMENTS

Documents that were indexed:

!`tools/vip.sh list`

1. Search with `tools/vip.sh find <2 to 4 words>`, in English also if the question is not: use the words that the document or the code would use. If the result does not fit, try the name of a class, a protocol term or another word, at most 6 searches.
2. Open the place that fits best with `read`: about 60 lines, starting 15 lines before the line of the search. The answer is often on the next page: read on if it is not complete.
3. Check it against the installed version: do the class, the fields and the functions really exist in the sources (`tools/vip.sh class <name>`), and is there an example that uses them the same way? If document and source differ, the source counts, write the difference.
4. If this project already uses this part of the VIP, look for the call that works there and compare.

Format of the answer:
- The answer, at most 10 lines
- The shortest code that shows it, if the question is about code. Only names you saw, with `// source: file:line` behind them. A value the project must fill in is written as `<...>`
- Sources: for a PDF its name and page, for HTML the file and the heading, for code file:line
- `NOT FOUND:` what you could not find, and the words you searched for

Do not write a file. Do not answer from memory: names differ between versions of a VIP. If the search finds nothing, say so.

Answer in Turkish.
```

### /write-wrapper

```text
Fill in the prim_* tasks of `tb/dv_common/generated_base_test.template.svh` with the way this project uses its VIP and write the result to `code_drafts/generated_base_test.svh`.

Source code that is known to work: $ARGUMENTS

1. First read the sources and find these. Write each one with `file:line`:
   - the path to the sequencer of the bus master (from the env)
   - the sequence class that makes a single write and a single read, its fields, how it is started
   - where the read data and the bus response are taken from when the sequence has ended
   - how a clock edge is awaited, how reset is applied
   - how the interrupt line is read
2. If one of these is not in the sources above, for example because the project has no single read yet, look it up in the VIP with `tools/vip.sh find`. Mark such a primitive with `// NEW: from the VIP, not used in this project yet`. Do NOT write a primitive that depends on information you could not find, add it to the `NOT FOUND:` list.
3. Write the file. Do not change the signatures.

Rules:
- If the existing code has the call, use it exactly as it works there, do not try to make it cleaner.
- Even if the project has a RAL, reads and writes go directly through the bus sequence, `write()`/`mirror()` are not called: tests stay the same in projects with and without a RAL.
- `resp` is never a constant, it is converted from the response the VIP returns. A response value you do not know becomes RESP_ERR.
- The `data` of a read is the value seen on the bus, not the value of a model or mirror.
- No force, no backdoor, no hierarchical access into the DUT.
- Comments and messages are in English, also if the existing code has them in Turkish.

At the end write: the primitives you filled in and their sources, the NOT FOUND list, and 5 short checks to run by hand that show this file works (for example write, read back, look at it in the waveform).

Answer in Turkish.
```

### /write-adapter

```text
Write the adapter that converts the transaction broadcast by the VIP to the common type: `code_drafts/<class name>.svh`

VIP folder: `$1`
File that uses this transaction today (or the name of the VIP class): `$2`

What a script found in the VIP folder:

!`tools/scan_vip.sh $1 $2`

1. If `$2` is a file read it, then read `tb/dv_common/dv_adapter.svh`, `tb/dv_common/packet_txn.svh` and `tb/dv_common/bus_txn.svh`.
2. Choose the base class: `packet_adapter` for an interface that sends packets or frames, `bus_txn_adapter` for reads and writes with an address.
3. Make the mapping table: target field | field or function of the VIP | conversion | source file:line
   - packet_txn: data, start of the packet, end of the packet, err
   - bus_txn: dir, addr, data, resp
4. Do not use any field or function that is not in the list above or in a file you read. Open the definition of a member you are not sure about with `read`. What a member means (unit of a time, is it the start or the end) is often only in the document: `tools/vip.sh find <class> <member>`. If a row of the table has no source do not write the code, list it as `NOT FOUND:` and stop.
5. Write the adapter: only `convert()`. Add the lines for the env (create, name of the port, connect) as a comment.

Rules:
- For the start and end of the packet use first the functions that the existing file uses today. If several functions look like they do the same, write the difference in the report and ask me which one.
- Do not multiply the time by hand: `p.set_times(<start>, <end>, vip_unit_ps)`. If the unit of the VIP is not 1ns set `vip_unit_ps` in the constructor. Write how you know the unit, if you do not know it write `NOT FOUND: time unit`.
- If the port broadcasts a base class the adapter is built with that base type, `$cast` is done inside, and if the cast fails it gives a `uvm_fatal`. A silent `return` is forbidden.
- All items of the packet are transferred in the order on the line. If a burst does not fit into one `bus_txn` do not silently take the first data item, ask how to handle it.
- Data that contains X is not cleaned. If the VIP field has 2 states (`bit`, `int`, `byte`) the X is already lost, write this in the report.
- Some VIPs broadcast the same object again and again: make a new `create()` in every call, copy the values, do not keep the VIP object.
- Comments and messages in the file are in English.

At the end write: 3 things to look at by hand (are the content, start and end of the first packet in the log the same as in the waveform) and the line to look for in the log: `ADAPTER <name> received=<n> skipped=0`.

Answer in Turkish.
```

### /make-example

```text
Convert the test `$1` to the new structure. Requirement: $2

1. Load the `uvm-test` skill. Read `prompt/tasks.svh`, `prompt/constants.svh`, `req/$2.txt` and the old test.
2. If the old test has force, release, backdoor, `uvm_hdl_*` or hierarchical access into the DUT do not convert it. Write `THIS TEST CANNOT BE AN EXAMPLE`, list the lines and stop.
3. Compare every check of the old test with the requirement text. Table: old line | what it checks | its words in the requirement. Mark a check without words as `DIFFERENCE`, do not correct it yourself.
4. Write the file `code_drafts/example_<topic>.svh` with the skeleton of the skill. The class name is the same as the file name.

Rules:
- Do not add more than the old test does, but do not carry over the WRONG patterns of the skill either.
- If a step cannot be done with the tasks you have write `MISSING: <what is needed>`.
- The model will follow this file: keep it short, on one topic, with comments that explain, in English.

Answer in Turkish.
```

## Teknikler

### /learn

```text
I tell you about a technique: a way we do something in our testbenches or tests that will be needed again. Write it down, so that you know it in every later session. I approve it, then it is in your list of skills.

The technique, in my words (or only files: then find the techniques in them yourself, at most 3, one file each):
$ARGUMENTS

1. Read `prompt/technique_template.md`: the format, and a complete example.
2. Find it in the code. Search the names I use (signals, tasks, classes) with the shell tool: `tools/technique.sh where <name> <name>`. It shows the places in the testbench and in the tests. Read them, about 40 lines around each, and the files I named. Follow the technique from end to end: who finds the event, how it is passed on, who waits for it, who takes it back.
3. If I named no file and the search finds nothing, write it from my words alone, put `// NEW:` above the code, and say so in the report.
4. Is one of your `technique-...` skills already about this? Load it. If it is the same way, write the improved version under the same name instead of a second one.
5. Separate what is always the same from what belongs to this interface. The first is the technique. Names of the interface become `<if>`, addresses, limits and Req IDs become `<...>`.
6. Write the file `code_drafts/techniques/<name>.md`. The most important line is `use when`: the situation in the words of a test case ("the test has to go on when the last data of a packet has arrived"), not the solution ("uart_end"). You will see only this line when you decide whether to open it.
7. Traps: go through these questions and write down what applies. What if the event never comes? What if it is still there from the time before? What if it comes before the test waits for it? What does a reset in the middle do? Does the DUT see the signal? Two writers?
   If our code falls into one of these traps today, describe the way that avoids it, mark that line with `// NEW:` and tell me in the report: `OUR CODE: <file:line>: <what can go wrong>`.
8. The code for the test only calls tasks. What waits for a signal goes into a task of the base test, with an upper limit.

If you are not sure what I mean, ask me at most 2 questions before you write.

Report in Turkish, short: how you understood the technique in 2 or 3 sentences, what you generalized, what you did not find (`NOT FOUND:`), the `OUR CODE:` lines.
The last line is the next step, for the terminal: `tools/technique.sh approve <name>`
```

### /use-technique

```text
Prepare this project for the technique `$1`. For: $2

1. Load the skill `technique-$1`. Read all of it, the traps and the experience, too.
2. Which parts does it have (interface, subscriber, base test, `prompt/tasks.svh`, test)? For each part find the place in this project: read the files I named, search names with the shell tool: `tools/technique.sh where <name>`. If a part is there already, say where and leave it out.
3. Write the missing parts into one file: `code_drafts/$1_<interface>.svh`. In front of each part:
   `// PLACE: <file>, after line <n>: <the text of that line>`
   Use the names of this project instead of `<...>`. Do not copy whole files.
4. The part for `prompt/tasks.svh` is the signature with a comment that says what the task waits for, its upper limit, and that it does not check. Without this line the AI must not call the task.
5. Go through the traps of the technique once more, with the code you have written.

Rules:
- Next to every name of the project or the VIP write where you saw it: `// source: file:line`. If you did not see it, list it as `NOT FOUND:`.
- You do not change the testbench, I put the parts into their places.
- Comments and messages are in English.

Report in Turkish: a table with part | file and line | new or already there. Then what has to be locked again (`tools/lock.sh`), and how I can see in one short simulation that it works: which signal in the waveform, which line in the log.
```

## Checker

### /adapt-subscriber

```text
Examine the file `$1`. Requirements it covers: $2
Do not change this file, write your proposal with the same name below `code_drafts/`.

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, compare it with this one: the gaps in part 2 are probably closed there. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

Read first: `$1`, `req/<ID>.txt` for each requirement, `tb/dv_common/packet_watchdog.svh`, `tb/dv_common/req_macros.svh`.

# 1. What it checks today
Table: line | check | sentence of the requirement it rests on | is the limit the same as in the text
Write `DIFFERENCE` for a value that does not match the text, `UNSUPPORTED` for a check that has no words in the text. List a check that is in the text but not in the file as `MISSING`.

# 2. What it misses
For each item write `YES`, `NO` or `NOT SURE` and the line number. YES: this gap is in this file.
1. If a packet never comes or is cut off, `write()` is not called and no check runs.
2. Expected packets left in the queue at the end of the test are not looked at in `check_phase`.
3. More packets than expected pass silently (a condition like `if (q.size() > 0)`).
4. It returns without an error when `$cast` fails or an unknown packet arrives.
5. The length is not compared: a short or long packet passes if its first items match.
6. Data is compared with `!=` or `==`: with an X the condition `if (a != b)` may not hold and the error is missed. Right is `!==`.
7. The time of the first packet is not checked or has no reference.
8. The queue and the time of the previous packet are not cleared at reset.
9. The unit of the time from the VIP and the unit of the limit can differ.
10. An error is written with `uvm_warning`, `uvm_info` or `$display` instead of `uvm_error`.
11. The number of comparisons is not counted, or the message does not say which requirement was checked.
12. Messages or comments are not in English.

# 3. Code with the fewest changes
If 11 is the only gap, write no code and recommend `/add-req-ids $1`: there a script changes the messages and nothing else.
Close only the gaps you found, do not rewrite comparisons that work. Put `// DV` at the end of every line you add or change.
- Requirement and counting: `` `uvm_error(<id>, <text>) `` of a check becomes `` `req_error("<Req ID>", <id>, <text>) ``. The message of a passed check becomes `` `req_info("<Req ID>", <id>, <text>, <verbosity>) ``. Where a passed check says nothing add `` else `req_passed("<Req ID>") ``. The first line of the file is `` `include "req_macros.svh" ``.
- Packet that never comes: `packet_watchdog`, as described in the comment at its top. Write times as plain numbers in microseconds (`0.2` for 200 ns), not `2.1us`.
- Left over: `uvm_error` in `check_phase` if the queue is not empty.
- Do not change limits and expected values, leave a `DIFFERENCE` to me.
- Translate the messages and comments of the file into English, without changing what they say.

At the end recommend in one sentence: should this file stay, or should a new one be written with `/write-subscriber`, and why. If it is based on `base_packet_subscriber` it can be tested on its own before the lock: `/test-checker <instance name> <Req IDs>`.

Answer in Turkish.
```

### /add-req-ids

```text
The logs of an existing checker do not show which requirement it checks. Fill in the list that says it for each message of the file `$1`. You do not change the checker: a script puts the IDs into the messages after I have approved your list.
Requirements I named, can be empty: $2

!`tools/req_ids.sh --list $ARGUMENTS`

1. Read `$1` completely. Then look at the condition of each message: what is compared with what, and with which value?
2. Look for the requirement that says exactly this. Above are the ones I named, or, if I named none, the ones with the most words in common. If none of them fits, search `req/` with `glob` and `read`.
3. Replace the `?` after the line number:
   - `error`, `fatal`: the ID of the requirement that is violated when this line runs. More than one only if the condition really covers all of them: `42: REQ-DEMO-006 REQ-DEMO-007 | ...`
   - `info`: an ID only if the line runs after a check has passed ("match", "ok"). Messages like "packet received" or "started" get `-`.
   - `warning`: an ID if it is about a requirement, `-` if not.
   - `-` also for errors of the testbench itself: a failed `$cast`, a missing configuration, a randomization that failed.
4. Leave the `?` if you are not sure. An ID in the wrong place is worse than none: the log would say that a requirement was checked that was not.
5. An ID that the list already shows was found next to the message in the file. Check it, too.

Change only what stands between the line number and the first `|`. Do not change the line `sha256`.

Report in Turkish, short:
- each line you left at `?`, with the requirements that come into question and what speaks for each of them
- `DIFFERENCE: line <n>` if a limit or value in the code is not the one of the requirement
- requirements I named for which this file has no check

The last line is the next step, for the terminal: `tools/req_ids.sh $1`
```

### /write-subscriber

```text
Write the draft of the subscriber `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_packet_subscriber.svh`.
2. Before you write code make the table, with the words it rests on in every cell:
   Req ID | constant content, in order | field that changes (counter, checksum, time) | period min and max | longest time from start-up to the first packet | duration of the packet min and max | what opens the interface (reset, an enable bit)
3. If the text does not mention a topic at all write `none` and leave that check out. If it mentions it but the value, tolerance, unit or starting moment is not clear do NOT write code: list the questions and stop. If the content is left to another document (ICD, message table) write the name of the document and ask me for those lines.
4. Write the class: its name is `$1_c`, derived from `base_packet_subscriber`, with only `setup()` in it.
   - If other packets flow on the same line add `is_mine()`.
   - If a field changes leave it out of the constant comparison with `add_packet_masked()`; if its rule is in the text check it with `extra_check()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- Write the source next to every value: `// REQ-DEMO-006: "with a period of 2 us (+-5%)"`
- Times are plain numbers in microseconds: `0.2` for 200 ns, `50000` for 50 ms. Do not write `2.1us`. If the text gives cycles write where you took the clock period from.
- If there is no tolerance do not assume zero or "a reasonable value", ask.
- The period is measured from the start of one packet to the start of the next. If the text says "gap between packets" or "after the end" that is another measure: do not write it, report it.
- A value from the old subscriber or from a waveform is not a source. If it differs from the text report it as `DIFFERENCE`.
- If the time has an accuracy of a few clock cycles do not check it here, write `NEEDS SVA: <Req ID>`.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
```

### /write-predict

```text
Write the draft of the scoreboard `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_scoreboard.svh` and `prompt/constants.svh`.
2. Before you write code make the table:
   Req ID | when which access arrives | what changes in the model | which access and value is expected | value after reset
3. If a cell of the table cannot be filled from the text do NOT write code. List the empty cells as questions to the owner of the requirement and stop.
4. Write the class: its name is `$1_c`, derived from `base_scoreboard`; it has only the variables of the model, `model_reset()` and `predict()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- The first argument of `expect_access()` is the Req ID behind that expectation.
- Only a write access and the events in the requirement change the model. Writing data that was read into the model is forbidden: it compares the DUT with itself.
- Do not model behavior with clock-cycle accuracy here (value of a counter, latency of an interrupt), report it as `NEEDS SVA: <Req ID>`.
- For undefined addresses, writes to read-only registers and reserved bits do what the text says. If it does not say it, ask.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
```

### /write-sva

````text
Write the draft of the assertion module `$1`: `code_drafts/$1.sv`

!`tools/draft.sh --show $2`

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Take the sentence about time apart: which clock, the trigger, the moment the time starts, shortest time, longest time, does it hold during reset, what happens if it is triggered again while the trigger lasts.
2. If a part is not in the text do NOT write code, list it as a question and stop.
3. Find the signals you need in the interface files below `tb/` (`file:line`). If you do not find them write `NOT FOUND:`.
4. Write the module: its inputs are only the clock, the reset and the signals it needs.

Pattern (time and signals are an example, write what is in the text):
```systemverilog
module $1 (input logic clk, input logic rst_n, input logic trigger, input logic irq);
  import dv_common_pkg::*;
  property p;
    @(posedge clk) disable iff (!rst_n) $rose(trigger) |-> ##[0:2] irq;
  endproperty
  a_check: assert property (p) else dv_counter::sva_fail("$2", "$1");
  // Count the moment the condition really occurs, a vacuous pass is not counted
  always @(posedge clk) if (rst_n && $rose(trigger)) dv_counter::add("$2", 1'b1, "$1");
endmodule
```

Rules:
- Justify `##[0:N]` or `##[1:N]` with the words in the text.
- Do not count in the pass block of the assertion. Do not change the name in `add()` and `sva_fail()`: the scripts look for `$1` in the log.
- Explain the difference between `|->` and `|=>` in one sentence of the report: write from which cycle it counts.
- Comments and messages are in English.

At the end write: 3 cases to try by hand (must pass, must fail, exactly on the limit) and the line that connects it in the environment.

Answer in Turkish.
````

### /test-checker

```text
Write the list of cases that tests the checker `$1` on its own: `checker_tests/draft/$1.cases`
Requirements it covers: $2

A script gives made-up packets or bus accesses to the checker, without the DUT. A sequence that follows the requirement must stay quiet. The same sequence with one thing wrong must give an error. You write the sequences, I approve them, a script runs them.

!`tools/checker_test.sh --form $ARGUMENTS`

!`tools/library.sh cases $ARGUMENTS`

Method:
1. The list rests on the requirement text alone. You cannot open the checker, and that is on purpose: the list has to find its mistakes.
2. For each requirement write down first what it fixes: content, period, duration, time to the first packet, data that is read back, response.
3. One `quiet` case for each requirement. Use values just inside the limits, not the nominal ones: for 10 ms +/-5 % the packets come after 10.4 ms and after 9.6 ms.
4. One `error` case for each thing of step 2. Copy the quiet case and change exactly one thing:
   - limit: just outside it, 1 % to 5 % beyond. The upper and the lower limit are two cases.
   - constant content: one item is different. One case for the first item, one for an item in the middle, one for the last
   - length: the last item is missing
   - packet that stops coming: `wait:` with 5 times the period instead of the last packet
   - register: another value is read back; an access that has to give an error response gives none
5. If the text gives a limit without a tolerance, or does not give a value at all, do not invent it: leave the case out and ask in your answer.
6. At most 20 cases. `why:` has the words or the calculation the case rests on, in one line.

Rules:
- Names of cases and `why:` are in English. Every time has a unit.
- Do not write approval lines.

Answer in Turkish, short: the number of cases, what you left out and why, open questions. The last line is the next step, for the terminal: `tools/checker_test.sh "<the checker line of the file, for example: subscriber $1>"`
```

## Günlük

### /analyze-fail

```text
The test below failed. Rank the possible causes with their evidence, I will decide.

!`tools/fail_digest.sh $1`

Classes:
- RTL BUG: the condition was created, the check was at the right moment and follows the requirement, the actual value violates the requirement
- TEST ERROR: the condition was not created, wrong address or value, check at the wrong moment
- CHECKER ERROR: the expectation of the checker violates the requirement
- REQUIREMENT PROBLEM: the text can be read in two ways, the test may have taken one and the design the other
- INFRASTRUCTURE: timeout, connection, license, compile

Method:
1. Go back from the first error line: which accesses happened until then, was the condition of the requirement in place at that moment?
2. Derive the expected value again yourself from the requirement text, compare it with the expected value in the test case and in the log.
3. Look at the difference between the seeds: does it fail always or sometimes?
4. If the message comes from the VIP (a protocol error or an assertion of the VIP) look up what it means: `tools/vip.sh find <name or number in the message>` with the shell tool, then read that place in the document. Write the page behind the evidence.
5. If the header of the test names a technique (`// Technique : <name>`), load the skill `technique-<name>` and go through its traps: does the log show one of them?
6. If other tests have the same first error, one cause has to explain all of them. If a person decided on this error before, check whether the evidence of this run fits that decision and say so. Do not take it over: the same message can have another cause.

Format of the answer, the most likely first, at most 3 items:
1. <class> | evidence: <line of the log or the code, as it is> | to tell them apart look at: <which signal in the waveform, which moment, what you must see to confirm this class>

Forbidden: suggesting to change the expected value, to make the time longer, to widen the mask or to remove the check. If you have no evidence write "no evidence".

Last line: the command that stores my decision, filled in for your first item, I will correct it:
`tools/triage.sh decide $1 <rtl|test|checker|requirement|infrastructure> "<cause in one English sentence>"`

Answer in Turkish.
```

### /write-defect

```text
I have decided that the failure below is an RTL bug. Write the text of the defect report. Do not write a file.

!`tools/fail_digest.sh $1`

Format, with these field names:
Title: <which block, in which condition, what is wrong; at most 100 characters>
Req ID:
Expected: <quote from the requirement>
Observed: <value and time in the log, as they are>
Steps to reproduce: <command, test name, seed>
Version: <RTL and testbench revision>
Evidence: <path of the log file>
Impact: <which function is affected according to the requirement; if you do not know "to be determined">

Rules: use only the information above. Do not write a guess of the root cause or a proposed solution. Leave a field you are not sure about as "to be determined".
The text is a record: write it in English.
```

### /summarize-rejects

```text
From the reject records of the last two weeks propose rules that prevent the same mistake from happening again. Do not change a file, I will add the rule.

!`tools/weekly.sh 14`

Reject records (last 60):
!`tail -n 60 log/rejected.csv`

1. Read `.opencode/skills/uvm-test/SKILL.md`.
2. Look at the codes that occur 2 or more times. Read the explanations and find the common root cause. If the same code came from different causes write them separately.
3. If needed look at the old review packets below `log/archive`.

Format of the answer for each cause:
### <code>, <how many times>: <test cases>
Root cause: <one sentence>
Is it already in the skill: <if yes, which rule and why it did not help>
Rule to add (to paste as it is, in English, at most 10 lines, with a WRONG and a RIGHT example)
Can check.sh catch it: <if yes, the grep pattern and the risk of a false alarm; if no, why>

Do not propose a rule for a cause that occurred once. At most 3 rules, the most frequent first. Also name a rule of the skill that is out of date or contradicts another one.

Answer in Turkish.
```
