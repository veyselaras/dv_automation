# DV otomasyonu: içeride yapılacaklar ve hazır promptlar

29 Aralık 2026

Paket uydurma bir projede, elle yazılmış model cevaplarıyla baştan sona çalıştı; DeepSeek’in kendisiyle denenmedi. Senin projene bağlanması için şirket içinde 13 iş var. İç bilgi isteyen her işin promptu pakette OpenCode komutu olarak hazır, metinleri bu dosyanın ikinci yarısında.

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
- Requirement metni listeden kelimesi kelimesine kopyalanır. Liste Türkçeyse kanıtta da Türkçe kalır, `split_reqs.sh` kaç satır olduğunu yazar.
- `tr/` klasörünü SVN’e koymak zorunda değilsin ama makinende kalsın: denetimin kelime listesi orada. `UI_LANG='en'` yaparsan ekran mesajları da İngilizce olur.

## İçeride yapılacaklar, sırayla

| # | İş | Nasıl | Bitti sayılır |
| --- | --- | --- | --- |
| 1 | Paketi VM’de dene | `bash selftest/run.sh` | Son satırda “0 FAILED” yazıyor |
| 2 | OpenCode V2’yi VM’e kur, DeepSeek’e bağla | Aşağıdaki OpenCode bölümü | `opencode run --standalone "merhaba"` cevap veriyor |
| 3 | Projeye kur | `bash tools/install.sh <proje klasörü>` | Yanına konan `.new` dosyalarına baktın |
| 4 | Ayarları bul | `/find-settings`, sonra `settings.sh` ve `tools/install.sh --permissions` | `[VERIFY]` satırlarının hepsi kontrol edildi |
| 5 | Register haritasını çıkar | `/reg-map <register dokümanı>` | Register sayısı dokümanla aynı, dosya `prompt/constants.svh` oldu |
| 6 | Eski testleri tara | `/scan-old <klasör>` | Örnek adayları ve eksik task listesi çıktı |
| 7 | Testbench’teki Türkçe mesajları çevir | `tools/lang_check.sh tb` | “Türkçe metin yok” yazdı |
| 8 | QVIP wrapper’ını yaz | `/write-wrapper <çalışan eski dosyalar>` | Yaz-oku denemesi dalgada doğru, `lock.sh common` yapıldı |
| 9 | Adapter, subscriber ve scoreboard’u yaz | `/write-adapter`, `/adapt-subscriber` ya da `/write-subscriber`, `/write-predict` | Eski bir testte karşılaştırma sayısı 0’dan büyük, kilitlendi |
| 10 | Örnek testleri hazırla | `/make-example <eski test> <Req ID>` | `tests/examples` altında farklı türde 3-5 temiz test var |
| 11 | Prova yap | `./nightly.sh --dry-run` | `PROVA TAMAM` yazdı |
| 12 | Requirement’lardan YAML çıkar | Requirement listesi bölümü | Pilot için 3 onaylı test case var |
| 13 | Pilot, gündüz | `./nightly.sh tc_a tc_b tc_c` | Eski elle yazılmış testle sonuç aynı ya da farkın sebebi belli |

Pilot temizse geceye 10 test bırak (`NIGHT_LIMIT` zaten 10).

## Requirement listesinden YAML’a

Requirement metnini model değil script taşır. Model metni değiştirirse script listeden düzeltir, `approve.sh` farklı metni kabul etmez.

```bash
# 1. Excel'de listeyi "CSV UTF-8" olarak kaydet
tools/split_reqs.sh liste.csv                         # sütun adlarını gösterir
tools/split_reqs.sh liste.csv "Req ID" "Requirement"  # her requirement -> req/<ID>.txt

# 2. Belirsizlikleri test yazmadan önce topla (gece bırakılabilir)
tools/draft.sh --review-reqs                          # -> log/req_review.csv

# 3. Taslak çıkar
tools/draft.sh --limit 10                             # test case'i olmayan ilk 10 requirement

# 4. Denetle ve onayla
tools/yaml_check.sh                                   # eksik alan, değişmiş metin, muğlak sonuç, dil
./approve.sh tc_demo_003_01                           # requirement ile beklenen sonucu yan yana gösterir
```

