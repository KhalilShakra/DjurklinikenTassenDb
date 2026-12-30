/* 02_seed.sql - testdata. Körs en gång efter 01_create.sql.
   Explicita ID:n gör att alla kopplingar blir förutsägbara. */
USE DjurklinikenTassenDb;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;   -- vid fel rullas hela transaktionen tillbaka
GO

BEGIN TRANSACTION;

DECLARE @idag DATETIME2(0) = CAST(CAST(GETDATE() AS DATE) AS DATETIME2(0));
-- Antal dagar till måndag nästa kalendervecka (1900-01-01 var en måndag)
DECLARE @v INT = 7 - (DATEDIFF(DAY, '19000101', GETDATE()) % 7);

SET IDENTITY_INSERT dbo.Djuragare ON;
INSERT INTO dbo.Djuragare (DjuragareId, Fornamn, Efternamn, Telefon, Epost, Adress) VALUES
(1, N'Anna',   N'Lindberg',  N'070-1740605', N'anna.lindberg@example.com',   N'Storgatan 1, Solna'),
(2, N'Erik',   N'Johansson', N'070-1740606', N'erik.johansson@example.com',  N'Björkvägen 12, Kista'),
(3, N'Fatima', N'Ali',       N'070-1740607', N'fatima.ali@example.com',      N'Ringvägen 8, Stockholm'),
(4, N'Lars',   N'Nilsson',   N'070-1740608', N'lars.nilsson@example.com',    N'Ängsgatan 3, Sundbyberg'),
(5, N'Sofia',  N'Bergström', N'070-1740609', N'sofia.bergstrom@example.com', N'Parkvägen 21, Järfälla'),
(6, N'Johan',  N'Ek',        N'070-1740610', N'johan.ek@example.com',        N'Skolgatan 5, Sollentuna');
SET IDENTITY_INSERT dbo.Djuragare OFF;

SET IDENTITY_INSERT dbo.Besoksstatus ON;
INSERT INTO dbo.Besoksstatus (BesoksstatusId, Statusnamn) VALUES
(1, N'Bokad'), (2, N'Genomford'), (3, N'Avbokad');
SET IDENTITY_INSERT dbo.Besoksstatus OFF;

SET IDENTITY_INSERT dbo.Veterinar ON;
INSERT INTO dbo.Veterinar (VeterinarId, Fornamn, Efternamn, Legitimationsnummer) VALUES
(1, N'Maria', N'Svensson', N'VET-10001'),
(2, N'Ahmed', N'Hassan',   N'VET-10002'),
(3, N'Karin', N'Holm',     N'VET-10003'),
(4, N'Peter', N'Wik',      N'VET-10004'),
(5, N'Elin',  N'Sjöberg',  N'VET-10005');
SET IDENTITY_INSERT dbo.Veterinar OFF;

SET IDENTITY_INSERT dbo.Specialitet ON;
INSERT INTO dbo.Specialitet (SpecialitetId, Namn) VALUES
(1, N'Kirurgi'), (2, N'Internmedicin'), (3, N'Dermatologi'), (4, N'Tandvård'), (5, N'Exotiska djur');
SET IDENTITY_INSERT dbo.Specialitet OFF;

INSERT INTO dbo.VeterinarSpecialitet (VeterinarId, SpecialitetId) VALUES
(1, 1), (1, 2), (2, 3), (3, 1), (3, 4), (4, 2), (4, 5), (5, 4);

SET IDENTITY_INSERT dbo.Behandling ON;
INSERT INTO dbo.Behandling (BehandlingId, Namn, Standardpris) VALUES
(1, N'Vaccination',    450.00),
(2, N'Hälsokontroll',  600.00),
(3, N'Tandrengöring', 1200.00),
(4, N'Kastrering',    2500.00),
(5, N'Kloklippning',   200.00),
(6, N'Blodprov',       750.00);
SET IDENTITY_INSERT dbo.Behandling OFF;

