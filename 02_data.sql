-- 02_data.sql - Örnek veri
-- 01'den hemen sonra, trigger'lar kurulmadan çalıştırılmalı. Tarihler GETDATE()'e göre üretiliyor.

USE SatisStokDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Hepsi tek transaction: bir yerde hata olursa yarım veri kalmasın
BEGIN TRANSACTION;

SET IDENTITY_INSERT dbo.Ulkeler ON;
INSERT dbo.Ulkeler (UlkeID, UlkeAdi, UlkeKodu) VALUES
 (1, N'Türkiye', 'TR'), (2, N'Almanya', 'DE'), (3, N'Güney Kore', 'KR'),
 (4, N'Amerika Birleşik Devletleri', 'US'), (5, N'Çin', 'CN');
SET IDENTITY_INSERT dbo.Ulkeler OFF;

SET IDENTITY_INSERT dbo.Sehirler ON;
INSERT dbo.Sehirler (SehirID, UlkeID, SehirAdi, PlakaKodu) VALUES
 (1, 1, N'İstanbul', 34), (2, 1, N'Ankara', 6),  (3, 1, N'İzmir', 35),  (4, 1, N'Bursa', 16),
 (5, 1, N'Antalya', 7),   (6, 1, N'Kocaeli', 41),(7, 1, N'Konya', 42),  (8, 1, N'Adana', 1),
 (9, 2, N'Berlin', NULL), (10, 2, N'Stuttgart', NULL), (11, 3, N'Seul', NULL),
 (12, 4, N'Cupertino', NULL), (13, 5, N'Pekin', NULL);
SET IDENTITY_INSERT dbo.Sehirler OFF;

SET IDENTITY_INSERT dbo.Kategoriler ON;
INSERT dbo.Kategoriler (KategoriID, KategoriAdi, UstKategoriID) VALUES
 (1, N'Elektronik', NULL), (2, N'Ev & Yaşam', NULL), (3, N'Ofis & Kırtasiye', NULL),
 (4, N'Bilgisayar', 1), (5, N'Telefon & Aksesuar', 1),
 (6, N'Dizüstü Bilgisayar', 4), (7, N'Bilgisayar Bileşenleri & Çevre Birimleri', 4),
 (8, N'Akıllı Telefon', 5), (9, N'Telefon Aksesuarları', 5),
 (10, N'Mutfak', 2), (11, N'Küçük Ev Aletleri', 10), (12, N'Mobilya', 2),
 (13, N'Kırtasiye', 3), (14, N'Ofis Mobilyası', 3);
SET IDENTITY_INSERT dbo.Kategoriler OFF;

SET IDENTITY_INSERT dbo.Markalar ON;
INSERT dbo.Markalar (MarkaID, MarkaAdi, UlkeID) VALUES
 (1, N'Lenovo', 5), (2, N'Samsung', 3), (3, N'Apple', 4), (4, N'Arçelik', 1), (5, N'Vestel', 1),
 (6, N'Bosch', 2), (7, N'Logitech', NULL), (8, N'Faber-Castell', 2), (9, N'Koleksiyon', 1), (10, N'Kingston', 4);
SET IDENTITY_INSERT dbo.Markalar OFF;

