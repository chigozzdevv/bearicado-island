import type { Db } from 'mongodb';

export async function ensureIndexes(db: Db): Promise<void> {
  await Promise.all([
    db.collection('island_watches').createIndex({removeAfter:1},{expireAfterSeconds:0}),
    db.collection('island_chart').createIndex({ area: -1, _id: 1 }),
    db.collection('island_nonces').createIndex({ removeAfter: 1 }, { expireAfterSeconds: 0 }),
    db.collection('island_deeds').createIndex({ id: 1 }, { unique: true }),
    db.collection('island_deeds').createIndex({ playerId: 1 }),
    db.collection('prices').createIndex({ coin: 1, at: -1 }),
    db.collection('callouts').createIndex({ state: 1, openedAt: -1 }),
    db.collection('seals').createIndex({ calloutId: 1, playerId: 1 }, { unique: true }),
    db.collection('daily_actions').createIndex({ playerId: 1 }),
    db.collection('expeditions').createIndex({ removeAfter: 1 }, { expireAfterSeconds: 0 }),
    db.collection('challenges').createIndex({ removeAfter: 1 }, { expireAfterSeconds: 0 }),
  ]);
}
