-- ======================================================================
-- Projet BI 06 - Partie B : creation de l'entrepot DW_Energie (SQL Server)
-- Constellation : 2 faits (Fait_Energie, Fait_Comparaison) et 4 dimensions
-- conformes (Dim_Date, Dim_Site, Dim_Source, Dim_Installation).
-- Les dimensions metier et les faits sont alimentes par l'ETL (partie C) ;
-- seule Dim_Date est initialisee ici (181 jours, 01/01/2026 - 30/06/2026).
-- Script re-executable : il supprime puis recree les objets du DW.
-- A executer dans SSMS (les lignes GO sont des separateurs de lots).
-- Le dernier lot affiche un controle de creation : tout doit etre OK.
-- ======================================================================
IF DB_ID(N'DW_Energie') IS NULL
    CREATE DATABASE DW_Energie;
GO
USE DW_Energie;
GO

-- Reinitialisation (ordre inverse des dependances)
IF OBJECT_ID(N'dbo.Fait_Comparaison', N'U') IS NOT NULL DROP TABLE dbo.Fait_Comparaison;
IF OBJECT_ID(N'dbo.Fait_Energie', N'U')     IS NOT NULL DROP TABLE dbo.Fait_Energie;
IF OBJECT_ID(N'dbo.Dim_Installation', N'U') IS NOT NULL DROP TABLE dbo.Dim_Installation;
IF OBJECT_ID(N'dbo.Dim_Source', N'U')       IS NOT NULL DROP TABLE dbo.Dim_Source;
IF OBJECT_ID(N'dbo.Dim_Site', N'U')         IS NOT NULL DROP TABLE dbo.Dim_Site;
IF OBJECT_ID(N'dbo.Dim_Date', N'U')         IS NOT NULL DROP TABLE dbo.Dim_Date;
GO

-- ---------------------------------------------------------------- Dimensions
-- Dimensions conformes : une seule definition partagee par les deux faits.
CREATE TABLE dbo.Dim_Date (
    Id_Date      INT         NOT NULL,          -- AAAAMMJJ
    Date_Jour    DATE        NOT NULL,
    Jour         INT         NOT NULL,
    Mois         INT         NOT NULL,
    Trimestre    INT         NOT NULL,
    Annee        INT         NOT NULL,
    Semestre     INT         NOT NULL,
    Nom_Mois     VARCHAR(10) NOT NULL,
    Semaine_ISO  INT         NOT NULL,
    Jour_Semaine INT         NOT NULL,          -- 1 = lundi ... 7 = dimanche
    Nom_Jour     VARCHAR(10) NOT NULL,
    Est_Weekend  BIT         NOT NULL,          -- 1 = vendredi ou samedi
    CONSTRAINT PK_Dim_Date PRIMARY KEY (Id_Date),
    CONSTRAINT UQ_Dim_Date_Jour UNIQUE (Date_Jour),
    CONSTRAINT CK_Dim_Date_Id CHECK (Id_Date = YEAR(Date_Jour) * 10000 + MONTH(Date_Jour) * 100 + DAY(Date_Jour)),
    CONSTRAINT CK_Dim_Date_Mois CHECK (Mois BETWEEN 1 AND 12),
    CONSTRAINT CK_Dim_Date_Trimestre CHECK (Trimestre BETWEEN 1 AND 4),
    CONSTRAINT CK_Dim_Date_Semestre CHECK (Semestre BETWEEN 1 AND 2),
    CONSTRAINT CK_Dim_Date_Jour_Semaine CHECK (Jour_Semaine BETWEEN 1 AND 7)
);
GO
CREATE TABLE dbo.Dim_Site (
    Id_Site   INT IDENTITY(1,1) NOT NULL,
    Code_Site CHAR(7)           NOT NULL,
    Nom_Site  VARCHAR(60)       NOT NULL,
    Region    VARCHAR(40)       NOT NULL,
    CONSTRAINT PK_Dim_Site PRIMARY KEY (Id_Site),
    CONSTRAINT UQ_Dim_Site_Code UNIQUE (Code_Site)
);
GO
CREATE TABLE dbo.Dim_Source (
    Id_Source INT IDENTITY(1,1) NOT NULL,
    Libelle   VARCHAR(20)       NOT NULL,
    CONSTRAINT PK_Dim_Source PRIMARY KEY (Id_Source),
    CONSTRAINT UQ_Dim_Source_Libelle UNIQUE (Libelle)
);
GO
CREATE TABLE dbo.Dim_Installation (
    Id_Installation   INT IDENTITY(1,1) NOT NULL,
    Code_Installation CHAR(7)           NOT NULL,
    Nom_Installation  VARCHAR(60)       NOT NULL,
    Puissance_kW      DECIMAL(10,2)     NOT NULL,
    Date_Mise_Service DATE              NOT NULL,
    CONSTRAINT PK_Dim_Installation PRIMARY KEY (Id_Installation),
    CONSTRAINT UQ_Dim_Installation_Code UNIQUE (Code_Installation),
    CONSTRAINT CK_Dim_Installation_Puissance CHECK (Puissance_kW > 0)
);
GO

