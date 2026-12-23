-- ======================================================================
-- Projet BI 06 - Partie C (ETL) - Script 08 : controles apres chargement,
-- bilan chiffre des anomalies et test de reexecution.
-- A executer APRES EXEC ODS_Energie.dbo.usp_ETL_Run.
-- ======================================================================
USE ODS_Energie;
GO

-- 1. Controles de chargement : chaque ligne doit afficher Statut = OK
SELECT Controle, Description, Resultat, Attendu,
       CASE WHEN Resultat = Attendu THEN 'OK' ELSE 'ECART' END AS Statut
FROM (
  SELECT 'E01' AS Controle, 'Dim_Date' AS Description, (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Date) AS Resultat, 181 AS Attendu
  UNION ALL SELECT 'E02', 'Dim_Site',          (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Site), 12
  UNION ALL SELECT 'E03', 'Dim_Source',        (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Source), 4
  UNION ALL SELECT 'E04', 'Dim_Installation',  (SELECT COUNT(*) FROM DW_Energie.dbo.Dim_Installation), 60
  UNION ALL SELECT 'E05', 'Fait_Energie',      (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Energie), 10860
  UNION ALL SELECT 'E06', 'Fait_Comparaison',  (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Comparaison), 98
  UNION ALL SELECT 'E07', 'CSV : lignes brutes lues',  (SELECT COUNT(*) FROM dbo.stg_EXTERNE_BRUT), 100
  UNION ALL SELECT 'E08', 'CSV : lignes rejetees',     (SELECT COUNT(*) FROM dbo.stg_EXTERNE_NETTOYE WHERE Statut_Ligne = 'REJETE'), 2
  UNION ALL SELECT 'E09', 'Somme production : DW = OLTP (ecart en kWh)',
         CAST((SELECT SUM(Production_kWh) FROM DW_Energie.dbo.Fait_Energie)
            - (SELECT SUM(Production_kWh) FROM OLTP_Energie.dbo.RELEVE) AS INT), 0
  UNION ALL SELECT 'E10', 'Somme consommation : DW = OLTP (ecart en kWh)',
         CAST((SELECT SUM(Consommation_kWh) FROM DW_Energie.dbo.Fait_Energie)
            - (SELECT SUM(Consommation_kWh) FROM OLTP_Energie.dbo.RELEVE) AS INT), 0
  UNION ALL SELECT 'E11', 'Faits orphelins (cles absentes des dimensions)',
         (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Energie f
          WHERE NOT EXISTS (SELECT 1 FROM DW_Energie.dbo.Dim_Installation d WHERE d.Id_Installation = f.Id_Installation)), 0
  UNION ALL SELECT 'E12', 'Doublons (date, installation) dans Fait_Comparaison',
         (SELECT COUNT(*) FROM (SELECT Id_Date, Id_Installation FROM DW_Energie.dbo.Fait_Comparaison
                                GROUP BY Id_Date, Id_Installation HAVING COUNT(*) > 1) x), 0
  UNION ALL SELECT 'E13', 'Fait_Comparaison : references NULL (EXT-054 et EXT-091)',
         (SELECT COUNT(*) FROM DW_Energie.dbo.Fait_Comparaison WHERE Reference_kWh IS NULL), 2
) t ORDER BY Controle;
GO

-- 2. Bilan chiffre des anomalies de la DERNIERE execution
DECLARE @Run UNIQUEIDENTIFIER = (SELECT TOP (1) Run_Id FROM dbo.ETL_Journal
                                 WHERE Etape = 'Nettoyage CSV externe' ORDER BY Id_Journal DESC);
SELECT Traitement, COUNT(*) AS Nb_Anomalies, COUNT(DISTINCT Id_Ligne) AS Nb_Lignes_CSV
FROM dbo.ETL_Anomalies WHERE Run_Id = @Run GROUP BY Traitement ORDER BY Traitement;

SELECT Regle, Traitement, COUNT(*) AS Nb, MIN(Anomalie) AS Description
FROM dbo.ETL_Anomalies WHERE Run_Id = @Run GROUP BY Regle, Traitement ORDER BY Regle, Traitement;

-- Detail ligne par ligne (a joindre au rapport)
SELECT Id_Ligne, Ref_Releve, Regle, Traitement, Anomalie, Valeur_Origine, Valeur_Retenue
FROM dbo.ETL_Anomalies WHERE Run_Id = @Run ORDER BY Id_Ligne, Regle;

-- Journal de la derniere execution
SELECT Etape, Lignes_Lues, Lignes_Chargees, Lignes_Rejetees, Statut, Message, Debut, Fin
FROM dbo.ETL_Journal WHERE Run_Id = (SELECT TOP (1) Run_Id FROM dbo.ETL_Journal ORDER BY Id_Journal DESC)
ORDER BY Id_Journal;
GO

-- 3. Test de reexecution : relancer l'ETL sans refaire l'extraction.
--    Resultat attendu : les volumes de l'entrepot ne changent pas (relancer le bloc 1 : tout OK)
--    et, dans le journal, les etapes de chargement affichent 0 ligne chargee.
-- EXEC dbo.usp_ETL_Run;
GO
