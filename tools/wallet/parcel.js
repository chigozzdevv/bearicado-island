import { PublicKey, SystemProgram, Transaction } from '@solana/web3.js'
import {
  AuthorityType, ExtensionType, TOKEN_2022_PROGRAM_ID as programId,
  TYPE_SIZE, LENGTH_SIZE, getMintLen, getAssociatedTokenAddressSync, getAccountLen,
  createInitializeNonTransferableMintInstruction, createInitializeMetadataPointerInstruction,
  createInitializeMint2Instruction, createAssociatedTokenAccountIdempotentInstruction,
  createMintToCheckedInstruction, createSetAuthorityInstruction, getMint, getAccount,
  getNonTransferable, getTokenMetadata,
} from '@solana/spl-token'
import { createInitializeInstruction, createUpdateAuthorityInstruction, pack } from '@solana/spl-token-metadata'

export const ISSUER = '5ro9YZ9gdA2c1NLuth1SzD3hTXiVB3Fxn1g4mPpon9hv'

export async function identify(owner, parcel, issuer = ISSUER) {
  const base = new PublicKey(issuer)
  const source = Buffer.concat([Buffer.from('bearicado-v2-' + parcel.id + ':'),owner.toBuffer()])
  const seed = Buffer.from(await crypto.subtle.digest('SHA-256',source)).toString('hex').slice(0,32)
  const mint = await PublicKey.createWithSeed(base, seed, programId)
  const account = getAssociatedTokenAddressSync(mint, owner, false, programId)
  const name = 'Bearicado · ' + parcel.name + ' · ' + parcel.area + ' m²'
  return { owner, base, seed, mint, account, name }
}

export async function prepare(connection, deed) {
  const { owner, seed, mint, account, name } = deed
  const metadata = {
    updateAuthority: owner, mint, name, symbol: 'BEARLAND', uri: '', additionalMetadata: [],
  }
  const space = getMintLen([ExtensionType.NonTransferable, ExtensionType.MetadataPointer])
  const fullSize = space + TYPE_SIZE + LENGTH_SIZE + pack(metadata).length
  const accountSize = getAccountLen([ExtensionType.ImmutableOwner, ExtensionType.NonTransferableAccount])
  const [lamports, tokenRent, block] = await Promise.all([
    connection.getMinimumBalanceForRentExemption(fullSize),
    connection.getMinimumBalanceForRentExemption(accountSize),
    connection.getLatestBlockhash('confirmed'),
  ])
  const transaction = new Transaction({ feePayer: owner, ...block }).add(
    SystemProgram.createAccountWithSeed({
      fromPubkey: owner, basePubkey: deed.base, seed, newAccountPubkey: mint, lamports, space, programId,
    }),
    createInitializeNonTransferableMintInstruction(mint, programId),
    createInitializeMetadataPointerInstruction(mint, null, mint, programId),
    createInitializeMint2Instruction(mint, 0, owner, null, programId),
    createInitializeInstruction({ ...metadata, programId, metadata: mint, mintAuthority: owner }),
    createUpdateAuthorityInstruction({ programId, metadata: mint, oldAuthority: owner, newAuthority: null }),
    createAssociatedTokenAccountIdempotentInstruction(owner, account, owner, mint, programId),
    createMintToCheckedInstruction(mint, account, owner, 1, 0, [], programId),
    createSetAuthorityInstruction(mint, owner, AuthorityType.MintTokens, null, [], programId),
  )
  const fee = await connection.getFeeForMessage(transaction.compileMessage(), 'confirmed')
  if (fee.value == null) throw new Error('The approval expired. Try again.')
  return { transaction, cost: lamports + tokenRent + fee.value, block }
}

export async function verify(connection, deed) {
  const { owner, mint, account, name } = deed
  const [asset, balance, metadata] = await Promise.all([
    getMint(connection, mint, 'finalized', programId),
    getAccount(connection, account, 'finalized', programId),
    getTokenMetadata(connection, mint, 'finalized', programId),
  ])
  if (asset.mintAuthority || asset.freezeAuthority || asset.decimals !== 0 || asset.supply !== 1n ||
      !getNonTransferable(asset) || !balance.owner.equals(owner) || !balance.mint.equals(mint) ||
      balance.amount !== 1n || metadata?.name !== name || metadata.updateAuthority) {
    throw new Error('The existing territory record could not be verified.')
  }
}
