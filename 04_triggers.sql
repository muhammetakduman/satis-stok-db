-- 04_triggers.sql - Trigger'lar
-- SQL Server'da BEFORE trigger yok; AFTER ve INSTEAD OF kullanıldı.
-- Trigger'lar satır başına değil, komut başına bir kez çalışır. Hepsi çok satırlı işleme göre yazıldı.

USE SatisStokDB;
GO

-- Ürün fiyatı değişince eski ve yeni fiyatı FiyatGecmisi'ne yazar
CREATE OR ALTER TRIGGER dbo.trg_Urunler_FiyatDegisim
ON dbo.Urunler
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Fiyat kolonu güncellenmediyse işimiz yok
    IF NOT UPDATE(BirimFiyat) RETURN;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    INSERT dbo.FiyatGecmisi (UrunID, EskiFiyat, YeniFiyat, DegisimTarihi, Kullanici)
    SELECT i.UrunID, d.BirimFiyat, i.BirimFiyat, SYSDATETIME(), ORIGINAL_LOGIN()
    FROM inserted i
    JOIN deleted  d ON d.UrunID = i.UrunID
    -- Aynı fiyat tekrar yazıldıysa log düşmesin
    WHERE i.BirimFiyat <> d.BirimFiyat;
END
GO

-- İade girilince stoğu siparişin çıktığı depoya geri ekler.
-- INSTEAD OF: önce kontrol ve kilit, sonra kaydı kendisi yazıyor.
-- İlk sürüm AFTER'dı; paralel iadelerde deadlock riski olduğu için değiştirildi.
CREATE OR ALTER TRIGGER dbo.trg_Iadeler_StokIade
ON dbo.Iadeler
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @Mesaj NVARCHAR(2048), @Liste NVARCHAR(MAX), @Kilit INT;

    -- Aynı satış satırına aynı anda iki iade gelirse sıraya girsin
    SELECT @Kilit = COUNT(*)
    FROM dbo.SiparisDetaylari sd WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
    WHERE sd.SiparisDetayID IN (SELECT SiparisDetayID FROM inserted);

    -- Olmayan sipariş satırı
    SELECT @Liste = STRING_AGG(CAST(i.SiparisDetayID AS NVARCHAR(MAX)), N', ')
    FROM (SELECT DISTINCT SiparisDetayID FROM inserted) i
    WHERE NOT EXISTS (SELECT 1 FROM dbo.SiparisDetaylari sd WHERE sd.SiparisDetayID = i.SiparisDetayID);
    IF @Liste IS NOT NULL
    BEGIN
        SET @Mesaj = LEFT(N'Sipariş satırı bulunamadı. SiparisDetayID: ' + @Liste, 2048);
        THROW 50022, @Mesaj, 1;
    END

    -- İptal edilmiş siparişe iade olmaz
    SELECT @Liste = STRING_AGG(CAST(s.SiparisID AS NVARCHAR(MAX)), N', ')
    FROM (SELECT DISTINCT sd.SiparisID
          FROM inserted i
          JOIN dbo.SiparisDetaylari sd ON sd.SiparisDetayID = i.SiparisDetayID) x
    JOIN dbo.Siparisler s ON s.SiparisID = x.SiparisID
    WHERE s.Durum = 'Iptal';
    IF @Liste IS NOT NULL
    BEGIN
        SET @Mesaj = LEFT(N'İptal edilmiş siparişe iade girilemez. SiparisID: ' + @Liste, 2048);
        THROW 50020, @Mesaj, 1;
    END

    -- Önceki iadeler + bu iade, satılan miktarı geçemez
    SELECT @Liste = STRING_AGG(
               CAST(CONCAT(N'SiparisDetayID=', k.SiparisDetayID, N' (satılan=', k.Satilan,
                           N', önceki iade=', k.Onceki, N', yeni iade=', k.Yeni, N')') AS NVARCHAR(MAX)), N'; ')
    FROM (
        SELECT sd.SiparisDetayID, sd.Miktar AS Satilan,
               ISNULL(o.Onceki, 0) AS Onceki, y.Yeni
        FROM (SELECT SiparisDetayID, SUM(Miktar) AS Yeni FROM inserted GROUP BY SiparisDetayID) y
        JOIN dbo.SiparisDetaylari sd ON sd.SiparisDetayID = y.SiparisDetayID
        OUTER APPLY (SELECT SUM(ia.Miktar) AS Onceki
                     FROM dbo.Iadeler ia
                     WHERE ia.SiparisDetayID = y.SiparisDetayID) o
        WHERE ISNULL(o.Onceki, 0) + y.Yeni > sd.Miktar
    ) k;
    IF @Liste IS NOT NULL
    BEGIN
        SET @Mesaj = LEFT(N'İade miktarı satılan miktarı aşıyor: ' + @Liste, 2048);
        THROW 50021, @Mesaj, 1;
    END

    -- Kontroller geçti, iadeyi yaz
    DECLARE @Yeni TABLE (IadeID INT PRIMARY KEY, SiparisDetayID INT, Miktar INT, IadeTarihi DATETIME2(0), IadeNedeni NVARCHAR(200));

    INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeTarihi, IadeNedeni)
    OUTPUT inserted.IadeID, inserted.SiparisDetayID, inserted.Miktar, inserted.IadeTarihi, inserted.IadeNedeni
      INTO @Yeni (IadeID, SiparisDetayID, Miktar, IadeTarihi, IadeNedeni)
    SELECT SiparisDetayID, Miktar, ISNULL(IadeTarihi, SYSDATETIME()), IadeNedeni
    FROM inserted;

    -- Stok satırı varsa artır, yoksa oluştur. Aynı ürüne birden fazla iade gelirse önce topluyoruz.
    MERGE dbo.Stoklar WITH (HOLDLOCK) AS hedef
    USING (
        SELECT s.DepoID, sd.UrunID, SUM(y.Miktar) AS Miktar
        FROM @Yeni y
        JOIN dbo.SiparisDetaylari sd ON sd.SiparisDetayID = y.SiparisDetayID
        JOIN dbo.Siparisler s        ON s.SiparisID = sd.SiparisID
        GROUP BY s.DepoID, sd.UrunID
    ) AS kaynak
       ON hedef.DepoID = kaynak.DepoID AND hedef.UrunID = kaynak.UrunID
    WHEN MATCHED THEN
        UPDATE SET hedef.Miktar = hedef.Miktar + kaynak.Miktar,
                   hedef.GuncellemeTarihi = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (DepoID, UrunID, Miktar) VALUES (kaynak.DepoID, kaynak.UrunID, kaynak.Miktar);

    -- Stok defterine giriş hareketi
    INSERT dbo.StokHareketleri (DepoID, UrunID, HareketTipi, Miktar, KaynakTipi, KaynakID, Aciklama, Kullanici)
    SELECT s.DepoID, sd.UrunID, 'GIRIS', y.Miktar, 'IADE', y.IadeID,
           LEFT(N'Müşteri iadesi: ' + y.IadeNedeni, 200), ORIGINAL_LOGIN()
    FROM @Yeni y
    JOIN dbo.SiparisDetaylari sd ON sd.SiparisDetayID = y.SiparisDetayID
    JOIN dbo.Siparisler s        ON s.SiparisID = sd.SiparisID;
END
GO

-- İade kaydı stoğa işlendiği için sonradan değiştirilemez/silinemez.
-- Düzeltme gerekirse ters stok hareketi girilir.
CREATE OR ALTER TRIGGER dbo.trg_Iadeler_Degistirilemez
ON dbo.Iadeler
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    THROW 50023, N'İade kayıtları değiştirilemez veya silinemez. Düzeltme için ters kayıt (stok düzeltme hareketi) kullanın.', 1;
END
GO

PRINT N'04_triggers.sql tamamlandı: trg_Urunler_FiyatDegisim, trg_Iadeler_StokIade, trg_Iadeler_Degistirilemez.';
GO
