CREATE TABLE livreur (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nom VARCHAR(100) NOT NULL,
  telephone VARCHAR(20)
);

CREATE TABLE mission (
  id INT AUTO_INCREMENT PRIMARY KEY,
  colis_uuid CHAR(36) UNIQUE NOT NULL,
  reference VARCHAR(30) NOT NULL,
  client_nom VARCHAR(100),
  client_tel VARCHAR(20),
  adresse VARCHAR(255),
  date_mission DATE NOT NULL,
  livreur_id INT,
  statut VARCHAR(20) DEFAULT 'EN_COURS',
  motif_echec VARCHAR(255),
  remarque_client VARCHAR(255),
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  last_source VARCHAR(10),
  FOREIGN KEY (livreur_id) REFERENCES livreur(id)
);

CREATE TABLE message_traite (
  message_id CHAR(36) PRIMARY KEY,
  traite_le TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE journal_message (
  id INT AUTO_INCREMENT PRIMARY KEY,
  message_id CHAR(36),
  sens VARCHAR(10),
  action VARCHAR(10),
  routing_key VARCHAR(60),
  statut VARCHAR(10),
  cree_le TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);