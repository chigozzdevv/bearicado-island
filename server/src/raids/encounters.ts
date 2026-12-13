import { createHash } from 'node:crypto';

export type Encounter = 'gate' | 'gate_and_river';

export interface Raid {
  id: string;
  mode: 'live' | 'historical' | 'training';
  label: string;
  encounter: Encounter;
  thresholdUsd: number;
  troughUsd: number;
  rulesVersion: 1;
  seed: number;
  source: 'CoinGecko' | 'Authored scenario';
}

export function selectEncounter(thresholdUsd: number, troughUsd: number): Encounter {
  return troughUsd <= thresholdUsd * 0.98 ? 'gate_and_river' : 'gate';
}

export function liveRaid(id: string, thresholdUsd: number, troughUsd: number): Raid {
  return {
    id, mode: 'live', label: 'Live SOL raid',
    encounter: selectEncounter(thresholdUsd, troughUsd), thresholdUsd, troughUsd,
    rulesVersion: 1, seed: createHash('sha256').update(id).digest().readUInt32BE(),
    source: 'CoinGecko',
  };
}

export function recordedRaid(raid: Raid): Raid {
  return { ...raid, id: `${raid.id}:replay`, mode: 'historical', label: 'Replay of a recorded CoinGecko raid' };
}

export const trainingRaid: Raid = {
  id: 'training-river', mode: 'training', label: 'Training raid · simulated prices',
  encounter: 'gate_and_river', thresholdUsd: 56, troughUsd: 54.7, rulesVersion: 1,
  seed: 8127, source: 'Authored scenario',
};
