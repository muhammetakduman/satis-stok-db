-- 01_schema.sql - Veritabanı ve 20 tablo
-- Dikkat: SatisStokDB varsa silip yeniden kurar.

USE master;
GO
IF DB_ID(N'SatisStokDB') IS NOT NULL
BEGIN
    ALTER DATABASE SatisStokDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SatisStokDB;
END
GO
-- Türkçe sıralama ve arama düzgün çalışsın diye Turkish_CI_AS
CREATE DATABASE SatisStokDB COLLATE Turkish_CI_AS;
GO
USE SatisStokDB;
GO

CREATE TABLE dbo.Ulkeler (
    UlkeID      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Ulkeler PRIMARY KEY,
    UlkeAdi     NVARCHAR(100)     NOT NULL CONSTRAINT UQ_Ulkeler_UlkeAdi UNIQUE,
    -- Ülke kodu binary collation: Türkçe i/İ kuralı 'TR' gibi kodları bozmasın
    UlkeKodu    CHAR(2) COLLATE Latin1_General_BIN NOT NULL CONSTRAINT UQ_Ulkeler_UlkeKodu UNIQUE,
    CONSTRAINT CK_Ulkeler_UlkeKodu CHECK (UlkeKodu LIKE '[A-Z][A-Z]')
);

CREATE TABLE dbo.Sehirler (
    SehirID     INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Sehirler PRIMARY KEY,
    UlkeID      INT               NOT NULL CONSTRAINT FK_Sehirler_Ulkeler REFERENCES dbo.Ulkeler(UlkeID),
    SehirAdi    NVARCHAR(100)     NOT NULL,
    PlakaKodu   TINYINT           NULL,
    CONSTRAINT UQ_Sehirler_Ulke_Sehir UNIQUE (UlkeID, SehirAdi)
);

CREATE TABLE dbo.Musteriler (
    MusteriID   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Musteriler PRIMARY KEY,
    Ad          NVARCHAR(50)      NOT NULL,
    Soyad       NVARCHAR(50)      NOT NULL,
    FirmaAdi    NVARCHAR(150)     NULL,
    Email       NVARCHAR(150)     NOT NULL CONSTRAINT UQ_Musteriler_Email UNIQUE,
    Telefon     VARCHAR(20)       NULL,
    MusteriTipi VARCHAR(10)       NOT NULL CONSTRAINT DF_Musteriler_Tip DEFAULT ('Bireysel'),
    Segment     VARCHAR(10)       NOT NULL CONSTRAINT DF_Musteriler_Segment DEFAULT ('Standart'),
    KayitTarihi DATE              NOT NULL CONSTRAINT DF_Musteriler_KayitTarihi DEFAULT (CAST(GETDATE() AS DATE)),
    AktifMi     BIT               NOT NULL CONSTRAINT DF_Musteriler_AktifMi DEFAULT (1),
    CONSTRAINT CK_Musteriler_Tip     CHECK (MusteriTipi IN ('Bireysel','Kurumsal')),
    CONSTRAINT CK_Musteriler_Segment CHECK (Segment IN ('Standart','Silver','Gold')),
    -- Kurumsal müşteride firma adı zorunlu
    CONSTRAINT CK_Musteriler_Firma   CHECK (MusteriTipi = 'Bireysel' OR FirmaAdi IS NOT NULL),
    CONSTRAINT CK_Musteriler_Email   CHECK (Email LIKE '%_@_%._%')
);

CREATE TABLE dbo.MusteriAdresleri (
    AdresID      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MusteriAdresleri PRIMARY KEY,
    MusteriID    INT               NOT NULL CONSTRAINT FK_MusteriAdresleri_Musteriler REFERENCES dbo.Musteriler(MusteriID),
    SehirID      INT               NOT NULL CONSTRAINT FK_MusteriAdresleri_Sehirler  REFERENCES dbo.Sehirler(SehirID),
    AdresBasligi NVARCHAR(50)      NOT NULL CONSTRAINT DF_MusteriAdresleri_Baslik DEFAULT (N'Ev'),
    AcikAdres    NVARCHAR(400)     NOT NULL,
    PostaKodu    VARCHAR(10)       NULL,
    VarsayilanMi BIT               NOT NULL CONSTRAINT DF_MusteriAdresleri_Varsayilan DEFAULT (0),

    -- Siparisler'deki (AdresID, MusteriID) FK'si için gerekli
    CONSTRAINT UQ_MusteriAdresleri_Adres_Musteri UNIQUE (AdresID, MusteriID)
);