- Model her çağrıda tek requirement görür. Context dolmaz, requirement’lar birbirine karışmaz.
- 3 ile 4 arasında her taslak için OpenCode’da `/tc-audit <tc>` çalıştır: dayanağı olmayan beklenen sonucu gösterir.
- Liste güncellenince `split_reqs.sh` komutunu yeniden çalıştır. Değişen requirement’ları ve etkilenen test case’leri yazar.
- Liste Word ya da DOORS’taysa tabloyu Excel’e aktar. Modele “bunu CSV yap” deme, metni değiştirebilir.
- YAML’ın alanları ve biçim kuralları `prompt/tc_template.yaml` içinde. Kendi script’ini yazdıracaksan YAML değil `req/<ID>.txt` üretsin: requirement başına bir dosya, içinde sadece metin. Gerisini `draft.sh` yapar.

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

// write(), after every comparison
dv_counter::add("REQ-DEMO-006", content_ok, get_name());

// check_phase
if (expected_q.size() != 0) `uvm_error("STATUS", "an expected packet never came")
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

## OpenCode VM’in içinde dursun

VM’in içine al: derleme, dosyalar ve izinler aynı makinede olur, SSH ve paylaşımlı klasör derdi kalmaz. Tek şart VM’in DeepSeek sunucusuna erişmesi. Erişemiyorsa dışarıda bırak, proje klasörünü iki taraftan da görünür yap ve `settings.sh` içindeki `VM_SSH` satırını doldur. O durumda OpenCode’u WSL içinde çalıştır, script’ler bash ister. SSH yolunu Linux’tan Linux’a denedim, Windows’tan denemedim.

VM’in Linux sürümü eski olsa da OpenCode çalışmalı: 2.6.7 sürümü [RHEL 7 çekirdeği ve glibc 2.17 ile yetinen](https://bun.sh/docs/installation) Bun 1.4.4 ile derlenmiş. RHEL 7’de denemedim, `opencode --version` cevap veriyorsa sorun yok.

```bash
# İnternetli makinede: tek dosyalık program, yaklaşık 130 MB
npm pack @opencode/cli-linux-x64