SET IDENTITY_INSERT dbo.Urunler ON;
INSERT dbo.Urunler (UrunID, UrunKodu, UrunAdi, KategoriID, MarkaID, BirimFiyat, KDVOrani) VALUES
 (1,  'NB-LEN-E14',   N'Lenovo ThinkPad E14 Gen 5',          6, 1, 32000.00, 20),
 (2,  'NB-APL-MBA13', N'Apple MacBook Air 13" M3',           6, 3, 52000.00, 20),
 (3,  'NB-SAM-BOOK4', N'Samsung Galaxy Book4',               6, 2, 28000.00, 20),
 (4,  'CMP-KNG-SSD1', N'Kingston NV2 1TB NVMe SSD',          7, 10, 2400.00, 20),
 (5,  'CMP-KNG-RAM16',N'Kingston Fury 16GB DDR5 RAM',        7, 10, 1900.00, 20),
 (6,  'CMP-LOG-MXK',  N'Logitech MX Keys Klavye',            7, 7, 3800.00, 20),
 (7,  'CMP-LOG-MXM',  N'Logitech MX Master 3S Mouse',        7, 7, 3300.00, 20),
 (8,  'TEL-SAM-S24',  N'Samsung Galaxy S24 256GB',           8, 2, 45000.00, 20),
 (9,  'TEL-APL-IP15', N'Apple iPhone 15 128GB',              8, 3, 55000.00, 20),
 (10, 'TEL-SAM-A55',  N'Samsung Galaxy A55 128GB',           8, 2, 17000.00, 20),
 (11, 'AKS-SAM-25W',  N'Samsung 25W Şarj Adaptörü',          9, 2,   650.00, 20),
 (12, 'AKS-APL-USBC', N'Apple USB-C Şarj Kablosu 1m',        9, 3,   900.00, 20),
 (13, 'AKS-SAM-BUDS', N'Samsung Galaxy Buds FE',             9, 2,  2800.00, 20),
 (14, 'AKS-LOG-STND', N'Logitech Telefon Standı',            9, 7,   450.00, 20),
 (15, 'KEA-ARC-KHV',  N'Arçelik Telve Türk Kahvesi Makinesi',11, 4, 2600.00, 20),
 (16, 'KEA-BSH-BLND', N'Bosch Blender Seti',                 11, 6, 3200.00, 20),
 (17, 'KEA-VST-AIRF', N'Vestel Airfryer XL',                 11, 5, 4100.00, 20),
 (18, 'KEA-ARC-CAY',  N'Arçelik Çaycı Çay Makinesi',         11, 4, 2900.00, 20),
 (19, 'KEA-BSH-TOST', N'Bosch Tost Makinesi',                11, 6, 2200.00, 20),
 (20, 'MTF-BSH-KTL',  N'Bosch Su Isıtıcı (Kettle)',          10, 6, 1500.00, 20),
 (21, 'MOB-KLK-KTP',  N'Koleksiyon Kitaplık',                12, 9, 7500.00, 20),
 (22, 'MOB-KLK-SHP',  N'Koleksiyon Orta Sehpa',              12, 9, 4200.00, 20),
 (23, 'MOB-VST-TVU',  N'Vestel TV Ünitesi',                  12, 5, 5600.00, 20),
 (24, 'KRT-FC-KRS12', N'Faber-Castell Kurşun Kalem 12''li',  13, 8,  180.00, 20),
 (25, 'KRT-FC-BOY36', N'Faber-Castell Kuru Boya 36''lı',     13, 8,  420.00, 20),
 (26, 'KRT-FC-DLM',   N'Faber-Castell Dolma Kalem',          13, 8, 1250.00, 20),
 (27, 'KRT-FC-DFT5',  N'Faber-Castell A4 Defter 5''li',      13, 8,  260.00, 20),
 (28, 'OFM-KLK-KLT',  N'Koleksiyon Ergonomik Ofis Koltuğu',  14, 9, 12500.00, 20),
 (29, 'OFM-KLK-MSA',  N'Koleksiyon Çalışma Masası 160cm',    14, 9, 9800.00, 20),
 (30, 'OFM-KLK-DLP',  N'Koleksiyon Çekmeceli Dosya Dolabı',  14, 9, 6400.00, 20);
SET IDENTITY_INSERT dbo.Urunler OFF;

SET IDENTITY_INSERT dbo.Tedarikciler ON;
INSERT dbo.Tedarikciler (TedarikciID, FirmaAdi, VergiNo, SehirID, Telefon, Email) VALUES
 (1, N'Bilge Bilişim Dağıtım A.Ş.',   '1234567801', 1, '02121110001', N'satis@bilgebilisim.com.tr'),
 (2, N'Anadolu Elektronik Ltd. Şti.', '1234567802', 2, '03122220002', N'info@anadoluelektronik.com.tr'),
 (3, N'Ege Teknoloji Toptan A.Ş.',    '1234567803', 3, '02323330003', N'siparis@egeteknoloji.com.tr'),
 (4, N'Marmara Beyaz Eşya Dağıtım',   '1234567804', 4, '02244440004', N'bayi@marmarabeyaz.com.tr'),
 (5, N'Akdeniz Ev Ürünleri Ltd.',     '1234567805', 5, '02425550005', N'info@akdenizev.com.tr'),
 (6, N'Körfez Lojistik ve Ticaret',   '1234567806', 6, '02626660006', N'tedarik@korfezticaret.com.tr'),
 (7, N'Konya Ofis Malzemeleri A.Ş.',  '1234567807', 7, '03327770007', N'satis@konyaofis.com.tr'),
 (8, N'Çukurova Mobilya Tedarik',     '1234567808', 8, '03228880008', N'info@cukurovamobilya.com.tr');
