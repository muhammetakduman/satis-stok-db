-- 06_test_senaryolari.sql - Testler (ödevde istenmedi, kendi kontrolüm için)
-- 01-05'ten sonra çalıştırılır. Testler transaction içinde ROLLBACK ile biter, veri değişmez.
-- Beklenmeyen bir sonuçta hata verip durur. Hepsi geçerse en sonda TÜM TESTLER GEÇTİ yazar.

USE SatisStokDB;
GO
SET NOCOUNT ON;
-- Hataları testler kendisi yakalıyor
SET XACT_ABORT OFF;
GO

-- Yardımcılar. #temp prosedür kullanmadım: tempdb collation'ı farklı, karşılaştırmada hata veriyor.
-- test_Bekle: beklenen hata numarası geldi mi
CREATE OR ALTER PROCEDURE dbo.test_Bekle @Test NVARCHAR(100), @Beklenen INT, @Gercek INT, @Mesaj NVARCHAR(4000) = NULL
AS
BEGIN
    IF ISNULL(@Gercek, 0) <> @Beklenen
    BEGIN
        DECLARE @m NVARCHAR(2048) = LEFT(CONCAT(N'BAŞARISIZ: ', @Test, N' | beklenen hata=', @Beklenen,
                                               N', gerçekleşen=', ISNULL(@Gercek, 0), N' | ', @Mesaj), 2048);
        THROW 51000, @m, 1;
    END
    PRINT CONCAT(N'OK  ', @Test, IIF(@Beklenen = 0, N'', CONCAT(N'  (hata ', @Gercek, N': ', LEFT(@Mesaj, 150), N')')));
END
GO
-- test_Dogrula: koşul doğru mu
CREATE OR ALTER PROCEDURE dbo.test_Dogrula @Test NVARCHAR(100), @Kosul BIT, @Detay NVARCHAR(1000) = NULL
AS
BEGIN
    IF ISNULL(@Kosul, 0) = 0
    BEGIN
        DECLARE @m NVARCHAR(2048) = LEFT(CONCAT(N'BAŞARISIZ: ', @Test, N' | ', @Detay), 2048);
        THROW 51000, @m, 1;
    END
    PRINT CONCAT(N'OK  ', @Test, IIF(@Detay IS NULL, N'', N'  (' + @Detay + N')'));
END
GO

-- T01: TVP ve boş liste kontrolleri
DECLARE @L dbo.SiparisUrunListesi, @ID INT, @Hata INT, @Msj NVARCHAR(4000);
BEGIN TRY EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T01a boş ürün listesi', 50001, @Hata, @Msj;

SET @Hata = NULL;
BEGIN TRY INSERT @L VALUES (1, 0); END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T01b TVP sıfır miktarı reddeder (CHECK)', 547, @Hata, @Msj;

SET @Hata = NULL;
BEGIN TRY INSERT @L VALUES (1, 1), (1, 2); END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T01c TVP aynı ürünü iki kez reddeder (PK)', 2627, @Hata, @Msj;
GO

BEGIN TRAN;
DECLARE @L dbo.SiparisUrunListesi, @ID INT, @Stok7 INT, @Stok24 INT, @Hareket INT, @Ok BIT;
SELECT @Stok7 = Miktar FROM dbo.Stoklar WHERE DepoID = 1 AND UrunID = 7;
SELECT @Stok24 = Miktar FROM dbo.Stoklar WHERE DepoID = 1 AND UrunID = 24;
-- T02/T05: normal sipariş
INSERT @L VALUES (1, 1), (7, 2), (24, 10);
EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT;

