# Kurulum ve kullanım (Türkçe)

Bu klasör (`tr/`) sadece senin için: ekran mesajlarının Türkçesi, rehber, günlük liste, sabah özeti (`ozet.txt`). Kanıt sayılan hiçbir dosya buna bağlı değildir. SVN'e koymak zorunda değilsin (bölüm 4).

## 1. Kurulum (VM'de)

```bash
unzip dv_automation.zip && cd dv_automation
bash selftest/run.sh                 # script'ler bu makinede çalışıyor mu. Sonda "0 FAILED" görmelisin, gerçek projeye dokunmaz
bash tools/install.sh /proje/yolu    # projeye kurar, var olan dosyayı ezmez (yanına .new koyar)
cd /proje/yolu
vi settings.sh                       # [VERIFY] satırları. Bulmana /find-settings komutu yardım eder
tools/install.sh --permissions       # RTL_DIRS'i agent izinlerine işler
```

OpenCode V2 gerekir (`opencode --version`). V1 bu izin dosyalarını yok sayar, script'ler V1'de başlamaz.
Model ayarı: `opencode.example.json` dosyasını `opencode.json` yap, sunucu adresini ve model adını yaz.

## 2. Testbench'e bağlama (bir kez)

1. `tb/dv_common/dv_common_pkg.sv` derleme listene girer. Adres ve veri genişliğini, `bus_err_e` değerlerini projene göre değiştir. Derleme satırında `-timescale` yoksa ekle (ör. `-timescale 1ns/1ps`): pakette zaman birimi yazılı, sizinkilerde yazılı değilse simülatör uyarı ya da hata verebilir.
2. `generated_base_test.template.svh` ve `generated_test_pkg.template.sv` dosyalarını `.template` olmadan kopyala, TODO'ları doldur (`/write-wrapper`).
3. `+incdir`: `tb/dv_common`, `tests`, `prompt`. `prompt/constants.svh` dosyasını register dokümanından çıkar (`/reg-map`).
4. `prompt/tasks.svh` içinden, projende yazılmamış primitifi kullanan satırları sil. Kendi örneklerini koyunca `tests/examples/` altındaki üç dosyayı da sil, uydurma projeye aitler.
5. Derleme çıktısı (`work`) paylaşımlı klasörde değil, VM'in kendi diskinde olsun. Şu an nerede olduğunu `/find-settings` söyler.
6. Paket gönderen arayüzler: `tools/scan_vip.sh <vip klasörü> <mevcut subscriber>` VIP'nin alanlarını ve zaman fonksiyonlarını listeler. Sonra ya `/adapt-subscriber` (mevcut kod kalır, eksikleri kapanır) ya da `/write-adapter` ve `/write-subscriber` (yeni subscriber).
7. Mevcut testbench'inde Türkçe mesaj ve yorum var mı: `tools/lang_check.sh tb tests`. Bulduklarını çevir, log'a onlar da basıyor.
8. Bitince kilitle: `tools/lock.sh common "review <no>" tb/dv_common/*.sv* <base test>`

## 3. Hangi dosya ne yapar

| Dosya | Ne yapar |
| --- | --- |
| `approve.sh <tc>` | Requirement ile beklenen sonucu gösterir, onayını alır |
| `nightly.sh` | Onaylı test case'leri AI'a yazdırır, denetler, derler, 3 seed koşar. `--rerun <tc>` AI'sız yeniden ölçer, `--dry-run` ön kontrol |
| `check.sh <dosya>` | Yasak yapıları ve İngilizce olmayan metni bulur. `compile.sh`: derler, sadece hata satırlarını basar |
| `packet.sh <tc>` | İnceleme paketini çıkarır (nightly.sh kendisi çağırır) |
| `accept.sh <tc> [dk]`, `reject.sh <tc> <kod> "..." [dk]` | Kararını kaydeder. Açıklamayı İngilizce yaz, kayda giriyor |
| `tools/split_reqs.sh`, `draft.sh`, `yaml_check.sh` | Requirement listesi -> YAML |
| `tools/lock.sh`, `independent.sh`, `official_run.sh` | Checker kilidi, bağımsız review kaydı, resmi koşu |
| `tools/trace.sh`, `weekly.sh` | Trace matrisi, haftalık ölçüm |
| `tools/lang_check.sh [klasör]` | Kanıtta, testbench'te ya da log'da kalan Türkçeyi satırıyla gösterir. Argümansız: hepsi |
| `tools/scan_vip.sh` | VIP klasöründen transaction sınıflarını, zaman fonksiyonlarını ve zaman birimini çıkarır. Sadece okur |
| `tb/dv_common/base_packet_subscriber.svh` | Sabit paket: içerik, periyot, ilk paket, paket süresi. Projede sadece `setup()` yazılır |
| `tb/dv_common/packet_watchdog.svh` | Hiç gelmeyen paketi yakalar, mevcut subscriber'a da eklenir |
| `.opencode/` | 4 agent, 16 komut (hazır promptlar), `uvm-test` skill'i |
| `tr/rehber.md` | İçeride yapılacaklar sırayla, öneriler, 16 promptun metni |
| `tr/gunluk_kontrol_listesi.md` | Günlük akış, 1 sayfa |
| `prompt/tc_template.yaml` | Test case şablonu: alanlar, kim doldurur, biçim kuralları |
| `prompt/example_tc.yaml`, `docs/sample_review_packet.md` | Örnek test case ve doldurulmuş inceleme paketi |

