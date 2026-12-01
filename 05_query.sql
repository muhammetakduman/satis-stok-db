-- 05_query.sql - Raporlar
-- Rapor 1: son 12 ay, ana kategori x şehir x ay
-- Rapor 2: her departmanda net satışa göre ilk 3 çalışan ve yöneticisi
-- Varsayımlar ve indeks notları README.md dosyasında.

USE SatisStokDB;
GO

-- Son 12 ay = bu ay dahil. LAG ilk ayda da çalışsın diye 1 ay fazla okunuyor.
DECLARE @RaporBitis     DATE = DATEADD(MONTH, 1, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1));
DECLARE @RaporBaslangic DATE = DATEADD(MONTH, -12, @RaporBitis);
DECLARE @OkumaBaslangic DATE = DATEADD(MONTH, -1, @RaporBaslangic);

WITH

-- Rapor 1
-- Recursive CTE: her kategoriyi en üstteki ana kategorisine bağlar
KategoriAgaci AS (
    SELECT k.KategoriID, k.KategoriID AS AnaKategoriID, k.KategoriAdi AS AnaKategoriAdi, 0 AS Seviye
    FROM dbo.Kategoriler k
    WHERE k.UstKategoriID IS NULL
    UNION ALL
    SELECT c.KategoriID, a.AnaKategoriID, a.AnaKategoriAdi, a.Seviye + 1
    FROM dbo.Kategoriler c
    JOIN KategoriAgaci a ON c.UstKategoriID = a.KategoriID
),

-- 13 aylık takvim (satış olmayan aylar da lazım)
Aylar AS (
    SELECT @OkumaBaslangic AS Ay
    UNION ALL
    SELECT DATEADD(MONTH, 1, Ay) FROM Aylar WHERE DATEADD(MONTH, 1, Ay) < @RaporBitis
),

-- Sipariş başına ödeme tamamlandı mı / kargoya verildi mi. İptaller dışarıda.
SiparisDurumu AS (
    SELECT s.SiparisID,
           CASE WHEN ISNULL(o.Odenen, 0) < s.ToplamTutar THEN 1 ELSE 0 END AS OdemeTamamlanmadi,
           CASE WHEN kg.KargoyaVerilisTarihi IS NULL     THEN 1 ELSE 0 END AS KargoyaVerilmedi
    FROM dbo.Siparisler s
    OUTER APPLY (SELECT SUM(od.Tutar) AS Odenen
                 FROM dbo.Odemeler od
                 WHERE od.SiparisID = s.SiparisID AND od.Durum = 'Tamamlandi') o
    LEFT JOIN dbo.Kargolar kg ON kg.SiparisID = s.SiparisID
    WHERE s.SiparisTarihi >= @OkumaBaslangic AND s.SiparisTarihi < @RaporBitis
      AND s.Durum <> 'Iptal'
),

-- Satır seviyesi: ana kategori, şehir (teslimat adresi), ay, iade tutarı.
-- İade, ürünün satıldığı aya yazılıyor.
Satirlar AS (
    SELECT ka.AnaKategoriID, ka.AnaKategoriAdi, ma.SehirID,
           DATEFROMPARTS(YEAR(s.SiparisTarihi), MONTH(s.SiparisTarihi), 1) AS Ay,
           s.SiparisID, s.MusteriID, d.UrunID, d.Miktar,
           ISNULL(ia.IadeAdet, 0) AS IadeAdet,
           d.SatirTutari AS Brut,
           CAST(ROUND(ISNULL(ia.IadeAdet, 0) * d.SatirTutari / d.Miktar, 2) AS DECIMAL(18,2)) AS IadeTutari,
           sd.OdemeTamamlanmadi, sd.KargoyaVerilmedi
    FROM SiparisDurumu sd
    JOIN dbo.Siparisler s        ON s.SiparisID = sd.SiparisID
    JOIN dbo.SiparisDetaylari d  ON d.SiparisID = s.SiparisID
    JOIN dbo.Urunler u           ON u.UrunID = d.UrunID
    JOIN KategoriAgaci ka        ON ka.KategoriID = u.KategoriID
    JOIN dbo.MusteriAdresleri ma ON ma.AdresID = s.AdresID
    LEFT JOIN (SELECT SiparisDetayID, SUM(Miktar) AS IadeAdet
               FROM dbo.Iadeler GROUP BY SiparisDetayID) ia
           ON ia.SiparisDetayID = d.SiparisDetayID
),