SET IDENTITY_INSERT dbo.Tedarikciler OFF;

;WITH U AS (SELECT UrunID, BirimFiyat FROM dbo.Urunler)
-- Her ürüne bir tercihli tedarikçi, her 3. ürüne ikinci bir tedarikçi
INSERT dbo.UrunTedarikci (UrunID, TedarikciID, AlisFiyati, TeslimSuresiGun, TercihliMi)
SELECT UrunID, ((UrunID - 1) % 8) + 1, ROUND(BirimFiyat * 0.70, 2), 3 + UrunID % 5, 1 FROM U
UNION ALL
SELECT UrunID, ((UrunID + 2) % 8) + 1, ROUND(BirimFiyat * 0.74, 2), 7 + UrunID % 7, 0 FROM U
WHERE UrunID % 3 = 0;

SET IDENTITY_INSERT dbo.Depolar ON;
INSERT dbo.Depolar (DepoID, DepoKodu, DepoAdi, SehirID, AktifMi) VALUES
 (1, 'IST-01', N'İstanbul Hadımköy Ana Depo', 1, 1),
 (2, 'ANK-01', N'Ankara Sincan Depo',         2, 1),
 (3, 'IZM-01', N'İzmir Kemalpaşa Depo',       3, 1),
 (4, 'BUR-01', N'Bursa Nilüfer Depo',         4, 1),
 -- Pasif depo: SP'nin pasif depo kontrolünü test etmek için
 (5, 'ANT-01', N'Antalya Depo (kapalı)',      5, 0);
SET IDENTITY_INSERT dbo.Depolar OFF;

SET IDENTITY_INSERT dbo.Departmanlar ON;
INSERT dbo.Departmanlar (DepartmanID, DepartmanAdi) VALUES
 (1, N'Genel Müdürlük'), (2, N'Bireysel Satış'), (3, N'Kurumsal Satış'),
 (4, N'Bölge Satış'), (5, N'Lojistik'), (6, N'Finans');
SET IDENTITY_INSERT dbo.Departmanlar OFF;

SET IDENTITY_INSERT dbo.Calisanlar ON;
INSERT dbo.Calisanlar (CalisanID, Ad, Soyad, Email, Unvan, DepartmanID, YoneticiID, IseGirisTarihi) VALUES
 (1,  N'Ahmet',  N'Yılmaz',  N'ahmet.yilmaz@firma.com.tr',  N'Genel Müdür',              1, NULL, '2015-03-01'),
 (2,  N'Elif',   N'Kaya',    N'elif.kaya@firma.com.tr',     N'Bireysel Satış Müdürü',    2, 1,    '2017-06-12'),
 (3,  N'Can',    N'Demir',   N'can.demir@firma.com.tr',     N'Kurumsal Satış Müdürü',    3, 1,    '2016-09-05'),
 (4,  N'Zeynep', N'Çelik',   N'zeynep.celik@firma.com.tr',  N'Bölge Satış Müdürü',       4, 1,    '2018-01-15'),
 (5,  N'Burak',  N'Şahin',   N'burak.sahin@firma.com.tr',   N'Lojistik Müdürü',          5, 1,    '2017-11-20'),
 (6,  N'Ayşe',   N'Arslan',  N'ayse.arslan@firma.com.tr',   N'Finans Müdürü',            6, 1,    '2016-04-04'),
 (7,  N'Mehmet', N'Öztürk',  N'mehmet.ozturk@firma.com.tr', N'Satış Temsilcisi',         2, 2,    '2020-02-03'),
 (8,  N'Selin',  N'Aydın',   N'selin.aydin@firma.com.tr',   N'Satış Temsilcisi',         2, 2,    '2021-05-17'),
 (9,  N'Emre',   N'Koç',     N'emre.koc@firma.com.tr',      N'Kıdemli Satış Temsilcisi', 2, 2,    '2019-08-26'),
 (10, N'Deniz',  N'Kurt',    N'deniz.kurt@firma.com.tr',    N'Satış Temsilcisi',         2, 2,    '2022-10-10'),
 (11, N'Gizem',  N'Yıldız',  N'gizem.yildiz@firma.com.tr',  N'Kurumsal Müşteri Yöneticisi', 3, 3, '2019-03-11'),
 (12, N'Onur',   N'Polat',   N'onur.polat@firma.com.tr',    N'Kurumsal Müşteri Yöneticisi', 3, 3, '2020-07-01'),
 (13, N'Merve',  N'Şimşek',  N'merve.simsek@firma.com.tr',  N'Kurumsal Satış Uzmanı',    3, 3,    '2023-01-09'),
 (14, N'Hakan',  N'Erdoğan', N'hakan.erdogan@firma.com.tr', N'Bölge Satış Temsilcisi',   4, 4,    '2018-12-03'),
 (15, N'Ece',    N'Güneş',   N'ece.gunes@firma.com.tr',     N'Bölge Satış Temsilcisi',   4, 4,    '2021-09-13'),
 (16, N'Serkan', N'Aksoy',   N'serkan.aksoy@firma.com.tr',  N'Bölge Satış Temsilcisi',   4, 4,    '2022-04-25'),
 (17, N'Tolga',  N'Uçar',    N'tolga.ucar@firma.com.tr',    N'Depo Sorumlusu',           5, 5,    '2019-05-06'),
 (18, N'Pınar',  N'Bulut',   N'pinar.bulut@firma.com.tr',   N'Muhasebe Uzmanı',          6, 6,    '2020-11-16');
