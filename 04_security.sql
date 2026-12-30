/* 04_security.sql - minsta behörighet. Kör som administratör.
   Inget lösenord lagras i repot: ett slumpat skapas och skrivs ut EN gång
   under fliken Messages. Spara det i en lösenordshanterare. */
USE master;
GO
IF SUSER_ID(N'TassenAppLogin') IS NULL
BEGIN
    DECLARE @pwd NVARCHAR(128) = N'Aa1!' + CONVERT(NVARCHAR(48), CRYPT_GEN_RANDOM(24), 2);
    DECLARE @sql NVARCHAR(MAX) =
        N'CREATE LOGIN TassenAppLogin WITH PASSWORD = N''' + @pwd + N''', CHECK_POLICY = ON;';
    EXEC (@sql);
    PRINT N'Lösenord för TassenAppLogin: ' + @pwd;
END
GO
USE DjurklinikenTassenDb;
GO
IF DATABASE_PRINCIPAL_ID(N'TassenAppUser') IS NULL
    CREATE USER TassenAppUser FOR LOGIN TassenAppLogin;
ELSE
    ALTER USER TassenAppUser WITH LOGIN = TassenAppLogin;
GO

-- Boknings- och kundtabeller (ingen DELETE)
GRANT SELECT, INSERT, UPDATE ON dbo.Djuragare       TO TassenAppUser;
GRANT SELECT, INSERT, UPDATE ON dbo.Djur            TO TassenAppUser;
GRANT SELECT, INSERT, UPDATE ON dbo.Besok           TO TassenAppUser;
GRANT SELECT, INSERT, UPDATE ON dbo.BesokBehandling TO TassenAppUser;

-- Uppslagstabeller: endast läsning
GRANT SELECT ON dbo.Behandling           TO TassenAppUser;
GRANT SELECT ON dbo.Besoksstatus         TO TassenAppUser;
GRANT SELECT ON dbo.Veterinar            TO TassenAppUser;
GRANT SELECT ON dbo.Specialitet          TO TassenAppUser;
GRANT SELECT ON dbo.VeterinarSpecialitet TO TassenAppUser;

-- Journalen är känslig
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Journalanteckning TO TassenAppUser;
GO

-- Vem får läsa journaler? Veterinärerna, via en egen roll.
-- Veterinärkonton läggs till med: ALTER ROLE TassenVeterinarRoll ADD MEMBER <användare>;
IF DATABASE_PRINCIPAL_ID(N'TassenVeterinarRoll') IS NULL
    CREATE ROLE TassenVeterinarRoll;
GO
GRANT SELECT, INSERT, UPDATE ON dbo.Journalanteckning TO TassenVeterinarRoll;
GRANT SELECT ON dbo.Besok           TO TassenVeterinarRoll;
GRANT SELECT ON dbo.Djur            TO TassenVeterinarRoll;
GRANT SELECT ON dbo.BesokBehandling TO TassenVeterinarRoll;
GRANT SELECT ON dbo.Behandling      TO TassenVeterinarRoll;
GO

-- Kontroll: förväntat resultat är 0 och 1
EXECUTE AS USER = N'TassenAppUser';
SELECT HAS_PERMS_BY_NAME(N'dbo.Journalanteckning', N'OBJECT', N'SELECT') AS KanLasaJournal,
       HAS_PERMS_BY_NAME(N'dbo.Djur', N'OBJECT', N'SELECT')              AS KanLasaDjur;
REVERT;
GO
