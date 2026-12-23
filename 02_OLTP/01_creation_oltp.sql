-- ======================================================================
-- Projet BI 06 - Partie 2 : creation de la base OLTP (SQL Server)
-- Script re-executable : il supprime puis recree les tables.
-- A executer dans SSMS (les lignes GO sont des separateurs de lots).
-- ======================================================================
IF DB_ID(N'OLTP_Energie') IS NULL
    CREATE DATABASE OLTP_Energie;
GO
USE OLTP_Energie;
GO

-- Reinitialisation (ordre inverse des dependances)
IF OBJECT_ID(N'dbo.RELEVE', N'U')          IS NOT NULL DROP TABLE dbo.RELEVE;
IF OBJECT_ID(N'dbo.EQUIPEMENT', N'U')      IS NOT NULL DROP TABLE dbo.EQUIPEMENT;
IF OBJECT_ID(N'dbo.INSTALLATION', N'U')    IS NOT NULL DROP TABLE dbo.INSTALLATION;
IF OBJECT_ID(N'dbo.SOURCE_ENERGIE', N'U')  IS NOT NULL DROP TABLE dbo.SOURCE_ENERGIE;
IF OBJECT_ID(N'dbo.SITE', N'U')            IS NOT NULL DROP TABLE dbo.SITE;
GO

CREATE TABLE SITE (
    Code_Site CHAR(7)     NOT NULL,
    Nom_Site  VARCHAR(60) NOT NULL,
    Region    VARCHAR(40) NULL,
    CONSTRAINT PK_SITE PRIMARY KEY (Code_Site),
    CONSTRAINT CK_SITE_Code CHECK (Code_Site LIKE 'SIT-[0-9][0-9][0-9]'
        AND Code_Site BETWEEN 'SIT-001' AND 'SIT-012')
);
GO
CREATE TABLE SOURCE_ENERGIE (
    Id_Source INT IDENTITY(1,1) NOT NULL,
    Libelle   VARCHAR(20)       NOT NULL,
    CONSTRAINT PK_SOURCE_ENERGIE PRIMARY KEY (Id_Source),
    CONSTRAINT UQ_SOURCE_Libelle UNIQUE (Libelle),
    CONSTRAINT CK_SOURCE_Libelle
        CHECK (Libelle IN ('Solaire','Éolien','Hydraulique','Mixte'))
);
GO
CREATE TABLE INSTALLATION (
    Code_Installation CHAR(7)       NOT NULL,
    Nom_Installation  VARCHAR(60)   NOT NULL,
    Code_Site         CHAR(7)       NOT NULL,
    Id_Source         INT           NOT NULL,
    Puissance_kW      DECIMAL(10,2) NOT NULL,
    Date_Mise_Service DATE          NOT NULL,
    CONSTRAINT PK_INSTALLATION PRIMARY KEY (Code_Installation),
    CONSTRAINT FK_INST_SITE FOREIGN KEY (Code_Site)
        REFERENCES SITE (Code_Site)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_INST_SOURCE FOREIGN KEY (Id_Source)
        REFERENCES SOURCE_ENERGIE (Id_Source)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_INST_Code CHECK (Code_Installation LIKE 'INS-[0-9][0-9][0-9]'
        AND Code_Installation BETWEEN 'INS-001' AND 'INS-060'),
    CONSTRAINT CK_INST_Puissance CHECK (Puissance_kW > 0)
);
GO
CREATE TABLE EQUIPEMENT (
    Id_Equipement     INT IDENTITY(1,1) NOT NULL,
    Type_Equipement   VARCHAR(40)       NOT NULL,
    Etat              VARCHAR(20)       NOT NULL,
    Code_Installation CHAR(7)           NOT NULL,
    CONSTRAINT PK_EQUIPEMENT PRIMARY KEY (Id_Equipement),
    CONSTRAINT FK_EQUIP_INST FOREIGN KEY (Code_Installation)
        REFERENCES INSTALLATION (Code_Installation)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_EQUIP_Etat
        CHECK (Etat IN ('En service','En maintenance','Hors service'))
);
GO
CREATE TABLE RELEVE (
    Id_Releve         INT IDENTITY(1,1) NOT NULL,
    Code_Installation CHAR(7)           NOT NULL,
    Date_Releve       DATE              NOT NULL,
    Production_kWh    DECIMAL(12,2)     NOT NULL,
    Consommation_kWh  DECIMAL(12,2)     NOT NULL,
    CONSTRAINT PK_RELEVE PRIMARY KEY (Id_Releve),
    CONSTRAINT FK_RELEVE_INST FOREIGN KEY (Code_Installation)
        REFERENCES INSTALLATION (Code_Installation)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT UQ_RELEVE_Inst_Date UNIQUE (Code_Installation, Date_Releve),
    CONSTRAINT CK_RELEVE_Valeurs
        CHECK (Production_kWh >= 0 AND Consommation_kWh >= 0),
    CONSTRAINT CK_RELEVE_Date
        CHECK (Date_Releve BETWEEN '2026-01-01' AND '2026-06-30')
);
GO

-- Donnees de reference : l'ordre d'insertion fixe Id_Source = 1 a 4
-- (Solaire, Eolien, Hydraulique, Mixte), comme la regle de rattachement.
INSERT INTO SOURCE_ENERGIE (Libelle)
VALUES ('Solaire'), ('Éolien'), ('Hydraulique'), ('Mixte');
GO

-- RG10 : date du releve >= date de mise en service
CREATE TRIGGER TR_RELEVE_Date_Mise_Service
ON RELEVE
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN INSTALLATION n ON n.Code_Installation = i.Code_Installation
        WHERE i.Date_Releve < n.Date_Mise_Service
    )
    BEGIN
        RAISERROR('RG10 : date de relevé antérieure à la mise en service.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- RG10 (complement) : on ne peut pas reculer la mise en service au-dela de releves existants
CREATE TRIGGER TR_INSTALLATION_Date_Mise_Service
ON INSTALLATION
AFTER UPDATE
AS
BEGIN
    IF UPDATE(Date_Mise_Service) AND EXISTS (
        SELECT 1 FROM inserted i
        JOIN RELEVE r ON r.Code_Installation = i.Code_Installation
        WHERE r.Date_Releve < i.Date_Mise_Service)
    BEGIN
        RAISERROR('RG10 : des relevés existants sont antérieurs à la nouvelle date de mise en service.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO
