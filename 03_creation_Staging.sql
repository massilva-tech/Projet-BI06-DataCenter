/* 03 - Zone de staging, journal ETL et quarantaine */
IF DB_ID('DataCenter_Staging') IS NULL
    CREATE DATABASE DataCenter_Staging;
GO
USE DataCenter_Staging;
GO
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');
GO
IF SCHEMA_ID('etl') IS NULL EXEC('CREATE SCHEMA etl');
GO

/* Le CSV tel qu'il arrive : tout en texte, rien n'est corrige ici */
IF OBJECT_ID('stg.Refroidissement_Brut') IS NULL
CREATE TABLE stg.Refroidissement_Brut (
    Ref_Controle           NVARCHAR(50),
    Code_Salle             NVARCHAR(50),
    Date_Controle          NVARCHAR(50),
    Technicien             NVARCHAR(100),
    Temperature_Ambiante_C NVARCHAR(50),
    Humidite_Pct           NVARCHAR(50),
    Energie_Froid_kWh      NVARCHAR(50),
    Statut_Controle        NVARCHAR(50)
);

/* Les controles apres nettoyage */
IF OBJECT_ID('stg.Refroidissement_Propre') IS NULL
CREATE TABLE stg.Refroidissement_Propre (
    Ref_Controle           VARCHAR(10)  NOT NULL,
    Code_Salle             CHAR(7)      NOT NULL,
    Date_Controle          DATE         NOT NULL,
    Technicien             NVARCHAR(100),
    Temperature_Ambiante_C DECIMAL(5,2),
    Humidite_Pct           DECIMAL(5,2),
    Energie_Froid_kWh      DECIMAL(10,2) NULL,
    Statut_Controle        NVARCHAR(50),
    Signalement            NVARCHAR(200) NULL
);

/* Journal : une ligne par execution d'un traitement */
IF OBJECT_ID('etl.Journal_Execution') IS NULL
CREATE TABLE etl.Journal_Execution (
    ExecutionID        INT IDENTITY(1,1) PRIMARY KEY,
    Nom_Traitement     NVARCHAR(100) NOT NULL,
    Date_Debut         DATETIME2(3)  NOT NULL DEFAULT SYSDATETIME(),
    Date_Fin           DATETIME2(3)  NULL,
    Duree_ms           AS DATEDIFF(MILLISECOND, Date_Debut, Date_Fin),
    Lignes_Extraites   INT NOT NULL DEFAULT 0,
    Lignes_Chargees    INT NOT NULL DEFAULT 0,
    Lignes_Doublons    INT NOT NULL DEFAULT 0,
    Lignes_Quarantaine INT NOT NULL DEFAULT 0,
    Statut             NVARCHAR(20) NOT NULL DEFAULT N'En cours'
);

/* Quarantaine : les lignes invalides sont conservees avec leur motif */
IF OBJECT_ID('etl.Quarantaine') IS NULL
CREATE TABLE etl.Quarantaine (
    QuarantaineID          INT IDENTITY(1,1) PRIMARY KEY,
    ExecutionID            INT NOT NULL REFERENCES etl.Journal_Execution(ExecutionID),
    Ref_Controle           NVARCHAR(50),
    Code_Salle             NVARCHAR(50),
    Date_Controle          NVARCHAR(50),
    Technicien             NVARCHAR(100),
    Temperature_Ambiante_C NVARCHAR(50),
    Humidite_Pct           NVARCHAR(50),
    Energie_Froid_kWh      NVARCHAR(50),
    Statut_Controle        NVARCHAR(50),
    Motif                  NVARCHAR(200) NOT NULL,
    Date_Mise_Quarantaine  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
);
GO

/* Verification : 4 tables attendues */
SELECT SCHEMA_NAME(schema_id) AS Zone, name AS Table_creee
FROM sys.tables ORDER BY Zone, name;
