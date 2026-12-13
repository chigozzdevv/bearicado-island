import { MongoClient, type Db } from 'mongodb';
import type { Config } from '../config.ts';
import { CalloutStore } from './store.ts';
import { ensureIndexes } from './indexes.ts';

export async function connect(config: Config): Promise<{ client: MongoClient; db: Db; store: CalloutStore }> {
  const client = new MongoClient(config.mongoUri, { serverSelectionTimeoutMS: 7000 });
  try {
    await client.connect();
    const db = client.db(config.mongoDb);
    const topology = await db.admin().command({ hello: 1 });
    if (!topology.setName && topology.msg !== 'isdbgrid') {
      throw new Error('Live mode requires MongoDB Atlas or a replica set for atomic seal acceptance.');
    }
    await ensureIndexes(db);
    const store = new CalloutStore(client, db);
    await store.initialize();
    return { client, db, store };
  } catch (error) {
    await client.close();
    throw error;
  }
}
