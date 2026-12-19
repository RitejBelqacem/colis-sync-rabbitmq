
INSERT INTO livreur (id, nom, telephone, login, actif) VALUES
(1, 'Ahmed Trabelsi', '+216 20 111 222', 'ahmed', 1),
(2, 'Youssef Ben Ali', '+216 50 123 456', 'youssef', 1);

INSERT INTO mission (colis_uuid, reference, client_nom, client_tel, adresse, date_mission, livreur_id, statut, last_source) VALUES
('0d9f5e3c-7a21-4c58-8b47-2f1a6e9c4d10', 'COL-2026-1045', 'Sami Ben Ali', '+216 20 000 000', '12 rue de la Republique, Grombalia', CURDATE(), 1, 'EN_COURS', 'LOGISTIQUE'),
('9a3b7c52-1d64-48e0-b2f9-5e8d0c6a1b37', 'COL-2026-1046', 'Leila Mansour', '+216 22 333 444', '5 avenue Habib Bourguiba, Nabeul', CURDATE(), 2, 'EN_COURS', 'LOGISTIQUE');