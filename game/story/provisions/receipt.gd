extends RefCounted
## Recognize a narrow class of finalized SOL->USDC swap receipts. No balances or keys are requested.
const Quote := preload("res://story/provisions/quotes.gd")
const RPC := "https://api.mainnet.solana.com"
const TOKEN := "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"
const JUP := "JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4"
const AMM := "675kPX9MHTjS2zt1qfr1NYHuzeLXfQM9H24wFSUt1Mp8"
const CPMM := "CPMMoo8L3F4NbTegBCKVNunggL7H1ZpdTHKxQB5qKP1C"
const CLMM := "CAMMCzo5YL8w4VFF8KVHrK22GGUsp5VTaW7grrKgrWqK"
const ALPHABET := "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
# Anchor instruction discriminators for swap entrypoints, excluding LP deposits and withdrawals.
const TAGS := {
	JUP:["e517cb977ae3ad2a","bb64facc31c4af14","c1209b3341d69c81","d19853937cfed8e9",
		"d033ef977b2bed5c","9d8ab85215f4f324","b0d169a89a7d453e","3560e5cad8bbfa18",
		"96564774a75d0e68","e6798f50779f6aaa"],
	CPMM:["8fbe5adac41e33de","37d96256a34ab4ad"],
	CLMM:["f8c69e91e17587c8","2b04ed0b1ac91e62"]
}

static func _bytes(value: String) -> PackedByteArray:
	var little := PackedByteArray()
	var leading := 0
	for character in value:
		var carry := ALPHABET.find(character)
		if carry < 0: return PackedByteArray()
		if carry == 0 and little.is_empty():
			leading += 1
			continue
		for j in little.size():
			carry += int(little[j])*58
			little[j] = carry & 255
			carry >>= 8
		while carry:
			little.append(carry & 255)
			carry >>= 8
	little.resize(little.size()+leading)
	little.reverse()
	return little

static func signature_from_link(input: String) -> String:
	var link := input.strip_edges()
	for prefix: String in ["https://explorer.solana.com/tx/","https://solscan.io/tx/"]:
		if link.begins_with(prefix):
			var sig := link.trim_prefix(prefix)
			if sig.ends_with("?cluster=mainnet-beta"): sig = sig.trim_suffix("?cluster=mainnet-beta")
			if sig.length() >= 64 and sig.length() <= 88 and _bytes(sig).size() == 64:
				return sig
	return ""

static func _route(ix: Dictionary) -> String:
	var id: String = ix.get("programId","")
	if id != AMM and not TAGS.has(id): return ""
	var data: String = ix.get("data","")
	if data.is_empty() or data.length()>1700: return ""
	var decoded := _bytes(data)
	if id == AMM:
		if decoded.size() == 17 and decoded[0] in [9,11]: return "Raydium"
	elif decoded.size()>=8 and decoded.slice(0,8).hex_encode() in TAGS[id]:
		return "Jupiter" if id==JUP else "Raydium"
	return ""

static func _quantity(raw: Variant) -> int:
	if not raw is String or raw.is_empty() or raw.length()>18 or not raw.is_valid_int(): return -1
	var n := int(raw)
	return n if n >= 0 else -1

static func _remember(book: Dictionary, address: String, owner: String, mint: String) -> bool:
	if address.is_empty() or owner.is_empty() or mint.is_empty(): return false
	var item := {"owner":owner,"mint":mint}
	if book.has(address) and book[address]!=item: return false
	book[address]=item
	return true