SET IDENTITY_INSERT dbo.Calisanlar OFF;

;WITH N AS (SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
-- 40 müşteri. Her 5.'si kurumsal, segmentler mod ile dağıtılıyor.
INSERT dbo.Musteriler (Ad, Soyad, FirmaAdi, Email, Telefon, MusteriTipi, Segment, KayitTarihi)
SELECT A.Ad, S.Soyad,
       CASE WHEN n % 5 = 0 THEN S.Soyad + N' Ticaret A.Ş.' END,
       CONCAT(N'musteri', n, N'@ornekmail.com'),
       CONCAT('05', 30 + n % 25, RIGHT('0000000' + CAST(n * 7919 % 10000000 AS VARCHAR(7)), 7)),
       CASE WHEN n % 5 = 0 THEN 'Kurumsal' ELSE 'Bireysel' END,
       CASE WHEN n % 7 = 0 THEN 'Gold' WHEN n % 3 = 0 THEN 'Silver' ELSE 'Standart' END,
       DATEADD(DAY, -(420 + n * 6), CAST(GETDATE() AS DATE))
FROM N
CROSS APPLY (SELECT CHOOSE(n % 10 + 1, N'Ali', N'Fatma', N'Mustafa', N'Zehra', N'Hüseyin', N'Esra',
                                       N'İbrahim', N'Büşra', N'Yusuf', N'Gamze') AS Ad) A
CROSS APPLY (SELECT CHOOSE(n % 8 + 1, N'Aslan', N'Doğan', N'Kılıç', N'Özdemir', N'Tekin',
                                      N'Karaca', N'Yavuz', N'Avcı') AS Soyad) S
ORDER BY n;

;WITH N AS (SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
INSERT dbo.MusteriAdresleri (MusteriID, SehirID, AdresBasligi, AcikAdres, PostaKodu, VarsayilanMi)
SELECT n, ((n - 1) % 8) + 1, N'Ev',
       CONCAT(N'Cumhuriyet Mah. ', n, N'. Sokak No:', n % 40 + 1, N' Daire:', n % 12 + 1),
       CONCAT(10 + ((n - 1) % 8) * 4, '000'), 1
FROM N ORDER BY n;

;WITH N AS (SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
INSERT dbo.MusteriAdresleri (MusteriID, SehirID, AdresBasligi, AcikAdres, PostaKodu, VarsayilanMi)
SELECT n, ((n + 3) % 8) + 1, N'İş',
       CONCAT(N'Atatürk Cad. İş Merkezi No:', n * 3, N' Kat:', n % 9 + 1),
       CONCAT(10 + ((n + 3) % 8) * 4, '100'), 0
-- Her 3. müşteriye ikinci (iş) adresi
FROM N WHERE n % 3 = 0 ORDER BY n;

-- 240 sipariş, son ~13 aya yayılıyor
DECLARE @Simdi DATETIME2(0) = SYSDATETIME();

;WITH N AS (SELECT TOP (240) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects),
P AS (
    SELECT n,
           ((n * 17) % 40) + 1                         AS MusteriID,
           ((n * 3) % 4) + 1                           AS DepoID,
           CASE WHEN n % 11 = 0 THEN 2 + n % 3
                ELSE ((n * 7) % 10) + 7 END            AS CalisanID,
           (240 - n) * 400 / 240                       AS OffsetGun,
           (n * 389) % 600                             AS OffsetDakika
    FROM N
)
INSERT dbo.Siparisler (MusteriID, AdresID, DepoID, CalisanID, SiparisTarihi, Durum)
SELECT P.MusteriID,
       CASE WHEN P.MusteriID % 3 = 0 AND n % 2 = 0 THEN 40 + P.MusteriID / 3 ELSE P.MusteriID END,
       P.DepoID, P.CalisanID,
       DATEADD(MINUTE, -P.OffsetDakika, DATEADD(DAY, -P.OffsetGun, @Simdi)),
       -- Her 25. sipariş iptal, son 1 gün yeni, son 4 gün kargoda
       CASE WHEN n % 25 = 0               THEN 'Iptal'
            WHEN P.OffsetGun <= 1          THEN 'Olusturuldu'
            WHEN n % 19 = 0                THEN 'Hazirlaniyor'
            WHEN P.OffsetGun <= 4          THEN 'Kargoda'
            ELSE 'TeslimEdildi' END
FROM P ORDER BY n;

;WITH K AS (SELECT k FROM (VALUES (1),(2),(3),(4)) v(k)),
Satir AS (
    SELECT s.SiparisID, s.SiparisTarihi, s.MusteriID, k.k,
           ((s.SiparisID * 7 + k.k * 13) % 30) + 1 AS UrunID
    FROM dbo.Siparisler s
    JOIN K ON k.k <= 1 + (s.SiparisID * 7) % 4
)
-- Sipariş başına 1-4 satır. Kırtasiye ürünleri 5'in katı adetle.
-- Örnek veride indirim sadece segment + kurumsal; +%2 sadakat SP'de var, burada sadeleştirildi.
INSERT dbo.SiparisDetaylari (SiparisID, UrunID, Miktar, BirimFiyat, IndirimOrani)
SELECT st.SiparisID, st.UrunID,
       (1 + (st.SiparisID + st.k) % 3) * CASE WHEN u.KategoriID = 13 THEN 5 ELSE 1 END,
       CASE WHEN st.UrunID % 3 = 0 AND st.SiparisTarihi < DATEADD(DAY, -200, @Simdi)
            -- Bazı ürünlerde eski siparişler zamdan önceki fiyatla
            THEN ROUND(u.BirimFiyat / 1.10, 2) ELSE u.BirimFiyat END,
       CASE m.Segment WHEN 'Gold' THEN 10 WHEN 'Silver' THEN 5 ELSE 0 END
         + CASE WHEN m.MusteriTipi = 'Kurumsal' THEN 3 ELSE 0 END
FROM Satir st
JOIN dbo.Urunler u    ON u.UrunID = st.UrunID
JOIN dbo.Musteriler m ON m.MusteriID = st.MusteriID
ORDER BY st.SiparisID, st.k;

-- Sipariş başlığı toplamları satırlardan hesaplanıyor
UPDATE s
SET AraToplam     = x.Ara,
    ToplamTutar   = x.Net,
    IndirimTutari = x.Ara - x.Net,
    IndirimOrani  = x.Oran
FROM dbo.Siparisler s
JOIN (SELECT SiparisID,
             SUM(CAST(Miktar * BirimFiyat AS DECIMAL(18,2))) AS Ara,
             SUM(SatirTutari) AS Net,
             MAX(IndirimOrani) AS Oran
      FROM dbo.SiparisDetaylari GROUP BY SiparisID) x ON x.SiparisID = s.SiparisID;

-- Yukarıdaki zammın geçmiş kaydı
INSERT dbo.FiyatGecmisi (UrunID, EskiFiyat, YeniFiyat, DegisimTarihi, Kullanici)
SELECT UrunID, ROUND(BirimFiyat / 1.10, 2), BirimFiyat, DATEADD(DAY, -200, @Simdi), N'fiyat.yonetimi'
FROM dbo.Urunler WHERE UrunID % 3 = 0;

-- Oluşturulan ve iptal siparişlerde kargo kaydı yok
INSERT dbo.Kargolar (SiparisID, KargoFirmasi, TakipNo, KargoyaVerilisTarihi, TeslimTarihi, Durum)
SELECT s.SiparisID,
       CHOOSE(s.SiparisID % 4 + 1, N'Yurtiçi Kargo', N'Aras Kargo', N'MNG Kargo', N'PTT Kargo'),
       CASE WHEN s.Durum IN ('Kargoda','TeslimEdildi') THEN CONCAT('TR', 7000000000 + s.SiparisID * 37) END,
       CASE WHEN s.Durum IN ('Kargoda','TeslimEdildi') THEN DATEADD(HOUR, 20, s.SiparisTarihi) END,
       CASE WHEN s.Durum = 'TeslimEdildi'                THEN DATEADD(HOUR, 70, s.SiparisTarihi) END,
       s.Durum
FROM dbo.Siparisler s
WHERE s.Durum IN ('Hazirlaniyor','Kargoda','TeslimEdildi');

-- Bazı siparişlerde önce başarısız, sonra başarılı ödeme; bazıları beklemede
INSERT dbo.Odemeler (SiparisID, OdemeTarihi, Tutar, OdemeYontemi, Durum)
SELECT s.SiparisID, DATEADD(MINUTE, 5, s.SiparisTarihi), s.ToplamTutar, 'KrediKarti', 'Basarisiz'
FROM dbo.Siparisler s WHERE s.SiparisID % 23 = 0 AND s.Durum <> 'Iptal'
UNION ALL
SELECT s.SiparisID, DATEADD(MINUTE, 15, s.SiparisTarihi), s.ToplamTutar,
       CHOOSE(s.SiparisID % 3 + 1, 'KrediKarti', 'Havale', 'KapidaOdeme'),
       CASE WHEN s.Durum = 'Iptal'                         THEN 'IadeEdildi'
            WHEN s.Durum = 'Olusturuldu' OR s.SiparisID % 17 = 0 THEN 'Beklemede'
            ELSE 'Tamamlandi' END
FROM dbo.Siparisler s;

-- Stok defteri: açılış girişi + sipariş çıkışları + iptal ve iade girişleri
;WITH DU AS (
    SELECT d.DepoID, u.UrunID,
           (60 + (d.DepoID * 13 + u.UrunID * 7) % 80) * CASE WHEN u.KategoriID = 13 THEN 5 ELSE 1 END AS Acilis
    FROM dbo.Depolar d CROSS JOIN dbo.Urunler u
    WHERE d.AktifMi = 1
)
INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama, Tarih, Kullanici)
SELECT DepoID, UrunID, 'GIRIS', Acilis, 'SATINALMA', NULL, N'Açılış stoğu / tedarikçi alımı',
       DATEADD(DAY, -420, @Simdi), N'tolga.ucar'
FROM DU;

INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama, Tarih, Kullanici)
SELECT s.DepoID, d.UrunID, 'CIKIS', d.Miktar, 'SIPARIS', s.SiparisID, N'Sipariş çıkışı', s.SiparisTarihi, N'sp_SiparisOlustur'
FROM dbo.SiparisDetaylari d JOIN dbo.Siparisler s ON s.SiparisID = d.SiparisID;

INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama, Tarih, Kullanici)
SELECT s.DepoID, d.UrunID, 'GIRIS', d.Miktar, 'SIPARIS', s.SiparisID, N'Sipariş iptali - stok geri alındı',
       DATEADD(HOUR, 2, s.SiparisTarihi), N'elif.kaya'