-- Siparişi kategori başına tek satıra indir, sipariş sayısı doğru çıksın
SiparisKategori AS (
    SELECT AnaKategoriID, AnaKategoriAdi, SehirID, Ay, SiparisID, MusteriID,
           OdemeTamamlanmadi, KargoyaVerilmedi,
           SUM(Brut) AS Brut, SUM(IadeTutari) AS Iade
    FROM Satirlar
    GROUP BY AnaKategoriID, AnaKategoriAdi, SehirID, Ay, SiparisID, MusteriID, OdemeTamamlanmadi, KargoyaVerilmedi
),

-- Kategori x şehir x ay toplamları
Ozet AS (
    SELECT AnaKategoriID, AnaKategoriAdi, SehirID, Ay,
           SUM(Brut)                 AS BrutCiro,
           SUM(Iade)                 AS IadeTutari,
           SUM(Brut - Iade)          AS NetCiro,
           COUNT(DISTINCT MusteriID) AS TekilMusteri,
           COUNT(*)                  AS SiparisSayisi,
           SUM(OdemeTamamlanmadi)    AS OdemesiTamamlanmamisSiparis,
           SUM(KargoyaVerilmedi)     AS KargoyaVerilmemisSiparis
    FROM SiparisKategori
    GROUP BY AnaKategoriID, AnaKategoriAdi, SehirID, Ay
),

-- Her kategori-şehir için 13 ayın tamamı. Yoksa LAG boş ayı atlayıp yanlış aya bakar.
Izgara AS (
    SELECT k.AnaKategoriID, k.AnaKategoriAdi, k.SehirID, a.Ay
    FROM (SELECT DISTINCT AnaKategoriID, AnaKategoriAdi, SehirID FROM Ozet) k
    CROSS JOIN Aylar a
),

-- Boş aylar 0, LAG ile önceki ayın net cirosu
Trend AS (
    SELECT g.AnaKategoriID, g.AnaKategoriAdi, g.SehirID, g.Ay,
           ISNULL(o.BrutCiro, 0)    AS BrutCiro,
           ISNULL(o.IadeTutari, 0)  AS IadeTutari,
           ISNULL(o.NetCiro, 0)     AS NetCiro,
           ISNULL(o.TekilMusteri, 0)  AS TekilMusteri,
           ISNULL(o.SiparisSayisi, 0) AS SiparisSayisi,
           ISNULL(o.OdemesiTamamlanmamisSiparis, 0) AS OdemesiTamamlanmamisSiparis,
           ISNULL(o.KargoyaVerilmemisSiparis, 0)    AS KargoyaVerilmemisSiparis,
           LAG(ISNULL(o.NetCiro, 0)) OVER (PARTITION BY g.AnaKategoriID, g.SehirID ORDER BY g.Ay) AS OncekiAyNetCiro
    FROM Izgara g
    LEFT JOIN Ozet o ON o.AnaKategoriID = g.AnaKategoriID AND o.SehirID = g.SehirID AND o.Ay = g.Ay
),

