# Hypothèses de simulation

Les données internes sont **simulées** avec `generer_oltp.py` (graine 2026), sur la période du 01/01/2026 au 30/06/2026.

**Sites** : 12 sites, un par wilaya.

**Installations** : 60, soit 5 par site, de 12,01 à 62,88 kW. L'installation INS-n est liée au site SIT-((n-1) mod 12 + 1) et à la source ((n-1) mod 4 + 1).

**Mise en service** : entre 2012 et juin 2025, donc toujours avant les relevés.

**Équipements** : 177, soit 2 à 4 par installation. Environ 80 % en service, 12 % en maintenance et 8 % hors service.

**Relevés** : un par installation et par jour, soit 10 860.

**Production** : basée sur la moyenne de l'installation dans le CSV, avec une variation saisonnière selon la source et un bruit aléatoire.

**Pannes** : certains relevés ont une production nulle (143 au total).

**Consommation** : un ratio propre à chaque site (de 0,60 à 1,20), plus forte en hiver et réduite de 10 % le week-end.

**Lien avec le CSV** : aux dates communes, la production interne s'écarte de 0,5 à 6 % de la production externe.

**Limite** : l'OLTP a un relevé par jour, alors que le CSV en a environ un tous les 5 jours. La comparaison se fait sur les dates communes.

**Unités** : toutes les valeurs sont en kWh. Le CSV n'est ni modifié ni inséré dans l'OLTP.