SELECT @Hareket = COUNT(*) FROM dbo.StokHareketleri WHERE KaynakTipi = 'SIPARIS' AND KaynakID = @ID AND HareketTipi = 'CIKIS';
SET @Ok = IIF(@ID IS NOT NULL
          AND (SELECT COUNT(*) FROM dbo.SiparisDetaylari WHERE SiparisID = @ID) = 3
          AND @Hareket = 3
          AND (SELECT Miktar FROM dbo.Stoklar WHERE DepoID = 1 AND UrunID = 7)  = @Stok7 - 2
          AND (SELECT Miktar FROM dbo.Stoklar WHERE DepoID = 1 AND UrunID = 24) = @Stok24 - 10, 1, 0);
EXEC dbo.test_Dogrula N'T02 sipariş: 1 başlık, 3 detay, 3 çıkış hareketi, stok düştü', @Ok;

DECLARE @Beklenen DECIMAL(5,2) =
    (SELECT CASE m.Segment WHEN 'Gold' THEN 10 WHEN 'Silver' THEN 5 ELSE 0 END
          + CASE WHEN m.MusteriTipi = 'Kurumsal' THEN 3 ELSE 0 END
          + CASE WHEN (SELECT SUM(ToplamTutar) FROM dbo.Siparisler
                       WHERE MusteriID = 14 AND Durum <> 'Iptal' AND SiparisID <> @ID
                         AND SiparisTarihi >= DATEADD(MONTH, -12, SYSDATETIME())) >= 100000 THEN 2 ELSE 0 END
     FROM dbo.Musteriler m WHERE m.MusteriID = 14);
IF @Beklenen > 15 SET @Beklenen = 15;
SET @Ok = IIF(EXISTS (SELECT 1 FROM dbo.Siparisler s
                      WHERE s.SiparisID = @ID AND s.IndirimOrani = @Beklenen
                        AND s.ToplamTutar = (SELECT SUM(SatirTutari) FROM dbo.SiparisDetaylari WHERE SiparisID = @ID)
                        AND s.AraToplam   = (SELECT SUM(Miktar * BirimFiyat) FROM dbo.SiparisDetaylari WHERE SiparisID = @ID)), 1, 0);
EXEC dbo.test_Dogrula N'T05 indirim oranı doğru, başlık = detay toplamı', @Ok, NULL;
ROLLBACK;
GO

DECLARE @L dbo.SiparisUrunListesi, @ID INT, @Hata INT, @Msj NVARCHAR(4000),
        @Sip INT = (SELECT COUNT(*) FROM dbo.Siparisler),
        @Har INT = (SELECT COUNT(*) FROM dbo.StokHareketleri),
        @Stok INT = (SELECT SUM(Miktar) FROM dbo.Stoklar);
-- T03: iki ürün yetersiz, biri yeterli. Mesajda sadece eksikler olmalı, hiçbir şey yazılmamalı.
INSERT @L VALUES (9, 5), (2, 1000), (24, 1);
BEGIN TRY EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T03 yetersiz stok', 50010, @Hata, @Msj;
DECLARE @Ok BIT = IIF(@Msj LIKE N'%UrunID=2,%' AND @Msj LIKE N'%UrunID=9,%' AND @Msj NOT LIKE N'%UrunID=24,%'
                     AND (SELECT COUNT(*) FROM dbo.Siparisler) = @Sip
                     AND (SELECT COUNT(*) FROM dbo.StokHareketleri) = @Har
                     AND (SELECT SUM(Miktar) FROM dbo.Stoklar) = @Stok, 1, 0);
EXEC dbo.test_Dogrula N'T03 mesaj sadece eksik ürünleri listeler; sipariş/hareket/stok değişmedi', @Ok;
GO

DECLARE @L dbo.SiparisUrunListesi, @ID INT, @Hata INT, @Msj NVARCHAR(4000);
-- T04: başka müşterinin adresi, pasif depo
INSERT @L VALUES (1, 1);
BEGIN TRY EXEC dbo.sp_SiparisOlustur 14, 15, 1, 7, @L, @ID OUTPUT; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T04a başka müşterinin adresi', 50003, @Hata, @Msj;
SET @Hata = NULL;
BEGIN TRY EXEC dbo.sp_SiparisOlustur 14, 14, 5, 7, @L, @ID OUTPUT; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T04b pasif depo', 50004, @Hata, @Msj;
GO

