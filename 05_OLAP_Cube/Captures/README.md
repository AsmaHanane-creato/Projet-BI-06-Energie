# Captures du cube OLAP

Ces captures montrent la construction, le déploiement et l'exploitation du cube construit sur **DW_Energie**.

## Construction et déploiement

**CO1.PNG** : la structure du cube, avec les 2 tables de faits (énergie et comparaison) et les 4 dimensions (date, site, installation, source).

**C02.PNG** : le lancement du traitement complet du cube.

**C03.PNG** : le traitement réussi des dimensions et des 2 groupes de mesures.

**C04.PNG** : le déploiement réussi du projet sur Analysis Services.

**C05.PNG** : la production totale du semestre, soit 2 485 245,02 kWh.

## Opérations OLAP sur la production

**Roll-Up.PNG** : agrégation par trimestre : 1 185 284,75 kWh au 1er trimestre et 1 299 960,27 kWh au 2e.

**Drill-Down.PNG** : détail par mois, de janvier à juin.

**Slice.PNG** : un seul filtre, la source Hydraulique : 313 092,36 kWh au 1er trimestre et 351 397,75 kWh au 2e.

**Dice.PNG** : deux filtres, la source Hydraulique et les régions Alger et Djelfa : 110 915,36 kWh au 1er trimestre et 123 032,60 kWh au 2e.
