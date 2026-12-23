# Hypothèses de simulation

Les données internes sont **simulées**. Le script d'alimentation a été généré par `generer_oltp.py` avec la graine 2026.

## Volumes

**Sites** : 12

**Installations** : 60, de 12,01 à 62,88 kW

**Équipements** : 177, soit 2 à 4 par installation

**Relevés** : 10 860, soit un par installation et par jour du 01/01/2026 au 30/06/2026

## Cohérence avec le fichier externe

Les codes vont de INS-001 à INS-060 et de SIT-001 à SIT-012, comme dans la convention du sujet.

**Site d'une installation n** : SIT-((n-1) mod 12 + 1)

**Source d'une installation n** : ((n-1) mod 4) + 1, dans l'ordre solaire, éolien, hydraulique, mixte

## Production et consommation

La production dépend de la puissance et de la source. Le taux moyen de production (par rapport à la puissance × 24 h) est d'environ 20 % en solaire, 31 % en éolien, 50 % en hydraulique et 36 % en mixte.

La consommation va d'environ 0,36 à 1,96 fois la production, ce qui donne des bilans positifs et négatifs.

## Cohérence interne

Toutes les installations ont été mises en service avant 2026. Les valeurs sont positives ou nulles, sans doublon par installation et par date.

Le fichier externe n'est pas inséré dans la base OLTP.
