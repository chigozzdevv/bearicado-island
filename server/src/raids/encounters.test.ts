import assert from 'node:assert/strict';
import { test } from 'node:test';
import { liveRaid, recordedRaid, selectEncounter, trainingRaid } from './encounters.ts';

test('breach depth chooses a repeatable encounter and stable seed', () => {
  assert.equal(selectEncounter(50, 49.99), 'gate');
  assert.equal(selectEncounter(50, 49), 'gate_and_river');
  const raid = liveRaid('sol-1796083200000', 50, 49);
  assert.deepEqual(liveRaid(raid.id, 50, 49), raid);
  const replay = recordedRaid(raid);
  assert.equal(replay.mode, 'historical');
  assert.equal(replay.encounter, raid.encounter);
  assert.equal(replay.seed, raid.seed);
  assert.equal(trainingRaid.mode, 'training');
  assert.equal(trainingRaid.source, 'Authored scenario');
});
