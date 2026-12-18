require('dotenv').config();
const express = require('express');
const { v4: uuidv4 } = require('uuid');
const pool = require('./db');
const { initRabbit } = require('./rabbit');
const { publier, donneesComplete, donneesStatut } = require('./publisher');
const { startConsumer } = require('./consumer');

const app = express();
app.use(express.json());

const STATUTS = ['EN_COURS', 'LIVRE', 'ECHEC'];

// Lister les missions (filtre optionnel ?date=2026-12-18)
app.get('/api/missions', async (req, res) => {
  try {
    const { date } = req.query;
    const [rows] = date
      ? await pool.query('SELECT * FROM mission WHERE date_mission = ?', [date])
      : await pool.query('SELECT * FROM mission');
    res.json(rows);
  } catch (e) {
    console.error(e);
res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});

// Détail d'une mission
app.get('/api/missions/:id', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT * FROM mission WHERE id = ?', [req.params.id]);
    if (rows.length === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    res.json(rows[0]);
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});

// Ajouter un colis trouvé sur le terrain
app.post('/api/missions', async (req, res) => {
  try {
    const { reference, client_nom, client_tel, adresse, date_mission, livreur_id } = req.body;
    if (!reference || !date_mission) {
      return res.status(400).json({ erreur: 'reference et date_mission sont obligatoires' });
    }
    const colisUuid = uuidv4();
    const [result] = await pool.query(
      `INSERT INTO mission (colis_uuid, reference, client_nom, client_tel, adresse, date_mission, livreur_id, statut, last_source)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'EN_COURS', 'MOBILE')`,
      [colisUuid, reference, client_nom, client_tel, adresse, date_mission, livreur_id || null]
    );
    const [rows] = await pool.query('SELECT * FROM mission WHERE id = ?', [result.insertId]);
    await publier('CREATE', donneesComplete(rows[0]));
    res.status(201).json(rows[0]);
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});

// Changer le statut (LIVRE ou ECHEC) avec motif et remarque
app.put('/api/missions/:id/statut', async (req, res) => {
  try {
    const { statut, motif_echec, remarque_client } = req.body;
    if (!STATUTS.includes(statut)) {
      return res.status(400).json({ erreur: 'statut doit etre EN_COURS, LIVRE ou ECHEC' });
    }
    const [result] = await pool.query(
      `UPDATE mission
       SET statut = ?, motif_echec = ?, remarque_client = ?, last_source = 'MOBILE', updated_at = NOW()
       WHERE id = ?`,
      [statut, motif_echec || null, remarque_client || null, req.params.id]
    );
    if (result.affectedRows === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    const [rows] = await pool.query('SELECT * FROM mission WHERE id = ?', [req.params.id]);
    await publier('UPDATE', donneesStatut(rows[0]));
    res.json(rows[0]);
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});

// Retirer une mission annulée sur place
app.delete('/api/missions/:id', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT colis_uuid FROM mission WHERE id = ?', [req.params.id]);
    if (rows.length === 0) return res.status(404).json({ erreur: 'Mission introuvable' });
    await pool.query('DELETE FROM mission WHERE id = ?', [req.params.id]);
    await publier('DELETE', { colisUuid: rows[0].colis_uuid });
    res.status(204).send();
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
});


app.get('/', (req, res) => {
  res.json({ service: 'API Mobile', statut: 'ok', routes: '/api/missions' });
});

initRabbit()
  .then(() => {
    startConsumer();
    app.listen(process.env.PORT, () => {
      console.log(`API Mobile sur http://localhost:${process.env.PORT}`);
    });
  })
  .catch((e) => {
    console.error('Connexion RabbitMQ impossible :', e.message);
    process.exit(1);
  });