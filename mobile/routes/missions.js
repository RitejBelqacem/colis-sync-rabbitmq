const express = require('express');
const { v4: uuidv4 } = require('uuid');
const pool = require('../db');
const authentifier = require('../middleware/auth');
const validerMission = require('../validation');
const { publier, donneesComplete, donneesStatut } = require('../publisher');

const router = express.Router();
const STATUTS = ['EN_COURS', 'LIVRE', 'ECHEC'];

// Toutes les routes ci-dessous exigent une connexion
router.use(authentifier);

function erreurServeur(res, e) {
  console.error(e);
  res.status(500).json({ erreur: e.message || e.code || String(e) });
}

// Lister MES missions 
router.get('/', async (req, res) => {
  try {
    const { date } = req.query;
    const [rows] = date
      ? await pool.query(
          'SELECT * FROM mission WHERE livreur_id = ? AND date_mission = ? ORDER BY id',
          [req.livreur.id, date])
      : await pool.query(
          'SELECT * FROM mission WHERE livreur_id = ? ORDER BY date_mission, id',
          [req.livreur.id]);
    res.json(rows);
  } catch (e) {
    erreurServeur(res, e);
  }
});

// Détail d'une de MES missions
router.get('/:id', async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT * FROM mission WHERE id = ? AND livreur_id = ?',
      [req.params.id, req.livreur.id]);
    if (rows.length === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    res.json(rows[0]);
  } catch (e) {
    erreurServeur(res, e);
  }
});

// Ajouter un colis trouvé sur le terrain (affecté au livreur connecté)
router.post('/', validerMission, async (req, res) => {  try {
    const { reference, client_nom, client_tel, adresse, date_mission } = req.body;
    if (!reference || !date_mission) {
      return res.status(400).json({ erreur: 'reference et date_mission sont obligatoires' });
    }
    const [result] = await pool.query(
      `INSERT INTO mission (colis_uuid, reference, client_nom, client_tel, adresse, date_mission, livreur_id, statut, last_source)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'EN_COURS', 'MOBILE')`,
      [uuidv4(), reference, client_nom || null, client_tel || null, adresse || null,
       date_mission, req.livreur.id]);
    const [rows] = await pool.query('SELECT * FROM mission WHERE id = ?', [result.insertId]);
    await publier('CREATE', donneesComplete(rows[0]));
    res.status(201).json(rows[0]);
  } catch (e) {
    erreurServeur(res, e);
  }
});

// Changer le statut de MA mission
router.put('/:id/statut', async (req, res) => {
  try {
    const { statut, motif_echec, remarque_client } = req.body;
    if (!STATUTS.includes(statut)) {
      return res.status(400).json({ erreur: 'statut doit être EN_COURS, LIVRE ou ECHEC' });
    }
    if (statut === 'ECHEC' && !motif_echec) {
      return res.status(400).json({ erreur: "le motif de l'échec est obligatoire" });
    }
    const [result] = await pool.query(
      `UPDATE mission
       SET statut = ?, motif_echec = ?, remarque_client = ?, last_source = 'MOBILE', updated_at = NOW()
       WHERE id = ? AND livreur_id = ?`,
      [statut, motif_echec || null, remarque_client || null, req.params.id, req.livreur.id]);
    if (result.affectedRows === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    const [rows] = await pool.query('SELECT * FROM mission WHERE id = ?', [req.params.id]);
    await publier('UPDATE', donneesStatut(rows[0]));
    res.json(rows[0]);
  } catch (e) {
    erreurServeur(res, e);
  }
});

// Retirer MA mission
router.delete('/:id', async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT colis_uuid FROM mission WHERE id = ? AND livreur_id = ?',
      [req.params.id, req.livreur.id]);
    if (rows.length === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    await pool.query('DELETE FROM mission WHERE id = ?', [req.params.id]);
    await publier('DELETE', { colisUuid: rows[0].colis_uuid });
    res.status(204).send();
  } catch (e) {
    erreurServeur(res, e);
  }
});

module.exports = router;