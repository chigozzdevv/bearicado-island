import { createHash } from 'node:crypto';
import { HttpError } from '../errors.ts';

const BASE58 = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';
const MSOL = 'mSoLzYCxHdYgdzU16g5QSh3i5K3z3KZK7ytfqcJm7So';
const WRAPPED_SOL = 'So11111111111111111111111111111111111111112';
const routes = ['route', 'shared_accounts_route', 'exact_out_route', 'shared_accounts_exact_out_route',
  'route_with_token_ledger', 'shared_accounts_route_with_token_ledger',
  'route_v2','shared_accounts_route_v2','exact_out_route_v2','shared_accounts_exact_out_route_v2'];

function opcode(name: string): string {
  return createHash('sha256').update(`global:${name}`).digest().subarray(0, 8).toString('hex');
}

export const rewards = {
  jupiter: {
    name: 'Jupiter v6 swap', finish: 'ember', program: 'JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4',
    operations: new Set(routes.map(opcode)),
  },
  marinade: {
    name: 'Marinade liquid-staking deposit', finish: 'frost', program: 'MarBmsSgKXdrN1egZf5sqe1TMai9K1rChYNDJgjq7aD',
    operations: new Set([opcode('deposit'), opcode('deposit_stake_account')]),
  },
} as const;

export type Partner = keyof typeof rewards;

export function partnerId(value: unknown): Partner | null {
  return value === 'jupiter' || value === 'marinade' ? value : null;
}

function bytes(value: string): Buffer | null {
  if (!value || value.length > 8_192) return null;
  let digits = 0n;
  for (const char of value) {
    const digit = BASE58.indexOf(char);
    if (digit < 0) return null;
    digits = 58n * digits + BigInt(digit);
  }
  const hex = digits.toString(16);
  const prefix = value.match(/^1*/)?.[0].length ?? 0;
  return Buffer.concat([
    Buffer.alloc(prefix), digits === 0n ? Buffer.alloc(0) : Buffer.from(hex.padStart(hex.length + hex.length % 2, '0'), 'hex'),
  ]);
}

export function transactionId(value: unknown): string | null {
  return typeof value === 'string' && value.length >= 64 && value.length <= 88 && bytes(value)?.length === 64 ? value : null;
}

interface Instruction { programId: string; data?: string }
interface Balance { mint: string; owner?: string; uiTokenAmount: { amount: string } }
interface Receipt {
  transaction: { signatures: string[]; message: { accountKeys: Array<{ pubkey: string; signer: boolean }>; instructions: Instruction[] } };
  meta: {
    err: unknown; fee: number; preBalances: number[]; postBalances: number[];
    preTokenBalances?: Balance[]; postTokenBalances?: Balance[];
    innerInstructions?: Array<{ instructions: Instruction[] }>;
  } | null;
}

export function qualifies(receipt: Receipt, partner: Partner, owner: string, signature: string): boolean {
  const meta = receipt?.meta;
  const tx = receipt?.transaction;
  if (!meta || meta.err !== null || tx?.signatures[0] !== signature) return false;
  const index = tx.message.accountKeys.findIndex((key) => key.pubkey === owner && key.signer);
  if (index < 0) return false;
  const reward = rewards[partner];
  const instructions = [...tx.message.instructions, ...(meta.innerInstructions ?? []).flatMap((group) => group.instructions)];
  if (!instructions.some((item) =>
    item.programId === reward.program && typeof item.data === 'string' &&
    reward.operations.has(bytes(item.data)?.subarray(0, 8).toString('hex') ?? ''))) return false;

  const balances = new Map<string, bigint>();
  for (const [change, rows] of [[-1n, meta.preTokenBalances], [1n, meta.postTokenBalances]] as const) {
    for (const row of rows ?? []) {
      if (row.owner === owner && /^\d{1,24}$/.test(row.uiTokenAmount.amount)) {
        balances.set(row.mint, (balances.get(row.mint) ?? 0n) + change * BigInt(row.uiTokenAmount.amount));
      }
    }
  }
  if (partner === 'marinade') return (balances.get(MSOL) ?? 0n) > 0n;
  if (Number.isSafeInteger(meta.preBalances?.[index]) && Number.isSafeInteger(meta.postBalances?.[index])) {
    const lamports = meta.postBalances[index] - meta.preBalances[index] + (index === 0 ? meta.fee : 0);
    balances.set(WRAPPED_SOL, (balances.get(WRAPPED_SOL) ?? 0n) + BigInt(lamports));
  }
  return [...balances.values()].some((delta) => delta > 0n) && [...balances.values()].some((delta) => delta < 0n);
}

export async function verifyReceipt(partner: Partner, owner: string, signature: string): Promise<void> {
  const rpc = process.env.SOLANA_MAINNET_RPC?.trim() || 'https://api.mainnet-beta.solana.com';
  let receipt: Receipt | null;
  try {
    const response = await fetch(rpc, {
      method: 'POST', signal: AbortSignal.timeout(4_000),
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        jsonrpc: '2.0', id: 1, method: 'getTransaction',
        params: [signature, { encoding: 'jsonParsed', commitment: 'finalized', maxSupportedTransactionVersion: 1 }],
      }),
    });
    if (!response.ok) throw new Error('RPC request failed');
    const result = await response.json() as { error?: unknown; result: Receipt | null };
    if (result.error) throw new Error('RPC returned an error');
    receipt = result.result;
  } catch {
    throw new HttpError(503, 'Solana receipt lookup is temporarily unavailable.');
  }
  if (!receipt) throw new HttpError(409, 'The public transaction is not finalized or could not be found.');
  if (!qualifies(receipt, partner, owner, signature)) {
    throw new HttpError(422, 'This transaction does not match the selected action and wallet.');
  }
}
