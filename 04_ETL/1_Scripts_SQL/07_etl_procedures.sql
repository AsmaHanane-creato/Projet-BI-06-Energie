-- ======================================================================
-- Projet BI 06 - Partie C (ETL) - Script 07 : procedures stockees de l'ETL
-- Contenu : usp_Log, usp_Extraction_SQL (variante sans SSIS), usp_Controle_Staging,
--           usp_Nettoyage_Externe, usp_Charge_Dimensions, usp_Charge_Faits,
--           usp_Controle_Final, usp_ETL_Run (procedure principale).
-- Prerequis : scripts 01 a 06 executes ; le staging est rempli (SSIS ou usp_Extraction_SQL).
-- Re-executable : les chargements utilisent MERGE (cles metier) => aucun doublon.
-- ======================================================================
USE ODS_Energie;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Log
    @Run UNIQUEIDENTIFIER, @Etape VARCHAR(60), @Debut DATETIME2,
    @Lues INT = NULL, @Chargees INT = NULL, @Rejetees INT = NULL,
    @Statut VARCHAR(10) = 'OK', @Message NVARCHAR(400) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.ETL_Journal (Run_Id, Etape, Debut, Fin, Lignes_Lues, Lignes_Chargees,
                                 Lignes_Rejetees, Statut, Message)
    VALUES (@Run, @Etape, @Debut, SYSDATETIME(), @Lues, @Chargees, @Rejetees, @Statut, @Message);
END;
GO

