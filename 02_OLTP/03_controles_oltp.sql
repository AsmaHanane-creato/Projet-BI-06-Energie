-- ======================================================================
-- Projet BI 06 - Partie 2 : controles de l'OLTP apres alimentation (SQL Server)
-- Chaque ligne doit afficher Statut = OK.
-- ======================================================================
USE OLTP_Energie;
GO

SELECT Controle, Regle, Description, Resultat, Attendu,
       CASE WHEN Resultat = Attendu THEN 'OK' ELSE 'ECART' END AS Statut
FROM (
  SELECT 'C01' AS Controle, '-' AS Regle, 'Nombre de sites' AS Description, (SELECT COUNT(*) FROM SITE) AS Resultat, 12 AS Attendu
  UNION ALL SELECT 'C02' AS Controle, '-' AS Regle, 'Nombre de sources d''énergie' AS Description, (SELECT COUNT(*) FROM SOURCE_ENERGIE) AS Resultat, 4 AS Attendu
  UNION ALL SELECT 'C03' AS Controle, '-' AS Regle, 'Nombre d''installations' AS Description, (SELECT COUNT(*) FROM INSTALLATION) AS Resultat, 60 AS Attendu
  UNION ALL SELECT 'C04' AS Controle, '-' AS Regle, 'Nombre d''équipements' AS Description, (SELECT COUNT(*) FROM EQUIPEMENT) AS Resultat, 177 AS Attendu
  UNION ALL SELECT 'C05' AS Controle, '-' AS Regle, 'Nombre de relevés (60 x 181 jours)' AS Description, (SELECT COUNT(*) FROM RELEVE) AS Resultat, 10860 AS Attendu
  UNION ALL SELECT 'C06' AS Controle, 'RG1' AS Regle, 'Sites sans installation' AS Description, (SELECT COUNT(*) FROM SITE s WHERE NOT EXISTS (SELECT 1 FROM INSTALLATION i WHERE i.Code_Site = s.Code_Site)) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C07' AS Controle, 'RG3' AS Regle, 'Installations avec moins de 2 ou plus de 4 équipements' AS Description, (SELECT COUNT(*) FROM (SELECT Code_Installation FROM EQUIPEMENT GROUP BY Code_Installation HAVING COUNT(*) NOT BETWEEN 2 AND 4) t) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C08' AS Controle, 'RG3' AS Regle, 'Installations sans équipement' AS Description, (SELECT COUNT(*) FROM INSTALLATION i WHERE NOT EXISTS (SELECT 1 FROM EQUIPEMENT e WHERE e.Code_Installation = i.Code_Installation)) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C09' AS Controle, 'RG4' AS Regle, 'Installations dont le nombre de relevés est différent de 181' AS Description, (SELECT COUNT(*) FROM (SELECT Code_Installation FROM RELEVE GROUP BY Code_Installation HAVING COUNT(*) <> 181) t) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C10' AS Controle, 'RG5' AS Regle, 'Doublons (installation, date)' AS Description, (SELECT COUNT(*) FROM (SELECT Code_Installation, Date_Releve FROM RELEVE GROUP BY Code_Installation, Date_Releve HAVING COUNT(*) > 1) t) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C11' AS Controle, 'RG6' AS Regle, 'Relevés avec production ou consommation négative' AS Description, (SELECT COUNT(*) FROM RELEVE WHERE Production_kWh < 0 OR Consommation_kWh < 0) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C12' AS Controle, 'RG7' AS Regle, 'Codes installation hors format ou hors plage' AS Description, (SELECT COUNT(*) FROM INSTALLATION WHERE Code_Installation NOT LIKE 'INS-[0-9][0-9][0-9]' OR Code_Installation NOT BETWEEN 'INS-001' AND 'INS-060') AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C13' AS Controle, 'RG7' AS Regle, 'Codes site hors format ou hors plage' AS Description, (SELECT COUNT(*) FROM SITE WHERE Code_Site NOT LIKE 'SIT-[0-9][0-9][0-9]' OR Code_Site NOT BETWEEN 'SIT-001' AND 'SIT-012') AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C14' AS Controle, 'RG8' AS Regle, 'Relevés hors du 01/01/2026 - 30/06/2026' AS Description, (SELECT COUNT(*) FROM RELEVE WHERE Date_Releve < '2026-01-01' OR Date_Releve > '2026-06-30') AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C15' AS Controle, 'RG10' AS Regle, 'Relevés antérieurs à la mise en service' AS Description, (SELECT COUNT(*) FROM RELEVE r JOIN INSTALLATION i ON i.Code_Installation = r.Code_Installation WHERE r.Date_Releve < i.Date_Mise_Service) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C16' AS Controle, 'Rattachement' AS Regle, 'Installations dont le site diffère de SIT-((n-1) mod 12 + 1)' AS Description, (SELECT COUNT(*) FROM INSTALLATION WHERE CAST(RIGHT(Code_Site,3) AS INT) <> ((CAST(RIGHT(Code_Installation,3) AS INT) - 1) % 12) + 1) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C17' AS Controle, 'Rattachement' AS Regle, 'Installations dont la source diffère de ((n-1) mod 4 + 1)' AS Description, (SELECT COUNT(*) FROM INSTALLATION WHERE Id_Source <> ((CAST(RIGHT(Code_Installation,3) AS INT) - 1) % 4) + 1) AS Resultat, 0 AS Attendu
  UNION ALL SELECT 'C18' AS Controle, 'Plausibilité' AS Regle, 'Relevés dont la production dépasse puissance x 24 h' AS Description, (SELECT COUNT(*) FROM RELEVE r JOIN INSTALLATION i ON i.Code_Installation = r.Code_Installation WHERE r.Production_kWh > i.Puissance_kW * 24) AS Resultat, 0 AS Attendu
) t
ORDER BY Controle;
GO

-- Consultation 1 : bilan energetique par site (production - consommation), en kWh
SELECT s.Code_Site, s.Region,
       SUM(r.Production_kWh)                         AS Production_kWh,
       SUM(r.Consommation_kWh)                       AS Consommation_kWh,
       SUM(r.Production_kWh - r.Consommation_kWh)    AS Bilan_kWh
FROM RELEVE r
JOIN INSTALLATION i ON i.Code_Installation = r.Code_Installation
JOIN SITE s         ON s.Code_Site = i.Code_Site
GROUP BY s.Code_Site, s.Region
ORDER BY Bilan_kWh DESC;
GO

-- Consultation 2 : production moyenne journaliere par source d'energie
SELECT e.Libelle, COUNT(DISTINCT i.Code_Installation) AS Nb_Installations,
       AVG(r.Production_kWh) AS Production_Moyenne_Jour_kWh
FROM RELEVE r
JOIN INSTALLATION i      ON i.Code_Installation = r.Code_Installation
JOIN SOURCE_ENERGIE e    ON e.Id_Source = i.Id_Source
GROUP BY e.Libelle
ORDER BY e.Libelle;
GO
