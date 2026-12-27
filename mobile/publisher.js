const { v4: uuidv4 } = require('uuid');
const pool = require('./db');
const { getChannel, EXCHANGE } = require('./rabbit');

// Écrit une ligne dans le journal (pour la page de monitoring plus tard)
async function journaliser(messageId, action, routingKey, statut) {
  try {
    await pool.query(
      'INSERT INTO journal_message (message_id, sens, action, routing_key, statut) VALUES (?, ?, ?, ?, ?)',
      [messageId, 'ENVOYE', action, routingKey, statut]
    );
  } catch (e) {
    console.error('Journal impossible :', e.message);
  }
}

// Construit le message JSON du contrat et le publie sur colis.exchange
async function publier(action, data, entity) {
  const messageId = uuidv4();
  const routingKey = `colis.mobile.${action.toLowerCase()}`;
  const message = {
    messageId,
    source: 'MOBILE',
    action,
    entity: 'colis',
    timestamp: new Date().toISOString(),
    version: 1,
    data
  };

  try {
    await new Promise((resolve, reject) => {
      getChannel().publish(
        EXCHANGE,
        routingKey,
        Buffer.from(JSON.stringify(message)),
        { persistent: true, contentType: 'application/json', messageId },
        (err) => (err ? reject(err) : resolve())
      );
    });
    await journaliser(messageId, action, routingKey, 'OK');
    console.log(`Message publie : ${routingKey}`);
  } catch (e) {
    console.error('Publication impossible :', e.message);
    await journaliser(messageId, action, routingKey, 'ERREUR');
  }
}

// Mission complète, au format camelCase du contrat (pour CREATE)
function donneesComplete(m) {
  return {
    colisUuid: m.colis_uuid,
    reference: m.reference,
    destinataireNom: m.client_nom,
    destinataireTel: m.client_tel,
    adresseLivraison: m.adresse,
    dateMission: m.date_mission,
    livreurId: m.livreur_id,
    statut: m.statut
  };
}

// Champs modifiables par le mobile (pour UPDATE)
function donneesStatut(m) {
  return {
    colisUuid: m.colis_uuid,
    reference: m.reference,
    statut: m.statut,
    motifEchec: m.motif_echec,
    remarqueClient: m.remarque_client
  };
}

module.exports = { publier, donneesComplete, donneesStatut };