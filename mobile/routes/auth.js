const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const pool = require('../db');

const router = express.Router();

router.post('/login', async (req, res) => {
  try {
    const { login, motDePasse } = req.body;
    if (!login || !motDePasse) {
      return res.status(400).json({ erreur: 'Identifiant et mot de passe obligatoires' });
    }
    const [rows] = await pool.query(
      'SELECT id, nom, mot_de_passe_hash, actif FROM livreur WHERE login = ?',
      [login]
    );
    const livreur = rows[0];
    const valide = livreur && livreur.mot_de_passe_hash &&
      (await bcrypt.compare(motDePasse, livreur.mot_de_passe_hash));
    if (!valide) {
      return res.status(401).json({ erreur: 'Identifiant ou mot de passe incorrect' });
    }
    if (!livreur.actif) {
      return res.status(403).json({ erreur: 'Compte désactivé, contactez le gestionnaire' });
    }
    const token = jwt.sign(
      { id: livreur.id, nom: livreur.nom },
      process.env.JWT_SECRET,
      { expiresIn: '8h' }
    );
    res.json({ token, livreur: { id: livreur.id, nom: livreur.nom } });
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});

module.exports = router;
