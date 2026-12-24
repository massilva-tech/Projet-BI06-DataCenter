/* 05 - Verifications (lecture seule, ne modifie rien) */
USE DataCenter_OLTP;

SELECT (SELECT COUNT(*) FROM dbo.Salle)   AS Salles,     -- attendu 60
       (SELECT COUNT(*) FROM dbo.Baie)    AS Baies,      -- attendu 120
       (SELECT COUNT(*) FROM dbo.Serveur) AS Serveurs,   -- attendu 240
       (SELECT COUNT(*) FROM dbo.Releve)  AS Releves;    -- attendu 173760

SELECT COUNT(*) AS Doublons                              -- attendu 0
FROM (SELECT ServeurID, Date_Heure FROM dbo.Releve
      GROUP BY ServeurID, Date_Heure HAVING COUNT(*) > 1) d;

SELECT CASE WHEN s.Code_Salle IN ('SAL-003','SAL-007','SAL-012','SAL-025','SAL-048')
            THEN 'Salles chaudes' ELSE 'Autres salles' END AS Groupe,
       CAST(AVG(r.Temperature_C) AS DECIMAL(5,2)) AS Temperature_moyenne
FROM dbo.Releve r
JOIN dbo.Serveur sv ON sv.ServeurID = r.ServeurID
JOIN dbo.Baie b     ON b.BaieID     = sv.BaieID
JOIN dbo.Salle s    ON s.SalleID    = b.SalleID
GROUP BY CASE WHEN s.Code_Salle IN ('SAL-003','SAL-007','SAL-012','SAL-025','SAL-048')
              THEN 'Salles chaudes' ELSE 'Autres salles' END;

SELECT COUNT(*) AS Tables_staging                        -- attendu 4
FROM DataCenter_Staging.sys.tables;

SELECT (SELECT COUNT(*) FROM DataCenter_DW.sys.tables)        AS Tables_DW,   -- attendu 5
       (SELECT COUNT(*) FROM DataCenter_DW.dbo.Dim_Date)      AS Nb_jours,    -- attendu 181
       (SELECT COUNT(*) FROM DataCenter_DW.dbo.Fait_Releve)   AS Faits_releve; -- attendu 0 avant SSIS