# VM'de
tar xzf opencode-cli-linux-x64-*.tgz && mkdir -p ~/bin && cp package/bin/opencode ~/bin/
~/bin/opencode --version          # 2.x olmalı
curl http://MODEL-SUNUCUSU:8000/v1/models
```

Model ayarı için paketteki `opencode.example.json` dosyasını `opencode.json` adıyla kaydet. Sunucu adresini ve model adını Windows’taki çalışan ayarından al.

OpenCode 2.6.7 ile sahte bir model sunucusu kurup şunları denedim:

| Davranış | Pakette ne yaptım | Sana düşen |
| --- | --- | --- |
| V2, proje dışındaki klasörlere [varsayılan olarak izin veriyor](https://opencode.ai/docs/migrate-v1/) | Agent’larda her şey kapalı başlıyor, tek tek açılıyor | Yeni agent yazarsan ilk satır `"*"` için `deny` olsun |
| `read` yasağı `grep` aracını kapsamıyor: RTL okuması kapalıyken grep, RTL satırını gösterdi | Hiçbir agent’ta grep yok | `RTL_DIRS` değişirse `tools/install.sh --permissions` |
| Yıldızlı shell izni (`tools/x.sh *` gibi) çıktı yönlendirmeyi engellemiyor: denemede model RTL dosyasının üstüne yazdı | Shell sadece test yazan agent’ta var, o da tek komut: `./compile.sh` | İzin eklersen yıldız kullanma, komutun tamamını yaz |
| `opencode run "/tc ..."` komutu açmıyor, metni tam yetkili `build` agent’ına yolluyor | Toplu işleri script açıp doğru agent’a veriyor | Eğik çizgili komutları sadece arayüzde kullan |
| Shell aracı 2 dakikada komutu arka plana atıyor | Agent, derlemeyi 10 dakika süreyle çağırıyor | Bir şey yok |
| V1, `permissions` listesini değil `permission` alanını kullanıyor | `nightly.sh` V1 görürse başlamıyor | VM’e V2 kur |
| SVN projesinde [`/undo` dosyayı geri getirmiyor](https://opencode.ai/docs/snapshots/), Git istiyor | - | Altyapı promptlarından önce commit et |
| Politika yokken dış sağlayıcıların modelleri de listeleniyor | `opencode.example.json` sadece yerel modele izin veriyor | Aynı `policies` bloğunu VM’de `/etc/opencode/opencode.json` dosyasına koy, [proje ayarı bunu ezemez](https://opencode.ai/docs/policies/) |
| Açılışta `models.opencode.ai` adresine bağlanmayı deniyor | Engelliyken sorunsuz çalıştı | VM internete açıksa bilgi güvenliğine sor |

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

RTL’e dokunmayan ucuz bir telafi var: yeni checker’ı kilitlemeden önce beklenen değeri bir kez bilerek yanlış ver, test kalmalı. Sonucu `lock.sh` kanıt notuna yaz. Checker başına bir düzenleme ve bir koşu ister.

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
| `/req-review <REQ>` | YAML’dan önce | Belirsiz yerler ve sorulacak soru |
| `/tc <REQ>` | Requirement temizse | `tc/draft/` altında YAML |
| `/tc-audit <tc>` | Onaydan önce | Dayanaksız ve eksik satırlar |
| `/find-settings` | Kurulumda bir kez | `settings.sh` için satırlar |
| `/reg-map <dosya>` | Kurulumda, register dokümanı değişince | `code_drafts/constants.svh` |
| `/scan-old <klasör>` | Kurulumda bir kez | Eski test envanteri, örnek adayları |
| `/write-wrapper <dosyalar>` | Kurulumda bir kez | `code_drafts/generated_base_test.svh` |
| `/write-adapter <vip klasörü> <dosya>` | Arayüz başına bir kez | `code_drafts/` altında adapter |
| `/make-example <eski test> <REQ>` | Test türü başına bir kez | `code_drafts/example_<konu>.svh` |
| `/adapt-subscriber <dosya> <REQ...>` | Mevcut subscriber’ı bağlarken | Açık listesi ve düzeltilmiş taslak |
| `/write-subscriber <ad> <REQ...>` | Sabit ya da periyodik paket için yeni subscriber gerekince | Paket subscriber’ı taslağı |
| `/write-predict <ad> <REQ...>` | Yeni scoreboard gerekince | `code_drafts/<ad>.svh` |
| `/write-sva <ad> <REQ>` | Süreli requirement’ta | `code_drafts/<ad>.sv` |
| `/analyze-fail <tc>` | Test kalınca | Olası sebepler, kanıtıyla |
| `/write-defect <tc>` | RTL bug’ı kararından sonra | İngilizce defect metni |
| `/summarize-rejects` | Haftada bir | Skill’e eklenecek kural önerisi |

- `code_drafts/` altına yazılan kod taslaktır. Okur, düzeltir, yerine taşır, `tools/lock.sh` ile kilitlersin.
- `/reg-map` için register tablosunu CSV olarak kaydet. Tablo PDF ya da Word’deyse önce Excel’e aktar.
- Aşağıdaki metinlerde `!` ile başlayan satırı OpenCode kendisi çalıştırır ve çıktısını oraya koyar.
- Promptu başka bir DeepSeek arayüzüne yapıştıracaksan `$1`, `$2` ve `$ARGUMENTS` yerine kendi değerini yaz, `!` satırındaki komutun çıktısını kendin yapıştır. Mesajın başına o komutun agent dosyasındaki metni de ekle (`.opencode/agents/`).

## Requirement’tan YAML’a

### /req-review

```text
Review the requirement below with the eyes of the engineer who will write its test. Do not write a file, do not suggest corrections.

!`tools/draft.sh --show $1`

Look for the answers to these questions ONLY in the text. If the answer is not in the text, that is a problem:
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

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the text or that can be read in two ways.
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
  (copy the text word for word)
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the text. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names and the number of open questions in each.

Answer in Turkish.
````

### /tc-audit

```text
Compare the drafted test case below with the requirement text in it (`req_text`). You did not write this draft, you look for its mistakes. Do not write a file.

!`tools/draft.sh --tc $1`

In this order:
1. For EVERY line in `expected`, quote the words of the requirement it rests on. If there are no words to quote: UNSUPPORTED.
2. For EVERY condition, value and time in the requirement, show the line that tries it. If there is none: MISSING.
3. Do the steps in `stimulus` really create the condition? If not: NOT CREATED, and why.
4. A point that is ambiguous in the requirement but is not in `open_questions`: QUESTION.

Format of the answer:
| Type | Where | Quote or what is missing | What to do |
| --- | --- | --- | --- |
Type: SUPPORTED, UNSUPPORTED, MISSING, NOT CREATED, QUESTION. The ones with a problem first.
After the table one line: the number of lines with a problem. Do not write a sentence that decides, such as "can be approved".

Answer in Turkish.
```

