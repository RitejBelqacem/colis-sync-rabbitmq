const jwt = require('jsonwebtoken');

function authentifier(req, res, next) {
  const entete = req.headers.authorization || '';
  const [type, token] = entete.split(' ');
  if (type !== 'Bearer' || !token) {
    return res.status(401).json({ erreur: 'Connexion requise' });
  }
  try {
    const donnees = jwt.verify(token, process.env.JWT_SECRET);
    req.livreur = { id: donnees.id, nom: donnees.nom };
    next();
  } catch (e) {
    res.status(401).json({ erreur: 'Session expirée, reconnectez-vous' });
  }
}

module.exports = authentifier;