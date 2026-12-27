const express = require('express');
const { v4: uuidv4 } = require('uuid');
const pool = require('../db');
const authentifier = require('../middleware/auth');
const { publier } = require('../publisher');

const router = express.Router();
router.use(authentifier);

// MA conversation avec le gestionnaire
router.get('/', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT message_uuid, auteur, texte, cree_le FROM chat_message
       WHERE livreur_id = ? ORDER BY cree_le, id`, [req.livreur.id]);
    res.json(rows);
  } catch (e) { res.status(500).json({ erreur: e.message }); }
});

router.post('/', async (req, res) => {
  try {
    const texte = String(req.body?.texte ?? '').trim();
    if (texte.length < 1 || texte.length > 500) {
      return res.status(400).json({ erreur: 'Message : 1 à 500 caractères' });
    }
    const messageUuid = uuidv4();
    const creeLe = new Date();
    await pool.query(
      `INSERT INTO chat_message (message_uuid, livreur_id, auteur, texte, cree_le)
       VALUES (?, ?, 'MOBILE', ?, ?)`, [messageUuid, req.livreur.id, texte, creeLe]);
    await publier('CREATE', {
      messageUuid, livreurId: req.livreur.id, auteur: 'MOBILE', texte,
      creeLe: creeLe.toISOString()
    }, 'message');
    res.status(201).json({ message_uuid: messageUuid, auteur: 'MOBILE', texte, cree_le: creeLe });
  } catch (e) { res.status(500).json({ erreur: e.message }); }
});

module.exports = router;
