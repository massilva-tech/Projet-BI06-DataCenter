/* 01 - Creation de la base OLTP (systeme operationnel) */
IF DB_ID('DataCenter_OLTP') IS NULL
    CREATE DATABASE DataCenter_OLTP;
GO
USE DataCenter_OLTP;
GO

/* Les salles : SAL-001 a SAL-060 */
IF OBJECT_ID('dbo.Salle') IS NULL
CREATE TABLE dbo.Salle (
    SalleID    INT IDENTITY(1,1) PRIMARY KEY,
    Code_Salle CHAR(7)      NOT NULL UNIQUE CHECK (Code_Salle LIKE 'SAL-[0-9][0-9][0-9]'),
    Nom_Salle  NVARCHAR(50) NOT NULL,
    Site       NVARCHAR(50) NOT NULL
);

/* Chaque baie est dans une salle */
IF OBJECT_ID('dbo.Baie') IS NULL
CREATE TABLE dbo.Baie (
    BaieID    INT IDENTITY(1,1) PRIMARY KEY,
    Code_Baie VARCHAR(10) NOT NULL UNIQUE,
    SalleID   INT         NOT NULL REFERENCES dbo.Salle(SalleID)
);

/* Chaque serveur est dans une baie, avec ses seuils d'alerte */
IF OBJECT_ID('dbo.Serveur') IS NULL
CREATE TABLE dbo.Serveur (
    ServeurID    INT IDENTITY(1,1) PRIMARY KEY,
    Code_Serveur VARCHAR(10)  NOT NULL UNIQUE,
    BaieID       INT          NOT NULL REFERENCES dbo.Baie(BaieID),
    Seuil_Temp_C DECIMAL(5,2) NOT NULL DEFAULT 35,
    Seuil_CPU    DECIMAL(5,2) NOT NULL DEFAULT 85 CHECK (Seuil_CPU BETWEEN 0 AND 100)
);

/* Les mesures horodatees de chaque serveur */
IF OBJECT_ID('dbo.Releve') IS NULL
CREATE TABLE dbo.Releve (
    ReleveID      BIGINT IDENTITY(1,1) PRIMARY KEY,
    ServeurID     INT          NOT NULL REFERENCES dbo.Serveur(ServeurID),
    Date_Heure    DATETIME2(0) NOT NULL,
    Charge_CPU    DECIMAL(5,2) NOT NULL CHECK (Charge_CPU BETWEEN 0 AND 100),
    Temperature_C DECIMAL(5,2) NOT NULL CHECK (Temperature_C BETWEEN 0 AND 100),
    Puissance_kW  DECIMAL(6,3) NOT NULL CHECK (Puissance_kW >= 0),
    CONSTRAINT UQ_Releve UNIQUE (ServeurID, Date_Heure)
);
GO

/* Verification : 4 tables attendues */
SELECT name AS Table_creee FROM sys.tables ORDER BY name;
