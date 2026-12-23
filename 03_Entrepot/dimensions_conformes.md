# Dimensions conformes

L'entrepôt contient deux tables de faits : **Fait_Energie** et **Fait_Comparaison**. Les quatre dimensions sont **conformes** : chacune est définie une seule fois et partagée par les deux faits, avec les mêmes attributs, les mêmes clés et les mêmes règles. On peut ainsi comparer les résultats des deux faits.

## Dim_Date

**Définition** : un jour de la période étudiée (janvier à juin 2026).

**Attributs** : date, jour, mois, nom du mois, trimestre, semestre, année, semaine ISO, jour de la semaine, nom du jour, week-end.

**Hiérarchie** : Année > Semestre > Trimestre > Mois > Jour.

**Clé** : Id_Date, au format AAAAMMJJ.

**Règle** : une ligne par jour ; le week-end correspond au vendredi et au samedi.

## Dim_Site

**Définition** : un site géographique.

**Attributs** : code, nom, région.

**Hiérarchie** : Région > Site.

**Clé** : Id_Site (clé de substitution).

**Règle** : le code du site est unique.

## Dim_Source

**Définition** : un type de source d'énergie.

**Attributs** : libellé.

**Hiérarchie** : un seul niveau.

**Clé** : Id_Source (clé de substitution).

**Règle** : le libellé est unique.

## Dim_Installation

**Définition** : une installation énergétique.

**Attributs** : code, nom, puissance en kW, date de mise en service.

**Hiérarchie** : un seul niveau.

**Clé** : Id_Installation (clé de substitution).

**Règle** : le code est unique et la puissance est positive.
