import { randomUUID } from 'node:crypto';
import type { Collection, Db, MongoClient } from 'mongodb';
import type { Callout } from '../callouts/engine.ts';
import { DAY_MS, nextCallout } from '../callouts/engine.ts';
import { HttpError } from '../errors.ts';
import { rewards, verifyReceipt } from '../rewards/receipts.ts';
import { areaOf, claimKey, killsAt, plots, river } from '../territory/catalog.ts';
import type { Price } from '../market/types.ts';
import type { Raid } from '../raids/encounters.ts';
import { buildNight, midnight, nightId, type DailyNight } from '../nights/daily.ts';
import type { Challenge, Seal, StoredSeal } from '../seals/verify.ts';

interface MarketState {
  _id: string;
  armed: boolean;
  lastPrice: Price | null;
  currentId: string | null;
}

type PriceDocument = Price & { _id: string };
type CalloutDocument = Callout & { sealWrites?: number };
interface Expedition {
  _id: string;
  permit: string;
  playerId: string;
  date: string;
  territoryId: string;
  openedAt: number;
  removeAfter: Date;
}

function priceId(price: Price): string {
  return `${price.coin}:${price.at}`;
}

function sealView({ calloutId, playerId, plan, acceptedAt, territoryId, orderPermit }: StoredSeal): Seal {
  return { calloutId, playerId, plan, acceptedAt, territoryId, orderPermit };
}

export class CalloutStore {
  readonly client: MongoClient;
  readonly states: Collection<MarketState>;
  readonly prices: Collection<PriceDocument>;
  readonly callouts: Collection<CalloutDocument>;
  readonly challenges: Collection<Challenge>;
  readonly seals: Collection<StoredSeal>;
  readonly nights: Collection<DailyNight>;
  readonly nightActions: Collection<StoredSeal>;
  readonly expeditions: Collection<Expedition>;

  constructor(client: MongoClient, db: Db) {
    this.client = client;
    this.states = db.collection('market_state');
    this.prices = db.collection('prices');
    this.callouts = db.collection('callouts');
    this.challenges = db.collection('challenges');
    this.seals = db.collection('seals');
    this.nights = db.collection('daily_nights');
    this.nightActions = db.collection('daily_actions');
    this.expeditions = db.collection('expeditions');
  }

  async initialize(): Promise<void> {
    await this.states.updateOne({ _id: 'solana' }, {
      $setOnInsert: { armed: true, lastPrice: null, currentId: null },
    }, { upsert: true });
  }

  async addHistory(history: Price[]): Promise<void> {
    if (history.length === 0) return;
    await this.prices.bulkWrite(history.map(({ volume, ...price }) => ({
      updateOne: {
        filter: { _id: priceId(price) }, upsert: true,
        update: { $setOnInsert: price, ...(volume === undefined ? {} : { $set: { volume } }) },
      },
    })), { ordered: false });
  }

  async record(price: Price, observedAt: number, maxGapMs: number): Promise<void> {
    await this.client.withSession(async (session) => session.withTransaction(async () => {
      const state = await this.states.findOne({ _id: 'solana' }, { session });
      if (!state) throw new Error('Market state was not initialized.');
      if (state.lastPrice && state.lastPrice.at >= price.at) return;

      const high = await this.prices.find({
        coin: 'solana', at: { $gte: price.at - DAY_MS, $lt: price.at },
      }, { session }).sort({ usd: -1 }).limit(1).next();
      const current = state.currentId ? await this.callouts.findOne({ _id: state.currentId }, { session }) : null;
      const step = nextCallout({ price, observedAt, maxGapMs, highUsd: high?.usd ?? null, armed: state.armed, current });

      await this.prices.updateOne({ _id: priceId(price) }, { $set: price }, { session, upsert: true });
      await this.states.updateOne({ _id: state._id }, {
        $set: { lastPrice: price, armed: step.armed, currentId: step.current?._id ?? null },
      }, { session });
      if (step.changed && step.current) {
        await this.callouts.replaceOne({ _id: step.current._id }, step.current, { session, upsert: true });
      }
    }));
  }

  async current(): Promise<{ price: Price | null; callout: Callout | null }> {
    const state = await this.states.findOne({ _id: 'solana' });
    return {
      price: state?.lastPrice ?? null,
      callout: state?.currentId ? await this.callouts.findOne({ _id: state.currentId }) : null,
    };
  }