-- Her müşterinin en fazla bir varsayılan adresi olabilir
CREATE UNIQUE INDEX UX_MusteriAdresleri_TekVarsayilan ON dbo.MusteriAdresleri(MusteriID) WHERE VarsayilanMi = 1;
CREATE INDEX IX_MusteriAdresleri_MusteriID ON dbo.MusteriAdresleri(MusteriID);
CREATE INDEX IX_MusteriAdresleri_SehirID ON dbo.MusteriAdresleri(SehirID);

-- Kendine referans: alt kategori üst kategoriyi gösterir.
-- A->B->A gibi uzun döngüler CHECK ile engellenemez, uygulama tarafında kontrol edilmeli.
CREATE TABLE dbo.Kategoriler (
    KategoriID    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Kategoriler PRIMARY KEY,
    KategoriAdi   NVARCHAR(100)     NOT NULL,
    UstKategoriID INT               NULL CONSTRAINT FK_Kategoriler_UstKategori REFERENCES dbo.Kategoriler(KategoriID),
    AktifMi       BIT               NOT NULL CONSTRAINT DF_Kategoriler_AktifMi DEFAULT (1),
    CONSTRAINT CK_Kategoriler_KendiUstuOlamaz CHECK (UstKategoriID <> KategoriID),
    CONSTRAINT UQ_Kategoriler_Ust_Ad UNIQUE (UstKategoriID, KategoriAdi)
);
CREATE INDEX IX_Kategoriler_UstKategoriID ON dbo.Kategoriler(UstKategoriID);

CREATE TABLE dbo.Markalar (
    MarkaID  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Markalar PRIMARY KEY,
    MarkaAdi NVARCHAR(100)     NOT NULL CONSTRAINT UQ_Markalar_MarkaAdi UNIQUE,
    UlkeID   INT               NULL CONSTRAINT FK_Markalar_Ulkeler REFERENCES dbo.Ulkeler(UlkeID)
);
CREATE INDEX IX_Markalar_UlkeID ON dbo.Markalar(UlkeID);

CREATE TABLE dbo.Urunler (
    UrunID          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Urunler PRIMARY KEY,
    UrunKodu        VARCHAR(20)       NOT NULL CONSTRAINT UQ_Urunler_UrunKodu UNIQUE,
    UrunAdi         NVARCHAR(200)     NOT NULL,
    KategoriID      INT               NOT NULL CONSTRAINT FK_Urunler_Kategoriler REFERENCES dbo.Kategoriler(KategoriID),
    MarkaID         INT               NOT NULL CONSTRAINT FK_Urunler_Markalar    REFERENCES dbo.Markalar(MarkaID),
    BirimFiyat      DECIMAL(18,2)     NOT NULL,
    KDVOrani        DECIMAL(4,2)      NOT NULL CONSTRAINT DF_Urunler_KDV DEFAULT (20),
    AktifMi         BIT               NOT NULL CONSTRAINT DF_Urunler_AktifMi DEFAULT (1),
    OlusturmaTarihi DATETIME2(0)      NOT NULL CONSTRAINT DF_Urunler_Olusturma DEFAULT (SYSDATETIME()),
    CONSTRAINT CK_Urunler_BirimFiyat CHECK (BirimFiyat >= 0),
    CONSTRAINT CK_Urunler_KDV        CHECK (KDVOrani IN (0, 1, 10, 20))
);
CREATE INDEX IX_Urunler_KategoriID ON dbo.Urunler(KategoriID);
CREATE INDEX IX_Urunler_MarkaID    ON dbo.Urunler(MarkaID);

CREATE TABLE dbo.Tedarikciler (
    TedarikciID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tedarikciler PRIMARY KEY,
    FirmaAdi    NVARCHAR(150)     NOT NULL CONSTRAINT UQ_Tedarikciler_FirmaAdi UNIQUE,
    VergiNo     CHAR(10)          NOT NULL CONSTRAINT UQ_Tedarikciler_VergiNo UNIQUE,
    SehirID     INT               NOT NULL CONSTRAINT FK_Tedarikciler_Sehirler REFERENCES dbo.Sehirler(SehirID),
    Telefon     VARCHAR(20)       NULL,
    Email       NVARCHAR(150)     NULL,
    CONSTRAINT CK_Tedarikciler_VergiNo CHECK (VergiNo NOT LIKE '%[^0-9]%')
);
CREATE INDEX IX_Tedarikciler_SehirID ON dbo.Tedarikciler(SehirID);

