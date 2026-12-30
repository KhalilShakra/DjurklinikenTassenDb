/* 01_create.sql - Djurkliniken Tassen (Case A, 3NF)
   Kör som administratör. OBS: skriptet tar bort och återskapar tabellerna. */
USE master;
GO
IF DB_ID(N'DjurklinikenTassenDb') IS NULL
    CREATE DATABASE DjurklinikenTassenDb;
GO
USE DjurklinikenTassenDb;
GO
-- Krävs för filtrerade index
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Ta bort i omvänd beroendeordning så att skriptet kan köras om
DROP TABLE IF EXISTS dbo.BesokBehandling;
DROP TABLE IF EXISTS dbo.VeterinarSpecialitet;
DROP TABLE IF EXISTS dbo.Journalanteckning;
DROP TABLE IF EXISTS dbo.Besok;
DROP TABLE IF EXISTS dbo.Djur;
DROP TABLE IF EXISTS dbo.Behandling;
DROP TABLE IF EXISTS dbo.Specialitet;
DROP TABLE IF EXISTS dbo.Veterinar;
DROP TABLE IF EXISTS dbo.Besoksstatus;
DROP TABLE IF EXISTS dbo.Djuragare;
GO

CREATE TABLE dbo.Djuragare (
    DjuragareId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Djuragare PRIMARY KEY,
    Fornamn     NVARCHAR(50)  NOT NULL,
    Efternamn   NVARCHAR(50)  NOT NULL,
    Telefon     NVARCHAR(20)  NOT NULL,
    Epost       NVARCHAR(254) NOT NULL CONSTRAINT UQ_Djuragare_Epost UNIQUE,
    Adress      NVARCHAR(200) NOT NULL
);

CREATE TABLE dbo.Besoksstatus (
    BesoksstatusId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Besoksstatus PRIMARY KEY,
    Statusnamn     NVARCHAR(30) NOT NULL CONSTRAINT UQ_Besoksstatus_Statusnamn UNIQUE
);

CREATE TABLE dbo.Veterinar (
    VeterinarId         INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Veterinar PRIMARY KEY,
    Fornamn             NVARCHAR(50) NOT NULL,
    Efternamn           NVARCHAR(50) NOT NULL,
    Legitimationsnummer NVARCHAR(30) NOT NULL CONSTRAINT UQ_Veterinar_Legitimationsnummer UNIQUE
);

CREATE TABLE dbo.Specialitet (
    SpecialitetId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Specialitet PRIMARY KEY,
    Namn          NVARCHAR(100) NOT NULL CONSTRAINT UQ_Specialitet_Namn UNIQUE
);

CREATE TABLE dbo.Behandling (
    BehandlingId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Behandling PRIMARY KEY,
    Namn         NVARCHAR(100) NOT NULL CONSTRAINT UQ_Behandling_Namn UNIQUE,
    Standardpris DECIMAL(10,2) NOT NULL CONSTRAINT CK_Behandling_Standardpris CHECK (Standardpris >= 0)
);

CREATE TABLE dbo.Djur (
    DjurId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Djur PRIMARY KEY,
    DjuragareId  INT NOT NULL CONSTRAINT FK_Djur_Djuragare REFERENCES dbo.Djuragare(DjuragareId),
    Namn         NVARCHAR(50) NOT NULL,
    Art          NVARCHAR(50) NOT NULL,
    Ras          NVARCHAR(50) NULL,
    Fodelsedatum DATE NULL,
    Chipmarkt    BIT NOT NULL,
    Chipnummer   NVARCHAR(20) NULL,
    CONSTRAINT CK_Djur_Chip CHECK (
        (Chipmarkt = 0 AND Chipnummer IS NULL) OR
        (Chipmarkt = 1 AND Chipnummer IS NOT NULL)
    )
);

CREATE TABLE dbo.Besok (
    BesokId        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Besok PRIMARY KEY,
    DjurId         INT NOT NULL CONSTRAINT FK_Besok_Djur REFERENCES dbo.Djur(DjurId),
    VeterinarId    INT NOT NULL CONSTRAINT FK_Besok_Veterinar REFERENCES dbo.Veterinar(VeterinarId),
    BesoksstatusId INT NOT NULL CONSTRAINT FK_Besok_Besoksstatus REFERENCES dbo.Besoksstatus(BesoksstatusId),
    Starttid       DATETIME2(0) NOT NULL,
    Sluttid        DATETIME2(0) NOT NULL,
    CONSTRAINT UQ_Besok_Veterinar_Starttid UNIQUE (VeterinarId, Starttid),
    CONSTRAINT CK_Besok_Tid CHECK (Sluttid > Starttid)
);

-- 1:1 mot Besok. Veterinären hämtas via Besok (ingen dubbelkälla).
CREATE TABLE dbo.Journalanteckning (
    JournalanteckningId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Journalanteckning PRIMARY KEY,
    BesokId             INT NOT NULL
        CONSTRAINT UQ_Journalanteckning_BesokId UNIQUE
        CONSTRAINT FK_Journalanteckning_Besok REFERENCES dbo.Besok(BesokId),
    Anteckning          NVARCHAR(MAX) NOT NULL,
    Skapad              DATETIME2(0) NOT NULL CONSTRAINT DF_Journalanteckning_Skapad DEFAULT SYSDATETIME()
);

CREATE TABLE dbo.VeterinarSpecialitet (
    VeterinarId   INT NOT NULL CONSTRAINT FK_VeterinarSpecialitet_Veterinar REFERENCES dbo.Veterinar(VeterinarId),
    SpecialitetId INT NOT NULL CONSTRAINT FK_VeterinarSpecialitet_Specialitet REFERENCES dbo.Specialitet(SpecialitetId),
    CONSTRAINT PK_VeterinarSpecialitet PRIMARY KEY (VeterinarId, SpecialitetId)
);

CREATE TABLE dbo.BesokBehandling (
    BesokId      INT NOT NULL CONSTRAINT FK_BesokBehandling_Besok REFERENCES dbo.Besok(BesokId),
    BehandlingId INT NOT NULL CONSTRAINT FK_BesokBehandling_Behandling REFERENCES dbo.Behandling(BehandlingId),
    PrisVidBesok DECIMAL(10,2) NOT NULL CONSTRAINT CK_BesokBehandling_Pris CHECK (PrisVidBesok >= 0),
    CONSTRAINT PK_BesokBehandling PRIMARY KEY (BesokId, BehandlingId)
);
GO

-- Unikt chipnummer, men flera djur får sakna chip (NULL)
CREATE UNIQUE INDEX UX_Djur_Chipnummer ON dbo.Djur(Chipnummer) WHERE Chipnummer IS NOT NULL;

-- Index för vanliga JOIN-villkor
CREATE INDEX IX_Djur_DjuragareId ON dbo.Djur(DjuragareId);
CREATE INDEX IX_Besok_DjurId ON dbo.Besok(DjurId);
CREATE INDEX IX_BesokBehandling_BehandlingId ON dbo.BesokBehandling(BehandlingId);
GO
