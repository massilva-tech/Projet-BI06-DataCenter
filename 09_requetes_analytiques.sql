/* 09 - Cinq requetes analytiques sur l'entrepot (lecture seule) */
USE DataCenter_DW;
GO

/* Q1 - Charge, temperature et energie par site et par mois */
SELECT s.Site, d.Mois, d.Nom_Mois,
       CAST(AVG(f.Charge_CPU) AS DECIMAL(5,2))    AS CPU_Moyen,
       CAST(AVG(f.Temperature_C) AS DECIMAL(5,2)) AS Temperature_Moyenne,
       CAST(AVG(f.Puissance_kW) AS DECIMAL(6,3))  AS Puissance_Moyenne_kW,
       SUM(f.Energie_kWh)                         AS Energie_IT_kWh
FROM dbo.Fait_Releve f
JOIN dbo.Dim_Date d  ON d.DateKey = f.DateKey
JOIN dbo.Dim_Salle s ON s.SalleKey = f.SalleKey
GROUP BY s.Site, d.Mois, d.Nom_Mois
ORDER BY s.Site, d.Mois;

/* Q2 - Les 10 salles a surveiller */
SELECT TOP (10) s.Code_Salle, s.Site,
       CAST(AVG(f.Temperature_C) AS DECIMAL(5,2)) AS Temperature_Moyenne,
       CAST(AVG(f.Charge_CPU) AS DECIMAL(5,2))    AS CPU_Moyen,
       CAST(100.0 * SUM(CASE WHEN f.Alerte_Temp = 1 OR f.Alerte_CPU = 1 THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,2))           AS Taux_Alertes_Pct
FROM dbo.Fait_Releve f
JOIN dbo.Dim_Salle s ON s.SalleKey = f.SalleKey
GROUP BY s.Code_Salle, s.Site
ORDER BY Taux_Alertes_Pct DESC;

/* Q3 - Les 10 serveurs avec le plus d'alertes de temperature */
SELECT TOP (10) v.Code_Serveur, v.Code_Baie,
       SUM(CAST(f.Alerte_Temp AS INT)) AS Nb_Alertes_Temp,
       SUM(CAST(f.Alerte_CPU AS INT))  AS Nb_Alertes_CPU
FROM dbo.Fait_Releve f
JOIN dbo.Dim_Serveur v ON v.ServeurKey = f.ServeurKey
GROUP BY v.Code_Serveur, v.Code_Baie
ORDER BY Nb_Alertes_Temp DESC;

/* Q4 - Controles de refroidissement par salle */
SELECT s.Code_Salle,
       COUNT(*)                                            AS Nb_Controles,
       CAST(AVG(r.Temperature_Ambiante_C) AS DECIMAL(5,2)) AS Ambiante_Moyenne,
       CAST(AVG(r.Humidite_Pct) AS DECIMAL(5,2))           AS Humidite_Moyenne,
       SUM(r.Energie_Froid_kWh)                            AS Energie_Froid_kWh
FROM dbo.Fait_Refroidissement r
JOIN dbo.Dim_Salle s ON s.SalleKey = r.SalleKey
GROUP BY s.Code_Salle
ORDER BY s.Code_Salle;

/* Q5 - Equipements et ambiante au meme grain : salle x jour.
   On agrege d'abord chaque fait, pour eviter le double comptage. */
WITH Equipement AS (
    SELECT SalleKey, DateKey, AVG(Temperature_C) AS Temp_Equipement
    FROM dbo.Fait_Releve
    GROUP BY SalleKey, DateKey
),
Ambiante AS (
    SELECT SalleKey, DateKey, AVG(Temperature_Ambiante_C) AS Temp_Ambiante
    FROM dbo.Fait_Refroidissement
    GROUP BY SalleKey, DateKey
)
SELECT s.Code_Salle,
       COUNT(*)                                                      AS Nb_Jours_Compares,
       CAST(AVG(e.Temp_Equipement) AS DECIMAL(5,2))                  AS Temp_Equipement,
       CAST(AVG(a.Temp_Ambiante) AS DECIMAL(5,2))                    AS Temp_Ambiante,
       CAST(AVG(e.Temp_Equipement - a.Temp_Ambiante) AS DECIMAL(5,2)) AS Ecart
FROM Ambiante a
JOIN Equipement e ON e.SalleKey = a.SalleKey AND e.DateKey = a.DateKey
JOIN dbo.Dim_Salle s ON s.SalleKey = a.SalleKey
GROUP BY s.Code_Salle
ORDER BY Ecart DESC;

/* Les 4 KPI (janvier a juin 2026) */
SELECT
    CAST(SUM(Energie_kWh) AS DECIMAL(12,0))   AS KPI1_Energie_IT_kWh,
    CAST(AVG(Temperature_C) AS DECIMAL(5,2))  AS KPI2_Temperature_Moyenne_C,
    CAST(AVG(Charge_CPU) AS DECIMAL(5,2))     AS KPI3_CPU_Moyen_Pct,
    CAST(100.0 * SUM(CASE WHEN Alerte_Temp = 1 OR Alerte_CPU = 1 THEN 1 ELSE 0 END)
         / COUNT(*) AS DECIMAL(5,2))          AS KPI4_Taux_Alertes_Pct
FROM dbo.Fait_Releve;
