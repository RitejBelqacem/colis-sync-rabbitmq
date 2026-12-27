require('dotenv').config();
const amqp = require('amqplib');

const EXCHANGE = 'colis.exchange';
const DLX = 'colis.dlx';
const QUEUE_MOBILE = 'colis.vers.mobile';
const QUEUE_LOGISTIQUE = 'colis.vers.logistique';

   const files = {
    'colis.vers.mobile': ['colis.logistique.#', 'livreur.logistique.#', 'message.logistique.#'],
    'colis.vers.logistique': ['colis.mobile.#', 'message.mobile.#']
  };

let channel;

async function initRabbit() {
  const conn = await amqp.connect(process.env.RABBIT_URL);
  channel = await conn.createConfirmChannel();

  // Exchange principal (topic) et exchange des messages rejetés
  await channel.assertExchange(EXCHANGE, 'topic', { durable: true });
  await channel.assertExchange(DLX, 'direct', { durable: true });

  // File des messages destinés au mobile, avec sa DLQ
  await channel.assertQueue(QUEUE_MOBILE + '.dlq', { durable: true });
  await channel.bindQueue(QUEUE_MOBILE + '.dlq', DLX, QUEUE_MOBILE);
  await channel.assertQueue(QUEUE_MOBILE, {
    durable: true,
    arguments: { 'x-dead-letter-exchange': DLX, 'x-dead-letter-routing-key': QUEUE_MOBILE }
  });
  await channel.bindQueue(QUEUE_MOBILE, EXCHANGE, 'colis.logistique.#');
  await channel.bindQueue(QUEUE_MOBILE, EXCHANGE, 'livreur.logistique.#');
  // File des messages destinés à la logistique, avec sa DLQ
  await channel.assertQueue(QUEUE_LOGISTIQUE + '.dlq', { durable: true });
  await channel.bindQueue(QUEUE_LOGISTIQUE + '.dlq', DLX, QUEUE_LOGISTIQUE);
  await channel.assertQueue(QUEUE_LOGISTIQUE, {
    durable: true,
    arguments: { 'x-dead-letter-exchange': DLX, 'x-dead-letter-routing-key': QUEUE_LOGISTIQUE }
  });
  await channel.bindQueue(QUEUE_LOGISTIQUE, EXCHANGE, 'colis.mobile.#');

  console.log('RabbitMQ pret : exchange, files et DLQ declares');
  return channel;
}

function getChannel() {
  return channel;
}

module.exports = { initRabbit, getChannel, EXCHANGE, QUEUE_MOBILE };

