const pool = require('./db');

const aujourdhui = () => new Date().toLocaleDateString('en-CA');   // AAAA-MM-JJ
const TEL = /^(\+216)?\d{8}$/;

module.exports = async function validerMission(req, res, next) {
  try {
    const b = req.body || {};
    for (const k of Object.keys(b)) if (typeof b[k] === 'string') b[k] = b[k].trim();
    const refuser = (msg) => res.status(400).json({ erreur: msg });

    b.reference = (b.reference || '').toUpperCase();
    if (!/^COL-\d{4}-\d{4}$/.test(b.reference)) return refuser('Référence : format COL-2026-0001');
    const [dejaVu] = await pool.query('SELECT 1 FROM mission WHERE UPPER(reference) = ?', [b.reference]);
    if (dejaVu.length) return refuser('Cette référence existe déjà');

    if (!/^\p{L}[\p{L} '-]{1,99}$/u.test(b.client_nom || '')) {
      return refuser('Client : au moins 2 lettres, sans chiffres');
    }
    if ((b.adresse || '').length < 3) return refuser('Adresse obligatoire');
    if (b.client_tel && !TEL.test(b.client_tel.replace(/\s/g, ''))) {
      return refuser('Téléphone : 8 chiffres, avec ou sans +216');
    }

    b.date_mission = b.date_mission || aujourdhui();
    if (!/^\d{4}-\d{2}-\d{2}$/.test(b.date_mission)) return refuser('Date : format AAAA-MM-JJ');
    if (b.date_mission < aujourdhui()) return refuser('La date ne peut pas être passée');

    next();
  } catch (e) {
    res.status(400).json({ erreur: 'Valeur non valide' });
  }
};