-- ----------------------------------------------------------------------
-- Variante 100 % SQL de l'extraction (utile si SSIS pose probleme, ou pour tester).
-- Exemple : EXEC dbo.usp_Extraction_SQL N'C:\ETL_BI06\releves_production_externes.csv';
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Extraction_SQL @CsvPath NVARCHAR(260)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Run UNIQUEIDENTIFIER = NEWID(), @d DATETIME2, @n INT, @sql NVARCHAR(MAX);

    TRUNCATE TABLE dbo.stg_EXTERNE_NETTOYE;
    TRUNCATE TABLE dbo.stg_EXTERNE_BRUT;
    TRUNCATE TABLE dbo.stg_RELEVE;
    TRUNCATE TABLE dbo.stg_EQUIPEMENT;
    TRUNCATE TABLE dbo.stg_INSTALLATION;
    TRUNCATE TABLE dbo.stg_SOURCE_ENERGIE;
    TRUNCATE TABLE dbo.stg_SITE;

    SET @d = SYSDATETIME();
    INSERT INTO dbo.stg_SITE (Code_Site, Nom_Site, Region)
    SELECT Code_Site, Nom_Site, Region FROM OLTP_Energie.dbo.SITE;
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Extraction SITE', @d, @n, @n, 0;

    SET @d = SYSDATETIME();
    INSERT INTO dbo.stg_SOURCE_ENERGIE (Id_Source, Libelle)
    SELECT Id_Source, Libelle FROM OLTP_Energie.dbo.SOURCE_ENERGIE;
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Extraction SOURCE_ENERGIE', @d, @n, @n, 0;

    SET @d = SYSDATETIME();
    INSERT INTO dbo.stg_INSTALLATION (Code_Installation, Nom_Installation, Code_Site, Id_Source,
                                      Puissance_kW, Date_Mise_Service)
    SELECT Code_Installation, Nom_Installation, Code_Site, Id_Source, Puissance_kW, Date_Mise_Service
    FROM OLTP_Energie.dbo.INSTALLATION;
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Extraction INSTALLATION', @d, @n, @n, 0;

    SET @d = SYSDATETIME();
    INSERT INTO dbo.stg_EQUIPEMENT (Id_Equipement, Type_Equipement, Etat, Code_Installation)
    SELECT Id_Equipement, Type_Equipement, Etat, Code_Installation FROM OLTP_Energie.dbo.EQUIPEMENT;
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Extraction EQUIPEMENT', @d, @n, @n, 0;

    SET @d = SYSDATETIME();
    INSERT INTO dbo.stg_RELEVE (Id_Releve, Code_Installation, Date_Releve, Production_kWh, Consommation_kWh)
    SELECT Id_Releve, Code_Installation, Date_Releve, Production_kWh, Consommation_kWh
    FROM OLTP_Energie.dbo.RELEVE;
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Extraction RELEVE', @d, @n, @n, 0;

    SET @d = SYSDATETIME();
    SET @sql = N'BULK INSERT dbo.vw_stg_externe_brut FROM ''' + REPLACE(@CsvPath, N'''', N'''''')
             + N''' WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''\n'', '
             + N'CODEPAGE = ''65001'', TABLOCK);';
    EXEC sys.sp_executesql @sql;
    SELECT @n = COUNT(*) FROM dbo.stg_EXTERNE_BRUT;
    EXEC dbo.usp_Log @Run, 'Extraction CSV externe', @d, @n, @n, 0;

    SELECT Etape, Lignes_Lues, Lignes_Chargees, Statut FROM dbo.ETL_Journal
    WHERE Run_Id = @Run ORDER BY Id_Journal;
END;
GO

-- ----------------------------------------------------------------------
-- Controle du staging : volumes attendus (12, 4, 60, 177, 10 860 et 100)
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Controle_Staging @Run UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATETIME2 = SYSDATETIME();
    DECLARE @c TABLE (Nom VARCHAR(30), Attendu INT, Reel INT);
    INSERT INTO @c VALUES
        ('stg_SITE', 12, (SELECT COUNT(*) FROM dbo.stg_SITE)),
        ('stg_SOURCE_ENERGIE', 4, (SELECT COUNT(*) FROM dbo.stg_SOURCE_ENERGIE)),
        ('stg_INSTALLATION', 60, (SELECT COUNT(*) FROM dbo.stg_INSTALLATION)),
        ('stg_EQUIPEMENT', 177, (SELECT COUNT(*) FROM dbo.stg_EQUIPEMENT)),
        ('stg_RELEVE', 10860, (SELECT COUNT(*) FROM dbo.stg_RELEVE)),
        ('stg_EXTERNE_BRUT', 100, (SELECT COUNT(*) FROM dbo.stg_EXTERNE_BRUT));

    IF EXISTS (SELECT 1 FROM @c WHERE Reel = 0)
    BEGIN
        EXEC dbo.usp_Log @Run, 'Controle staging', @d, NULL, NULL, NULL, 'ERREUR',
             N'Une table de staging est vide : relancer l''extraction.';
        THROW 50001, 'Staging incomplet : une table est vide.', 1;
    END;

    DECLARE @ecarts NVARCHAR(400) = N'';
    SELECT @ecarts = @ecarts + Nom + N' (attendu ' + CAST(Attendu AS NVARCHAR(10))
                   + N', reel ' + CAST(Reel AS NVARCHAR(10)) + N') '
    FROM @c WHERE Attendu <> Reel;

    DECLARE @tot INT = (SELECT SUM(Reel) FROM @c);
    IF @ecarts = N''
        EXEC dbo.usp_Log @Run, 'Controle staging', @d, @tot, @tot, 0, 'OK', N'Volumes conformes.';
    ELSE
        EXEC dbo.usp_Log @Run, 'Controle staging', @d, @tot, @tot, 0, 'ATTENTION', @ecarts;
END;
GO

-- ----------------------------------------------------------------------
-- Nettoyage du CSV externe : regles R01 a R12
--  R01 code installation : espaces/minuscules                 -> CORRIGE
--  R02 date non ISO (jj-mm-aaaa, aaaa/mm/jj, jj/mm/aaaa)      -> CORRIGE ; jj/mm ambigue -> SIGNALE
--  R03 date manquante ou impossible (31/02)                   -> REJETE
--  R04 installation inconnue de l'OLTP                        -> REJETE
--  R05 Code_Site vide / invalide / different de l'OLTP        -> CORRIGE (valeur de l'OLTP)
--  R06 Source_Energie vide / differente de l'OLTP             -> CORRIGE (valeur de l'OLTP)
--  R07 Statut_Validation vide                                 -> CORRIGE ('Non renseigne')
--  R08 production manquante, non numerique ou negative        -> REJETE
--  R09 reference non numerique ou negative                    -> QUARANTAINE (NULL, valeur d'origine tracee)
--  R10 meme Ref_Releve sur plusieurs lignes                   -> SIGNALE (lignes conservees)
--  R11 doublon (installation, date)                           -> REJETE (on garde la 1re ligne)
--  R12 aucun releve interne le meme jour pour l'installation  -> REJETE
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Nettoyage_Externe @Run UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATETIME2 = SYSDATETIME(), @lues INT, @ok INT, @rej INT, @ano INT;

    TRUNCATE TABLE dbo.stg_EXTERNE_NETTOYE;

    -- Normalisation et conversion de types (sans rien supprimer)
    INSERT INTO dbo.stg_EXTERNE_NETTOYE
        (Id_Ligne, Ref_Releve, Code_Installation, Code_Site, Date_Releve, Source_Energie,
         Production_kWh, Reference_kWh, Statut_Validation, Statut_Ligne)
    SELECT b.Id_Ligne,
           NULLIF(LTRIM(RTRIM(b.Ref_Releve)), N''),
           UPPER(NULLIF(LTRIM(RTRIM(b.Code_Installation)), N'')),
           UPPER(NULLIF(LTRIM(RTRIM(b.Code_Site)), N'')),
           CASE
             WHEN x.d LIKE N'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN TRY_CONVERT(DATE, x.d, 23)
             WHEN x.d LIKE N'[0-9][0-9][0-9][0-9]/[0-9][0-9]/[0-9][0-9]' THEN TRY_CONVERT(DATE, REPLACE(x.d, N'/', N'-'), 23)
             WHEN x.d LIKE N'[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]' THEN TRY_CONVERT(DATE, x.d, 105)
             WHEN x.d LIKE N'[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]' THEN TRY_CONVERT(DATE, x.d, 103)
           END,
           NULLIF(LTRIM(RTRIM(b.Source_Energie)), N''),
           CASE WHEN x.p LIKE N'%[^0-9.-]%' THEN NULL ELSE TRY_CONVERT(DECIMAL(12,2), x.p) END,
           CASE WHEN x.r LIKE N'%[^0-9.-]%' THEN NULL ELSE TRY_CONVERT(DECIMAL(12,2), x.r) END,
           NULLIF(LTRIM(RTRIM(REPLACE(b.Statut_Validation, NCHAR(13), N''))), N''),
           'OK'
    FROM dbo.stg_EXTERNE_BRUT b
    CROSS APPLY (SELECT LTRIM(RTRIM(b.Date_Releve)) AS d,
                        NULLIF(LTRIM(RTRIM(b.Production_kWh)), N'') AS p,
                        NULLIF(LTRIM(RTRIM(b.Reference_kWh)), N'') AS r) x;
    SET @lues = @@ROWCOUNT;

    -- R01 : code installation normalise
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R01', N'Code installation avec espaces ou minuscules',
           b.Code_Installation, n.Code_Installation, 'CORRIGE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Code_Installation IS NOT NULL
      AND b.Code_Installation COLLATE Latin1_General_BIN <> n.Code_Installation COLLATE Latin1_General_BIN;

    -- R02 : date dans un format non ISO, convertie
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R02', N'Format de date non ISO converti en AAAA-MM-JJ',
           b.Date_Releve, CONVERT(NVARCHAR(10), n.Date_Releve, 23), 'CORRIGE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Date_Releve IS NOT NULL
      AND LTRIM(RTRIM(b.Date_Releve)) NOT LIKE N'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]';

    -- R02 (suite) : date jj/mm/aaaa ambigue (jour et mois <= 12), lue jj/mm/aaaa
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R02', N'Date jj/mm/aaaa ambigue, lue jour/mois/annee',
           b.Date_Releve, CONVERT(NVARCHAR(10), n.Date_Releve, 23), 'SIGNALE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Date_Releve IS NOT NULL
      AND LTRIM(RTRIM(b.Date_Releve)) LIKE N'[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
      AND TRY_CAST(LEFT(LTRIM(RTRIM(b.Date_Releve)), 2) AS INT) <= 12
      AND TRY_CAST(SUBSTRING(LTRIM(RTRIM(b.Date_Releve)), 4, 2) AS INT) <= 12;

    -- R03 : date manquante ou impossible
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R03', N'Date manquante ou impossible',
           b.Date_Releve, NULL, 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Statut_Ligne = 'OK' AND n.Date_Releve IS NULL;
    UPDATE dbo.stg_EXTERNE_NETTOYE SET Statut_Ligne = 'REJETE'
    WHERE Statut_Ligne = 'OK' AND Date_Releve IS NULL;

    -- R04 : installation inconnue
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R04', N'Installation inconnue de l''OLTP',
           b.Code_Installation, NULL, 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Statut_Ligne = 'OK'
      AND (n.Code_Installation IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.stg_INSTALLATION i WHERE i.Code_Installation = n.Code_Installation));
    UPDATE n SET Statut_Ligne = 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    WHERE n.Statut_Ligne = 'OK'
      AND (n.Code_Installation IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.stg_INSTALLATION i WHERE i.Code_Installation = n.Code_Installation));

    -- R08 : production manquante, non numerique ou negative
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R08', N'Production manquante, non numerique ou negative',
           b.Production_kWh, NULL, 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Statut_Ligne = 'OK' AND (n.Production_kWh IS NULL OR n.Production_kWh < 0);
    UPDATE dbo.stg_EXTERNE_NETTOYE SET Statut_Ligne = 'REJETE'
    WHERE Statut_Ligne = 'OK' AND (Production_kWh IS NULL OR Production_kWh < 0);

    -- R11 : doublon (installation, date) : on garde la premiere ligne
    ;WITH dup AS (
        SELECT n.Id_Ligne, n.Ref_Releve,
               ROW_NUMBER() OVER (PARTITION BY n.Code_Installation, n.Date_Releve ORDER BY n.Id_Ligne) AS rn
        FROM dbo.stg_EXTERNE_NETTOYE n WHERE n.Statut_Ligne = 'OK')
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', Id_Ligne, Ref_Releve, 'R11', N'Doublon (installation, date)', NULL, NULL, 'REJETE'
    FROM dup WHERE rn > 1;
    ;WITH dup AS (
        SELECT n.Id_Ligne, n.Statut_Ligne,
               ROW_NUMBER() OVER (PARTITION BY n.Code_Installation, n.Date_Releve ORDER BY n.Id_Ligne) AS rn
        FROM dbo.stg_EXTERNE_NETTOYE n WHERE n.Statut_Ligne = 'OK')
    UPDATE dup SET Statut_Ligne = 'REJETE' WHERE rn > 1;

    -- R12 : pas de releve interne correspondant (impossible de comparer)
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R12', N'Aucun releve interne le meme jour pour cette installation',
           CONVERT(NVARCHAR(10), n.Date_Releve, 23), NULL, 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    WHERE n.Statut_Ligne = 'OK'
      AND NOT EXISTS (SELECT 1 FROM dbo.stg_RELEVE r
                      WHERE r.Code_Installation = n.Code_Installation AND r.Date_Releve = n.Date_Releve);
    UPDATE n SET Statut_Ligne = 'REJETE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    WHERE n.Statut_Ligne = 'OK'
      AND NOT EXISTS (SELECT 1 FROM dbo.stg_RELEVE r
                      WHERE r.Code_Installation = n.Code_Installation AND r.Date_Releve = n.Date_Releve);

    -- R05 : Code_Site repris de l'OLTP
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R05',
           CASE WHEN n.Code_Site IS NULL THEN N'Code_Site vide, complete depuis l''OLTP'
                ELSE N'Code_Site invalide ou incoherent, repris de l''OLTP' END,
           b.Code_Site, i.Code_Site, 'CORRIGE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = n.Code_Installation
    WHERE n.Statut_Ligne = 'OK' AND ISNULL(n.Code_Site, N'') <> i.Code_Site;
    UPDATE n SET Code_Site = i.Code_Site
    FROM dbo.stg_EXTERNE_NETTOYE n
    JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = n.Code_Installation
    WHERE n.Statut_Ligne = 'OK' AND ISNULL(n.Code_Site, N'') <> i.Code_Site;

    -- R06 : Source_Energie reprise de l'OLTP
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R06',
           CASE WHEN n.Source_Energie IS NULL THEN N'Source d''energie vide, completee depuis l''OLTP'
                ELSE N'Source d''energie incoherente, reprise de l''OLTP' END,
           b.Source_Energie, se.Libelle, 'CORRIGE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = n.Code_Installation
    JOIN dbo.stg_SOURCE_ENERGIE se ON se.Id_Source = i.Id_Source
    WHERE n.Statut_Ligne = 'OK' AND ISNULL(n.Source_Energie, N'') <> se.Libelle;
    UPDATE n SET Source_Energie = se.Libelle
    FROM dbo.stg_EXTERNE_NETTOYE n
    JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = n.Code_Installation
    JOIN dbo.stg_SOURCE_ENERGIE se ON se.Id_Source = i.Id_Source
    WHERE n.Statut_Ligne = 'OK' AND ISNULL(n.Source_Energie, N'') <> se.Libelle;

    -- R07 : statut vide
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R07', N'Statut de validation vide',
           b.Statut_Validation, N'Non renseigné', 'CORRIGE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Statut_Ligne = 'OK' AND n.Statut_Validation IS NULL;
    UPDATE dbo.stg_EXTERNE_NETTOYE SET Statut_Validation = N'Non renseigné'
    WHERE Statut_Ligne = 'OK' AND Statut_Validation IS NULL;

    -- R09 : reference invalide -> NULL (valeur d'origine conservee dans ETL_Anomalies)
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R09', N'Reference non numerique ou negative, mise a NULL',
           b.Reference_kWh, NULL, 'QUARANTAINE'
    FROM dbo.stg_EXTERNE_NETTOYE n JOIN dbo.stg_EXTERNE_BRUT b ON b.Id_Ligne = n.Id_Ligne
    WHERE n.Statut_Ligne = 'OK'
      AND NULLIF(LTRIM(RTRIM(b.Reference_kWh)), N'') IS NOT NULL
      AND (n.Reference_kWh IS NULL OR n.Reference_kWh < 0);
    UPDATE n SET Reference_kWh = NULL
    FROM dbo.stg_EXTERNE_NETTOYE n
    WHERE n.Statut_Ligne = 'OK' AND n.Reference_kWh < 0;

    -- R10 : meme Ref_Releve sur plusieurs lignes : signale, lignes conservees
    INSERT INTO dbo.ETL_Anomalies (Run_Id, Source, Id_Ligne, Ref_Releve, Regle, Anomalie, Valeur_Origine, Valeur_Retenue, Traitement)
    SELECT @Run, 'CSV', n.Id_Ligne, n.Ref_Releve, 'R10', N'Ref_Releve en double (installations ou dates differentes)',
           n.Ref_Releve, n.Ref_Releve, 'SIGNALE'
    FROM dbo.stg_EXTERNE_NETTOYE n
    WHERE n.Statut_Ligne = 'OK' AND n.Ref_Releve IS NOT NULL
      AND n.Ref_Releve IN (SELECT Ref_Releve FROM dbo.stg_EXTERNE_NETTOYE
                           WHERE Ref_Releve IS NOT NULL GROUP BY Ref_Releve HAVING COUNT(*) > 1);

    SELECT @ok  = COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE WHERE Statut_Ligne = 'OK';
    SELECT @rej = COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE WHERE Statut_Ligne = 'REJETE';
    SELECT @ano = COUNT(*) FROM dbo.ETL_Anomalies WHERE Run_Id = @Run;
    DECLARE @msg NVARCHAR(400) = CAST(@ano AS NVARCHAR(10)) + N' anomalies enregistrees dans ETL_Anomalies.';
    EXEC dbo.usp_Log @Run, 'Nettoyage CSV externe', @d, @lues, @ok, @rej, 'OK', @msg;
END;
GO

-- ----------------------------------------------------------------------
-- Chargement des dimensions (MERGE sur la cle metier : pas de doublon, relancable)
-- Dim_Date est deja chargee par le script 05.
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Charge_Dimensions @Run UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATETIME2, @l INT, @n INT;

    SET @d = SYSDATETIME();
    SELECT @l = COUNT(*) FROM dbo.stg_SITE;
    MERGE DW_Energie.dbo.Dim_Site AS t
    USING (SELECT Code_Site, Nom_Site, ISNULL(Region, 'Non renseignée') AS Region FROM dbo.stg_SITE) AS s
       ON t.Code_Site = s.Code_Site
    WHEN MATCHED AND (t.Nom_Site <> s.Nom_Site OR t.Region <> s.Region)
         THEN UPDATE SET Nom_Site = s.Nom_Site, Region = s.Region
    WHEN NOT MATCHED BY TARGET
         THEN INSERT (Code_Site, Nom_Site, Region) VALUES (s.Code_Site, s.Nom_Site, s.Region);
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Chargement Dim_Site', @d, @l, @n, 0;

    SET @d = SYSDATETIME();
    SELECT @l = COUNT(*) FROM dbo.stg_SOURCE_ENERGIE;
    MERGE DW_Energie.dbo.Dim_Source AS t
    USING (SELECT DISTINCT Libelle FROM dbo.stg_SOURCE_ENERGIE) AS s
       ON t.Libelle = s.Libelle
    WHEN NOT MATCHED BY TARGET
         THEN INSERT (Libelle) VALUES (s.Libelle);
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Chargement Dim_Source', @d, @l, @n, 0;

    SET @d = SYSDATETIME();
    SELECT @l = COUNT(*) FROM dbo.stg_INSTALLATION;
    MERGE DW_Energie.dbo.Dim_Installation AS t
    USING (SELECT Code_Installation, Nom_Installation, Puissance_kW, Date_Mise_Service
           FROM dbo.stg_INSTALLATION) AS s
       ON t.Code_Installation = s.Code_Installation
    WHEN MATCHED AND (t.Nom_Installation <> s.Nom_Installation OR t.Puissance_kW <> s.Puissance_kW
                      OR t.Date_Mise_Service <> s.Date_Mise_Service)
         THEN UPDATE SET Nom_Installation = s.Nom_Installation, Puissance_kW = s.Puissance_kW,
                         Date_Mise_Service = s.Date_Mise_Service
    WHEN NOT MATCHED BY TARGET
         THEN INSERT (Code_Installation, Nom_Installation, Puissance_kW, Date_Mise_Service)
              VALUES (s.Code_Installation, s.Nom_Installation, s.Puissance_kW, s.Date_Mise_Service);
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Chargement Dim_Installation', @d, @l, @n, 0;
END;
GO

-- ----------------------------------------------------------------------
-- Chargement des faits. Grain : (date, installation). La cle primaire (Id_Date, Id_Installation)
-- et le MERGE empechent tout double comptage, meme apres plusieurs executions.
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Charge_Faits @Run UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATETIME2, @l INT, @n INT, @rej INT;

    -- Fait_Energie : releves internes (OLTP)
    SET @d = SYSDATETIME();
    SELECT @l = COUNT(*) FROM dbo.stg_RELEVE;
    ;WITH src AS (
        SELECT dd.Id_Date, ds.Id_Site, dso.Id_Source, di.Id_Installation,
               r.Production_kWh, r.Consommation_kWh
        FROM dbo.stg_RELEVE r
        JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = r.Code_Installation
        JOIN dbo.stg_SOURCE_ENERGIE se ON se.Id_Source = i.Id_Source
        JOIN DW_Energie.dbo.Dim_Date dd ON dd.Date_Jour = r.Date_Releve
        JOIN DW_Energie.dbo.Dim_Site ds ON ds.Code_Site = i.Code_Site
        JOIN DW_Energie.dbo.Dim_Source dso ON dso.Libelle = se.Libelle
        JOIN DW_Energie.dbo.Dim_Installation di ON di.Code_Installation = i.Code_Installation
        WHERE r.Production_kWh >= 0 AND r.Consommation_kWh >= 0)
    MERGE DW_Energie.dbo.Fait_Energie AS t
    USING src AS s ON t.Id_Date = s.Id_Date AND t.Id_Installation = s.Id_Installation
    WHEN MATCHED AND (t.Production_kWh <> s.Production_kWh OR t.Consommation_kWh <> s.Consommation_kWh
                      OR t.Id_Site <> s.Id_Site OR t.Id_Source <> s.Id_Source)
         THEN UPDATE SET Production_kWh = s.Production_kWh, Consommation_kWh = s.Consommation_kWh,
                         Id_Site = s.Id_Site, Id_Source = s.Id_Source
    WHEN NOT MATCHED BY TARGET
         THEN INSERT (Id_Date, Id_Site, Id_Source, Id_Installation, Production_kWh, Consommation_kWh)
              VALUES (s.Id_Date, s.Id_Site, s.Id_Source, s.Id_Installation, s.Production_kWh, s.Consommation_kWh);
    SET @n = @@ROWCOUNT;
    SELECT @rej = @l - COUNT(*) FROM dbo.stg_RELEVE WHERE Production_kWh >= 0 AND Consommation_kWh >= 0;
    EXEC dbo.usp_Log @Run, 'Chargement Fait_Energie', @d, @l, @n, @rej;

    -- Fait_Comparaison : releves externes valides, rapproches du releve interne du meme jour
    SET @d = SYSDATETIME();
    SELECT @l = COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE;
    SELECT @rej = COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE WHERE Statut_Ligne = 'REJETE';
    ;WITH src AS (
        SELECT dd.Id_Date, ds.Id_Site, dso.Id_Source, di.Id_Installation,
               r.Production_kWh AS Prod_Interne_kWh,
               c.Production_kWh AS Prod_Externe_kWh,
               c.Reference_kWh
        FROM dbo.stg_EXTERNE_NETTOYE c
        JOIN dbo.stg_RELEVE r ON r.Code_Installation = c.Code_Installation AND r.Date_Releve = c.Date_Releve
        JOIN dbo.stg_INSTALLATION i ON i.Code_Installation = c.Code_Installation
        JOIN dbo.stg_SOURCE_ENERGIE se ON se.Id_Source = i.Id_Source
        JOIN DW_Energie.dbo.Dim_Date dd ON dd.Date_Jour = c.Date_Releve
        JOIN DW_Energie.dbo.Dim_Site ds ON ds.Code_Site = i.Code_Site
        JOIN DW_Energie.dbo.Dim_Source dso ON dso.Libelle = se.Libelle
        JOIN DW_Energie.dbo.Dim_Installation di ON di.Code_Installation = i.Code_Installation
        WHERE c.Statut_Ligne = 'OK')
    MERGE DW_Energie.dbo.Fait_Comparaison AS t
    USING src AS s ON t.Id_Date = s.Id_Date AND t.Id_Installation = s.Id_Installation
    WHEN MATCHED AND (t.Prod_Interne_kWh <> s.Prod_Interne_kWh OR t.Prod_Externe_kWh <> s.Prod_Externe_kWh
                      OR ISNULL(t.Reference_kWh, -1) <> ISNULL(s.Reference_kWh, -1)
                      OR t.Id_Site <> s.Id_Site OR t.Id_Source <> s.Id_Source)
         THEN UPDATE SET Prod_Interne_kWh = s.Prod_Interne_kWh, Prod_Externe_kWh = s.Prod_Externe_kWh,
                         Reference_kWh = s.Reference_kWh, Id_Site = s.Id_Site, Id_Source = s.Id_Source
    WHEN NOT MATCHED BY TARGET
         THEN INSERT (Id_Date, Id_Site, Id_Source, Id_Installation, Prod_Interne_kWh, Prod_Externe_kWh, Reference_kWh)
              VALUES (s.Id_Date, s.Id_Site, s.Id_Source, s.Id_Installation, s.Prod_Interne_kWh,
                      s.Prod_Externe_kWh, s.Reference_kWh);
    SET @n = @@ROWCOUNT;
    EXEC dbo.usp_Log @Run, 'Chargement Fait_Comparaison', @d, @l, @n, @rej;
END;
GO

-- ----------------------------------------------------------------------
-- Controle final : volumes de l'entrepot et absence de double comptage
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_Controle_Final @Run UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATETIME2 = SYSDATETIME();
    DECLARE @c TABLE (Nom VARCHAR(30), Attendu INT, Reel INT);
    INSERT INTO @c VALUES
        ('Dim_Date', 181, (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Date)),
        ('Dim_Site', (SELECT COUNT(*) FROM dbo.stg_SITE), (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Site)),
        ('Dim_Source', (SELECT COUNT(DISTINCT Libelle) FROM dbo.stg_SOURCE_ENERGIE), (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Source)),
        ('Dim_Installation', (SELECT COUNT(*) FROM dbo.stg_INSTALLATION), (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Installation)),
        ('Fait_Energie', (SELECT COUNT(*) FROM dbo.stg_RELEVE), (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Energie)),
        ('Fait_Comparaison', (SELECT COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE WHERE Statut_Ligne = 'OK'),
                             (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Comparaison));

    DECLARE @ecarts NVARCHAR(400) = N'';
    SELECT @ecarts = @ecarts + Nom + N' (attendu ' + CAST(Attendu AS NVARCHAR(10))
                   + N', reel ' + CAST(Reel AS NVARCHAR(10)) + N') '
    FROM @c WHERE Attendu <> Reel;

    DECLARE @sDW DECIMAL(18,2) = (SELECT SUM(Production_kWh) FROM DW_Energie.dbo.Fait_Energie);
    DECLARE @sST DECIMAL(18,2) = (SELECT SUM(Production_kWh) FROM dbo.stg_RELEVE);
    IF @sDW <> @sST
        SET @ecarts = @ecarts + N'Somme de production DW (' + CAST(@sDW AS NVARCHAR(30))
                    + N') differente du staging (' + CAST(@sST AS NVARCHAR(30)) + N').';

    DECLARE @tot INT = (SELECT SUM(Reel) FROM @c);
    IF @ecarts = N''
        EXEC dbo.usp_Log @Run, 'Controle final DW', @d, @tot, @tot, 0, 'OK', N'Volumes et sommes conformes.';
    ELSE
        EXEC dbo.usp_Log @Run, 'Controle final DW', @d, @tot, @tot, 0, 'ATTENTION', @ecarts;
END;
GO

-- ----------------------------------------------------------------------
-- Procedure principale : a appeler apres l'extraction (SSIS ou usp_Extraction_SQL)
-- ----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_ETL_Run
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Run UNIQUEIDENTIFIER = NEWID(), @d DATETIME2 = SYSDATETIME();
    BEGIN TRY
        EXEC dbo.usp_Controle_Staging @Run;
        EXEC dbo.usp_Nettoyage_Externe @Run;
        EXEC dbo.usp_Charge_Dimensions @Run;
        EXEC dbo.usp_Charge_Faits @Run;
        EXEC dbo.usp_Controle_Final @Run;
    END TRY
    BEGIN CATCH
        DECLARE @m NVARCHAR(400) = LEFT(ERROR_MESSAGE(), 400);
        EXEC dbo.usp_Log @Run, 'ERREUR ETL', @d, NULL, NULL, NULL, 'ERREUR', @m;
        THROW;
    END CATCH;

    SELECT Etape, Lignes_Lues, Lignes_Chargees, Lignes_Rejetees, Statut, Message
    FROM dbo.ETL_Journal WHERE Run_Id = @Run ORDER BY Id_Journal;
END;
GO