-- ---------------------------------------------------------------- Faits
-- Grain des deux faits : une ligne par couple (date, installation).
CREATE TABLE dbo.Fait_Energie (
    Id_Date          INT           NOT NULL,
    Id_Site          INT           NOT NULL,
    Id_Source        INT           NOT NULL,
    Id_Installation  INT           NOT NULL,
    Production_kWh   DECIMAL(12,2) NOT NULL,
    Consommation_kWh DECIMAL(12,2) NOT NULL,
    Bilan_kWh AS (Production_kWh - Consommation_kWh) PERSISTED,
    CONSTRAINT PK_Fait_Energie PRIMARY KEY (Id_Date, Id_Installation),
    CONSTRAINT FK_FE_Date         FOREIGN KEY (Id_Date)         REFERENCES dbo.Dim_Date (Id_Date),
    CONSTRAINT FK_FE_Site         FOREIGN KEY (Id_Site)         REFERENCES dbo.Dim_Site (Id_Site),
    CONSTRAINT FK_FE_Source       FOREIGN KEY (Id_Source)       REFERENCES dbo.Dim_Source (Id_Source),
    CONSTRAINT FK_FE_Installation FOREIGN KEY (Id_Installation) REFERENCES dbo.Dim_Installation (Id_Installation),
    CONSTRAINT CK_FE_Valeurs CHECK (Production_kWh >= 0 AND Consommation_kWh >= 0)
);
GO
CREATE TABLE dbo.Fait_Comparaison (
    Id_Date          INT           NOT NULL,
    Id_Site          INT           NOT NULL,
    Id_Source        INT           NOT NULL,
    Id_Installation  INT           NOT NULL,
    Prod_Interne_kWh DECIMAL(12,2) NOT NULL,
    Prod_Externe_kWh DECIMAL(12,2) NOT NULL,
    Reference_kWh    DECIMAL(12,2) NULL,        -- NULL si valeur invalide dans le CSV
    Ecart_kWh AS (Prod_Externe_kWh - Prod_Interne_kWh) PERSISTED,   -- externe - interne
    CONSTRAINT PK_Fait_Comparaison PRIMARY KEY (Id_Date, Id_Installation),
    CONSTRAINT FK_FC_Date         FOREIGN KEY (Id_Date)         REFERENCES dbo.Dim_Date (Id_Date),
    CONSTRAINT FK_FC_Site         FOREIGN KEY (Id_Site)         REFERENCES dbo.Dim_Site (Id_Site),
    CONSTRAINT FK_FC_Source       FOREIGN KEY (Id_Source)       REFERENCES dbo.Dim_Source (Id_Source),
    CONSTRAINT FK_FC_Installation FOREIGN KEY (Id_Installation) REFERENCES dbo.Dim_Installation (Id_Installation),
    CONSTRAINT CK_FC_Valeurs CHECK (Prod_Interne_kWh >= 0 AND Prod_Externe_kWh >= 0
                                    AND (Reference_kWh IS NULL OR Reference_kWh >= 0))
);
GO
CREATE INDEX IX_FE_Site         ON dbo.Fait_Energie (Id_Site);
CREATE INDEX IX_FE_Source       ON dbo.Fait_Energie (Id_Source);
CREATE INDEX IX_FE_Installation ON dbo.Fait_Energie (Id_Installation);
CREATE INDEX IX_FC_Site         ON dbo.Fait_Comparaison (Id_Site);
CREATE INDEX IX_FC_Source       ON dbo.Fait_Comparaison (Id_Source);
CREATE INDEX IX_FC_Installation ON dbo.Fait_Comparaison (Id_Installation);
GO