FROM dbo.SiparisDetaylari d JOIN dbo.Siparisler s ON s.SiparisID = d.SiparisID
-- İptal edilen siparişin stoğu geri alınıyor
WHERE s.Durum = 'Iptal';

-- Teslim edilmiş bazı satırlara iade. Trigger henüz yok, stok hareketi aşağıda elle yazılıyor.
INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeTarihi, IadeNedeni)
SELECT d.SiparisDetayID,
       CASE WHEN d.Miktar >= 2 AND d.SiparisDetayID % 2 = 0 THEN 2 ELSE 1 END,
       DATEADD(DAY, 7, s.SiparisTarihi),
       CHOOSE(d.SiparisDetayID % 4 + 1, N'Ürün hasarlı geldi', N'Yanlış ürün gönderildi',
                                         N'Müşteri vazgeçti (14 gün cayma hakkı)', N'Ürün açıklamayla uyuşmuyor')
FROM dbo.SiparisDetaylari d JOIN dbo.Siparisler s ON s.SiparisID = d.SiparisID
WHERE s.Durum = 'TeslimEdildi' AND d.SiparisDetayID % 23 = 0;

INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama, Tarih, Kullanici)
SELECT s.DepoID, d.UrunID, 'GIRIS', i.Miktar, 'IADE', i.IadeID, N'Müşteri iadesi', i.IadeTarihi, N'trg_Iadeler_StokIade'
FROM dbo.Iadeler i
JOIN dbo.SiparisDetaylari d ON d.SiparisDetayID = i.SiparisDetayID
JOIN dbo.Siparisler s       ON s.SiparisID = d.SiparisID;