-- Ürün - tedarikçi çoka-çok ilişkisi. Alış fiyatı ilişkiye ait olduğu için burada.
CREATE TABLE dbo.UrunTedarikci (
    UrunID          INT           NOT NULL CONSTRAINT FK_UrunTedarikci_Urunler      REFERENCES dbo.Urunler(UrunID),
    TedarikciID     INT           NOT NULL CONSTRAINT FK_UrunTedarikci_Tedarikciler REFERENCES dbo.Tedarikciler(TedarikciID),
    AlisFiyati      DECIMAL(18,2) NOT NULL,
    TeslimSuresiGun SMALLINT      NOT NULL CONSTRAINT DF_UrunTedarikci_Teslim DEFAULT (7),
    TercihliMi      BIT           NOT NULL CONSTRAINT DF_UrunTedarikci_Tercihli DEFAULT (0),
    CONSTRAINT PK_UrunTedarikci PRIMARY KEY (UrunID, TedarikciID),
    CONSTRAINT CK_UrunTedarikci_AlisFiyati CHECK (AlisFiyati > 0),
    CONSTRAINT CK_UrunTedarikci_Teslim     CHECK (TeslimSuresiGun BETWEEN 0 AND 365)
);

CREATE INDEX IX_UrunTedarikci_TedarikciID ON dbo.UrunTedarikci(TedarikciID);

-- Bir ürünün tek tercihli tedarikçisi olur
CREATE UNIQUE INDEX UX_UrunTedarikci_TekTercihli ON dbo.UrunTedarikci(UrunID) WHERE TercihliMi = 1;

CREATE TABLE dbo.Depolar (
    DepoID   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Depolar PRIMARY KEY,
    DepoKodu VARCHAR(10)       NOT NULL CONSTRAINT UQ_Depolar_DepoKodu UNIQUE,
    DepoAdi  NVARCHAR(100)     NOT NULL,
    SehirID  INT               NOT NULL CONSTRAINT FK_Depolar_Sehirler REFERENCES dbo.Sehirler(SehirID),
    AktifMi  BIT               NOT NULL CONSTRAINT DF_Depolar_AktifMi DEFAULT (1)
);
CREATE INDEX IX_Depolar_SehirID ON dbo.Depolar(SehirID);

-- Depo bazında stok. Eksi stok CHECK ile engelleniyor.
CREATE TABLE dbo.Stoklar (
    DepoID           INT          NOT NULL CONSTRAINT FK_Stoklar_Depolar REFERENCES dbo.Depolar(DepoID),
    UrunID           INT          NOT NULL CONSTRAINT FK_Stoklar_Urunler REFERENCES dbo.Urunler(UrunID),
    Miktar           INT          NOT NULL CONSTRAINT DF_Stoklar_Miktar DEFAULT (0),
    KritikSeviye     INT          NOT NULL CONSTRAINT DF_Stoklar_Kritik DEFAULT (5),
    GuncellemeTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_Stoklar_Guncelleme DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Stoklar PRIMARY KEY (DepoID, UrunID),
    CONSTRAINT CK_Stoklar_Miktar  CHECK (Miktar >= 0),
    CONSTRAINT CK_Stoklar_Kritik  CHECK (KritikSeviye >= 0)
);
CREATE INDEX IX_Stoklar_UrunID ON dbo.Stoklar(UrunID) INCLUDE (Miktar);

-- Her stok değişikliğinin kaydı (stok defteri)
CREATE TABLE dbo.StokHareketleri (
    HareketID   BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StokHareketleri PRIMARY KEY,
    DepoID      INT                  NOT NULL,
    UrunID      INT                  NOT NULL,
    HareketTipi VARCHAR(5)           NOT NULL,
    Miktar      INT                  NOT NULL,
    KaynakTipi  VARCHAR(10)          NOT NULL,
    KaynakID    INT                  NULL,
    Aciklama    NVARCHAR(200)        NULL,
    Tarih       DATETIME2(0)         NOT NULL CONSTRAINT DF_StokHareketleri_Tarih DEFAULT (SYSDATETIME()),
    Kullanici   NVARCHAR(128)        NOT NULL CONSTRAINT DF_StokHareketleri_Kullanici DEFAULT (SUSER_SNAME()),
    CONSTRAINT FK_StokHareketleri_Depolar FOREIGN KEY (DepoID) REFERENCES dbo.Depolar(DepoID),
    CONSTRAINT FK_StokHareketleri_Urunler FOREIGN KEY (UrunID) REFERENCES dbo.Urunler(UrunID),
    CONSTRAINT CK_StokHareketleri_Tip    CHECK (HareketTipi IN ('GIRIS','CIKIS')),
    CONSTRAINT CK_StokHareketleri_Miktar CHECK (Miktar > 0),
    CONSTRAINT CK_StokHareketleri_Kaynak CHECK (KaynakTipi IN ('SATINALMA','SIPARIS','IADE','SAYIM','TRANSFER'))
);
CREATE INDEX IX_StokHareketleri_Urun_Depo_Tarih ON dbo.StokHareketleri(UrunID, DepoID, Tarih);
CREATE INDEX IX_StokHareketleri_DepoID ON dbo.StokHareketleri(DepoID);
CREATE INDEX IX_StokHareketleri_Kaynak ON dbo.StokHareketleri(KaynakTipi, KaynakID);

