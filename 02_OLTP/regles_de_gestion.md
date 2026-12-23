# Règles de gestion

**RG1** : un site regroupe une ou plusieurs installations, et une installation appartient à un seul site.

**RG2** : une installation possède une seule source d'énergie : solaire, éolien, hydraulique ou mixte.

**RG3** : une installation comporte un ou plusieurs équipements, et un équipement appartient à une seule installation.

**RG4** : un relevé concerne une seule installation à une date donnée.

**RG5** : il existe au plus un relevé par installation et par date.

**RG6** : la production et la consommation, en kWh, sont supérieures ou égales à 0.

**RG7** : les codes vont de INS-001 à INS-060 pour les installations et de SIT-001 à SIT-012 pour les sites.

**RG8** : la date d'un relevé est comprise entre le 01/01/2026 et le 30/06/2026.

**RG9** : une installation ne peut pas être supprimée tant qu'elle possède des relevés ou des équipements.

**RG10** : la date de mise en service d'une installation est antérieure ou égale à la date de ses relevés.

**RG11** : les relevés du partenaire restent dans le fichier CSV ; ils ne sont pas reproduits dans l'OLTP.

**RG12** : la production et la consommation sont exprimées en kWh dans l'OLTP.