-- ---------------------------------------------------------------- Chargement de Dim_Date
-- 181 jours du 01/01/2026 au 30/06/2026. Le jour de semaine est calcule depuis
-- le lundi 01/01/1900 : il ne depend pas de SET DATEFIRST.
WITH j AS (
    SELECT CAST('2026-01-01' AS DATE) AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d) FROM j WHERE d < '2026-06-30'
)
INSERT INTO dbo.Dim_Date (Id_Date, Date_Jour, Jour, Mois, Trimestre, Annee, Semestre, Nom_Mois,
                          Semaine_ISO, Jour_Semaine, Nom_Jour, Est_Weekend)
SELECT YEAR(d) * 10000 + MONTH(d) * 100 + DAY(d),
       d, DAY(d), MONTH(d), (MONTH(d) - 1) / 3 + 1, YEAR(d),
       CASE WHEN MONTH(d) <= 6 THEN 1 ELSE 2 END,
       CHOOSE(MONTH(d), N'Janvier', N'Février', N'Mars', N'Avril', N'Mai', N'Juin', N'Juillet',
                        N'Août', N'Septembre', N'Octobre', N'Novembre', N'Décembre'),
       DATEPART(ISO_WEEK, d),
       DATEDIFF(DAY, '19000101', d) % 7 + 1,
       CHOOSE(DATEDIFF(DAY, '19000101', d) % 7 + 1, N'Lundi', N'Mardi', N'Mercredi', N'Jeudi',
                                                    N'Vendredi', N'Samedi', N'Dimanche'),
       CASE WHEN DATEDIFF(DAY, '19000101', d) % 7 + 1 IN (5, 6) THEN 1 ELSE 0 END
FROM j
OPTION (MAXRECURSION 400);
GO

-- ---------------------------------------------------------------- Controle de creation
-- Chaque ligne doit afficher Statut = OK (les faits et les autres dimensions
-- sont vides a ce stade : ils sont charges par l'ETL de la partie C).
SELECT Controle, Description, Resultat, Attendu,
       CASE WHEN Resultat = Attendu THEN 'OK' ELSE 'ECART' END AS Statut
FROM (
  SELECT 'V01' AS Controle, 'Tables creees (4 dimensions + 2 faits)' AS Description,
         (SELECT COUNT(*) FROM sys.tables) AS Resultat, 6 AS Attendu
  UNION ALL SELECT 'V02', 'Cles etrangeres des faits',
         (SELECT COUNT(*) FROM sys.foreign_keys), 8
  UNION ALL SELECT 'V03', 'Colonnes calculees (Bilan_kWh, Ecart_kWh)',
         (SELECT COUNT(*) FROM sys.computed_columns), 2
  UNION ALL SELECT 'V04', 'Dim_Date : nombre de jours (01/01 au 30/06/2026)',
         (SELECT COUNT(*) FROM dbo.Dim_Date), 181
  UNION ALL SELECT 'V05', 'Dim_Date : premier jour (Id_Date)',
         (SELECT MIN(Id_Date) FROM dbo.Dim_Date), 20260101
  UNION ALL SELECT 'V06', 'Dim_Date : dernier jour (Id_Date)',
         (SELECT MAX(Id_Date) FROM dbo.Dim_Date), 20260630
  UNION ALL SELECT 'V07', 'Dim_Date : jours de week-end (vendredi et samedi)',
         (SELECT COUNT(*) FROM dbo.Dim_Date WHERE Est_Weekend = 1), 52
  UNION ALL SELECT 'V08', 'Dim_Date : jour de semaine du 01/01/2026 (4 = jeudi)',
         (SELECT Jour_Semaine FROM dbo.Dim_Date WHERE Id_Date = 20260101), 4
  UNION ALL SELECT 'V09', 'Dim_Date : semaine ISO maximale (30/06/2026)',
         (SELECT MAX(Semaine_ISO) FROM dbo.Dim_Date), 27
  UNION ALL SELECT 'V10', 'Dim_Date : noms de mois sans caractere remplace par ?',
         (SELECT COUNT(*) FROM dbo.Dim_Date WHERE Nom_Mois LIKE '%?%'), 0
) t
ORDER BY Controle;
GO