DECLARE @L dbo.SiparisUrunListesi, @ID INT, @Hata INT, @Msj NVARCHAR(4000), @Ok BIT;
-- T07: SP dışarıda açılmış transaction içinde hata alırsa dıştaki işlem de geri alınır
INSERT @L VALUES (9, 50);
BEGIN TRAN;
    INSERT dbo.Departmanlar (DepartmanAdi) VALUES (N'TEST - dış işlem kaydı');
    BEGIN TRY EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT; END TRY
    BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
IF @@TRANCOUNT > 0 ROLLBACK;
EXEC dbo.test_Bekle N'T07 dış transaction içinde yetersiz stok', 50010, @Hata, @Msj;
SET @Ok = IIF(@@TRANCOUNT = 0 AND NOT EXISTS (SELECT 1 FROM dbo.Departmanlar WHERE DepartmanAdi LIKE N'TEST -%'), 1, 0);
EXEC dbo.test_Dogrula N'T07 dış işlemin kaydı da geri alındı (belgelenen sözleşme)', @Ok;
GO

BEGIN TRAN;
-- T08: fiyat trigger'ı. 3 ürün güncelleniyor, birinin fiyatı aynı kalıyor.
DECLARE @Once INT = (SELECT COUNT(*) FROM dbo.FiyatGecmisi), @Yeni INT, @Ok BIT;
UPDATE dbo.Urunler
SET BirimFiyat = CASE UrunID WHEN 4 THEN 2550.00 WHEN 5 THEN 1990.00 ELSE BirimFiyat END
WHERE UrunID IN (4, 5, 6);
SET @Yeni = (SELECT COUNT(*) FROM dbo.FiyatGecmisi) - @Once;
SET @Ok = IIF(@Yeni = 2
          AND EXISTS (SELECT 1 FROM dbo.FiyatGecmisi WHERE UrunID = 4 AND EskiFiyat = 2400 AND YeniFiyat = 2550)
          AND EXISTS (SELECT 1 FROM dbo.FiyatGecmisi WHERE UrunID = 5 AND EskiFiyat = 1900 AND YeniFiyat = 1990)
          AND NOT EXISTS (SELECT 1 FROM dbo.FiyatGecmisi WHERE UrunID = 6 AND DegisimTarihi >= DATEADD(MINUTE, -1, SYSDATETIME())), 1, 0);
EXEC dbo.test_Dogrula N'T08a 3 satırlık UPDATE: sadece değişen 2 ürün loglandı', @Ok;
UPDATE dbo.Urunler SET UrunAdi = UrunAdi WHERE UrunID = 4;
SET @Ok = IIF((SELECT COUNT(*) FROM dbo.FiyatGecmisi) - @Once = 2, 1, 0);
EXEC dbo.test_Dogrula N'T08b fiyat kolonu yoksa log yok', @Ok;
ROLLBACK;
GO

BEGIN TRAN;
DECLARE @DetayID INT, @Depo INT, @Urun INT, @Satilan INT, @StokOnce INT, @HarOnce INT,
        @Hata INT, @Msj NVARCHAR(4000), @Ok BIT;
-- T10/T09: iade trigger'ı. Satılan >= 3, henüz iadesi olmayan bir satır seçiliyor.
SELECT TOP (1) @DetayID = d.SiparisDetayID, @Depo = s.DepoID, @Urun = d.UrunID, @Satilan = d.Miktar
FROM dbo.SiparisDetaylari d JOIN dbo.Siparisler s ON s.SiparisID = d.SiparisID
WHERE s.Durum = 'TeslimEdildi' AND d.Miktar >= 3
  AND NOT EXISTS (SELECT 1 FROM dbo.Iadeler i WHERE i.SiparisDetayID = d.SiparisDetayID)