CREATE TABLE dbo.Departmanlar (
    DepartmanID  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Departmanlar PRIMARY KEY,
    DepartmanAdi NVARCHAR(100)     NOT NULL CONSTRAINT UQ_Departmanlar_Adi UNIQUE
);

CREATE TABLE dbo.Calisanlar (
    CalisanID      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Calisanlar PRIMARY KEY,
    Ad             NVARCHAR(50)      NOT NULL,
    Soyad          NVARCHAR(50)      NOT NULL,
    Email          NVARCHAR(150)     NOT NULL CONSTRAINT UQ_Calisanlar_Email UNIQUE,
    Unvan          NVARCHAR(100)     NOT NULL,
    DepartmanID    INT               NOT NULL CONSTRAINT FK_Calisanlar_Departmanlar REFERENCES dbo.Departmanlar(DepartmanID),
    -- Kendine referans: çalışanın yöneticisi
    YoneticiID     INT               NULL     CONSTRAINT FK_Calisanlar_Yonetici     REFERENCES dbo.Calisanlar(CalisanID),
    IseGirisTarihi DATE              NOT NULL CONSTRAINT DF_Calisanlar_IseGiris DEFAULT (CAST(GETDATE() AS DATE)),
    AktifMi        BIT               NOT NULL CONSTRAINT DF_Calisanlar_AktifMi DEFAULT (1),
    CONSTRAINT CK_Calisanlar_KendiYoneticisiOlamaz CHECK (YoneticiID <> CalisanID)
);
CREATE INDEX IX_Calisanlar_DepartmanID ON dbo.Calisanlar(DepartmanID);
CREATE INDEX IX_Calisanlar_YoneticiID  ON dbo.Calisanlar(YoneticiID);

CREATE TABLE dbo.Siparisler (
    SiparisID     INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Siparisler PRIMARY KEY,
    -- SP + 10 haneli numara, ID'den hesaplanıyor
    SiparisNo     AS ('SP' + RIGHT('0000000000' + CAST(SiparisID AS VARCHAR(10)), 10)) PERSISTED,
    MusteriID     INT               NOT NULL CONSTRAINT FK_Siparisler_Musteriler REFERENCES dbo.Musteriler(MusteriID),
    AdresID       INT               NOT NULL,
    DepoID        INT               NOT NULL CONSTRAINT FK_Siparisler_Depolar    REFERENCES dbo.Depolar(DepoID),
    CalisanID     INT               NOT NULL CONSTRAINT FK_Siparisler_Calisanlar REFERENCES dbo.Calisanlar(CalisanID),
    SiparisTarihi DATETIME2(0)      NOT NULL CONSTRAINT DF_Siparisler_Tarih DEFAULT (SYSDATETIME()),
    Durum         VARCHAR(15)       NOT NULL CONSTRAINT DF_Siparisler_Durum DEFAULT ('Olusturuldu'),
    AraToplam     DECIMAL(18,2)     NOT NULL CONSTRAINT DF_Siparisler_AraToplam DEFAULT (0),
    IndirimOrani  DECIMAL(5,2)      NOT NULL CONSTRAINT DF_Siparisler_IndirimOrani DEFAULT (0),
    IndirimTutari DECIMAL(18,2)     NOT NULL CONSTRAINT DF_Siparisler_IndirimTutari DEFAULT (0),
    ToplamTutar   DECIMAL(18,2)     NOT NULL CONSTRAINT DF_Siparisler_ToplamTutar DEFAULT (0),
    -- Sipariş sadece müşterinin kendi adresine kesilebilir
    CONSTRAINT FK_Siparisler_MusteriAdres FOREIGN KEY (AdresID, MusteriID)
        REFERENCES dbo.MusteriAdresleri(AdresID, MusteriID),
    CONSTRAINT CK_Siparisler_Durum   CHECK (Durum IN ('Olusturuldu','Hazirlaniyor','Kargoda','TeslimEdildi','Iptal')),
    CONSTRAINT CK_Siparisler_Indirim CHECK (IndirimOrani BETWEEN 0 AND 50),
    -- Toplam her zaman ara toplam - indirim olmalı
    CONSTRAINT CK_Siparisler_Tutar   CHECK (AraToplam >= 0 AND IndirimTutari >= 0 AND IndirimTutari <= AraToplam
                                            AND ToplamTutar >= 0 AND ToplamTutar = AraToplam - IndirimTutari),
    CONSTRAINT UQ_Siparisler_SiparisNo UNIQUE (SiparisNo)
);

