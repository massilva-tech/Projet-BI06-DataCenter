/* 06 - Controles de qualite : une vue qui nettoie et classe chaque ligne du CSV.
   Les donnees brutes ne sont pas modifiees. */
USE DataCenter_Staging;
GO
CREATE OR ALTER VIEW stg.V_Refroidissement_Controle
AS
WITH Copies AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY Ref_Controle, Code_Salle, Date_Controle,
                Technicien, Temperature_Ambiante_C, Humidite_Pct,
                Energie_Froid_kWh, Statut_Controle
                ORDER BY (SELECT NULL)) AS Rang_Copie
    FROM stg.Refroidissement_Brut
),
Rangs AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY Ref_Controle
                ORDER BY Rang_Copie, Date_Controle, Code_Salle) AS Rang,
           COUNT(*) OVER (PARTITION BY Ref_Controle) AS Nb_Ref,
           MAX(Rang_Copie) OVER (PARTITION BY Ref_Controle) AS Nb_Copies
    FROM Copies
),
Propre AS (
    SELECT r.*,
        UPPER(TRIM(r.Code_Salle)) AS Salle_N,
        CASE
          WHEN TRIM(r.Date_Controle) LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
               THEN TRY_CONVERT(date, TRIM(r.Date_Controle), 23)
          WHEN TRIM(r.Date_Controle) LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
               THEN TRY_CONVERT(date, TRIM(r.Date_Controle), 103)
        END AS Date_N,
        TRY_CONVERT(decimal(10,2), NULLIF(TRIM(r.Energie_Froid_kWh), '')) AS Energie_N
    FROM Rangs r
),
Controle AS (
    SELECT p.*,
        CASE
          WHEN p.Rang_Copie > 1 THEN N'Ligne en double'
          WHEN p.Rang > 1 THEN N'Reference en conflit'
          WHEN NOT EXISTS (SELECT 1 FROM DataCenter_OLTP.dbo.Salle s
                           WHERE s.Code_Salle = p.Salle_N) THEN N'Salle inconnue'
          WHEN p.Date_N IS NULL THEN N'Date ambigue ou invalide'
          WHEN p.Energie_N < 0 THEN N'Energie negative'
          WHEN p.Energie_N IS NULL AND NULLIF(TRIM(p.Energie_Froid_kWh), '') IS NOT NULL
               THEN N'Energie non numerique'
        END AS Motif
    FROM Propre p
)
SELECT
    CASE WHEN Rang_Copie > 1 THEN 'DOUBLON'
         WHEN Motif IS NOT NULL THEN 'QUARANTAINE'
         ELSE 'VALIDE' END AS Decision,
    Motif,
    /* valeurs d'origine, pour la quarantaine */
    Ref_Controle, Code_Salle, Date_Controle, Technicien, Temperature_Ambiante_C,
    Humidite_Pct, Energie_Froid_kWh, Statut_Controle,
    /* valeurs nettoyees, pour la table Propre */
    CAST(TRIM(Ref_Controle) AS varchar(10)) AS P_Ref_Controle,
    CAST(Salle_N AS char(7)) AS P_Code_Salle,
    Date_N AS P_Date_Controle,
    TRY_CONVERT(decimal(5,2), Temperature_Ambiante_C) AS P_Temperature,
    TRY_CONVERT(decimal(5,2), Humidite_Pct) AS P_Humidite,
    Energie_N AS P_Energie,
    CAST(CASE WHEN LOWER(TRIM(Statut_Controle)) = N'validé' THEN N'Validé'
              ELSE TRIM(Statut_Controle) END AS nvarchar(50)) AS P_Statut,
    CAST(CASE WHEN Energie_N IS NULL THEN N'Energie absente'
              WHEN Nb_Ref > 1 AND Nb_Copies = 1 THEN N'Reference utilisee deux fois'
         END AS nvarchar(200)) AS P_Signalement,
    (SELECT MAX(ExecutionID) FROM etl.Journal_Execution
     WHERE Statut = N'En cours') AS ExecutionID
FROM Controle;
GO
/* Verification attendue : DOUBLON 1, QUARANTAINE 4, VALIDE 95 */
SELECT Decision, COUNT(*) AS Nb FROM stg.V_Refroidissement_Controle
GROUP BY Decision ORDER BY Decision;

SELECT Ref_Controle, Decision, Motif FROM stg.V_Refroidissement_Controle
WHERE Decision <> 'VALIDE' ORDER BY Ref_Controle;