ORDER BY d.SiparisDetayID;
SELECT @StokOnce = Miktar FROM dbo.Stoklar WHERE DepoID = @Depo AND UrunID = @Urun;
SELECT @HarOnce = COUNT(*) FROM dbo.StokHareketleri WHERE KaynakTipi = 'IADE';

INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeNedeni) VALUES (@DetayID, 1, N'Test 1'), (@DetayID, 1, N'Test 2');
SET @Ok = IIF((SELECT Miktar FROM dbo.Stoklar WHERE DepoID = @Depo AND UrunID = @Urun) = @StokOnce + 2
          AND (SELECT COUNT(*) FROM dbo.StokHareketleri WHERE KaynakTipi = 'IADE') = @HarOnce + 2
          AND NOT EXISTS (SELECT 1 FROM dbo.Iadeler WHERE IadeTarihi IS NULL), 1, 0);
EXEC dbo.test_Dogrula N'T10 çok satırlı geçerli iade: stok +2, 2 hareket, tarih varsayılanı dolu', @Ok;

BEGIN TRY INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeNedeni) VALUES (@DetayID, @Satilan - 1, N'Fazla'); END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T09 satılanı aşan iade', 50021, @Hata, @Msj;
SET @Ok = IIF((SELECT Miktar FROM dbo.Stoklar WHERE DepoID = @Depo AND UrunID = @Urun) = @StokOnce + 2
          AND (SELECT SUM(Miktar) FROM dbo.Iadeler WHERE SiparisDetayID = @DetayID) = 2, 1, 0);
EXEC dbo.test_Dogrula N'T09 reddedilen iade stok ve iade toplamını değiştirmedi', @Ok;

IF @@TRANCOUNT > 0 ROLLBACK;
GO

BEGIN TRAN;
-- T13: iade kaydı değiştirilemez. Ayrı transaction'da, çünkü trigger hatası transaction'ı kullanılamaz yapıyor.
DECLARE @Hata INT, @Msj NVARCHAR(4000), @IadeID INT = (SELECT MIN(IadeID) FROM dbo.Iadeler);
BEGIN TRY UPDATE dbo.Iadeler SET Miktar = Miktar + 1 WHERE IadeID = @IadeID; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T13a iade UPDATE engellendi', 50023, @Hata, @Msj;
IF @@TRANCOUNT > 0 ROLLBACK;
GO
BEGIN TRAN;
DECLARE @Hata INT, @Msj NVARCHAR(4000), @IadeID INT = (SELECT MIN(IadeID) FROM dbo.Iadeler);
BEGIN TRY DELETE dbo.Iadeler WHERE IadeID = @IadeID; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T13b iade DELETE engellendi', 50023, @Hata, @Msj;
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- T09b: iptal edilmiş siparişe iade
DECLARE @Hata INT, @Msj NVARCHAR(4000),
        @DetayID INT = (SELECT TOP (1) d.SiparisDetayID FROM dbo.SiparisDetaylari d
                        JOIN dbo.Siparisler s ON s.SiparisID = d.SiparisID WHERE s.Durum = 'Iptal');
BEGIN TRY INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeNedeni) VALUES (@DetayID, 1, N'İptale iade'); END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
EXEC dbo.test_Bekle N'T09b iptal edilmiş siparişe iade', 50020, @Hata, @Msj;
GO