## Kurulum

### /find-settings

```text
Find the right value in this project for the settings marked [VERIFY] in `settings.sh`. Do not change any file, write the result as your answer.

Read first: `settings.sh`, `Makefile`, the files the Makefile includes, the script called by the `sim_debug` target, the `.do`, `.tcl` and `.f` files.

What to find:
1. RUN_CMD: which make variable is connected to `-sv_seed` in the `vsim` call? If there is none, a seed cannot be given today: write which line needs what.
2. SIM_LOG: does the simulation log go to the screen, or to a file with `-l` or `-logfile`? If it is a file, write its path with @TEST@ and @SEED@.
3. WAVE_FILE: path of the `-wlf` file or of the default wave file.
4. RTL_DIRS and TB_DIRS: folders of the files in the compile list.
5. HIERARCHY: name of the top testbench module, name of the DUT instance in it, and name of the env variable in the base test.
6. Does `make sim_debug` without TEST_NAME only compile, or does it also run a default test?
7. In which folder is the `work` library created?

Format of the answer: first the lines to paste into `settings.sh`, each ending with `# source: file:line`. Then one sentence each for 1, 6 and 7.
Do not write a value you did not see in a file, write `NOT FOUND: <setting>`.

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

When you are done write the number of rows in each section, no other explanation.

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
2. Do NOT write a primitive that depends on information you could not find, add it to the `NOT FOUND:` list.
3. Write the file. Do not change the signatures.

Rules:
- Use the call exactly as it works in the existing code, do not try to make it cleaner.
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
4. Do not use any field or function that is not in the list above or in a file you read. Open the definition of a member you are not sure about with `read`. If a row of the table has no source do not write the code, list it as `NOT FOUND:` and stop.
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

## Checker

### /adapt-subscriber

```text
Examine the file `$1`. Requirements it covers: $2
Do not change this file, write your proposal with the same name below `code_drafts/`.

Read first: `$1`, `req/<ID>.txt` for each requirement, `tb/dv_common/packet_watchdog.svh`, `tb/dv_common/dv_counter.svh`.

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
11. The number of comparisons is not counted.
12. Messages or comments are not in English.

# 3. Code with the fewest changes
Close only the gaps you found, do not rewrite comparisons that work. Put `// DV` at the end of every line you add or change.
- Counting: after every comparison `dv_counter::add("<Req ID>", <did it match>, get_name());`
- Packet that never comes: `packet_watchdog`, as described in the comment at its top. Write times as plain numbers in microseconds (`0.2` for 200 ns), not `2.1us`.
- Left over: `uvm_error` in `check_phase` if the queue is not empty.
- Do not change limits and expected values, leave a `DIFFERENCE` to me.
- Translate the messages and comments of the file into English, without changing what they say.

At the end recommend in one sentence: should this file stay, or should a new one be written with `/write-subscriber`, and why.

Answer in Turkish.
```

### /write-subscriber

```text
Write the draft of the subscriber `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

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

At the end write: 3 temporary changes to try before the lock (one bit of the expected content, upper limit of the period below the measured value, limit of the first packet below the measured one). The test must fail in all three, then the values are put back.

Answer in Turkish.
```

### /write-predict

```text
Write the draft of the scoreboard `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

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

At the end write: 5 access sequences to try by hand before the lock, with the expected value of each (for example "write 0x1FFFF to PERIOD, read: 0xFFFF expected").

Answer in Turkish.
```

### /write-sva

````text
Write the draft of the assertion module `$1`: `code_drafts/$1.sv`

!`tools/draft.sh --show $2`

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

Format of the answer, the most likely first, at most 3 items:
1. <class> | evidence: <line of the log or the code, as it is> | to tell them apart look at: <which signal in the waveform, which moment, what you must see to confirm this class>

Forbidden: suggesting to change the expected value, to make the time longer, to widen the mask or to remove the check. If you have no evidence write "no evidence".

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