SET IDENTITY_INSERT dbo.Djur ON;
INSERT INTO dbo.Djur (DjurId, DjuragareId, Namn, Art, Ras, Fodelsedatum, Chipmarkt, Chipnummer) VALUES
(1, 1, N'Bella',   N'Hund',  N'Labrador',   '20190412', 1, N'752000000000001'),
(2, 1, N'Misse',   N'Katt',  N'Huskatt',    '20200601', 1, N'752000000000002'),
(3, 2, N'Rex',     N'Hund',  N'Schäfer',    '20180903', 1, N'752000000000003'),
(4, 3, N'Nala',    N'Katt',  N'Maine Coon', '20210215', 1, N'752000000000004'),
(5, 4, N'Skutt',   N'Kanin', NULL,          NULL,       0, NULL),
(6, 5, N'Charlie', N'Hund',  N'Beagle',     '20220720', 1, N'752000000000006'),
(7, 6, N'Pelle',   N'Fågel', NULL,          NULL,       0, NULL),  -- aldrig haft besök
(8, 1, N'Simba',   N'Katt',  N'Bengal',     '20230110', 1, N'752000000000008');
SET IDENTITY_INSERT dbo.Djur OFF;

-- Dag = dagar från idag, StartMin = minuter efter midnatt, Langd = minuter
SET IDENTITY_INSERT dbo.Besok ON;
INSERT INTO dbo.Besok (BesokId, DjurId, VeterinarId, BesoksstatusId, Starttid, Sluttid)
SELECT x.BesokId, x.DjurId, x.VeterinarId, x.StatusId,
       DATEADD(MINUTE, x.StartMin, DATEADD(DAY, x.Dag, @idag)),
       DATEADD(MINUTE, x.StartMin + x.Langd, DATEADD(DAY, x.Dag, @idag))
FROM (VALUES
    ( 1, 1, 1, 2, -400,   540,  30),
    ( 2, 1, 2, 2, -200,   600,  60),
    ( 3, 1, 1, 2,  -30,   780,  90),
    ( 4, 2, 3, 2,  -90,   660,  45),
    ( 5, 3, 1, 2,  -60,   540, 120),
    ( 6, 4, 2, 2,  -45,   840,  30),
    ( 7, 5, 4, 2,  -20,   600,  30),
    ( 8, 6, 3, 3,  -14,   540,  30),
    ( 9, 8, 2, 3,   -7,   660,  30),
    (10, 6, 5, 2,   -5,   720,  60),
    (11, 1, 1, 1, @v,     540,  30),  -- måndag nästa vecka
    (12, 3, 1, 1, @v + 1, 600,  30),
    (13, 4, 1, 3, @v + 2, 660,  30),
    (14, 2, 3, 1, @v + 3, 780,  45),
    (15, 5, 4, 1, @v + 21, 600, 30)
) AS x(BesokId, DjurId, VeterinarId, StatusId, Dag, StartMin, Langd);
SET IDENTITY_INSERT dbo.Besok OFF;

-- Besök 1 har äldre, lägre priser än dagens Standardpris
INSERT INTO dbo.BesokBehandling (BesokId, BehandlingId, PrisVidBesok) VALUES
( 1, 1,  395.00), ( 1, 2,  550.00),
( 2, 2,  600.00), ( 2, 6,  700.00), (2, 3, 1200.00),
( 3, 4, 2300.00),
( 4, 3, 1100.00), ( 4, 2,  600.00),
( 5, 4, 2500.00), ( 5, 6,  750.00),
( 6, 1,  450.00), ( 6, 2,  600.00),
( 7, 2,  600.00), ( 7, 5,  200.00),
(10, 1,  450.00), (10, 3, 1200.00);

-- Journal endast för genomförda besök
INSERT INTO dbo.Journalanteckning (BesokId, Anteckning, Skapad)
SELECT b.BesokId, j.Anteckning, b.Sluttid
FROM (VALUES
    ( 1, N'Årlig vaccination. Allmäntillståndet gott.'),
    ( 2, N'Trötthet utredd. Blodprov utan anmärkning, tandsten borttagen.'),
    ( 3, N'Kastrering utförd utan komplikationer.'),
    ( 4, N'Tandrengöring under lätt sedering.'),
    ( 5, N'Operation genomförd. Återbesök vid behov.'),
    ( 6, N'Vaccinerad, inga reaktioner.'),
    ( 7, N'Kontroll och kloklippning. Frisk.'),
    (10, N'Vaccination och tandrengöring.')
) AS j(BesokId, Anteckning)
INNER JOIN dbo.Besok AS b ON b.BesokId = j.BesokId;

COMMIT TRANSACTION;
GO
