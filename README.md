# Satış ve Stok Yönetimi Veritabanı

Muhammet Akduman - Select Bilişim teknik ödevi

Birden fazla depodan satış yapan bir dağıtım firması için hazırladığım SQL Server veritabanı. 20 tablo, sipariş oluşturan bir stored procedure, 3 trigger ve 2 rapor sorgusu var.

## Kurulum

SQL Server 2019 veya üstü gerekiyor. Dosyaları bu sırayla çalıştırın:

1. `01_schema.sql` - veritabanı ve tablolar (SatisStokDB varsa silip yeniden kurar)
2. `02_data.sql` - örnek veri
3. `03_sp.sql` - sp_SiparisOlustur
4. `04_triggers.sql` - trigger'lar
5. `05_query.sql` - Rapor 1 ve Rapor 2

`06_test_senaryolari.sql` ödevde istenmedi, kendi kontrolüm için yazdığım 23 test. ER diyagramı `ER_Diyagrami_v3.png` dosyasında.

Komut satırından tek seferde:

```
sqlcmd -S localhost -E -f 65001 -i 01_schema.sql -i 02_data.sql -i 03_sp.sql -i 04_triggers.sql -i 05_query.sql
```

Testleri çalıştırmak için (01-05 kurulduktan sonra):

```
sqlcmd -S localhost -E -f 65001 -i 06_test_senaryolari.sql
```

Örnek verideki tarihler çalıştırıldığı güne göre üretiliyor, böylece "son 12 ay" raporu her zaman dolu geliyor. SQL Server 2022'de, ayrıca 2019 uyumluluk modunda (compatibility level 150) test ettim.

## Tasarım

Kategoriler ve Çalışanlar kendi tablolarına bağlı: alt kategori üst kategoriyi, çalışan yöneticisini gösteriyor. Ürün-tedarikçi ilişkisi için UrunTedarikci, sipariş-ürün ilişkisi için SiparisDetaylari ara tablolarını kullandım.

Stoklar tablosu her depodaki anlık miktarı tutuyor, stok eksiye düşemiyor (CHECK). Her stok değişikliği ayrıca StokHareketleri tablosuna yazılıyor.

Siparişe sadece müşterinin kendi adreslerinden biri yazılabiliyor. Bunu (MusteriID, AdresID) üzerinden composite FK ile sağladım. Satır tutarı hesaplanan kolon. Sipariş toplamının ara toplam eksi indirime eşit olmasını da CHECK ile zorunlu tuttum.

Her FK için indeks var. Rapor ve SP'nin sık kullandığı sorgular için covering indeksler ekledim.

## sp_SiparisOlustur

```sql
DECLARE @L dbo.SiparisUrunListesi, @ID INT;
INSERT @L VALUES (9, 1), (2, 1);   -- (UrunID, Miktar)
EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT;   -- müşteri, adres, depo, çalışan
```

Ürün listesi tablo tipi parametre (TVP) ile geliyor. Aynı ürün iki kez ya da 0 adetle gönderilemiyor. Müşteri, adres, depo, çalışan ve ürünler transaction açılmadan önce kontrol ediliyor.

İndirim kuralı: Gold %10, Silver %5, kurumsal müşteriye +%3, son 12 ayda 100.000 TL üstü alışveriş yapana +%2. Toplam indirim en fazla %15.

Stok yetmezse sipariş açılmıyor, eksik ürünlerin hepsi tek hata mesajında dönüyor. Sipariş başlığı, satırlar, stok düşümü ve stok hareketi aynı transaction içinde. Biri hata verirse hepsi geri alınıyor.

Aynı ürüne aynı anda iki sipariş gelirse stok eksiye düşmesin diye stok satırlarını UPDLOCK ve HOLDLOCK ile kilitleyerek okuyorum. İkinci sipariş bekliyor, birincisi bitince güncel stoğu görüyor. Farklı ürün sipariş edenler birbirini beklemiyor. Bunu iki ayrı oturumla test ettim. Test sırasında iki gereksiz bekleme çıktı, onları da düzelttim.

