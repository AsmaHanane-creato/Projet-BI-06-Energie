# 02_OLTP : base opérationnelle OLTP_Energie

Base SQL Server normalisée qui enregistre les sites, les sources d'énergie,
les installations, les équipements et les relevés.

## Contenu

| Fichier | Rôle |
|---|---|
| `01_creation_oltp.sql` | Création de la base, des tables et des contraintes |
| `02_alimentation_oltp.sql` | Alimentation des tables |
| `03_controles_oltp.sql` | 18 contrôles (C01 à C18) |
| `04_tests_contraintes.sql` | 13 tests d'opérations interdites |
| `generer_oltp.py` | Génération des données internes simulées |
| `MCD_Projet_BI_06.png` | Modèle conceptuel de données |
| `MLD_Projet_BI_06.png` | Modèle logique de données |
| `regles_de_gestion.md` | Règles de gestion |
| `hypotheses_simulation.md` | Hypothèses de simulation |

## Tables

- `SITE`
- `SOURCE_ENERGIE`
- `INSTALLATION`
- `EQUIPEMENT`
- `RELEVE`

## Données

Les données internes sont **simulées** (graine 2026, résultats reproductibles) :

- 12 sites
- 4 sources d'énergie
- 60 installations
- 177 équipements
- 10 860 relevés (du 01/01/2026 au 30/06/2026)

Les fichiers CSV sont dans `01_Donnees/01_Donnees_Internes`.

## Exécution

Exécuter les scripts dans SQL Server, dans l'ordre de 01 à 04.

## Résultats attendus

- Script 03 : les 18 contrôles affichent `OK`.
- Script 04 : les 13 opérations interdites sont refusées.