-- Her ana kategorinin en çok satan ürünü. Eşitlikte ciro, sonra UrunID.
UrunSirasi AS (
    SELECT AnaKategoriID, UrunID,
           SUM(Miktar - IadeAdet)  AS NetAdet,
           SUM(Brut - IadeTutari)  AS NetCiro,
           ROW_NUMBER() OVER (PARTITION BY AnaKategoriID
                              ORDER BY SUM(Miktar - IadeAdet) DESC, SUM(Brut - IadeTutari) DESC, UrunID) AS Sira
    FROM Satirlar
    WHERE Ay >= @RaporBaslangic
    GROUP BY AnaKategoriID, UrunID
)
SELECT
    t.AnaKategoriAdi                                   AS AnaKategori,
    sh.SehirAdi                                        AS Sehir,
    -- FORMAT yerine CONVERT, daha hızlı
    CONVERT(CHAR(7), t.Ay, 120)                        AS Ay,
    t.BrutCiro,
    t.IadeTutari,
    t.NetCiro,
    t.TekilMusteri,
    t.SiparisSayisi,
    CAST(t.BrutCiro / NULLIF(t.SiparisSayisi, 0) AS DECIMAL(18,2))                   AS OrtalamaSepetTutari,
    t.OncekiAyNetCiro,
    CAST((t.NetCiro - t.OncekiAyNetCiro) * 100.0 / NULLIF(t.OncekiAyNetCiro, 0) AS DECIMAL(9,2)) AS NetCiroDegisimYuzde,
    u.UrunAdi                                          AS KategorininEnCokSatanUrunu,
    us.NetAdet                                         AS EnCokSatanNetAdet,
    t.OdemesiTamamlanmamisSiparis,
    t.KargoyaVerilmemisSiparis
FROM Trend t
JOIN dbo.Sehirler sh    ON sh.SehirID = t.SehirID
LEFT JOIN UrunSirasi us ON us.AnaKategoriID = t.AnaKategoriID AND us.Sira = 1
LEFT JOIN dbo.Urunler u ON u.UrunID = us.UrunID
-- 13. ay sadece LAG içindi, gösterme
WHERE t.Ay >= @RaporBaslangic
ORDER BY t.AnaKategoriAdi, sh.SehirAdi, t.Ay
OPTION (MAXRECURSION 100);

-- Rapor 2
;WITH CalisanSatis AS (
    SELECT s.CalisanID,
           COUNT(DISTINCT s.SiparisID) AS SiparisSayisi,
           SUM(d.SatirTutari - CAST(ROUND(ISNULL(ia.IadeAdet, 0) * d.SatirTutari / d.Miktar, 2) AS DECIMAL(18,2))) AS NetSatis
    FROM dbo.Siparisler s
    JOIN dbo.SiparisDetaylari d ON d.SiparisID = s.SiparisID
    LEFT JOIN (SELECT SiparisDetayID, SUM(Miktar) AS IadeAdet
               FROM dbo.Iadeler GROUP BY SiparisDetayID) ia
           ON ia.SiparisDetayID = d.SiparisDetayID
    WHERE s.Durum <> 'Iptal'
      AND s.SiparisTarihi >= @RaporBaslangic AND s.SiparisTarihi < @RaporBitis
    GROUP BY s.CalisanID
),
Sirali AS (
    SELECT c.DepartmanID, c.CalisanID, c.Ad, c.Soyad, c.Unvan, c.YoneticiID,
           ISNULL(cs.SiparisSayisi, 0) AS SiparisSayisi,
           ISNULL(cs.NetSatis, 0)      AS NetSatis,
           ROW_NUMBER() OVER (PARTITION BY c.DepartmanID
                              ORDER BY ISNULL(cs.NetSatis, 0) DESC, c.CalisanID) AS Sira
    -- Satışı olmayan çalışan ve departmanlar da listede kalsın diye çalışanlardan başlıyor
    FROM dbo.Calisanlar c
    LEFT JOIN CalisanSatis cs ON cs.CalisanID = c.CalisanID
    WHERE c.AktifMi = 1
)
SELECT dp.DepartmanAdi,
       r.Sira,
       r.Ad + N' ' + r.Soyad                 AS Calisan,
       r.Unvan,
       r.SiparisSayisi,
       r.NetSatis,
       ISNULL(y.Ad + N' ' + y.Soyad, N'-')   AS Yonetici
FROM Sirali r
JOIN dbo.Departmanlar dp     ON dp.DepartmanID = r.DepartmanID
-- Genel müdürün yöneticisi yok, LEFT JOIN
LEFT JOIN dbo.Calisanlar y   ON y.CalisanID = r.YoneticiID
WHERE r.Sira <= 3
ORDER BY dp.DepartmanAdi, r.Sira;
GO