  async daily(now: number): Promise<DailyNight | null> {
    const date = nightId(now);
    const saved = await this.nights.findOne({ _id: date });
    if (saved) return saved;
    const cutoff = midnight(now);
    const prices = await this.prices.find({ coin: 'solana', at: { $gte: cutoff - 9 * DAY_MS, $lt: cutoff } }).toArray();
    const night = buildNight(cutoff, prices);
    if (!night) return null;
    return this.nights.findOneAndUpdate({ _id: date }, { $setOnInsert: night }, { upsert: true, returnDocument: 'after' });
  }

  async allowClaim(night: DailyNight, playerId: string, id: string): Promise<StoredSeal> {
    const plot = plots.get(id);
    if (!plot || (plot.requiresThaw && !night.thaw)) throw new HttpError(409, 'This parcel is closed for the day.');
    const order = await this.nightActions.findOne({ _id: `crew:${night.date}:${playerId}` });
    if (!order) throw new HttpError(409, 'Lock in today’s crew with this wallet first.');
    if (plot.parent && !await this.nightActions.findOne({ _id: claimKey(plot.parent, playerId) })) {
      throw new HttpError(409, 'Claim the river outpost before moving farther inland.');
    }
    return order;
  }

  async startExpedition(night: DailyNight, playerId: string, id: string, permit: unknown): Promise<string> {
    const order = await this.allowClaim(night, playerId, id);
    if (typeof permit !== 'string' || order.orderPermit !== permit) throw new HttpError(403, 'This watch order does not authorize the expedition.');
    if (await this.nightActions.findOne({ _id: claimKey(id, playerId) })) throw new HttpError(409, 'You already hold this parcel.');
    const slot = `${night.date}:${id}:${playerId}`;
    const previous = await this.expeditions.findOne({ _id: slot });
    const now = Date.now();
    if (previous && now - previous.openedAt < 4_000) return previous.permit;
    const expedition = {
      _id: slot, playerId, date: night.date, territoryId: id, openedAt: now,
      permit: randomUUID(), removeAfter: new Date(night.closesAt + DAY_MS),
    };
    await this.expeditions.replaceOne({ _id: slot }, expedition, { upsert: true });
    return expedition.permit;
  }

  async confirmExpedition(night: DailyNight, owner: string, territoryId: string, expeditionId: unknown, kills: unknown): Promise<void> {
    await this.allowClaim(night, owner, territoryId);
    const record = await this.expeditions.findOne({ _id: `${night.date}:${territoryId}:${owner}`, permit: expeditionId as string });
    const expected = killsAt(territoryId);
    if (!record || kills !== expected || Date.now() - record.openedAt < expected * 1_500 + 8_000) {
      throw new HttpError(409, 'Finish the expedition before signing its claim.');
    }
  }

  async holdings(owner: string): Promise<string[]> {
    const rows = await this.nightActions.find({ playerId: owner, _id: /^claim:/ }, {
      projection: { territoryId: 1 },
    }).toArray();
    return [...new Set(rows.map((document) => document.territoryId ?? river))];
  }

  async standings(owner?: string) {
    const claimPrefix = /^claim:/;
    const territory = { $ifNull: ['$territoryId', river] };
    const areas = Array.from(plots.keys(), (id) => ({
      case: { $eq: ['$_id.territory', id] }, then: areaOf(id),
    }));
    const positions = await this.nightActions.aggregate<{ _id: string; area: number; territories: string[] }>([
      { $match: { _id: claimPrefix } },
      { $group: { _id: { wallet: '$playerId', territory } } },
      { $group: {
        _id: '$_id.wallet',
        area: { $sum: { $switch: { branches: areas, default: 0 } } },
        territories: { $push: '$_id.territory' },
      } },
      { $match: { area: { $gt: 0 } } },
      { $sort: { area: -1, _id: 1 } },
      { $limit: 20 },
    ]).toArray();
    const badges = owner ? await this.nightActions.find({ playerId: owner, _id: /^reward:/ }, {
      projection: { rewardFinish: 1 },
    }).toArray() : [];
    const mine = owner ? await this.holdings(owner) : [];
    return {
      entries: positions.map((position) => ({
        player: `${position._id.slice(0, 4)}…${position._id.slice(-4)}`, area: position.area, parcels: position.territories.length,
      })),
      owned: mine,
      finishes: badges.map((document) => document.rewardFinish).filter(Boolean),
    };
  }

  async acceptReward(challenge: Challenge): Promise<{ finish: string; playerId: string }> {
    const { partner, playerId, receipt } = challenge;
    if (!partner || !receipt || Date.now() >= challenge.expiresAt) throw new HttpError(409, 'Request a fresh receipt message.');
    const finish = rewards[partner].finish;
    const id = `reward:${partner}:${playerId}`;
    if (!await this.nightActions.findOne({ _id: id })) {
      await verifyReceipt(partner, playerId, receipt);
      const acceptedAt = new Date().toISOString();
      await this.nightActions.updateOne({ _id: id }, { $setOnInsert: {
        challengeId: challenge._id, calloutId: receipt, playerId, plan: challenge.plan, rewardFinish: finish, acceptedAt,
      } }, { upsert: true });
    }
    return { finish, playerId };
  }