-- SP'deki son 12 ay ciro sorgusu için. Covering olmazsa başka siparişlerin kilidine takılıyordu.
CREATE INDEX IX_Siparisler_MusteriID ON dbo.Siparisler(MusteriID, SiparisTarihi)
    INCLUDE (Durum, ToplamTutar);
CREATE INDEX IX_Siparisler_AdresID   ON dbo.Siparisler(AdresID);
CREATE INDEX IX_Siparisler_DepoID    ON dbo.Siparisler(DepoID);
CREATE INDEX IX_Siparisler_CalisanID ON dbo.Siparisler(CalisanID) INCLUDE (ToplamTutar, Durum);

-- Rapordaki tarih filtresi için
CREATE INDEX IX_Siparisler_Tarih ON dbo.Siparisler(SiparisTarihi)
    INCLUDE (MusteriID, AdresID, Durum, ToplamTutar);

-- Sipariş - ürün çoka-çok ilişkisi. Fiyat sipariş anındaki fiyattır.
CREATE TABLE dbo.SiparisDetaylari (
    SiparisDetayID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SiparisDetaylari PRIMARY KEY,
    SiparisID      INT               NOT NULL CONSTRAINT FK_SiparisDetaylari_Siparisler REFERENCES dbo.Siparisler(SiparisID),
    UrunID         INT               NOT NULL CONSTRAINT FK_SiparisDetaylari_Urunler    REFERENCES dbo.Urunler(UrunID),
    Miktar         INT               NOT NULL,
    BirimFiyat     DECIMAL(18,2)     NOT NULL,
    IndirimOrani   DECIMAL(5,2)      NOT NULL CONSTRAINT DF_SiparisDetaylari_Indirim DEFAULT (0),
    SatirTutari    AS (CAST(ROUND(Miktar * BirimFiyat * (100 - IndirimOrani) / 100, 2) AS DECIMAL(18,2))) PERSISTED,
    -- Aynı ürün bir siparişte tek satır
    CONSTRAINT UQ_SiparisDetaylari_Siparis_Urun UNIQUE (SiparisID, UrunID),
    CONSTRAINT CK_SiparisDetaylari_Miktar  CHECK (Miktar > 0),
    CONSTRAINT CK_SiparisDetaylari_Fiyat   CHECK (BirimFiyat >= 0),
    CONSTRAINT CK_SiparisDetaylari_Indirim CHECK (IndirimOrani BETWEEN 0 AND 50)
);

CREATE INDEX IX_SiparisDetaylari_UrunID ON dbo.SiparisDetaylari(UrunID) INCLUDE (SiparisID, Miktar, SatirTutari);

CREATE TABLE dbo.Odemeler (
    OdemeID      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Odemeler PRIMARY KEY,
    SiparisID    INT               NOT NULL CONSTRAINT FK_Odemeler_Siparisler REFERENCES dbo.Siparisler(SiparisID),
    OdemeTarihi  DATETIME2(0)      NOT NULL CONSTRAINT DF_Odemeler_Tarih DEFAULT (SYSDATETIME()),
    Tutar        DECIMAL(18,2)     NOT NULL,
    OdemeYontemi VARCHAR(15)       NOT NULL,
    Durum        VARCHAR(12)       NOT NULL CONSTRAINT DF_Odemeler_Durum DEFAULT ('Beklemede'),
    CONSTRAINT CK_Odemeler_Tutar   CHECK (Tutar > 0),
    CONSTRAINT CK_Odemeler_Yontem  CHECK (OdemeYontemi IN ('KrediKarti','Havale','KapidaOdeme')),
    CONSTRAINT CK_Odemeler_Durum   CHECK (Durum IN ('Beklemede','Tamamlandi','Basarisiz','IadeEdildi'))
);
CREATE INDEX IX_Odemeler_SiparisID ON dbo.Odemeler(SiparisID) INCLUDE (Durum, Tutar);