static func verify(tx: Dictionary, signature: String, provider: String) -> Dictionary:
	if not tx.get("meta") is Dictionary or not tx.get("transaction") is Dictionary or provider not in ["Jupiter","Raydium"]: return {}
	var meta: Dictionary = tx.meta
	var transaction: Dictionary = tx.transaction
	if not transaction.get("message") is Dictionary or not transaction.get("signatures") is Array: return {}
	var message: Dictionary = transaction.message
	var sigs: Array = transaction.signatures
	if sigs.is_empty() or sigs[0]!=signature or not meta.has("err") or meta.err!=null or int(tx.get("slot",0))<=0: return {}
	if not message.get("accountKeys") is Array or not message.get("instructions") is Array: return {}
	var keys: Array = message.accountKeys
	var outer: Array = message.instructions
	var inner: Variant = meta.get("innerInstructions")
	if not inner is Array or not meta.get("preTokenBalances") is Array or not meta.get("postTokenBalances") is Array: return {}
	var signers := {}
	for key in keys:
		if not key is Dictionary: return {}
		if key.get("signer")==true: signers[key.get("pubkey","")] = true
	var accounts := {}
	var gains := {}
	for before: bool in [true,false]:
		for b in (meta.preTokenBalances if before else meta.postTokenBalances):
			if not b is Dictionary or not b.get("uiTokenAmount") is Dictionary: return {}
			var idx := int(b.get("accountIndex",-1))
			if idx<0 or idx>=keys.size(): return {}
			var mint: String = b.get("mint","")
			var owner: String = b.get("owner","")
			if mint not in [Quote.USDC,Quote.SOL]: continue
			if not _remember(accounts,keys[idx].get("pubkey",""),owner,mint): return {}
			if mint==Quote.USDC and signers.has(owner):
				var n := _quantity(b.get("uiTokenAmount",{}).get("amount",null))
				if n<0: return {}
				gains[owner] = int(gains.get(owner,0)) + (-n if before else n)
	var groups := {}
	for group in inner:
		if not group is Dictionary: return {}
		var idx := int(group.get("index",-1))
		if idx<0 or idx>=outer.size() or groups.has(idx) or not group.get("instructions") is Array: return {}
		groups[idx]=group.instructions
	# Canonical SPL init instructions prove the mint and explicit owner of transient native accounts.
	# A close, network fee or rent-only change cannot supply evidence of a swap.
	for idx in outer.size():
		var sequence: Array = [outer[idx]]
		sequence.append_array(groups.get(idx,[]))
		for ix in sequence:
			if not ix is Dictionary: return {}
			if ix.get("programId")!=TOKEN: continue
			var op: Dictionary = ix.get("parsed",{})
			var info: Dictionary = op.get("info",{})
			if op.get("type")=="setAuthority": return {}
			if op.get("type") in ["initializeAccount","initializeAccount2","initializeAccount3"]:
				if info.get("mint") in [Quote.USDC,Quote.SOL]:
					if not _remember(accounts,info.get("account",""),info.get("owner",""),info.mint): return {}
	var found := {}
	for idx in outer.size():
		if _route(outer[idx])!=provider: continue
		var flows := {}
		for ix in groups.get(idx,[]):
			if ix.get("programId")!=TOKEN: continue
			var op: Dictionary=ix.get("parsed",{})
			if op.get("type") not in ["transfer","transferChecked"]: continue
			var info: Dictionary=op.get("info",{})
			var n := _quantity(info.get("amount",info.get("tokenAmount",{}).get("amount",null)))
			if n<=0: continue
			for sending: bool in [true,false]:
				var account: Dictionary = accounts.get(info.get("source" if sending else "destination",""),{})
				if account.is_empty() or not signers.has(account.owner): continue
				if info.has("mint") and info.mint!=account.mint: return {}
				if not flows.has(account.owner): flows[account.owner]={Quote.SOL:0,Quote.USDC:0}
				var balance: Dictionary=flows[account.owner]
				balance[account.mint] = int(balance[account.mint])+(-n if sending else n)
		for owner: String in flows:
			var out := -int(flows[owner][Quote.SOL])
			var received := int(flows[owner][Quote.USDC])
			if out<=0 or received<=0 or received!=int(gains.get(owner,0)): continue
			if not found.is_empty(): return {}
			found={"lamports":out,"micros":received,"slot":int(tx.slot),"provider":provider}
	return found