## 4. SVN

```bash
svn propset svn:ignore -F - . <<< $'build\ncode_drafts\nopencode.json\ntr'   # tr'yi depoya koyacaksan \ntr kısmını çıkar
svn add --depth empty log && svn propset svn:ignore '*' log    # klasör girer, içindekiler girmez
svn propset svn:ignore generated_list.svh tests                # nightly.sh sürekli yeniden yazar
svn propset svn:needs-lock '*' <kilitli checker dosyaları>     # çalışma kopyasında salt okunur olur
# günlük commit
svn add --force -q tc tests reviews req checker_locks.csv
svn add --force -q log/accepted.csv log/independent_review.csv log/rejected.csv   # karar kayıtları
svn status | awk '/^!/ { print $2 }' | xargs -r svn rm -q
svn commit -m "tc_demo_001_01: REQ-DEMO-001 accepted"
```

Commit mesajları da kayıttır, İngilizce yaz.
`tr/` klasörünü başka bir makineye taşımazsan dil denetimi orada sadece Türkçe harfleri yakalar, kelime listesi (`tr/words.txt`) olmadan "deger", "beklenen" gibi kelimeleri kaçırır.
Resmi koşunun kanıtı `official/` altına yazılır, kendi arşiv kuralına göre sakla.
Gece koşusu için ayrı bir çalışma kopyası kullan: `nightly.sh` test listesini ve derleme klasörünü değiştirir, gündüz işinle çakışır.

## 5. Deneme projesi

`example_project/` uydurma bir zamanlayıcıdır. Gerçek projeden önce akışı bununla dene:

```bash
cp -r example_project ~/trial && bash tools/install.sh ~/trial && cd ~/trial
cp opencode.example.json opencode.json && vi opencode.json
tools/split_reqs.sh req_list.csv ID Text
./approve.sh tc_demo_001_01 && ./nightly.sh
```

`tc_demo_001_02` bilerek hatalıdır: fail analizi ve ret akışını denemek için. `REQ-DEMO-005` bilerek belirsizdir: `/req-review` için.
`tc_demo_003_01`, `tc_demo_004_01` ve `tc_demo_006_01` checker bekler:

```bash
tools/lock.sh "sva a_irq" "trial" tb/demo_sva.sv
tools/lock.sh "scoreboard timer_sb" "trial" tb/demo_env.svh
tools/lock.sh "subscriber status_sub" "trial" tb/demo_env.svh
```

## 6. Ne denendi, ne denenmedi

| Denendi | Denenmedi |
| --- | --- |
| Script'ler: sahte log ve sahte modelle 105 kontrol (bash 5.2; gawk, mawk, busybox awk) | Senin Makefile'ın, Questa 2020.1 ve 2025, gerçek Questa log'u |
| SV dosyaları ve örnek testler: UVM 2020 ile gerçek simülasyon (Verilator), UVM 1.1d ve 1.2 ile hatasız derleme (slang) | QVIP bağlantısı, eski bash (4.2-4.4) |
| Paket subscriber'ı: 29 durum (geç, erken, bozuk, eksik, fazla, hiç gelmeyen, reset ortasında, yanlış zaman birimi...) | Uzun periyotlu gerçek trafik |
| `scan_vip.sh`: UVM kütüphanesinin 328 sınıfı üzerinde gerçek bir ayrıştırıcıyla (slang) karşılaştırma | Gerçek VIP klasörü, şifreli dosyalar |
| Agent izinleri ve komutlar: gerçek OpenCode 2.6.7, sahte model sunucusu | DeepSeek'in bu promptlara vereceği cevabın kalitesi |
| Dil denetimi: 425 bin satır açık kaynak SystemVerilog'da yanlış alarm yok | Senin projendeki register ve sinyal isimleri (Türkçe olan varsa `settings.sh` içinde `LANG_ALLOW`) |
| `VM_SSH` yolu: Linux'tan Linux'a gerçek SSH ile | `VM_SSH` yolu Windows'tan (WSL gerekir), `example_project/Makefile` içindeki Questa hedefleri |
