/* 03_queries.sql - frågor och CRUD-exempel */
USE DjurklinikenTassenDb;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

-- 1. En veterinärs besök nästa kalendervecka (mån-sön), exkl. avbokade
DECLARE @VeterinarId INT = 1;
DECLARE @idag DATE = GETDATE();
DECLARE @Mandag DATE = DATEADD(DAY, 7 - (DATEDIFF(DAY, '19000101', @idag) % 7), @idag);

SELECT b.Starttid, b.Sluttid, d.Namn AS Djur,
       CONCAT(a.Fornamn, N' ', a.Efternamn) AS Agare, a.Telefon, s.Statusnamn
FROM dbo.Besok AS b
INNER JOIN dbo.Djur AS d         ON d.DjurId = b.DjurId
INNER JOIN dbo.Djuragare AS a    ON a.DjuragareId = d.DjuragareId
INNER JOIN dbo.Besoksstatus AS s ON s.BesoksstatusId = b.BesoksstatusId
WHERE b.VeterinarId = @VeterinarId
  AND b.Starttid >= @Mandag
  AND b.Starttid <  DATEADD(DAY, 7, @Mandag)
  AND s.Statusnamn <> N'Avbokad'
ORDER BY b.Starttid;
GO

-- 2. Hela besökshistoriken för ett djur, en rad per besök
DECLARE @DjurId INT = 1;

SELECT b.Starttid,
       CONCAT(v.Fornamn, N' ', v.Efternamn) AS Veterinar,
       s.Statusnamn,
       ISNULL(STRING_AGG(bh.Namn, N', ') WITHIN GROUP (ORDER BY bh.Namn), N'-') AS Behandlingar
FROM dbo.Besok AS b
INNER JOIN dbo.Veterinar AS v        ON v.VeterinarId = b.VeterinarId
INNER JOIN dbo.Besoksstatus AS s     ON s.BesoksstatusId = b.BesoksstatusId
LEFT JOIN dbo.BesokBehandling AS bb  ON bb.BesokId = b.BesokId
LEFT JOIN dbo.Behandling AS bh       ON bh.BehandlingId = bb.BehandlingId
WHERE b.DjurId = @DjurId
GROUP BY b.BesokId, b.Starttid, v.Fornamn, v.Efternamn, s.Statusnamn
ORDER BY b.Starttid DESC;
GO

-- 3. Djurägare med mer än ett djur
SELECT a.DjuragareId, a.Fornamn, a.Efternamn, COUNT(d.DjurId) AS AntalDjur
FROM dbo.Djuragare AS a
INNER JOIN dbo.Djur AS d ON d.DjuragareId = a.DjuragareId
GROUP BY a.DjuragareId, a.Fornamn, a.Efternamn
HAVING COUNT(d.DjurId) > 1
ORDER BY AntalDjur DESC;
GO

-- 4. Totalt belopp per djurägare för genomförda besök (0 om inga)
DECLARE @Genomford INT =
    (SELECT BesoksstatusId FROM dbo.Besoksstatus WHERE Statusnamn = N'Genomford');

SELECT a.DjuragareId, a.Fornamn, a.Efternamn,
       ISNULL(SUM(bb.PrisVidBesok), 0) AS TotaltBetalat
FROM dbo.Djuragare AS a
LEFT JOIN dbo.Djur AS d             ON d.DjuragareId = a.DjuragareId
LEFT JOIN dbo.Besok AS b            ON b.DjurId = d.DjurId AND b.BesoksstatusId = @Genomford
LEFT JOIN dbo.BesokBehandling AS bb ON bb.BesokId = b.BesokId
GROUP BY a.DjuragareId, a.Fornamn, a.Efternamn
ORDER BY TotaltBetalat DESC;
GO

-- 5. Veterinärer med specialiteten kirurgi
SELECT v.VeterinarId, v.Fornamn, v.Efternamn
FROM dbo.Veterinar AS v
INNER JOIN dbo.VeterinarSpecialitet AS vs ON vs.VeterinarId = v.VeterinarId
INNER JOIN dbo.Specialitet AS sp          ON sp.SpecialitetId = vs.SpecialitetId
WHERE sp.Namn = N'Kirurgi'
ORDER BY v.Efternamn;
GO

-- 6. Djur som aldrig besökt kliniken (inget genomfört besök)
SELECT d.DjurId, d.Namn, d.Art
FROM dbo.Djur AS d
LEFT JOIN (
    dbo.Besok AS b
    INNER JOIN dbo.Besoksstatus AS s
        ON s.BesoksstatusId = b.BesoksstatusId AND s.Statusnamn = N'Genomford'
) ON b.DjurId = d.DjurId
WHERE b.BesokId IS NULL
ORDER BY d.Namn;
GO

-- 7. De tre vanligaste behandlingarna (utförda, delade platser tas med)
SELECT TOP (3) WITH TIES bh.Namn, COUNT(*) AS Antal
FROM dbo.BesokBehandling AS bb
INNER JOIN dbo.Behandling AS bh  ON bh.BehandlingId = bb.BehandlingId
INNER JOIN dbo.Besok AS b        ON b.BesokId = bb.BesokId
INNER JOIN dbo.Besoksstatus AS s ON s.BesoksstatusId = b.BesoksstatusId
WHERE s.Statusnamn = N'Genomford'
GROUP BY bh.BehandlingId, bh.Namn
ORDER BY COUNT(*) DESC;
GO

-- 8. Genomförda besök och avbokningar per veterinär
SELECT v.VeterinarId, v.Fornamn, v.Efternamn,
       SUM(CASE WHEN s.Statusnamn = N'Genomford' THEN 1 ELSE 0 END) AS Genomforda,
       SUM(CASE WHEN s.Statusnamn = N'Avbokad'   THEN 1 ELSE 0 END) AS Avbokningar
FROM dbo.Veterinar AS v
LEFT JOIN dbo.Besok AS b        ON b.VeterinarId = v.VeterinarId
LEFT JOIN dbo.Besoksstatus AS s ON s.BesoksstatusId = b.BesoksstatusId
GROUP BY v.VeterinarId, v.Fornamn, v.Efternamn
ORDER BY Genomforda DESC, v.Efternamn;
GO

/* CRUD-exempel. ROLLBACK gör att testdatan lämnas orörd och att
   skriptet kan köras om. Byt till COMMIT för att spara. */

-- INSERT
BEGIN TRANSACTION;
INSERT INTO dbo.Djuragare (Fornamn, Efternamn, Telefon, Epost, Adress)
VALUES (N'Nora', N'Berg', N'070-1740611', N'nora.berg@example.com', N'Lindvägen 2, Solna');
SELECT * FROM dbo.Djuragare WHERE Epost = N'nora.berg@example.com';
ROLLBACK TRANSACTION;
GO

-- UPDATE (historiska PrisVidBesok påverkas inte)
BEGIN TRANSACTION;
UPDATE dbo.Behandling SET Standardpris = 495.00 WHERE Namn = N'Vaccination';
SELECT Namn, Standardpris FROM dbo.Behandling WHERE Namn = N'Vaccination';
ROLLBACK TRANSACTION;
GO

-- DELETE på kopplingstabell
BEGIN TRANSACTION;
DELETE FROM dbo.VeterinarSpecialitet WHERE VeterinarId = 1 AND SpecialitetId = 2;
SELECT * FROM dbo.VeterinarSpecialitet WHERE VeterinarId = 1;
ROLLBACK TRANSACTION;
GO
