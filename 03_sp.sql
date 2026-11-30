-- 03_sp.sql - Sipariş oluşturma prosedürü
--
-- Örnek kullanım:
--   DECLARE @L dbo.SiparisUrunListesi, @ID INT;
--   INSERT @L VALUES (9, 1), (2, 1);
--   EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT;

USE SatisStokDB;
GO

IF OBJECT_ID(N'dbo.sp_SiparisOlustur', N'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_SiparisOlustur;
IF TYPE_ID(N'dbo.SiparisUrunListesi') IS NOT NULL
    DROP TYPE dbo.SiparisUrunListesi;
GO

-- Ürün listesi tablo tipi parametre (TVP) olarak geliyor.
-- PK aynı ürünün iki kez gelmesini, CHECK sıfır/eksi adedi engelliyor.
CREATE TYPE dbo.SiparisUrunListesi AS TABLE (
    UrunID INT NOT NULL PRIMARY KEY,
    Miktar INT NOT NULL CHECK (Miktar > 0)
);
GO

CREATE PROCEDURE dbo.sp_SiparisOlustur
    @MusteriID  INT,
    @AdresID    INT,
    @DepoID     INT,
    @CalisanID  INT,
    @Urunler    dbo.SiparisUrunListesi READONLY,
    @SiparisID  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    -- Hata olursa transaction otomatik geri alınsın.
    -- Not: dışarıda açılmış bir transaction içinde çağrılırsa o da geri alınır (bilinçli tercih).
    SET XACT_ABORT ON;

    DECLARE @IndirimOrani DECIMAL(5,2),
            @Mesaj        NVARCHAR(2048),
            @Liste        NVARCHAR(MAX);

    SET @SiparisID = NULL;

    BEGIN TRY

        -- Kontroller transaction'dan önce: hatalı istek için kilit almaya gerek yok
        IF NOT EXISTS (SELECT 1 FROM @Urunler)
            THROW 50001, N'Sipariş için en az bir ürün gönderilmelidir.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.Musteriler WHERE MusteriID = @MusteriID AND AktifMi = 1)
        BEGIN
            SET @Mesaj = CONCAT(N'Müşteri bulunamadı veya pasif. MusteriID=', @MusteriID);
            THROW 50002, @Mesaj, 1;
        END

        IF NOT EXISTS (SELECT 1 FROM dbo.MusteriAdresleri WHERE AdresID = @AdresID AND MusteriID = @MusteriID)
        BEGIN
            SET @Mesaj = CONCAT(N'Adres bu müşteriye ait değil. AdresID=', @AdresID, N', MusteriID=', @MusteriID);
            THROW 50003, @Mesaj, 1;
        END

        IF NOT EXISTS (SELECT 1 FROM dbo.Depolar WHERE DepoID = @DepoID AND AktifMi = 1)
        BEGIN
            SET @Mesaj = CONCAT(N'Depo bulunamadı veya aktif değil. DepoID=', @DepoID);
            THROW 50004, @Mesaj, 1;
        END

        IF NOT EXISTS (SELECT 1 FROM dbo.Calisanlar WHERE CalisanID = @CalisanID AND AktifMi = 1)
        BEGIN
            SET @Mesaj = CONCAT(N'Çalışan bulunamadı veya pasif. CalisanID=', @CalisanID);
            THROW 50005, @Mesaj, 1;
        END

        -- Olmayan veya pasif ürünlerin hepsi tek mesajda
        SELECT @Liste = STRING_AGG(CAST(l.UrunID AS NVARCHAR(MAX)), N', ')
        FROM @Urunler l
        LEFT JOIN dbo.Urunler u ON u.UrunID = l.UrunID AND u.AktifMi = 1
        WHERE u.UrunID IS NULL;
        IF @Liste IS NOT NULL
        BEGIN
            SET @Mesaj = N'Geçersiz veya satışa kapalı ürün(ler): UrunID ' + @Liste;
            THROW 50006, @Mesaj, 1;
        END

        -- İndirim: Gold %10, Silver %5, kurumsal +%3, son 12 ay ciro >= 100.000 ise +%2. Üst sınır %15.
        SELECT @IndirimOrani =
               CASE m.Segment WHEN 'Gold' THEN 10 WHEN 'Silver' THEN 5 ELSE 0 END
             + CASE WHEN m.MusteriTipi = 'Kurumsal' THEN 3 ELSE 0 END
             + CASE WHEN ISNULL(c.Ciro12Ay, 0) >= 100000 THEN 2 ELSE 0 END
        FROM dbo.Musteriler m
        OUTER APPLY (SELECT SUM(s.ToplamTutar) AS Ciro12Ay
                     FROM dbo.Siparisler s
                     WHERE s.MusteriID = m.MusteriID
                       AND s.Durum <> 'Iptal'
                       AND s.SiparisTarihi >= DATEADD(MONTH, -12, SYSDATETIME())) c
        WHERE m.MusteriID = @MusteriID;

        IF @IndirimOrani > 15 SET @IndirimOrani = 15;

        BEGIN TRANSACTION;

        -- İstenen ürünler, güncel fiyat ve depodaki stok
        DECLARE @Kalemler TABLE (
            UrunID     INT PRIMARY KEY,
            UrunAdi    NVARCHAR(200),
            Talep      INT,
            Mevcut     INT,
            BirimFiyat DECIMAL(18,2)
        );

        INSERT @Kalemler (UrunID, UrunAdi, Talep, Mevcut, BirimFiyat)
        SELECT l.UrunID, u.UrunAdi, l.Miktar, ISNULL(s.Miktar, 0), u.BirimFiyat
        FROM @Urunler l
        JOIN dbo.Urunler u ON u.UrunID = l.UrunID AND u.AktifMi = 1
        -- Stok satırlarını kilitleyerek okuyorum. Aynı ürüne aynı anda iki sipariş gelirse
        -- ikincisi burada bekler, sonra güncel stoğu görür. Böylece stok eksiye düşmez.
        LEFT JOIN dbo.Stoklar s WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
               ON s.DepoID = @DepoID AND s.UrunID = l.UrunID;

        -- Ön kontrolden sonra ürün satışa kapatılmış olabilir
        IF (SELECT COUNT(*) FROM @Kalemler) <> (SELECT COUNT(*) FROM @Urunler)
            THROW 50007, N'Sipariş sırasında bir veya daha fazla ürün satışa kapatıldı; sipariş oluşturulmadı.', 1;

        -- Yetersiz stoktaki ürünlerin hepsi tek mesajda listeleniyor
        SELECT @Liste = STRING_AGG(
                   CAST(CONCAT(UrunAdi, N' (UrunID=', UrunID, N', istenen=', Talep, N', mevcut=', Mevcut, N')') AS NVARCHAR(MAX)),
                   N'; ') WITHIN GROUP (ORDER BY UrunID)
        FROM @Kalemler
        WHERE Mevcut < Talep;

        IF @Liste IS NOT NULL
        BEGIN
            SET @Mesaj = LEFT(CONCAT(N'Yetersiz stok (DepoID=', @DepoID, N'): ', @Liste), 2048);
            THROW 50010, @Mesaj, 1;
        END

        INSERT dbo.Siparisler (MusteriID, AdresID, DepoID, CalisanID, Durum, IndirimOrani)
        VALUES (@MusteriID, @AdresID, @DepoID, @CalisanID, 'Olusturuldu', @IndirimOrani);

        -- @@IDENTITY değil: trigger başka tabloya yazarsa yanlış ID dönebilir
        SET @SiparisID = SCOPE_IDENTITY();

        -- Yazılan satırları OUTPUT ile alıyorum, toplam için tabloyu tekrar okumuyorum.
        -- Tekrar okumak başka siparişlerin kilidine takılmaya sebep oluyordu.
        DECLARE @Yazilan TABLE (Miktar INT, BirimFiyat DECIMAL(18,2), SatirTutari DECIMAL(18,2));
        INSERT dbo.SiparisDetaylari (SiparisID, UrunID, Miktar, BirimFiyat, IndirimOrani)
        OUTPUT inserted.Miktar, inserted.BirimFiyat, inserted.SatirTutari INTO @Yazilan
        SELECT @SiparisID, UrunID, Talep, BirimFiyat, @IndirimOrani
        FROM @Kalemler;

        UPDATE dbo.Siparisler
        SET AraToplam     = x.Ara,
            ToplamTutar   = x.Net,
            IndirimTutari = x.Ara - x.Net
        FROM (SELECT SUM(CAST(Miktar * BirimFiyat AS DECIMAL(18,2))) AS Ara,
                     SUM(SatirTutari) AS Net
              FROM @Yazilan) x
        WHERE SiparisID = @SiparisID;

        -- Stoktan düş ve deftere çıkış hareketi yaz
        UPDATE s
        SET s.Miktar = s.Miktar - k.Talep,
            s.GuncellemeTarihi = SYSDATETIME()
        FROM dbo.Stoklar s
        JOIN @Kalemler k ON k.UrunID = s.UrunID
        WHERE s.DepoID = @DepoID;

        INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama)
        SELECT @DepoID, UrunID, 'CIKIS', Talep, 'SIPARIS', @SiparisID, N'Sipariş çıkışı'
        FROM @Kalemler;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        SET @SiparisID = NULL;
        -- Orijinal hatayı çağırana aynen ilet
        THROW;
    END CATCH
END
GO

PRINT N'03_sp.sql tamamlandı: dbo.SiparisUrunListesi tipi ve dbo.sp_SiparisOlustur oluşturuldu.';
GO
