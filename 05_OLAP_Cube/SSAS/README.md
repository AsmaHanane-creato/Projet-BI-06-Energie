# Cube OLAP (SSAS)

Cube construit sur l'entrepôt **DW_Energie**.

**Dim Date.dim, Dim Site.dim, Dim Installation.dim, Dim Source.dim** : les dimensions

**DW Energie.cube** : le cube et ses mesures

**DW Energie.partitions** : le stockage des données du cube

**DW Energie.ds** : la connexion à l'entrepôt

**DW Energie.dsv, DW Energie 1.dsv** : les vues des tables

**ProjetMultidimensionnel1.database** : la base Analysis Services

**ProjetMultidimensionnel1.dwproj** : le projet à ouvrir dans Visual Studio

Avant de déployer, adaptez la connexion **DW Energie.ds** à votre serveur SQL.
