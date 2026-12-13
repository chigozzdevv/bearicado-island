import { createPublicKey, randomUUID, verify } from 'node:crypto';
import { areaOf, plots } from '../territory/catalog.ts';
import { rewards, type Partner } from '../rewards/receipts.ts';

const SOLANA_ALPHABET = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';
const ED25519_SPKI = Buffer.from('302a300506032b6570032100', 'hex');
const PLAN_FIELDS = ['gateCrew', 'riverCrew', 'trapCrew', 'runners'] as const;

export type DefensePlan = Record<(typeof PLAN_FIELDS)[number], number>;

export interface Challenge {
  _id: string;
  calloutId: string;
  playerId: string;
  plan: DefensePlan;
  message: string;
  createdAt: number;
  expiresAt: number;
  removeAfter: Date;
  purpose?: "crew" | "claim" | "reward";
  partner?: Partner;
  receipt?: string;
  territoryId?: string;
  expeditionId?: string;
}

export interface Seal {
  calloutId: string;
  playerId: string;
  plan: DefensePlan;
  acceptedAt: string;
  territoryId?: string;
  orderPermit?: string;
}

export type StoredSeal = Seal & { _id: string; challengeId: string; rewardFinish?: string };

export function publicKeyBytes(address: unknown): Buffer | null {
  if (typeof address !== 'string' || address.length < 32 || address.length > 44) return null;
  let value = 0n;
  for (const char of address) {
    const digit = SOLANA_ALPHABET.indexOf(char);
    if (digit < 0) return null;
    value = value * 58n + BigInt(digit);
  }
  const leadingZeros = address.match(/^1*/)?.[0].length ?? 0;
  const hex = value.toString(16);
  const tail = value === 0n ? Buffer.alloc(0) : Buffer.from(hex.padStart(hex.length + (hex.length % 2), '0'), 'hex');
  if (leadingZeros + tail.length !== 32) return null;
  return Buffer.concat([Buffer.alloc(leadingZeros), tail]);
}

export function parsePlan(candidate: unknown): DefensePlan | null {
  if (!candidate || typeof candidate !== 'object' || Array.isArray(candidate)) return null;
  const data = candidate as Record<string, unknown>;
  if (Object.keys(data).length !== PLAN_FIELDS.length) return null;
  const counts = PLAN_FIELDS.map((key) => data[key]);
  if (!counts.every((value) => typeof value === 'number' && Number.isInteger(value) && value >= 0 && value <= 6)) return null;
  const [gateCrew, riverCrew, trapCrew, runners] = counts as number[];
  if (gateCrew + riverCrew + trapCrew + runners > 6) return null;
  return { gateCrew, riverCrew, trapCrew, runners };
}

export function issueChallenge(input: {
  calloutId: string; playerId: string; plan: DefensePlan; now: number; deadline: number;
  purpose?: Challenge['purpose']; territoryId?: string; expeditionId?: string; partner?: Partner; receipt?: string;
}): Challenge {
  const { calloutId, playerId, plan, now, deadline, purpose, territoryId, expeditionId, partner, receipt } = input;
  const id = randomUUID();
  const expiresAt = Math.min(deadline, now + 90_000);
  const crew = [`Gate crew: ${plan.gateCrew}`, `River crew: ${plan.riverCrew}`, `Supply runners: ${plan.runners}`];
  const order = purpose === 'reward' && partner
    ? ['Bearicado Island Blade Finish', `Partner: ${rewards[partner].name}`, `Public receipt: ${receipt}`]
    : purpose === 'claim'
    ? ['Bearicado Island Territory Claim', `Parcel: ${plots.get(territoryId ?? '')?.name ?? 'River outpost'}`,
        `Land: ${areaOf(territoryId ?? '')} m²`, `Expedition: ${expeditionId}`, `Expedition date (UTC): ${calloutId}`]
    : purpose === 'crew'
      ? ['Bearicado Island Crew Orders', `Night (UTC): ${calloutId}`, ...crew]
      : ['Bearicado Island Defense Seal', 'Version: 1', `Callout: ${calloutId}`, `Gate crew: ${plan.gateCrew}`,
        `River crew: ${plan.riverCrew}`, `Trap crew: ${plan.trapCrew}`, `Runners: ${plan.runners}`];
  const message = [
    ...order, `Wallet: ${playerId}`, `Challenge: ${id}`,
    `Expires: ${new Date(expiresAt).toISOString()}`,
    ...(purpose ? ['This is a game record. No SOL or tokens will move.'] : []),
  ].join('\n');
  return {
    _id: id, calloutId, playerId, plan, message, createdAt: now, expiresAt, purpose, territoryId, expeditionId, partner, receipt,
    removeAfter: new Date(expiresAt + 24 * 60 * 60_000),
  };
}

export function verifySignature(challenge: Pick<Challenge, "message" | "playerId">, encoded: unknown): boolean {
  if (typeof encoded !== 'string' || encoded.length !== 88) return false;
  const signature = Buffer.from(encoded, 'base64');
  const bytes = publicKeyBytes(challenge.playerId);
  if (!bytes || signature.length !== 64 || signature.toString('base64') !== encoded) return false;
  const publicKey = createPublicKey({ key: Buffer.concat([ED25519_SPKI, bytes]), format: 'der', type: 'spki' });
  return verify(null, Buffer.from(challenge.message, 'utf8'), publicKey, signature);
}
