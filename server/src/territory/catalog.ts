import { readFileSync } from 'node:fs';

interface Plot {
  name: string;
  bounds: [number, number, number, number];
  waves: number[];
  parent: string;
  requiresThaw: boolean;
}

const data = JSON.parse(readFileSync(new URL('../../../game/world/territories.json', import.meta.url), 'utf8')) as Record<string, Plot>;

const winter = JSON.parse(readFileSync(new URL('../../../game/world/winter_routes.json', import.meta.url), 'utf8')) as Record<string, Plot>;
export const plots = new Map(Object.entries({ ...data, ...winter }));
export const river = 'river';

export function plotId(input: unknown): string | null {
  return typeof input === 'string' && Object.hasOwn(data, input) ? input : null;
}

export function areaOf(id: string): number {
  const plot = plots.get(id);
  return plot ? plot.bounds[2] * plot.bounds[3] : 0;
}

export function claimKey(id: string, owner: string): string {
  return `claim:${id === river ? 'east-landing' : id}:${owner}`;
}

export function killsAt(id: string): number {
  return plots.get(id)?.waves?.reduce((total, bears) => total + bears, 0) ?? 0;
}