CREATE TABLE dbo.Kargolar (
    KargoID              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Kargolar PRIMARY KEY,
    SiparisID            INT               NOT NULL CONSTRAINT FK_Kargolar_Siparisler REFERENCES dbo.Siparisler(SiparisID),
    KargoFirmasi         NVARCHAR(50)      NOT NULL,
    TakipNo              VARCHAR(30)       NULL,
    KargoyaVerilisTarihi DATETIME2(0)      NULL,
    TeslimTarihi         DATETIME2(0)      NULL,
    Durum                VARCHAR(15)       NOT NULL CONSTRAINT DF_Kargolar_Durum DEFAULT ('Hazirlaniyor'),
    CONSTRAINT UQ_Kargolar_SiparisID UNIQUE (SiparisID),
    CONSTRAINT CK_Kargolar_Durum   CHECK (Durum IN ('Hazirlaniyor','Kargoda','TeslimEdildi')),
    CONSTRAINT CK_Kargolar_Tarih   CHECK (TeslimTarihi IS NULL OR (KargoyaVerilisTarihi IS NOT NULL AND TeslimTarihi >= KargoyaVerilisTarihi)),

    -- Durum ile tarihler uyumlu olmalı
    CONSTRAINT CK_Kargolar_DurumTarih CHECK (
           (Durum = 'Hazirlaniyor' AND KargoyaVerilisTarihi IS NULL     AND TeslimTarihi IS NULL)
        OR (Durum = 'Kargoda'      AND KargoyaVerilisTarihi IS NOT NULL AND TeslimTarihi IS NULL)
        OR (Durum = 'TeslimEdildi' AND KargoyaVerilisTarihi IS NOT NULL AND TeslimTarihi IS NOT NULL))
);

-- Takip no boş olabilir, doluysa tekrar edemez
CREATE UNIQUE INDEX UX_Kargolar_TakipNo ON dbo.Kargolar(TakipNo) WHERE TakipNo IS NOT NULL;

CREATE TABLE dbo.Iadeler (
    IadeID         INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Iadeler PRIMARY KEY,
    SiparisDetayID INT               NOT NULL CONSTRAINT FK_Iadeler_SiparisDetaylari REFERENCES dbo.SiparisDetaylari(SiparisDetayID),
    Miktar         INT               NOT NULL,
    IadeTarihi     DATETIME2(0)      NOT NULL CONSTRAINT DF_Iadeler_Tarih DEFAULT (SYSDATETIME()),
    IadeNedeni     NVARCHAR(200)     NOT NULL,
    CONSTRAINT CK_Iadeler_Miktar CHECK (Miktar > 0)
);
CREATE INDEX IX_Iadeler_SiparisDetayID ON dbo.Iadeler(SiparisDetayID) INCLUDE (Miktar);

-- trg_Urunler_FiyatDegisim tarafından dolduruluyor
CREATE TABLE dbo.FiyatGecmisi (
    FiyatGecmisiID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_FiyatGecmisi PRIMARY KEY,
    UrunID         INT                  NOT NULL CONSTRAINT FK_FiyatGecmisi_Urunler REFERENCES dbo.Urunler(UrunID),
    EskiFiyat      DECIMAL(18,2)        NOT NULL,
    YeniFiyat      DECIMAL(18,2)        NOT NULL,
    DegisimTarihi  DATETIME2(0)         NOT NULL CONSTRAINT DF_FiyatGecmisi_Tarih DEFAULT (SYSDATETIME()),
    Kullanici      NVARCHAR(128)        NOT NULL CONSTRAINT DF_FiyatGecmisi_Kullanici DEFAULT (SUSER_SNAME()),
    CONSTRAINT CK_FiyatGecmisi_Farkli CHECK (EskiFiyat <> YeniFiyat)
);
CREATE INDEX IX_FiyatGecmisi_Urun_Tarih ON dbo.FiyatGecmisi(UrunID, DegisimTarihi);
GO

PRINT N'01_schema.sql tamamlandı: 20 tablo oluşturuldu.';
GO