-- Stok miktarı defterden hesaplanıyor, böylece ikisi baştan tutarlı
INSERT dbo.Stoklar (DepoID, UrunID, Miktar, KritikSeviye, GuncellemeTarihi)
SELECT DepoID, UrunID,
       SUM(CASE HareketTipi WHEN 'GIRIS' THEN Miktar ELSE -Miktar END),
       10, MAX(Tarih)
FROM dbo.StokHareketleri
GROUP BY DepoID, UrunID;

-- Depo 1'deki iPhone stoğunu 3'e çekiyorum: yetersiz stok ve eşzamanlılık testleri bunu kullanıyor
DECLARE @Fark INT = (SELECT Miktar - 3 FROM dbo.Stoklar WHERE DepoID = 1 AND UrunID = 9);
IF @Fark > 0
BEGIN
    INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, Aciklama, Kullanici)
    VALUES (1, 9, 'CIKIS', @Fark, 'SAYIM', N'Sayım düzeltmesi (test senaryosu için stok 3''e çekildi)', N'tolga.ucar');
    UPDATE dbo.Stoklar SET Miktar = 3, GuncellemeTarihi = SYSDATETIME() WHERE DepoID = 1 AND UrunID = 9;
END

COMMIT TRANSACTION;
GO

-- Kontrol: tablo başına kayıt sayısı
SELECT 'Ulkeler' AS Tablo, COUNT(*) AS Kayit FROM dbo.Ulkeler UNION ALL
SELECT 'Sehirler', COUNT(*) FROM dbo.Sehirler UNION ALL
SELECT 'Musteriler', COUNT(*) FROM dbo.Musteriler UNION ALL
SELECT 'MusteriAdresleri', COUNT(*) FROM dbo.MusteriAdresleri UNION ALL
SELECT 'Kategoriler', COUNT(*) FROM dbo.Kategoriler UNION ALL
SELECT 'Markalar', COUNT(*) FROM dbo.Markalar UNION ALL
SELECT 'Urunler', COUNT(*) FROM dbo.Urunler UNION ALL
SELECT 'Tedarikciler', COUNT(*) FROM dbo.Tedarikciler UNION ALL
SELECT 'UrunTedarikci', COUNT(*) FROM dbo.UrunTedarikci UNION ALL
SELECT 'Depolar', COUNT(*) FROM dbo.Depolar UNION ALL
SELECT 'Stoklar', COUNT(*) FROM dbo.Stoklar UNION ALL
SELECT 'StokHareketleri', COUNT(*) FROM dbo.StokHareketleri UNION ALL
SELECT 'Departmanlar', COUNT(*) FROM dbo.Departmanlar UNION ALL
SELECT 'Calisanlar', COUNT(*) FROM dbo.Calisanlar UNION ALL
SELECT 'Siparisler', COUNT(*) FROM dbo.Siparisler UNION ALL
SELECT 'SiparisDetaylari', COUNT(*) FROM dbo.SiparisDetaylari UNION ALL
SELECT 'Odemeler', COUNT(*) FROM dbo.Odemeler UNION ALL
SELECT 'Kargolar', COUNT(*) FROM dbo.Kargolar UNION ALL
SELECT 'Iadeler', COUNT(*) FROM dbo.Iadeler UNION ALL
SELECT 'FiyatGecmisi', COUNT(*) FROM dbo.FiyatGecmisi;
GO
