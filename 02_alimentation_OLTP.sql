/* 02 - Alimentation de la base OLTP avec des donnees simulees (janvier a juin 2026)
   Reproductible : les memes valeurs sont generees a chaque execution sur une base vide. */
USE DataCenter_OLTP;
GO
SET NOCOUNT ON;

/* 1. 60 salles reparties sur 3 sites */
IF NOT EXISTS (SELECT 1 FROM dbo.Salle)
    WITH N AS (SELECT TOP (60) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
               FROM sys.all_objects)
    INSERT INTO dbo.Salle (Code_Salle, Nom_Salle, Site)
    SELECT CONCAT('SAL-', RIGHT(CONCAT('000', n), 3)),
           CONCAT(N'Salle ', n),
           CASE WHEN n <= 20 THEN N'Alger' WHEN n <= 40 THEN N'Oran' ELSE N'Tizi Ouzou' END
    FROM N ORDER BY n;

/* 2. 2 baies par salle = 120 baies */
IF NOT EXISTS (SELECT 1 FROM dbo.Baie)
    INSERT INTO dbo.Baie (Code_Baie, SalleID)
    SELECT CONCAT('BAI-', RIGHT(CONCAT('000', ROW_NUMBER() OVER (ORDER BY s.Code_Salle, v.k)), 3)),
           s.SalleID
    FROM dbo.Salle s CROSS JOIN (VALUES (1), (2)) v(k);

/* 3. 2 serveurs par baie = 240 serveurs */
IF NOT EXISTS (SELECT 1 FROM dbo.Serveur)
    INSERT INTO dbo.Serveur (Code_Serveur, BaieID)
    SELECT CONCAT('SRV-', RIGHT(CONCAT('0000', ROW_NUMBER() OVER (ORDER BY b.Code_Baie, v.k)), 4)),
           b.BaieID
    FROM dbo.Baie b CROSS JOIN (VALUES (1), (2)) v(k);

/* 4. 1 releve toutes les 6 heures par serveur, sur 181 jours */
IF NOT EXISTS (SELECT 1 FROM dbo.Releve)
    WITH T AS (SELECT TOP (724) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
               FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    INSERT INTO dbo.Releve (ServeurID, Date_Heure, Charge_CPU, Temperature_C, Puissance_kW)
    SELECT sv.ServeurID,
           d.Date_Heure,
           c.CPU,
           /* temperature : depend du CPU, du mois, de la salle, avec de rares pics */
           22 + c.CPU * 0.08
              + MONTH(d.Date_Heure) * 0.5
              + CASE WHEN sa.Code_Salle IN ('SAL-003','SAL-007','SAL-012','SAL-025','SAL-048')
                     THEN 6 ELSE 0 END
              + (h.h2 % 400) / 100.0
              + CASE WHEN h.h3 % 100 = 0 THEN 8 ELSE 0 END,
           /* puissance : augmente avec la charge CPU */
           0.150 + c.CPU * 0.004 + (h.h3 % 50) / 1000.0
    FROM dbo.Serveur sv
    JOIN dbo.Baie  b  ON b.BaieID   = sv.BaieID
    JOIN dbo.Salle sa ON sa.SalleID = b.SalleID
    CROSS JOIN T
    CROSS APPLY (SELECT DATEADD(HOUR, T.n * 6,
                        CAST('2026-01-01' AS DATETIME2(0))) AS Date_Heure) d
    CROSS APPLY (SELECT
        CAST(CAST(HASHBYTES('MD5', CONCAT(sv.ServeurID,'|',T.n,'|a')) AS BINARY(3)) AS INT) AS h1,
        CAST(CAST(HASHBYTES('MD5', CONCAT(sv.ServeurID,'|',T.n,'|b')) AS BINARY(3)) AS INT) AS h2,
        CAST(CAST(HASHBYTES('MD5', CONCAT(sv.ServeurID,'|',T.n,'|c')) AS BINARY(3)) AS INT) AS h3) h
    CROSS APPLY (SELECT 30
                      + CASE WHEN DATEPART(HOUR, d.Date_Heure) IN (12, 18) THEN 20 ELSE 0 END
                      + CASE WHEN sv.ServeurID % 17 = 0 THEN 30 ELSE 0 END
                      + (h.h1 % 3000) / 100.0 AS brut) x
    CROSS APPLY (SELECT CAST(CASE WHEN x.brut > 100 THEN 100 ELSE x.brut END
                             AS DECIMAL(5,2)) AS CPU) c;
GO

/* Verification */
SELECT (SELECT COUNT(*) FROM dbo.Salle)   AS Salles,
       (SELECT COUNT(*) FROM dbo.Baie)    AS Baies,
       (SELECT COUNT(*) FROM dbo.Serveur) AS Serveurs,
       (SELECT COUNT(*) FROM dbo.Releve)  AS Releves;

SELECT MIN(Date_Heure) AS Premier_releve, MAX(Date_Heure) AS Dernier_releve,
       MAX(Temperature_C) AS Temp_max, MAX(Charge_CPU) AS CPU_max
FROM dbo.Releve;
