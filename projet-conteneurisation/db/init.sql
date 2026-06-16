-- Initialisation de la base "appdb"
-- Ce script est exécuté automatiquement au premier démarrage du conteneur PostgreSQL
-- (via /docker-entrypoint-initdb.d)

CREATE TABLE IF NOT EXISTS produits (
    id    SERIAL PRIMARY KEY,
    nom   VARCHAR(100) NOT NULL,
    prix  NUMERIC(10,2) NOT NULL
);

INSERT INTO produits (nom, prix) VALUES
    ('Clavier mécanique', 59.90),
    ('Souris sans fil', 24.50),
    ('Écran 27 pouces', 199.00),
    ('Casque audio', 79.99),
    ('Webcam HD', 39.90);
