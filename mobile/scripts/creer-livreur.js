require('dotenv').config();
const bcrypt = require('bcryptjs');
const pool = require('../db');

async function main() {
  const [login, motDePasse, nom, telephone] = process.argv.slice(2);
  if (!login || !motDePasse || !nom) {
    console.log('Usage : node scripts/creer-livreur.js <login> <motDePasse> "<Nom>" [telephone]');
    process.exit(1);
  }
  const hash = await bcrypt.hash(motDePasse, 10);
  const [existe] = await pool.query('SELECT id FROM livreur WHERE login = ?', [login]);
  if (existe.length > 0) {
    await pool.query(
      'UPDATE livreur SET mot_de_passe_hash = ?, nom = ?, telephone = ? WHERE login = ?',
      [hash, nom, telephone || null, login]);
    console.log(`Compte mis à jour : ${login} (id ${existe[0].id})`);
  } else {
    const [r] = await pool.query(
      'INSERT INTO livreur (nom, telephone, login, mot_de_passe_hash) VALUES (?, ?, ?, ?)',
      [nom, telephone || null, login, hash]);
    console.log(`Compte créé : ${login} (id ${r.insertId})`);
  }
  process.exit(0);
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});