extends SceneTree
const Receipt := preload("res://story/provisions/receipt.gd")
const Quote := preload("res://story/provisions/quotes.gd")
const Desk := preload("res://story/provisions/desk.gd")
const SIGNATURE := "53aTmC5f7Q1wZsPvADW5nBFujcbGmQ1CgAxVpr3kCQAE5QnBCJrzME9zcQBVLuGnoAhF2cU2bvSW1L95rE2JZKEP"
var failed := 0

func check(ok: bool, message: String) -> void:
	if ok: print("PASS ",message)
	else:
		printerr("FAIL ",message)
		failed += 1

func balance(index: int,mint: String,amount: String,owner := "crew") -> Dictionary:
	return {"accountIndex":index,"owner":owner,"mint":mint,"uiTokenAmount":{"amount":amount}}

func spl(kind: String,options: Dictionary) -> Dictionary:
	return {"programId":Receipt.TOKEN,"parsed":{"type":kind,"info":options}}

func transaction() -> Dictionary:
	return {"slot":2345,"transaction":{"signatures":[SIGNATURE],"message":{
		"accountKeys":[{"pubkey":"crew","signer":true},{"pubkey":"walletSol","signer":false},{"pubkey":"walletUsdc","signer":false}],
		"instructions":[{"programId":Receipt.AMM,"data":"5uWT3ejfHphsyZgjiBHyK6P"}]}},
		"meta":{"err":null,"preTokenBalances":[balance(1,Quote.SOL,"9000000"),balance(2,Quote.USDC,"611")],
		"postTokenBalances":[balance(1,Quote.SOL,"4000000"),balance(2,Quote.USDC,"270611")],
		"innerInstructions":[{"index":0,"instructions":[
		spl("transfer",{"source":"walletSol","destination":"dexSource","amount":"5000000"}),
		spl("transferChecked",{"source":"dexUsdc","destination":"walletUsdc","mint":Quote.USDC,"tokenAmount":{"amount":"270000"}})]}]}}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--live" in OS.get_cmdline_user_args():
		var desk := Desk.new()
		root.add_child(desk)
		desk.open("Jupiter")
		desk.address.text = "https://explorer.solana.com/tx/"+SIGNATURE
		desk._lookup()
		var until := Time.get_ticks_msec()+12000
		while is_instance_valid(desk._request) and Time.get_ticks_msec()<until: await process_frame
		check(desk.detail.text.contains("Finalized in slot 480163679") and desk.detail.text.contains("1147.975831 USDC"),"Actual public mainnet receipt read inside the Godot dialog")
		desk.queue_free()
		await process_frame
		quit(failed)
		return
	var tx := transaction()
	check(Receipt.verify({"meta":null},SIGNATURE,"Jupiter").is_empty(),"Missing node metadata produces an unverified receipt")
	check(Desk._units(20_000_000_000,9)=="20" and Desk._units(2,6)=="0.000002","Token units retain precision without padded zeros")
	var proof := Receipt.verify(tx,SIGNATURE,"Raydium")
	check(proof.get("lamports")==5000000 and proof.get("micros")==270000,"Same-signer Raydium SOL out and USDC in match the swap group")
	check(Receipt.verify(tx,SIGNATURE,"Jupiter").is_empty(),"Route must match the exchange selected at the freight counter")
	check(Receipt.verify(tx,"different","Raydium").is_empty(),"RPC must return the exact public transaction requested")
	tx.meta.err={"InstructionError":[0,"Rejected"]}
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"Failed transaction is never verified")
	tx=transaction()
	tx.transaction.message.instructions[0].data="2dqV1tFDmGuHzXEFEj6f72o"
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"Non-swap instruction on a real DEX program is rejected")
	tx=transaction()
	tx.meta.innerInstructions[0].instructions.pop_front()
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"Fees, rent and independent balance changes cannot prove a routed SOL debit")
	tx=transaction()
	tx.meta.postTokenBalances[1]=balance(2,Quote.USDC,"270700")
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"An unrelated transfer prevents exact output reconciliation")
	tx=transaction()
	tx.meta.preTokenBalances[1]=balance(2,Quote.USDC,"611","another")
	tx.meta.postTokenBalances[1]=balance(2,Quote.USDC,"270611","another")
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"Input and output must belong to the same transaction signer")
	tx=transaction()
	tx.meta.preTokenBalances.pop_front()
	tx.meta.postTokenBalances.pop_front()
	tx.transaction.message.instructions.push_front(spl("initializeAccount3",{"owner":"crew","mint":Quote.SOL,"account":"walletSol"}))
	tx.meta.innerInstructions[0].index=1
	check(Receipt.verify(tx,SIGNATURE,"Raydium").get("lamports")==5000000,"Canonical SPL initialization identifies temporary wrapped native SOL")
	tx.transaction.message.instructions[0].programId="Unrecognized"
	check(Receipt.verify(tx,SIGNATURE,"Raydium").is_empty(),"An instruction impersonating SPL cannot establish account ownership")
	check(Receipt.signature_from_link("https://solscan.io/tx/"+SIGNATURE)==SIGNATURE,"Accept valid public explorer transaction links")
	check(Receipt.signature_from_link(SIGNATURE)=="" and Receipt.signature_from_link("https://solscan.io/tx/"+SIGNATURE+"?cluster=devnet")=="","Reject raw secrets, malformed inputs and non-mainnet explorer links")
	quit(failed)