  async acceptNight(challenge: Challenge): Promise<{ seal: Seal; replayed: boolean }> {
    const now = Date.now();
    const claiming = challenge.purpose === 'claim';
    const territoryId = challenge.territoryId ?? river;
    const id = claiming ? claimKey(territoryId, challenge.playerId) : `crew:${challenge.calloutId}:${challenge.playerId}`;
    const existing = await this.nightActions.findOne({ _id: id });
    if (existing) {
      if (claiming || existing.challengeId === challenge._id) return { seal: sealView(existing), replayed: true };
      throw new HttpError(409, 'This wallet has already started today’s defense.');
    }
    if (now >= challenge.expiresAt || challenge.calloutId !== nightId(now)) {
      throw new HttpError(409, 'Today’s signing window closed. Refresh the night.');
    }
    const night = await this.nights.findOne({ _id: challenge.calloutId });
    if (!night) throw new HttpError(409, 'The daily night is unavailable.');
    if (claiming) {
      await this.confirmExpedition(night, challenge.playerId, territoryId, challenge.expeditionId, killsAt(territoryId));
    }
    const seal: StoredSeal = {
      _id: id, challengeId: challenge._id, calloutId: challenge.calloutId,
      playerId: challenge.playerId, plan: challenge.plan, acceptedAt: new Date(now).toISOString(),
      ...(claiming ? { territoryId } : { orderPermit: randomUUID() }),
    };
    try {
      await this.nightActions.insertOne(seal);
    } catch (error) {
      if ((error as { code?: number }).code !== 11000) throw error;
      const winner = await this.nightActions.findOne({ _id: id });
      if (winner && (claiming || winner.challengeId === challenge._id)) return { seal: sealView(winner), replayed: true };
      throw new HttpError(409, 'This wallet has already started today’s defense.');
    }
    return { seal: sealView(seal), replayed: false };
  }

  async latestRaid(): Promise<Raid | null> {
    const callout = await this.callouts.find({ state: 'raid' }).sort({ openedAt: -1 }).limit(1).next();
    return callout?.raid ?? null;
  }

  async raid(calloutId: string): Promise<Raid | null> {
    const callout = await this.callouts.findOne({ _id: calloutId, state: 'raid' });
    return callout?.raid ?? null;
  }

  async requireOpen(calloutId: string, now: number, maxGapMs: number): Promise<Callout> {
    const callout = await this.callouts.findOne({
      _id: calloutId, state: 'warning', sealsClosedAt: null,
      sealDeadline: { $gt: now }, lastSampleAt: { $gte: now - maxGapMs },
    });
    if (!callout) throw new HttpError(409, 'This callout is closed or the market feed is stale.');
    return callout;
  }

  async accept(challenge: Challenge, maxGapMs: number): Promise<{ seal: Seal; replayed: boolean }> {
    return this.client.withSession(async (session) => session.withTransaction(async () => {
      const id = `${challenge.calloutId}:${challenge.playerId}`;
      const existing = await this.seals.findOne({ _id: id }, { session });
      if (existing) {
        if (existing.challengeId !== challenge._id) {
          throw new HttpError(409, 'This wallet already sealed a defense for the callout.');
        }
        return { seal: sealView(existing), replayed: true };
      }
      const now = Date.now();
      if (now >= challenge.expiresAt) throw new HttpError(409, 'The signing challenge expired.');

      // Touch the same document the market worker advances. A concurrent breach
      // conflicts with this transaction, so a retry sees the new state before accepting.
      const locked = await this.callouts.updateOne({
        _id: challenge.calloutId, state: 'warning', sealsClosedAt: null,
        sealDeadline: { $gt: now }, lastSampleAt: { $gte: now - maxGapMs },
      }, { $inc: { sealWrites: 1 } }, { session });
      if (locked.matchedCount === 0) throw new HttpError(409, 'This callout is closed or the market feed is stale.');

      const seal: StoredSeal = {
        _id: id, challengeId: challenge._id, calloutId: challenge.calloutId,
        playerId: challenge.playerId, plan: challenge.plan, acceptedAt: new Date(now).toISOString(),
      };
      await this.seals.insertOne(seal, { session });
      return { seal: sealView(seal), replayed: false };
    }));
  }
}
