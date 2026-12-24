/* 07 - Procedure de chargement de l'entrepot (appelee par SSIS) */
USE DataCenter_Staging;
GO
CREATE OR ALTER PROCEDURE etl.Charger_DW
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   /* en cas d'erreur, tout est annule */

    DECLARE @id INT, @releves INT, @controles INT;
    INSERT INTO etl.Journal_Execution (Nom_Traitement) VALUES (N'Chargement DW');
    SET @id = SCOPE_IDENTITY();

    BEGIN TRANSACTION;

    /* 1. Vider : les faits d'abord, puis les dimensions */
    DELETE FROM DataCenter_DW.dbo.Fait_Releve;
    DELETE FROM DataCenter_DW.dbo.Fait_Refroidissement;
    DELETE FROM DataCenter_DW.dbo.Dim_Serveur;
    DELETE FROM DataCenter_DW.dbo.Dim_Salle;

    /* 2. Charger les dimensions */
    INSERT INTO DataCenter_DW.dbo.Dim_Salle (Code_Salle, Nom_Salle, Site)
    SELECT Code_Salle, Nom_Salle, Site FROM DataCenter_OLTP.dbo.Salle;

    INSERT INTO DataCenter_DW.dbo.Dim_Serveur (Code_Serveur, Code_Baie, Seuil_Temp_C, Seuil_CPU)
    SELECT sv.Code_Serveur, b.Code_Baie, sv.Seuil_Temp_C, sv.Seuil_CPU
    FROM DataCenter_OLTP.dbo.Serveur sv
    JOIN DataCenter_OLTP.dbo.Baie b ON b.BaieID = sv.BaieID;

    /* 3. Charger les faits : on remplace les codes par les cles des dimensions */
    INSERT INTO DataCenter_DW.dbo.Fait_Releve
        (DateKey, Heure, SalleKey, ServeurKey, Charge_CPU, Temperature_C,
         Puissance_kW, Energie_kWh, Alerte_Temp, Alerte_CPU)
    SELECT CONVERT(INT, CONVERT(CHAR(8), r.Date_Heure, 112)),
           DATEPART(HOUR, r.Date_Heure),
           ds.SalleKey, dv.ServeurKey,
           r.Charge_CPU, r.Temperature_C, r.Puissance_kW,
           r.Puissance_kW * 6,
           CASE WHEN r.Temperature_C > sv.Seuil_Temp_C THEN 1 ELSE 0 END,
           CASE WHEN r.Charge_CPU    > sv.Seuil_CPU    THEN 1 ELSE 0 END
    FROM DataCenter_OLTP.dbo.Releve r
    JOIN DataCenter_OLTP.dbo.Serveur sv ON sv.ServeurID = r.ServeurID
    JOIN DataCenter_OLTP.dbo.Baie b     ON b.BaieID     = sv.BaieID
    JOIN DataCenter_OLTP.dbo.Salle s    ON s.SalleID    = b.SalleID
    JOIN DataCenter_DW.dbo.Dim_Salle ds   ON ds.Code_Salle   = s.Code_Salle
    JOIN DataCenter_DW.dbo.Dim_Serveur dv ON dv.Code_Serveur = sv.Code_Serveur;
    SET @releves = @@ROWCOUNT;

    INSERT INTO DataCenter_DW.dbo.Fait_Refroidissement
        (DateKey, SalleKey, Ref_Controle, Technicien, Temperature_Ambiante_C,
         Humidite_Pct, Energie_Froid_kWh, Signalement)
    SELECT CONVERT(INT, CONVERT(CHAR(8), p.Date_Controle, 112)),
           ds.SalleKey, p.Ref_Controle, p.Technicien, p.Temperature_Ambiante_C,
           p.Humidite_Pct, p.Energie_Froid_kWh, p.Signalement
    FROM stg.Refroidissement_Propre p
    JOIN DataCenter_DW.dbo.Dim_Salle ds ON ds.Code_Salle = p.Code_Salle;
    SET @controles = @@ROWCOUNT;

    COMMIT;

    UPDATE etl.Journal_Execution
    SET Date_Fin = SYSDATETIME(),
        Lignes_Extraites = (SELECT COUNT(*) FROM DataCenter_OLTP.dbo.Releve)
                         + (SELECT COUNT(*) FROM stg.Refroidissement_Propre),
        Lignes_Chargees = @releves + @controles,
        Statut = N'Réussi'
    WHERE ExecutionID = @id;
END;
GO
SELECT name AS Procedure_creee FROM sys.procedures;
