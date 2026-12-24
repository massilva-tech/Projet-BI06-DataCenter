/* 04 - Entrepot de donnees : 2 faits, 2 dimensions conformes (Date, Salle) */
IF DB_ID('DataCenter_DW') IS NULL
    CREATE DATABASE DataCenter_DW;
GO
USE DataCenter_DW;
GO

IF OBJECT_ID('dbo.Dim_Date') IS NULL
CREATE TABLE dbo.Dim_Date (
    DateKey   INT PRIMARY KEY,          /* ex. 20260115 */
    Date_Jour DATE NOT NULL UNIQUE,
    Jour      TINYINT NOT NULL,
    Mois      TINYINT NOT NULL,
    Nom_Mois  NVARCHAR(10) NOT NULL,
    Trimestre TINYINT NOT NULL,
    Annee     SMALLINT NOT NULL
);

IF OBJECT_ID('dbo.Dim_Salle') IS NULL
CREATE TABLE dbo.Dim_Salle (
    SalleKey   INT IDENTITY(1,1) PRIMARY KEY,
    Code_Salle CHAR(7) NOT NULL UNIQUE,
    Nom_Salle  NVARCHAR(50) NOT NULL,
    Site       NVARCHAR(50) NOT NULL
);

IF OBJECT_ID('dbo.Dim_Serveur') IS NULL
CREATE TABLE dbo.Dim_Serveur (
    ServeurKey   INT IDENTITY(1,1) PRIMARY KEY,
    Code_Serveur VARCHAR(10) NOT NULL UNIQUE,
    Code_Baie    VARCHAR(10) NOT NULL,
    Seuil_Temp_C DECIMAL(5,2) NOT NULL,
    Seuil_CPU    DECIMAL(5,2) NOT NULL
);

/* Fait 1 : une ligne = un releve d'un serveur a une date et une heure */
IF OBJECT_ID('dbo.Fait_Releve') IS NULL
CREATE TABLE dbo.Fait_Releve (
    DateKey       INT NOT NULL REFERENCES dbo.Dim_Date(DateKey),
    Heure         TINYINT NOT NULL,
    SalleKey      INT NOT NULL REFERENCES dbo.Dim_Salle(SalleKey),
    ServeurKey    INT NOT NULL REFERENCES dbo.Dim_Serveur(ServeurKey),
    Charge_CPU    DECIMAL(5,2) NOT NULL,
    Temperature_C DECIMAL(5,2) NOT NULL,
    Puissance_kW  DECIMAL(6,3) NOT NULL,
    Energie_kWh   DECIMAL(8,3) NOT NULL,  /* estimation : puissance x 6 h */
    Alerte_Temp   BIT NOT NULL,
    Alerte_CPU    BIT NOT NULL,
    CONSTRAINT PK_Fait_Releve PRIMARY KEY (ServeurKey, DateKey, Heure)
);

/* Fait 2 : une ligne = un controle de refroidissement d'une salle */
IF OBJECT_ID('dbo.Fait_Refroidissement') IS NULL
CREATE TABLE dbo.Fait_Refroidissement (
    DateKey                INT NOT NULL REFERENCES dbo.Dim_Date(DateKey),
    SalleKey               INT NOT NULL REFERENCES dbo.Dim_Salle(SalleKey),
    Ref_Controle           VARCHAR(10) NOT NULL,
    Technicien             NVARCHAR(100),
    Temperature_Ambiante_C DECIMAL(5,2),
    Humidite_Pct           DECIMAL(5,2),
    Energie_Froid_kWh      DECIMAL(10,2) NULL,
    Signalement            NVARCHAR(200) NULL,
    CONSTRAINT PK_Fait_Refroidissement PRIMARY KEY (Ref_Controle, SalleKey, DateKey)
);
GO

/* Calendrier : du 1er janvier au 30 juin 2026 */
IF NOT EXISTS (SELECT 1 FROM dbo.Dim_Date)
    WITH N AS (SELECT TOP (181) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
               FROM sys.all_objects)
    INSERT INTO dbo.Dim_Date
    SELECT YEAR(d) * 10000 + MONTH(d) * 100 + DAY(d), d, DAY(d), MONTH(d),
           CHOOSE(MONTH(d), N'Janvier', N'Février', N'Mars', N'Avril', N'Mai', N'Juin'),
           DATEPART(QUARTER, d), YEAR(d)
    FROM N CROSS APPLY (SELECT DATEADD(DAY, n, CAST('2026-01-01' AS DATE)) AS d) x;
GO

/* Verification : 5 tables et 181 jours */
SELECT name AS Table_creee FROM sys.tables ORDER BY name;
SELECT COUNT(*) AS Nb_jours FROM dbo.Dim_Date;
