# Günlük kontrol listesi

## Sabah: gece ne oldu (`cat tr/ozet.txt`, İngilizcesi `log/summary.txt`)

- [ ] `DURDU` satırı varsa önce onu çöz: model, lisans, bozulan kilit ya da izinsiz yazma.
- [ ] **forbidden**: `log/<tc>/check.txt`. Modelin hatasıysa `./reject.sh <tc> R9 "..."`. Force gerçekten gerekiyorsa task'ı wrapper'a sen yaz, gerekçesini ve Req ID'sini kilit notuna geç.
- [ ] **missing**: `log/<tc>/missing.txt`. Bir tekniğin task'ı eksikse özet `/use-technique ...` komutunu yazar. Task ya da sabiti ekle, `tools/lock.sh common "..." <dosya>`, sonra `mv tc/missing/<tc>.yaml tc/approved/`.
- [ ] **not_compiled**: `log/<tc>/compile.txt`. Küçük hatayı elle düzelt, `./nightly.sh --rerun <tc>`. Aynı hata 2 testte varsa skill'e kural olarak yaz.
- [ ] **fail**: özetin sonunda kalan testler ilk hatalarına göre gruplu (`G1: 4 test ...`). Her gruptan bir teste bak: OpenCode'da `/analyze-fail <tc>`, sonra kararı sen ver:

| Karar | Yapılacak |
| --- | --- |
| RTL bug'ı | `/write-defect <tc>`, Excel'e işle. Test case fail'de kalır, RTL düzelince `./nightly.sh --rerun <tc>` |
| Test hatası | `./reject.sh <tc> R4` (uyaran), `R5` (sahte check) ya da `R6` (yer/zaman) |
| Checker hatası | `./reject.sh <tc> R8`, checker'ı düzelt, kilitle, onu kullanan bütün testleri yeniden koş |
| Requirement sorunu | `./reject.sh <tc> R2 "..."`, soruyu requirement sahibine gönder |
| Beklenen değer yanlış | `./reject.sh <tc> R1 "..."`. Değeri sırf test geçsin diye değiştirme |

- [ ] Sebebi bulunca kaydet: `tools/triage.sh decide G1 rtl "Reset value of PERIOD is wrong, DR-12"` (sınıflar: `rtl`, `test`, `checker`, `requirement`, `infrastructure`). Aynı hata tekrar gelince yanında bu not çıkar. Sadece nottur, testi geçirmez.

Tırnak içindeki açıklama kayda giriyor: İngilizce yaz, script Türkçeyi kabul etmez.

## İnceleme: kafan tazeyken, tek oturumda en fazla 6-8 paket

- [ ] `reviews/<tc>.md`: önce sadece requirement'ı oku, beklenen sonucu kendin söyle, sonra bölüm 2 ile karşılaştır.
- [ ] En üstteki uyarıların (WARNINGS) her birine cevabın olsun. `NEW` varsa benzer bir ister daha önce görülmedi: o testi en dikkatli sen oku, kodda `// OWN SOLUTION:` satırlarına bak.
- [ ] Bölüm 3 ve 4: koşul gerçekten kuruluyor mu, check doğru anda mı?
- [ ] Listeyi işaretle, notunu İngilizce yaz, `./accept.sh <tc> <dakika>` ya da `./reject.sh <tc> <kod> "<açıklama>" <dakika>`.

Paketteki 4 maddenin Türkçesi: beklenen sonuç requirement'tan geliyor · uyaran requirement'taki koşulu gerçekten kuruyor · check doğru sinyale/değere doğru anda bakıyor · sınır ve hata durumları kapsanıyor.

## Yeni iş: gece için kuyruk doldur

- [ ] Önce VP'de olmayanlar: `tools/draft.sh --not-in-vp`. Sonra kalanlar: `tools/draft.sh --limit 10` ya da tek tek `/tc <REQ>`.
- [ ] Her taslak için `/tc-audit <tc>`. `VP DIFFERENCE` yazan soruda RS'e bak: RS haklıysa VP'yi düzelt, sonra `open_questions` alanını boşalt.
- [ ] `req/library.csv` (kütüphane açıksa): hangi ister tanıdık, hangisi `NEW`, tanıdıkların farkı ne.
- [ ] Açık soruları gönder, cevaplananları `./approve.sh <tc>` ile onayla.
- [ ] `waiting_checker` boş değilse checker'ı yaz, `/test-checker <isim> <Req ID'ler>` ile sınama listesini çıkar, `tools/checker_test.sh "subscriber <isim>"` ile dene, geçince kilitle.

## Akşam, çıkmadan

- [ ] `svn update`, `svn status`, kabul edilenleri commit et (komutlar `tr/kurulum.md` bölüm 7'de).
- [ ] `tmux new -s night`, içinde `./nightly.sh --dry-run`. `PROVA TAMAM` gördüysen `./nightly.sh`, sonra Ctrl-b d.
- [ ] VM'de ve VM'in koştuğu bilgisayarda uyku kapalı.

## Haftada bir

- [ ] `tools/technique.sh`: onay bekleyen teknik var mı? Elle yazdığın bir testte yeni bir yol kullandıysan `/learn <ne yaptığın> <test dosyası>`.
- [ ] `tools/weekly.sh`, `/summarize-rejects`. Beğendiğin kuralı skill'e ekle, `version` değerini 1 artır.
- [ ] `tools/req_log.sh`: hiçbir log'da kontrol edilmeyen requirement kaldı mı? Liste `log/req_log.csv`: hangi log hangi requirement'ı kaç kez kontrol etmiş.
- [ ] `tools/trace.sh`: test case'i olmayan requirement kaldı mı? `vp/update.csv` satırlarını VP'ye işle.
- [ ] RS ya da VP güncellendiyse yeni CSV'yi yeniden oku (`split_reqs.sh`, `split_vp.sh`). Etkilenen test case'leri script yazar.
- [ ] `tools/lang_check.sh`: kanıtta Türkçe kalmış mı?
