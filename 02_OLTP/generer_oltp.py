#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Projet BI 06 - Partie 2 : generation de la base OLTP simulee (bibliotheque standard uniquement).

Usage :  python generer_oltp.py [chemin_csv_externe] [dossier_de_sortie]
Produit : 01_creation_oltp.sql, 02_alimentation_oltp.sql, 03_controles_oltp.sql, 04_tests_contraintes.sql
          et donnees/*.csv (une copie de chaque table).
La graine est fixe (SEED) : deux executions donnent exactement les memes donnees.
"""
import csv, math, os, random, re, sys
from datetime import date, datetime, timedelta

SEED = 2026
D0, D1 = date(2026, 1, 1), date(2026, 6, 30)
SOURCES = ["Solaire", "Éolien", "Hydraulique", "Mixte"]
FACTEUR_CHARGE = [0.20, 0.30, 0.45, 0.35]          # production / (puissance x 24 h)
RATIO_CONSO_SITE = [0.60, 0.75, 0.90, 1.10, 0.80, 1.20,
                    0.65, 0.95, 1.05, 0.70, 1.15, 0.85]   # consommation / production, par site
REGIONS = ["Tizi Ouzou", "Alger", "Oran", "Constantine", "Béjaïa", "Ghardaïa",
           "Adrar", "Tamanrasset", "Batna", "Biskra", "Djelfa", "Laghouat"]
ADJ = ["solaire", "éolienne", "hydraulique", "mixte"]
EQUIP = {
    0: ["Panneau photovoltaïque", "Onduleur", "Compteur de production", "Batterie de stockage"],
    1: ["Turbine éolienne", "Générateur", "Transformateur", "Compteur de production"],
    2: ["Turbine hydraulique", "Alternateur", "Vanne de régulation", "Compteur de production"],
    3: ["Panneau photovoltaïque", "Turbine éolienne", "Onduleur", "Transformateur"],
}
ETATS = ["En service", "En maintenance", "Hors service"]


def parse_date(s):
    """Regle d'interpretation des dates (section 8.2 du rapport) : jour/mois/annee."""
    s = s.strip()
    for pat, fmt in ((r"\d{4}-\d{2}-\d{2}", "%Y-%m-%d"), (r"\d{4}/\d{2}/\d{2}", "%Y/%m/%d"),
                     (r"\d{2}/\d{2}/\d{4}", "%d/%m/%Y"), (r"\d{2}-\d{2}-\d{4}", "%d-%m-%Y")):
        if re.fullmatch(pat, s):
            try:
                return datetime.strptime(s, fmt).date()
            except ValueError:
                return None
    return None


def lire_csv(chemin):
    """Retourne {n: [(date, production)]} pour les lignes dont installation et date sont exploitables."""
    par_inst = {}
    if not chemin or not os.path.exists(chemin):
        return par_inst
    with open(chemin, encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f, delimiter=";"):
            m = re.fullmatch(r"INS-(\d{3})", r["Code_Installation"].strip().upper())
            if not m or not 1 <= int(m.group(1)) <= 60:
                continue
            try:
                prod = float(r["Production_kWh"])
            except ValueError:
                continue
            par_inst.setdefault(int(m.group(1)), []).append((parse_date(r["Date_Releve"]), prod))
    return par_inst


def saison(src, d):
    j = d.timetuple().tm_yday
    sol = 1 + 0.25 * math.sin(2 * math.pi * (j - 81) / 365)
    eol = 1 + 0.15 * math.cos(2 * math.pi * (j - 30) / 365)
    hyd = 1 + 0.20 * math.cos(2 * math.pi * (j - 120) / 365)
    return [sol, eol, hyd, (sol + eol) / 2][src]


def borne(x, lo, hi):
    return max(lo, min(hi, x))


def generer(chemin_csv):
    rng = random.Random(SEED)
    csv_data = lire_csv(chemin_csv)
    jours = [D0 + timedelta(days=i) for i in range((D1 - D0).days + 1)]

    sites = [(f"SIT-{i:03d}", f"Site de {REGIONS[i-1]}", REGIONS[i-1]) for i in range(1, 13)]

    installations, equipements, releves = [], [], []
    for n in range(1, 61):
        code = f"INS-{n:03d}"
        s_idx, src = (n - 1) % 12, (n - 1) % 4                      # regle de rattachement
        lignes = csv_data.get(n, [])
        base = sum(p for _, p in lignes) / len(lignes) if lignes else 200.0
        puissance = round(base / (24 * FACTEUR_CHARGE[src]) * rng.uniform(0.95, 1.05), 2)
        mise_service = date(2012, 1, 1) + timedelta(days=rng.randint(0, (date(2025, 6, 30) - date(2012, 1, 1)).days))
        nom = f"Centrale {ADJ[src]} {REGIONS[s_idx]} {(n - 1) // 12 + 1}"
        installations.append((code, nom, sites[s_idx][0], src + 1, puissance, mise_service))

        k = rng.randint(2, 4)
        types = sorted(rng.sample(range(4), k))
        etats = [rng.choices(ETATS, weights=[80, 12, 8])[0] for _ in types]
        for t, e in zip(types, etats):
            equipements.append((EQUIP[src][t], e, code))
        p_panne = 0.03 if "Hors service" in etats else 0.008

        ancre = {}
        for d, p in lignes:
            if d is not None and D0 <= d <= D1 and d not in ancre:
                e = rng.uniform(0.005, 0.06) * rng.choice([-1, 1])
                ancre[d] = round(p * (1 + e), 2)
        cons_base = base * RATIO_CONSO_SITE[s_idx] * rng.uniform(0.95, 1.05)
        for d in jours:
            if d in ancre:
                prod = ancre[d]
            elif rng.random() < p_panne:
                prod = 0.0
            else:
                prod = round(base * saison(src, d) * borne(1 + rng.gauss(0, 0.06), 0.85, 1.15), 2)
            j = d.timetuple().tm_yday
            cons = cons_base * (1 + 0.08 * math.cos(2 * math.pi * (j - 15) / 365))
            cons *= 0.90 if d.weekday() in (4, 5) else 1.0                 # vendredi, samedi
            cons = round(cons * borne(1 + rng.gauss(0, 0.07), 0.85, 1.15), 2)
            releves.append((code, d, prod, cons))
    return sites, installations, equipements, releves, sum(len(v) for v in csv_data.values())


# ------------------------------------------------------------------ SQL
def q(s):
    return "'" + str(s).replace("'", "''") + "'"


def f2(x):
    return f"{x:.2f}"


DDL = r"""
CREATE TABLE SITE (
    Code_Site CHAR(7)     NOT NULL,
    Nom_Site  VARCHAR(60) NOT NULL,
    Region    VARCHAR(40) NULL,
    CONSTRAINT PK_SITE PRIMARY KEY (Code_Site),
    CONSTRAINT CK_SITE_Code CHECK (Code_Site LIKE 'SIT-[0-9][0-9][0-9]'
        AND Code_Site BETWEEN 'SIT-001' AND 'SIT-012')
);
GO
CREATE TABLE SOURCE_ENERGIE (
    Id_Source INT IDENTITY(1,1) NOT NULL,
    Libelle   VARCHAR(20)       NOT NULL,
    CONSTRAINT PK_SOURCE_ENERGIE PRIMARY KEY (Id_Source),
    CONSTRAINT UQ_SOURCE_Libelle UNIQUE (Libelle),
    CONSTRAINT CK_SOURCE_Libelle
        CHECK (Libelle IN ('Solaire','Éolien','Hydraulique','Mixte'))
);
GO
CREATE TABLE INSTALLATION (
    Code_Installation CHAR(7)       NOT NULL,
    Nom_Installation  VARCHAR(60)   NOT NULL,
    Code_Site         CHAR(7)       NOT NULL,
    Id_Source         INT           NOT NULL,
    Puissance_kW      DECIMAL(10,2) NOT NULL,
    Date_Mise_Service DATE          NOT NULL,
    CONSTRAINT PK_INSTALLATION PRIMARY KEY (Code_Installation),
    CONSTRAINT FK_INST_SITE FOREIGN KEY (Code_Site)
        REFERENCES SITE (Code_Site)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_INST_SOURCE FOREIGN KEY (Id_Source)
        REFERENCES SOURCE_ENERGIE (Id_Source)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_INST_Code CHECK (Code_Installation LIKE 'INS-[0-9][0-9][0-9]'
        AND Code_Installation BETWEEN 'INS-001' AND 'INS-060'),
    CONSTRAINT CK_INST_Puissance CHECK (Puissance_kW > 0)
);
GO
CREATE TABLE EQUIPEMENT (
    Id_Equipement     INT IDENTITY(1,1) NOT NULL,
    Type_Equipement   VARCHAR(40)       NOT NULL,
    Etat              VARCHAR(20)       NOT NULL,
    Code_Installation CHAR(7)           NOT NULL,
    CONSTRAINT PK_EQUIPEMENT PRIMARY KEY (Id_Equipement),
    CONSTRAINT FK_EQUIP_INST FOREIGN KEY (Code_Installation)
        REFERENCES INSTALLATION (Code_Installation)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_EQUIP_Etat
        CHECK (Etat IN ('En service','En maintenance','Hors service'))
);
GO
CREATE TABLE RELEVE (
    Id_Releve         INT IDENTITY(1,1) NOT NULL,
    Code_Installation CHAR(7)           NOT NULL,
    Date_Releve       DATE              NOT NULL,
    Production_kWh    DECIMAL(12,2)     NOT NULL,
    Consommation_kWh  DECIMAL(12,2)     NOT NULL,
    CONSTRAINT PK_RELEVE PRIMARY KEY (Id_Releve),
    CONSTRAINT FK_RELEVE_INST FOREIGN KEY (Code_Installation)
        REFERENCES INSTALLATION (Code_Installation)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT UQ_RELEVE_Inst_Date UNIQUE (Code_Installation, Date_Releve),
    CONSTRAINT CK_RELEVE_Valeurs
        CHECK (Production_kWh >= 0 AND Consommation_kWh >= 0),
    CONSTRAINT CK_RELEVE_Date
        CHECK (Date_Releve BETWEEN '2026-01-01' AND '2026-06-30')
);
GO
""".strip("\n")

TRIGGER = r"""
CREATE TRIGGER TR_RELEVE_Date_Mise_Service
ON RELEVE
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN INSTALLATION n ON n.Code_Installation = i.Code_Installation
        WHERE i.Date_Releve < n.Date_Mise_Service
    )
    BEGIN
        RAISERROR('RG10 : date de relevé antérieure à la mise en service.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO
""".strip("\n")


def sql_creation():
    return f"""-- ======================================================================
-- Projet BI 06 - Partie 2 : creation de la base OLTP (SQL Server)
-- Script re-executable : il supprime puis recree les tables.
-- A executer dans SSMS (les lignes GO sont des separateurs de lots).
-- ======================================================================
IF DB_ID(N'OLTP_Energie') IS NULL
    CREATE DATABASE OLTP_Energie;
GO
USE OLTP_Energie;
GO

-- Reinitialisation (ordre inverse des dependances)
IF OBJECT_ID(N'dbo.RELEVE', N'U')          IS NOT NULL DROP TABLE dbo.RELEVE;
IF OBJECT_ID(N'dbo.EQUIPEMENT', N'U')      IS NOT NULL DROP TABLE dbo.EQUIPEMENT;
IF OBJECT_ID(N'dbo.INSTALLATION', N'U')    IS NOT NULL DROP TABLE dbo.INSTALLATION;
IF OBJECT_ID(N'dbo.SOURCE_ENERGIE', N'U')  IS NOT NULL DROP TABLE dbo.SOURCE_ENERGIE;
IF OBJECT_ID(N'dbo.SITE', N'U')            IS NOT NULL DROP TABLE dbo.SITE;
GO

{DDL}

-- Donnees de reference : l'ordre d'insertion fixe Id_Source = 1 a 4
-- (Solaire, Eolien, Hydraulique, Mixte), comme la regle de rattachement.
INSERT INTO SOURCE_ENERGIE (Libelle)
VALUES ('Solaire'), ('Éolien'), ('Hydraulique'), ('Mixte');
GO

-- RG10 : date du releve >= date de mise en service
{TRIGGER}
"""


def lots(lignes, taille):
    for i in range(0, len(lignes), taille):
        yield lignes[i:i + taille]


def sql_alimentation(sites, insts, equips, rels):
    o = ["""-- ======================================================================
-- Projet BI 06 - Partie 2 : alimentation de la base OLTP (donnees simulees)
-- Genere par generer_oltp.py (graine 2026) - a executer apres 01_creation_oltp.sql
-- Script re-executable : il vide les tables (sauf SOURCE_ENERGIE) avant de charger.
-- ======================================================================
USE OLTP_Energie;
GO
SET NOCOUNT ON;

-- TRUNCATE remet les identifiants a 1 (aucune cle etrangere ne reference ces deux tables)
TRUNCATE TABLE RELEVE;
TRUNCATE TABLE EQUIPEMENT;
DELETE FROM INSTALLATION;
DELETE FROM SITE;
GO
"""]
    o.append("-- SITE (12 lignes)\nINSERT INTO SITE (Code_Site, Nom_Site, Region) VALUES\n" +
             ",\n".join(f"  ({q(a)}, {q(b)}, {q(c)})" for a, b, c in sites) + ";\nGO\n")
    o.append("-- INSTALLATION (60 lignes)\nINSERT INTO INSTALLATION (Code_Installation, Nom_Installation, Code_Site, Id_Source, Puissance_kW, Date_Mise_Service) VALUES\n" +
             ",\n".join(f"  ({q(a)}, {q(b)}, {q(c)}, {d}, {f2(e)}, {q(f.isoformat())})" for a, b, c, d, e, f in insts) + ";\nGO\n")
    o.append(f"-- EQUIPEMENT ({len(equips)} lignes)\nINSERT INTO EQUIPEMENT (Type_Equipement, Etat, Code_Installation) VALUES\n" +
             ",\n".join(f"  ({q(a)}, {q(b)}, {q(c)})" for a, b, c in equips) + ";\nGO\n")
    o.append(f"-- RELEVE ({len(rels)} lignes, par lots de 500 : limite de 1000 lignes par VALUES)")
    for lot in lots([f"  ({q(a)}, {q(b.isoformat())}, {f2(c)}, {f2(d)})" for a, b, c, d in rels], 500):
        o.append("INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES\n" +
                 ",\n".join(lot) + ";")
    o.append("GO\n\nPRINT 'Alimentation terminee.';\nGO\n")
    return "\n".join(o)


# ------------------------------------------------------------------ controles
def controles(d, n_equip):
    """Liste (id, regle, description, requete, attendu) ; d = 'tsql' ou 'sqlite'."""
    r3 = (lambda c: f"CAST(RIGHT({c},3) AS INT)") if d == "tsql" else (lambda c: f"CAST(substr({c},-3) AS INT)")
    mal_forme = ("Code_Installation NOT LIKE 'INS-[0-9][0-9][0-9]' OR Code_Installation NOT BETWEEN 'INS-001' AND 'INS-060'"
                 if d == "tsql" else
                 "Code_Installation NOT GLOB 'INS-[0-9][0-9][0-9]' OR Code_Installation NOT BETWEEN 'INS-001' AND 'INS-060'")
    mal_site = ("Code_Site NOT LIKE 'SIT-[0-9][0-9][0-9]' OR Code_Site NOT BETWEEN 'SIT-001' AND 'SIT-012'"
                if d == "tsql" else
                "Code_Site NOT GLOB 'SIT-[0-9][0-9][0-9]' OR Code_Site NOT BETWEEN 'SIT-001' AND 'SIT-012'")
    return [
        ("C01", "-", "Nombre de sites", "SELECT COUNT(*) FROM SITE", 12),
        ("C02", "-", "Nombre de sources d'énergie", "SELECT COUNT(*) FROM SOURCE_ENERGIE", 4),
        ("C03", "-", "Nombre d'installations", "SELECT COUNT(*) FROM INSTALLATION", 60),
        ("C04", "-", "Nombre d'équipements", "SELECT COUNT(*) FROM EQUIPEMENT", n_equip),
        ("C05", "-", "Nombre de relevés (60 x 181 jours)", "SELECT COUNT(*) FROM RELEVE", 10860),
        ("C06", "RG1", "Sites sans installation", "SELECT COUNT(*) FROM SITE s WHERE NOT EXISTS (SELECT 1 FROM INSTALLATION i WHERE i.Code_Site = s.Code_Site)", 0),
        ("C07", "RG3", "Installations avec moins de 2 ou plus de 4 équipements",
         "SELECT COUNT(*) FROM (SELECT Code_Installation FROM EQUIPEMENT GROUP BY Code_Installation HAVING COUNT(*) NOT BETWEEN 2 AND 4) t", 0),
        ("C08", "RG3", "Installations sans équipement", "SELECT COUNT(*) FROM INSTALLATION i WHERE NOT EXISTS (SELECT 1 FROM EQUIPEMENT e WHERE e.Code_Installation = i.Code_Installation)", 0),
        ("C09", "RG4", "Installations dont le nombre de relevés est différent de 181",
         "SELECT COUNT(*) FROM (SELECT Code_Installation FROM RELEVE GROUP BY Code_Installation HAVING COUNT(*) <> 181) t", 0),
        ("C10", "RG5", "Doublons (installation, date)",
         "SELECT COUNT(*) FROM (SELECT Code_Installation, Date_Releve FROM RELEVE GROUP BY Code_Installation, Date_Releve HAVING COUNT(*) > 1) t", 0),
        ("C11", "RG6", "Relevés avec production ou consommation négative", "SELECT COUNT(*) FROM RELEVE WHERE Production_kWh < 0 OR Consommation_kWh < 0", 0),
        ("C12", "RG7", "Codes installation hors format ou hors plage", f"SELECT COUNT(*) FROM INSTALLATION WHERE {mal_forme}", 0),
        ("C13", "RG7", "Codes site hors format ou hors plage", f"SELECT COUNT(*) FROM SITE WHERE {mal_site}", 0),
        ("C14", "RG8", "Relevés hors du 01/01/2026 - 30/06/2026", "SELECT COUNT(*) FROM RELEVE WHERE Date_Releve < '2026-01-01' OR Date_Releve > '2026-06-30'", 0),
        ("C15", "RG10", "Relevés antérieurs à la mise en service",
         "SELECT COUNT(*) FROM RELEVE r JOIN INSTALLATION i ON i.Code_Installation = r.Code_Installation WHERE r.Date_Releve < i.Date_Mise_Service", 0),
        ("C16", "Rattachement", "Installations dont le site diffère de SIT-((n-1) mod 12 + 1)",
         f"SELECT COUNT(*) FROM INSTALLATION WHERE {r3('Code_Site')} <> (({r3('Code_Installation')} - 1) % 12) + 1", 0),
        ("C17", "Rattachement", "Installations dont la source diffère de ((n-1) mod 4 + 1)",
         f"SELECT COUNT(*) FROM INSTALLATION WHERE Id_Source <> (({r3('Code_Installation')} - 1) % 4) + 1", 0),
        ("C18", "Plausibilité", "Relevés dont la production dépasse puissance x 24 h",
         "SELECT COUNT(*) FROM RELEVE r JOIN INSTALLATION i ON i.Code_Installation = r.Code_Installation WHERE r.Production_kWh > i.Puissance_kW * 24", 0),
    ]


def sql_controles(n_equip):
    sel = "\n  UNION ALL ".join(
        f"SELECT '{i}' AS Controle, '{r}' AS Regle, '{ds.replace(chr(39), chr(39)*2)}' AS Description, ({req}) AS Resultat, {att} AS Attendu"
        for i, r, ds, req, att in controles("tsql", n_equip))
    return f"""-- ======================================================================
-- Projet BI 06 - Partie 2 : controles de l'OLTP apres alimentation (SQL Server)
-- Chaque ligne doit afficher Statut = OK.
-- ======================================================================
USE OLTP_Energie;
GO

SELECT Controle, Regle, Description, Resultat, Attendu,
       CASE WHEN Resultat = Attendu THEN 'OK' ELSE 'ECART' END AS Statut
FROM (
  {sel}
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
"""



# ------------------------------------------------------------------ tests de refus
def tests_contraintes():
    """(id, regle, description, [instructions]) : la derniere instruction doit etre refusee."""
    ins = "INSERT INTO RELEVE (Code_Installation, Date_Releve, Production_kWh, Consommation_kWh) VALUES "
    lib = "DELETE FROM RELEVE WHERE Code_Installation = 'INS-001' AND Date_Releve = '2026-03-01';"
    return [
        ("T01", "RG5", "Releve en double pour (INS-001, 2026-03-01)", [ins + "('INS-001', '2026-03-01', 10, 10);"]),
        ("T02", "RG6", "Production negative", [lib, ins + "('INS-001', '2026-03-01', -1, 10);"]),
        ("T03", "RG6", "Consommation negative", [lib, ins + "('INS-001', '2026-03-01', 10, -1);"]),
        ("T04", "RG8", "Date de releve hors periode (01/07/2026)", [ins + "('INS-001', '2026-07-01', 10, 10);"]),
        ("T05", "RG10", "Releve anterieur a la mise en service",
         ["UPDATE INSTALLATION SET Date_Mise_Service = '2026-03-01' WHERE Code_Installation = 'INS-001';",
          "DELETE FROM RELEVE WHERE Code_Installation = 'INS-001' AND Date_Releve = '2026-02-01';",
          ins + "('INS-001', '2026-02-01', 10, 10);"]),
        ("T06", "RG7", "Code installation INS-061 (hors plage)", ["INSERT INTO INSTALLATION (Code_Installation, Nom_Installation, Code_Site, Id_Source, Puissance_kW, Date_Mise_Service) VALUES ('INS-061', 'Test', 'SIT-001', 1, 10, '2020-01-01');"]),
        ("T07", "RG7", "Code site SIT-013 (hors plage)", ["INSERT INTO SITE (Code_Site, Nom_Site, Region) VALUES ('SIT-013', 'Test', 'Test');"]),
        ("T08", "RG4", "Releve pour une installation inexistante", [ins + "('INS-099', '2026-03-01', 10, 10);"]),
        ("T09", "RG3", "Equipement rattache a une installation inexistante", ["INSERT INTO EQUIPEMENT (Type_Equipement, Etat, Code_Installation) VALUES ('Test', 'En service', 'INS-099');"]),
        ("T10", "RG9", "Suppression d'une installation qui a des releves", ["DELETE FROM EQUIPEMENT WHERE Code_Installation = 'INS-001';", "DELETE FROM INSTALLATION WHERE Code_Installation = 'INS-001';"]),
        ("T11", "RG2", "Source d'energie inconnue", ["INSERT INTO SOURCE_ENERGIE (Libelle) VALUES ('Nucleaire');"]),
        ("T12", "-", "Etat d'equipement hors liste", ["INSERT INTO EQUIPEMENT (Type_Equipement, Etat, Code_Installation) VALUES ('Test', 'Casse', 'INS-001');"]),
    ]


def sql_tests():
    o = ["""-- ======================================================================
-- Projet BI 06 - Partie A (TP2) : tests de refus des contraintes (SQL Server)
-- Chaque test tente une operation interdite : le resultat attendu est "refuse".
-- Toutes les operations sont annulees (ROLLBACK) : les donnees ne sont pas modifiees.
-- Remarque : un INSERT refuse peut consommer une valeur d'identite (trou dans Id_Releve) ;
-- sans consequence, mais a executer de preference une fois le chargement termine.
-- ======================================================================
USE OLTP_Energie;
GO
SET NOCOUNT ON;
GO
"""]
    for i, r, ds, stmts in tests_contraintes():
        corps = "\n".join("    " + x for x in stmts)
        o.append(f"""-- {i} ({r}) : {ds}
BEGIN TRY
    BEGIN TRAN;
{corps}
    ROLLBACK;
    PRINT '{i} {r} : ACCEPTE (anormal) - {ds}';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '{i} {r} : refuse (attendu) - {ds}';
END CATCH;
GO
""")
    return "\n".join(o)


def ecrire(chemin, texte, bom=True):
    with open(chemin, "w", encoding="utf-8-sig" if bom else "utf-8", newline="\r\n") as f:
        f.write(texte)


def main():
    chemin_csv = sys.argv[1] if len(sys.argv) > 1 else "releves_production_externes.csv"
    sortie = sys.argv[2] if len(sys.argv) > 2 else "."
    os.makedirs(os.path.join(sortie, "donnees"), exist_ok=True)
    sites, insts, equips, rels, nb_csv = generer(chemin_csv)
    ecrire(os.path.join(sortie, "01_creation_oltp.sql"), sql_creation())
    ecrire(os.path.join(sortie, "02_alimentation_oltp.sql"), sql_alimentation(sites, insts, equips, rels))
    ecrire(os.path.join(sortie, "03_controles_oltp.sql"), sql_controles(len(equips)))
    ecrire(os.path.join(sortie, "04_tests_contraintes.sql"), sql_tests())

    def dump(nom, entete, lignes):
        with open(os.path.join(sortie, "donnees", nom), "w", encoding="utf-8-sig", newline="") as f:
            w = csv.writer(f, delimiter=";"); w.writerow(entete); w.writerows(lignes)
    dump("site.csv", ["Code_Site", "Nom_Site", "Region"], sites)
    dump("source_energie.csv", ["Id_Source", "Libelle"], list(enumerate(SOURCES, 1)))
    dump("installation.csv", ["Code_Installation", "Nom_Installation", "Code_Site", "Id_Source", "Puissance_kW", "Date_Mise_Service"],
         [(a, b, c, d, f2(e), g.isoformat()) for a, b, c, d, e, g in insts])
    dump("equipement.csv", ["Id_Equipement", "Type_Equipement", "Etat", "Code_Installation"],
         [(i, a, b, c) for i, (a, b, c) in enumerate(equips, 1)])
    dump("releve.csv", ["Id_Releve", "Code_Installation", "Date_Releve", "Production_kWh", "Consommation_kWh"],
         [(i, a, b.isoformat(), f2(c), f2(d)) for i, (a, b, c, d) in enumerate(rels, 1)])
    print(f"Sites {len(sites)} | installations {len(insts)} | equipements {len(equips)} | releves {len(rels)} | lignes CSV exploitees {nb_csv}")


if __name__ == "__main__":
    main()
