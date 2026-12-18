const pool = require('./db');
const { getChannel, QUEUE_MOBILE } = require('./rabbit');

async function journaliser(msg, routingKey, statut) {
  try {
    await pool.query(
      'INSERT INTO journal_message (message_id, sens, action, routing_key, statut) VALUES (?, ?, ?, ?, ?)',
      [msg && msg.messageId ? msg.messageId : null, 'RECU', msg && msg.action ? msg.action : null, routingKey, statut]
    );
  } catch (e) {
    console.error('Journal impossible :', e.message);
  }
}

// Applique le changement dans MySQL, dans la transaction en cours
async function appliquer(conn, msg) {
  const d = msg.data;

  if (msg.action === 'CREATE') {
    // Si le livreur n'existe pas dans cette base, on laisse le champ vide
    let livreurId = d.livreurId ?? null;
    if (livreurId !== null) {
      const [l] = await conn.query('SELECT id FROM livreur WHERE id = ?', [livreurId]);
      if (l.length === 0) livreurId = null;
    }
    await conn.query(
      `INSERT INTO mission (colis_uuid, reference, client_nom, client_tel, adresse, date_mission, livreur_id, statut, last_source)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'LOGISTIQUE')
       ON DUPLICATE KEY UPDATE reference = VALUES(reference), client_nom = VALUES(client_nom),
         client_tel = VALUES(client_tel), adresse = VALUES(adresse), date_mission = VALUES(date_mission),
         livreur_id = VALUES(livreur_id), last_source = 'LOGISTIQUE', updated_at = NOW()`,
      [d.colisUuid, d.reference, d.destinataireNom ?? null, d.destinataireTel ?? null,
       d.adresseLivraison ?? null, d.dateMission, livreurId, d.statut || 'EN_COURS']
    );
  } else if (msg.action === 'UPDATE') {
    // La logistique ne modifie que adresse, destinataire, date et livreur
    await conn.query(
      `UPDATE mission SET
         client_nom = COALESCE(?, client_nom),
         client_tel = COALESCE(?, client_tel),
         adresse = COALESCE(?, adresse),
         date_mission = COALESCE(?, date_mission),
         last_source = 'LOGISTIQUE', updated_at = NOW()
       WHERE colis_uuid = ?`,
      [d.destinataireNom ?? null, d.destinataireTel ?? null, d.adresseLivraison ?? null,
       d.dateMission ?? null, d.colisUuid]
    );
  } else if (msg.action === 'DELETE') {
    await conn.query('DELETE FROM mission WHERE colis_uuid = ?', [d.colisUuid]);
  } else {
    throw new Error('Action inconnue : ' + msg.action);
  }
}

function startConsumer() {
  const channel = getChannel();
  channel.prefetch(1);

  channel.consume(QUEUE_MOBILE, async (raw) => {
    if (!raw) return;
    const routingKey = raw.fields.routingKey;

    // 1. Lire le JSON
    let msg;
    try {
      msg = JSON.parse(raw.content.toString());
    } catch (e) {
      await journaliser(null, routingKey, 'DLQ');
      channel.nack(raw, false, false);   // JSON illisible : direction la DLQ
      return;
    }

    // 2. Vérifier les champs obligatoires du contrat
    if (!msg.messageId || !msg.action || !msg.data || !msg.data.colisUuid) {
      await journaliser(msg, routingKey, 'DLQ');
      channel.nack(raw, false, false);
      return;
    }

    // 3. Anti-boucle : on ignore ce que le mobile a lui-même émis
    if (msg.source === 'MOBILE') {
      channel.ack(raw);
      return;
    }

    // 4. Idempotence + application dans une transaction
    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      const [deja] = await conn.query('SELECT 1 FROM message_traite WHERE message_id = ?', [msg.messageId]);
      if (deja.length > 0) {
        await conn.rollback();
        channel.ack(raw);                // déjà appliqué : on ignore le doublon
        console.log('Doublon ignore :', msg.messageId);
        return;
      }
      await appliquer(conn, msg);
      await conn.query('INSERT INTO message_traite (message_id) VALUES (?)', [msg.messageId]);
      await conn.commit();
      channel.ack(raw);
      await journaliser(msg, routingKey, 'OK');
      console.log(`Message applique : ${routingKey}`);
    } catch (e) {
      await conn.rollback();
      console.error('Echec du message :', e.message);
      await journaliser(msg, routingKey, 'DLQ');
      channel.nack(raw, false, false);   // erreur : direction la DLQ
    } finally {
      conn.release();
    }
  });

  console.log('Consumer demarre sur ' + QUEUE_MOBILE);
}

module.exports = { startConsumer };