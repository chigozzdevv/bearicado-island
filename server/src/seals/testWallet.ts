import { generateKeyPairSync, sign } from 'node:crypto';

const alphabet = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';

export function testWallet() {
  const { publicKey, privateKey } = generateKeyPairSync('ed25519');
  const bytes = publicKey.export({ type: 'spki', format: 'der' }).subarray(-32);
  let address = '';
  let number = BigInt(`0x${bytes.toString('hex')}`);
  while (number) {
    address = alphabet[Number(number % 58n)] + address;
    number /= 58n;
  }
  for (const byte of bytes) {
    if (byte !== 0) break;
    address = `1${address}`;
  }
  return {
    bytes, address,
    sign(message: string) { return sign(null, Buffer.from(message, 'utf8'), privateKey).toString('base64'); },
  };
}
