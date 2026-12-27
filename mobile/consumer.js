const pool = require('./db');
const { getChannel, QUEUE_MOBILE } = require('./rabbit');

// Identifiant attendu dans data, selon l'entité
const IDENTIFIANT = { colis: 'colisUuid', livreur: 'livreurId' };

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

async function livreurExiste(conn, id) {
  if (id === undefined || id === null) return false;
  const [l] = await conn.query('SELECT id FROM livreur WHERE id = ?', [id]);
  return l.length > 0;
}

// ---------- Entité colis ----------
async function appliquerColis(conn, msg) {
  const d = msg.data;

  if (msg.action === 'CREATE') {
    const livreurId = (await livreurExiste(conn, d.livreurId)) ? d.livreurId : null;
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
    // livreurId n'est appliqué que si ce livreur existe, sinon il est ignoré
    const nouveauLivreur = (await livreurExiste(conn, d.livreurId)) ? d.livreurId : null;
    await conn.query(
      `UPDATE mission SET
         client_nom = COALESCE(?, client_nom),
         client_tel = COALESCE(?, client_tel),
         adresse = COALESCE(?, adresse),
         date_mission = COALESCE(?, date_mission),
         livreur_id = COALESCE(?, livreur_id),
         last_source = 'LOGISTIQUE', updated_at = NOW()
       WHERE colis_uuid = ?`,
      [d.destinataireNom ?? null, d.destinataireTel ?? null, d.adresseLivraison ?? null,
       d.dateMission ?? null, nouveauLivreur, d.colisUuid]
    );
  } else if (msg.action === 'DELETE') {
    await conn.query('DELETE FROM mission WHERE colis_uuid = ?', [d.colisUuid]);
  } else {
    throw new Error('Action inconnue : ' + msg.action);
  }
}

// ---------- Entité livreur ----------
async function appliquerLivreur(conn, msg) {
  const d = msg.data;
  if (msg.action !== 'CREATE' && msg.action !== 'UPDATE') {
    throw new Error('Action non prevue pour un livreur : ' + msg.action);
  }
  if (!d.login || !d.motDePasseHash || !d.nom) {
    throw new Error('login, motDePasseHash et nom sont obligatoires');
  }
  // Un login ne peut appartenir qu'à un seul livreur
  const [autre] = await conn.query(
    'SELECT id FROM livreur WHERE login = ? AND id <> ?',
    [d.login, d.livreurId]
  );
  if (autre.length > 0) {
    throw new Error('login deja utilise par un autre livreur : ' + d.login);
  }
  await conn.query(
    `INSERT INTO livreur (id, nom, telephone, login, mot_de_passe_hash, actif)
     VALUES (?, ?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE nom = VALUES(nom), telephone = VALUES(telephone), login = VALUES(login),
       mot_de_passe_hash = VALUES(mot_de_passe_hash), actif = VALUES(actif)`,
    [d.livreurId, d.nom, d.telephone ?? null, d.login, d.motDePasseHash, d.actif === false ? 0 : 1]
  );
}

async function appliquer(conn, msg) {
    if (msg.entity === 'message') {
    const d = msg.data;
    const texte = String(d.texte ?? '').trim();
    if (msg.action !== 'CREATE') throw new Error('Action inconnue : ' + msg.action);
    if (!d.messageUuid || !d.livreurId || texte.length < 1 || texte.length > 500) {
      throw new Error('Message invalide');
    }
    await db.query(
      `INSERT INTO chat_message (message_uuid, livreur_id, auteur, texte, cree_le)
       VALUES (?, ?, 'LOGISTIQUE', ?, ?)
       ON DUPLICATE KEY UPDATE message_uuid = message_uuid`,
      [d.messageUuid, d.livreurId, texte, new Date(d.creeLe)]);
    return;
  }
  if (msg.entity === 'colis') return appliquerColis(conn, msg);
  if (msg.entity === 'livreur') return appliquerLivreur(conn, msg);
  throw new Error('Entite inconnue : ' + msg.entity);
}

function startConsumer() {
  const channel = getChannel();
  channel.prefetch(1);

  channel.consume(QUEUE_MOBILE, async (raw) => {
    if (!raw) return;
    const routingKey = raw.fields.routingKey;

    // 1. JSON illisible
    let msg;
    try {
      msg = JSON.parse(raw.content.toString());
    } catch (e) {
      await journaliser(null, routingKey, 'DLQ');
      channel.nack(raw, false, false);
      return;
    }

    // 2. Champs obligatoires, selon l'entité
    const cle = msg && typeof msg === 'object' ? IDENTIFIANT[msg.entity] : undefined;
    if (!cle || !msg.messageId || !msg.action || !msg.data || msg.data[cle] == null) {
      await journaliser(msg, routingKey, 'DLQ');
      channel.nack(raw, false, false);
      return;
    }

    // 3. Anti-boucle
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
        channel.ack(raw);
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
      channel.nack(raw, false, false);
    } finally {
      conn.release();
    }
  });

  console.log('Consumer demarre sur ' + QUEUE_MOBILE);
}

module.exports = { startConsumer };