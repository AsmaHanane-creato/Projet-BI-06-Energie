-- ======================================================================
-- Projet BI 06 - Partie 2 (TP2) : tests de refus des contraintes (SQL Server)
-- Chaque test tente une operation interdite : le resultat attendu est "refuse".
-- Toutes les operations sont annulees (ROLLBACK) : les donnees ne sont pas modifiees.
-- Remarque : un INSERT refuse peut consommer une valeur d'identite (trou dans Id_Releve) ;
-- sans consequence, mais a executer de preference une fois le chargement termine.
-- ======================================================================
USE OLTP_Energie;
GO
SET NOCOUNT ON;
GO

-- T01 (RG5) : Releve en double pour (INS-001, 2026-03-01)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-001', '2026-03-01', 10, 10);
    ROLLBACK;
    PRINT 'T01 RG5 : ACCEPTE (anormal) - Releve en double pour (INS-001, 2026-03-01)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T01 RG5 : refuse (attendu) - Releve en double pour (INS-001, 2026-03-01)';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T02 (RG6) : Production negative
BEGIN TRY
    BEGIN TRAN;
    DELETE FROM RELEVE WHERE Code_Installation = 'INS-001' AND Date_Releve = '2026-03-01';
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-001', '2026-03-01', -1, 10);
    ROLLBACK;
    PRINT 'T02 RG6 : ACCEPTE (anormal) - Production negative';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T02 RG6 : refuse (attendu) - Production negative';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T03 (RG6) : Consommation negative
BEGIN TRY
    BEGIN TRAN;
    DELETE FROM RELEVE WHERE Code_Installation = 'INS-001' AND Date_Releve = '2026-03-01';
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-001', '2026-03-01', 10, -1);
    ROLLBACK;
    PRINT 'T03 RG6 : ACCEPTE (anormal) - Consommation negative';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T03 RG6 : refuse (attendu) - Consommation negative';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T04 (RG8) : Date de releve hors periode (01/07/2026)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-001', '2026-07-01', 10, 10);
    ROLLBACK;
    PRINT 'T04 RG8 : ACCEPTE (anormal) - Date de releve hors periode (01/07/2026)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T04 RG8 : refuse (attendu) - Date de releve hors periode (01/07/2026)';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T05a (RG10) : modifier la mise en service au-dela de releves existants
BEGIN TRY
    BEGIN TRAN;
    UPDATE INSTALLATION SET Date_Mise_Service = '2026-03-01' WHERE Code_Installation = 'INS-001';
    ROLLBACK;
    PRINT 'T05a RG10 : ACCEPTE (anormal) - Mise en service posterieure a des releves';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T05a RG10 : refuse (attendu) - Mise en service posterieure a des releves';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO
-- T05b (RG10) : releve anterieur a la mise en service
BEGIN TRY
    BEGIN TRAN;
    DELETE FROM RELEVE WHERE Code_Installation = 'INS-001' AND Date_Releve < '2026-03-01';
    UPDATE INSTALLATION SET Date_Mise_Service = '2026-03-01' WHERE Code_Installation = 'INS-001';
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-001', '2026-02-01', 10, 10);
    ROLLBACK;
    PRINT 'T05b RG10 : ACCEPTE (anormal) - Releve anterieur a la mise en service';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T05b RG10 : refuse (attendu) - Releve anterieur a la mise en service';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T06 (RG7) : Code installation INS-061 (hors plage)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO INSTALLATION (Code_Installation, Nom_Installation, Code_Site, Id_Source, Puissance_kW, Date_Mise_Service) VALUES ('INS-061', 'Test', 'SIT-001', 1, 10, '2020-01-01');
    ROLLBACK;
    PRINT 'T06 RG7 : ACCEPTE (anormal) - Code installation INS-061 (hors plage)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T06 RG7 : refuse (attendu) - Code installation INS-061 (hors plage)';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T07 (RG7) : Code site SIT-013 (hors plage)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO SITE (Code_Site, Nom_Site, Region) VALUES ('SIT-013', 'Test', 'Test');
    ROLLBACK;
    PRINT 'T07 RG7 : ACCEPTE (anormal) - Code site SIT-013 (hors plage)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T07 RG7 : refuse (attendu) - Code site SIT-013 (hors plage)';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T08 (RG4) : Releve pour une installation inexistante
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES ('INS-099', '2026-03-01', 10, 10);
    ROLLBACK;
    PRINT 'T08 RG4 : ACCEPTE (anormal) - Releve pour une installation inexistante';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T08 RG4 : refuse (attendu) - Releve pour une installation inexistante';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T09 (RG3) : Equipement rattache a une installation inexistante
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO EQUIPEMENT (Type_Equipement, Etat, Code_Installation) VALUES ('Test', 'En service', 'INS-099');
    ROLLBACK;
    PRINT 'T09 RG3 : ACCEPTE (anormal) - Equipement rattache a une installation inexistante';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T09 RG3 : refuse (attendu) - Equipement rattache a une installation inexistante';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T10 (RG9) : Suppression d'une installation qui a des releves
BEGIN TRY
    BEGIN TRAN;
    -- Retirer temporairement les equipements pour isoler le test de la FK RELEVE -> INSTALLATION.
    -- La suppression de l'installation doit ensuite echouer a cause des releves existants.
    DELETE FROM EQUIPEMENT WHERE Code_Installation = 'INS-001';
    DELETE FROM INSTALLATION WHERE Code_Installation = 'INS-001';
    ROLLBACK;
    PRINT 'T10 RG9 : ACCEPTE (anormal) - Suppression d''une installation qui a des releves';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T10 RG9 : refuse (attendu) - Suppression d''une installation qui a des releves';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T11 (RG2) : Source d''energie inconnue
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO SOURCE_ENERGIE (Libelle) VALUES ('Nucleaire');
    ROLLBACK;
    PRINT 'T11 RG2 : ACCEPTE (anormal) - Source d''energie inconnue';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T11 RG2 : refuse (attendu) - Source d''energie inconnue';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO

-- T12 (-) : Etat d''equipement hors liste
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO EQUIPEMENT (Type_Equipement, Etat, Code_Installation) VALUES ('Test', 'Casse', 'INS-001');
    ROLLBACK;
    PRINT 'T12 - : ACCEPTE (anormal) - Etat d''equipement hors liste';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'T12 - : refuse (attendu) - Etat d''equipement hors liste';
    PRINT 'Motif SQL Server : ' + LEFT(ERROR_MESSAGE(), 200);
END CATCH;
GO
