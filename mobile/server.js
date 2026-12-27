require('dotenv').config();
const express = require('express');
const cors = require('cors');
const pool = require('./db');
const { initRabbit } = require('./rabbit');
const { startConsumer } = require('./consumer');
const authRoutes = require('./routes/auth');
const missionsRoutes = require('./routes/missions');

const app = express();
app.use(cors());
app.use(express.json());
app.use(express.static('public'));

app.get('/', (req, res) => {
  res.json({ service: 'API Mobile', statut: 'ok' });
});

app.use('/api/auth', authRoutes);
app.use('/api/missions', missionsRoutes);
app.use('/api/chat', require('./routes/chat'));
// Journal des messages (page de monitoring)
app.get('/api/messages', async (req, res) => {
  try {
    const { statut } = req.query;
    const [rows] = statut
      ? await pool.query('SELECT * FROM journal_message WHERE statut = ? ORDER BY id DESC LIMIT 100', [statut])
      : await pool.query('SELECT * FROM journal_message ORDER BY id DESC LIMIT 100');
    res.json(rows);
  } catch (e) {
    console.error(e);
    res.status(500).json({ erreur: e.message || e.code || String(e) });
  }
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