Aynı yaklaşımı kendi Spring Boot projemde de kullanıyorum ([stockTrackerMicroservicesMQ](https://github.com/muhammetakduman/stockTrackerMicroservicesMQ)). Stok satırını JPA'da PESSIMISTIC_WRITE ile kilitleyerek okuyorum, bu SQL Server'daki UPDLOCK'un karşılığı. Birden fazla stok satırı kilitlenecekse deadlock olmasın diye kilitleri hep aynı sırayla (stok kalemi ID sırasına göre) alıyorum.

SP dışarıda açılmış bir transaction içinde çağrılıp hata alırsa dıştaki transaction da geri alınır. Deadlock (1205) gelirse işlemin uygulama tarafında tekrar denenmesi gerekir.

Hata kodları:

| Kod | Anlamı |
|---|---|
| 50001 | Ürün listesi boş |
| 50002 | Müşteri yok veya pasif |
| 50003 | Adres bu müşteriye ait değil |
| 50004 | Depo yok veya pasif |
| 50005 | Çalışan yok veya pasif |
| 50006 | Geçersiz veya satışa kapalı ürün |
| 50007 | Ürün işlem sırasında satışa kapatıldı |
| 50010 | Yetersiz stok |
| 50020 | İptal edilmiş siparişe iade |
| 50021 | İade, satılan miktarı aşıyor |
| 50022 | Sipariş satırı bulunamadı |
| 50023 | İade kaydı değiştirilemez |

## Trigger'lar

SQL Server'da BEFORE trigger olmadığı için AFTER ve INSTEAD OF kullandım. Trigger komut başına bir kez çalıştığından hepsini çok satırlı işleme göre yazdım.

- `trg_Urunler_FiyatDegisim` (AFTER UPDATE): fiyatı gerçekten değişen ürünlerin eski ve yeni fiyatını FiyatGecmisi tablosuna yazıyor.
- `trg_Iadeler_StokIade` (INSTEAD OF INSERT): iptal edilmiş siparişe ve satılandan fazla iadeye izin vermiyor. Geçerli iadede stoğu siparişin çıktığı depoya geri ekliyor, stok hareketi yazıyor. İlk halinde AFTER trigger'dı. Aynı satıra aynı anda iki iade gelince deadlock riski gördüm, önce kilitleyip sonra yazmak için INSTEAD OF'a çevirdim.
- `trg_Iadeler_Degistirilemez` (INSTEAD OF UPDATE, DELETE): iade stoğa işlendiği için sonradan değiştirilemiyor. Düzeltme gerekirse ters stok hareketi girilmeli.

## Raporlar

Rapor 1, son 12 ayı ana kategori, şehir ve ay bazında gösteriyor: brüt ciro, iade, net ciro, müşteri ve sipariş sayısı, ortalama sepet, önceki aya göre değişim, kategorinin en çok satan ürünü, ödemesi tamamlanmamış ve kargoya verilmemiş sipariş sayısı.

Kategori ağacını recursive CTE ile ana kategoriye bağladım. Önceki ay için LAG, en çok satan ürün için ROW_NUMBER kullandım. Satış olmayan ayları 0 ile doldurdum, yoksa LAG boş ayı atlayıp yanlış ayla kıyaslıyordu.

En çok satan ürün net adede göre seçiliyor, eşitlikte net ciro, sonra UrunID. Her zaman tek ürün dönüyor. Eşit olanların hepsi istenirse ROW_NUMBER yerine RANK kullanılabilir.

Rapor 2, her departmanda son 12 ayın net satışına göre ilk 3 çalışanı ve yöneticisini listeliyor. Satışı olmayan departmanlar da listede görünüyor.

Rapor 1 tek sorgu: başındaki tarih değişkenlerinden sonra tek bir WITH ... SELECT ifadesi. Departman raporunun kırılımı farklı olduğu için onu ayrı sorgu olarak yazdım.

Raporlarda yaptığım varsayımlar:

- Son 12 ay, içinde bulunulan ayı da kapsıyor.
- Tutarlar TL ve KDV hariç.
- İptal siparişler ciroya girmiyor.
- İade, ürünün satıldığı aydan düşülüyor.
- Şehir, teslimat adresinin şehri.
- Ürün ve müşterinin güncel kategori/segment bilgisi kullanılıyor.
- Ortalama sepet = brüt ciro / sipariş sayısı (sipariş anındaki sepet, iadeler düşülmeden).

## İndeks ve performans notları

Siparişlerdeki tarih filtresi covering indeks (IX_Siparisler_Tarih) üzerinden okunuyor, ana tabloya dönmüyor. SiparisDetaylari ve Kargolar'da Key Lookup var. Veri büyürse şu indeksler eklenebilir:

- `SiparisDetaylari(SiparisID) INCLUDE (UrunID, Miktar, SatirTutari)`
- `Kargolar(SiparisID) INCLUDE (KargoyaVerilisTarihi)`

CTE'ler SQL Server'da saklanmıyor, kullanıldıkları her yerde tekrar hesaplanıyor. Veri büyürse ara sonucu #temp tabloya almak denenebilir, ama hangisinin hızlı olduğuna ölçerek karar vermek gerekir. Çok büyük veride SiparisDetaylari için columnstore indeks de düşünülebilir.

## Uygulama tarafı

Deadlock (1205) gelirse uygulama işlemi birkaç kez yeniden denemeli. Kendi projemde ([stockTrackerMicroservicesMQ](https://github.com/muhammetakduman/stockTrackerMicroservicesMQ)) RabbitMQ consumer'larında retry policy, olaylar kaybolmasın diye de outbox tablosu kullandım. Bu veritabanında sipariş sonrası olay yayınlanacaksa aynı yapı uygulanabilir.

## Bilinen eksikler

- `01_schema.sql` veritabanını silip yeniden kuruyor, sadece kurulum ve demo için.
- Sipariş iptali için ayrı bir prosedür yok. Örnek verideki iptal siparişlerin stoğu stok hareketiyle geri alındı.
- Kategori ve yönetici ilişkisinde A->B->A gibi döngüler veritabanında engellenmiyor.
- Örnek verideki indirimler sadece segment ve kurumsal kuralına göre üretildi. SP ise kuralın tamamını uyguluyor.
- Sipariş adrese ID ile bağlı. Müşteri adresini sonradan değiştirirse eski siparişlerde de yeni adres görünür. Gerçek sistemde sipariş anındaki adresin kopyasını siparişe de yazmak gerekir.
