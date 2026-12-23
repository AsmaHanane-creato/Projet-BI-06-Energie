-- ======================================================================
-- Projet BI 06 - Partie C (ETL) - Script 06 : zone de staging ODS_Energie,
-- table des anomalies et journal ETL.
-- Script re-executable : il recree les tables de staging (donnees brutes)
-- mais CONSERVE l'historique de ETL_Journal et ETL_Anomalies.
-- A executer dans SSMS apres les scripts 01 a 05.
-- ======================================================================
IF DB_ID(N'ODS_Energie') IS NULL
    CREATE DATABASE ODS_Energie;
GO
USE ODS_Energie;
GO

-- Reinitialisation du staging (jamais le journal)
IF OBJECT_ID(N'dbo.vw_stg_externe_brut', N'V') IS NOT NULL DROP VIEW dbo.vw_stg_externe_brut;
IF OBJECT_ID(N'dbo.stg_EXTERNE_NETTOYE', N'U') IS NOT NULL DROP TABLE dbo.stg_EXTERNE_NETTOYE;
IF OBJECT_ID(N'dbo.stg_EXTERNE_BRUT', N'U')    IS NOT NULL DROP TABLE dbo.stg_EXTERNE_BRUT;
IF OBJECT_ID(N'dbo.stg_RELEVE', N'U')          IS NOT NULL DROP TABLE dbo.stg_RELEVE;
IF OBJECT_ID(N'dbo.stg_EQUIPEMENT', N'U')      IS NOT NULL DROP TABLE dbo.stg_EQUIPEMENT;
IF OBJECT_ID(N'dbo.stg_INSTALLATION', N'U')    IS NOT NULL DROP TABLE dbo.stg_INSTALLATION;
IF OBJECT_ID(N'dbo.stg_SOURCE_ENERGIE', N'U')  IS NOT NULL DROP TABLE dbo.stg_SOURCE_ENERGIE;
IF OBJECT_ID(N'dbo.stg_SITE', N'U')            IS NOT NULL DROP TABLE dbo.stg_SITE;
GO

-- ---------------- Copies brutes de l'OLTP (aucune contrainte : copie telle quelle)
CREATE TABLE dbo.stg_SITE (
    Code_Site CHAR(7)     NOT NULL,
    Nom_Site  VARCHAR(60) NOT NULL,
    Region    VARCHAR(40) NULL
);
CREATE TABLE dbo.stg_SOURCE_ENERGIE (
    Id_Source INT         NOT NULL,
    Libelle   VARCHAR(20) NOT NULL
);
CREATE TABLE dbo.stg_INSTALLATION (
    Code_Installation CHAR(7)       NOT NULL,
    Nom_Installation  VARCHAR(60)   NOT NULL,
    Code_Site         CHAR(7)       NOT NULL,
    Id_Source         INT           NOT NULL,
    Puissance_kW      DECIMAL(10,2) NOT NULL,
    Date_Mise_Service DATE          NOT NULL
);
CREATE TABLE dbo.stg_EQUIPEMENT (
    Id_Equipement     INT         NOT NULL,
    Type_Equipement   VARCHAR(40) NOT NULL,
    Etat              VARCHAR(20) NOT NULL,
    Code_Installation CHAR(7)     NOT NULL
);
CREATE TABLE dbo.stg_RELEVE (
    Id_Releve         INT           NOT NULL,
    Code_Installation CHAR(7)       NOT NULL,
    Date_Releve       DATE          NOT NULL,
    Production_kWh    DECIMAL(12,2) NOT NULL,
    Consommation_kWh  DECIMAL(12,2) NOT NULL
);
GO

