# ⚡ Projet BI 06 : Production et consommation énergétique

**Module :** Business Intelligence | **Niveau :** 4e année Ingénieur IA, UMMTO | **Année :** 2026/2027

## 📌 Présentation
Ce projet réunit les données internes d'un parc énergétique (12 sites, 60 installations)
et les relevés d'un partenaire externe, afin d'aider la direction à prendre ses décisions.

## 🎯 Problématique et objectifs
Les données internes et celles du partenaire n'ont ni le même format ni la même fréquence.
L'objectif est d'en tirer une vision fiable pour suivre la production et la consommation,
comparer les sites, mesurer les écarts et choisir les installations à contrôler.

## 🔄 Démarche
`OLTP → ETL → Entrepôt → Cube OLAP → Requêtes et Power BI`

## 📁 Organisation
| Dossier | Contenu |
|---|---|
| `01_Donnees` | Données internes (simulées) et externes |
| `02_OLTP` | Base opérationnelle |
| `03_Entrepot` | Entrepôt de données |
| `04_ETL` | Intégration et nettoyage |
| `05_OLAP_Cube` | Cube d'analyse |
| `06_Exploitation_Decisionnelle` | Requêtes, résultats et tableau de bord |
| `07_Rapport_Documentation` | Rapport final |

## ▶️ Exécution et reproduction
Outils : SQL Server, SSMS, Visual Studio (SSIS et SSAS), Power BI Desktop.

1. Exécuter les scripts 01 à 04 (OLTP).
2. Exécuter le script 05 (entrepôt).
3. Exécuter les scripts 06 et 07 (staging et procédures).
4. Placer le CSV externe dans `C:\ETL_BI06\ETL_Energie\`, adapter les connexions, puis exécuter le package SSIS.
5. Exécuter le script 08 (contrôles), puis les scripts 09 à 11.
6. Adapter la connexion du cube, le déployer et le traiter.
7. Ouvrir le fichier `.pbix`, indiquer l'emplacement du fichier Excel et actualiser.

## 📊 Résultats clés
- Le parc est excédentaire : **+392 671,81 kWh**.
- Les relevés internes et externes concordent (écart de **+0,11 %**).
- **Ghardaïa** est déficitaire les six mois.
- Batna, Djelfa et Constantine sont déficitaires en hiver.

## ✅ Recommandations
- Auditer les éoliennes de Ghardaïa.
- Préparer l'hiver à Batna, Djelfa et Constantine.
- Clarifier la référence fournie par le partenaire.

## ⚠️ Difficultés rencontrées
- Fichier externe avec des dates, des codes et des valeurs invalides.
- Fréquences de relevés différentes, d'où deux tables de faits.

## 🚀 Perspectives
- Connecter Power BI directement à l'entrepôt.
- Automatiser l'exécution de l'ETL.
- Utiliser des données réelles sur une période plus longue.

## 👩‍💻 Équipe
 ASMA Hanane,OUSADANE Ghania, BOUADEMA Zakia, BOUREMMA Hanane, HADDAD Imene

**Encadrante :** Mme Samia LAZIB

> Les données internes sont simulées.