DECLARE @Hata INT, @Msj NVARCHAR(4000);
-- T17: CHECK kısıtları
BEGIN TRY UPDATE dbo.Siparisler SET AraToplam = 100, IndirimTutari = 150, ToplamTutar = -50 WHERE SiparisID = 1; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
IF @@TRANCOUNT > 0 ROLLBACK;
EXEC dbo.test_Bekle N'T17a negatif sipariş toplamı reddedildi', 547, @Hata, @Msj;
SET @Hata = NULL;
BEGIN TRY UPDATE dbo.Kargolar SET TeslimTarihi = NULL WHERE Durum = 'TeslimEdildi' AND KargoID = (SELECT MIN(KargoID) FROM dbo.Kargolar WHERE Durum = 'TeslimEdildi'); END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
IF @@TRANCOUNT > 0 ROLLBACK;
EXEC dbo.test_Bekle N'T17b teslim tarihi boş "TeslimEdildi" kargo reddedildi', 547, @Hata, @Msj;
SET @Hata = NULL;
BEGIN TRY UPDATE dbo.Stoklar SET Miktar = -1 WHERE DepoID = 1 AND UrunID = 1; END TRY
BEGIN CATCH SELECT @Hata = ERROR_NUMBER(), @Msj = ERROR_MESSAGE(); END CATCH
IF @@TRANCOUNT > 0 ROLLBACK;
EXEC dbo.test_Bekle N'T17c eksi stok reddedildi', 547, @Hata, @Msj;
GO

-- T18: Stoklar ile stok defteri birebir tutuyor mu (iki yönlü)
DECLARE @Fark INT;
WITH H AS (
    SELECT DepoID, UrunID,
           SUM(CASE HareketTipi WHEN 'GIRIS' THEN CONVERT(BIGINT, Miktar) ELSE -CONVERT(BIGINT, Miktar) END) AS Net
    FROM dbo.StokHareketleri GROUP BY DepoID, UrunID
)
SELECT @Fark = COUNT(*)
FROM dbo.Stoklar s
FULL OUTER JOIN H ON H.DepoID = s.DepoID AND H.UrunID = s.UrunID
WHERE s.DepoID IS NULL OR H.DepoID IS NULL OR H.Net <> s.Miktar;
DECLARE @Ok BIT = IIF(@Fark = 0, 1, 0), @D NVARCHAR(100) = CONCAT(N'farklı çift: ', @Fark);
EXEC dbo.test_Dogrula N'T18 Stoklar = StokHareketleri net toplamı (iki yönlü)', @Ok, @D;
GO

DROP PROCEDURE dbo.test_Bekle;
DROP PROCEDURE dbo.test_Dogrula;
PRINT N'---- 06_test_senaryolari: TÜM TESTLER GEÇTİ ----';
GO

-- Eşzamanlılık testleri: iki ayrı SSMS penceresinde elle çalıştırılır.
-- Benim aldığım çıktılar: kanit/eszamanlilik_testleri.txt
--
-- T06 - Aynı ürüne aynı anda sipariş (Depo 1, iPhone, stok 3)
--   Pencere A:
--     USE SatisStokDB;
--     BEGIN TRAN;
--     DECLARE @L dbo.SiparisUrunListesi, @ID INT; INSERT @L VALUES (9, 2);
--     EXEC dbo.sp_SiparisOlustur 14, 14, 1, 7, @L, @ID OUTPUT;
--     WAITFOR DELAY '00:00:10';
--     COMMIT;
--   Pencere B (A beklerken):
--     USE SatisStokDB;
--     DECLARE @L dbo.SiparisUrunListesi, @ID INT; INSERT @L VALUES (9, 2);
--     EXEC dbo.sp_SiparisOlustur 21, 21, 1, 8, @L, @ID OUTPUT;
--   Beklenen: B, A bitene kadar bekler, sonra 50010 alır (istenen 2, mevcut 1).
--
-- T11 - Aynı satış satırına aynı anda iade (SiparisDetayID 4, satılan 3)
--   A: BEGIN TRAN; INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeNedeni) VALUES (4, 2, N'A');
--      WAITFOR DELAY '00:00:10'; COMMIT;
--   B: INSERT dbo.Iadeler (SiparisDetayID, Miktar, IadeNedeni) VALUES (4, 2, N'B');
--   Beklenen: B bekler, sonra 50021 alır. Deadlock olmaz.
--
-- Bu iki test veriyi kalıcı değiştirir; sonra 01-04 ile veritabanını yeniden kurun.