-- ---------------- CSV externe : copie brute, tout en texte (rien n'est interprete)
CREATE TABLE dbo.stg_EXTERNE_BRUT (
    Id_Ligne           INT IDENTITY(1,1) NOT NULL PRIMARY KEY,   -- numero de ligne du fichier
    Ref_Releve         NVARCHAR(50) NULL,
    Code_Installation  NVARCHAR(50) NULL,
    Code_Site          NVARCHAR(50) NULL,
    Date_Releve        NVARCHAR(50) NULL,
    Source_Energie     NVARCHAR(50) NULL,
    Production_kWh     NVARCHAR(50) NULL,
    Reference_kWh      NVARCHAR(50) NULL,
    Statut_Validation  NVARCHAR(50) NULL
);
GO
-- Vue sans la colonne identite : cible du BULK INSERT (variante 100 % SQL)
CREATE VIEW dbo.vw_stg_externe_brut AS
SELECT Ref_Releve, Code_Installation, Code_Site, Date_Releve, Source_Energie,
       Production_kWh, Reference_kWh, Statut_Validation
FROM dbo.stg_EXTERNE_BRUT;
GO

-- ---------------- CSV externe apres nettoyage (types propres)
CREATE TABLE dbo.stg_EXTERNE_NETTOYE (
    Id_Ligne           INT           NOT NULL PRIMARY KEY,
    Ref_Releve         NVARCHAR(50)  NULL,
    Code_Installation  NVARCHAR(20)  NULL,
    Code_Site          NVARCHAR(20)  NULL,
    Date_Releve        DATE          NULL,
    Source_Energie     NVARCHAR(20)  NULL,
    Production_kWh     DECIMAL(12,2) NULL,
    Reference_kWh      DECIMAL(12,2) NULL,
    Statut_Validation  NVARCHAR(30)  NULL,
    Statut_Ligne       VARCHAR(10)   NOT NULL DEFAULT 'OK'    -- OK ou REJETE
);
GO

-- ---------------- Anomalies (historique conserve, une ligne par anomalie et par execution)
-- Traitement : CORRIGE | REJETE | QUARANTAINE | SIGNALE
IF OBJECT_ID(N'dbo.ETL_Anomalies', N'U') IS NULL
CREATE TABLE dbo.ETL_Anomalies (
    Id_Anomalie    INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Run_Id         UNIQUEIDENTIFIER  NOT NULL,
    Date_Heure     DATETIME2         NOT NULL DEFAULT SYSDATETIME(),
    Source         VARCHAR(10)       NOT NULL,
    Id_Ligne       INT               NULL,
    Ref_Releve     NVARCHAR(50)      NULL,
    Regle          VARCHAR(10)       NOT NULL,
    Anomalie       NVARCHAR(200)     NOT NULL,
    Valeur_Origine NVARCHAR(100)     NULL,
    Valeur_Retenue NVARCHAR(100)     NULL,
    Traitement     VARCHAR(12)       NOT NULL
);
GO
-- ---------------- Journal des traitements (historique conserve)
IF OBJECT_ID(N'dbo.ETL_Journal', N'U') IS NULL
CREATE TABLE dbo.ETL_Journal (
    Id_Journal      INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Run_Id          UNIQUEIDENTIFIER  NOT NULL,
    Etape           VARCHAR(60)       NOT NULL,
    Debut           DATETIME2         NOT NULL,
    Fin             DATETIME2         NULL,
    Lignes_Lues     INT               NULL,
    Lignes_Chargees INT               NULL,    -- inserees ou mises a jour
    Lignes_Rejetees INT               NULL,
    Statut          VARCHAR(10)       NOT NULL,   -- OK | ATTENTION | ERREUR
    Message         NVARCHAR(400)     NULL
);
GO
-- ---------------- Index de performance (jointures du nettoyage et des chargements)
CREATE INDEX IX_stg_RELEVE ON dbo.stg_RELEVE (Code_Installation, Date_Releve);
CREATE INDEX IX_stg_INSTALLATION ON dbo.stg_INSTALLATION (Code_Installation);
CREATE INDEX IX_stg_EXTERNE_NETTOYE ON dbo.stg_EXTERNE_NETTOYE (Code_Installation, Date_Releve);
GO
SELECT name AS Objet_cree FROM sys.tables ORDER BY name;
GO
