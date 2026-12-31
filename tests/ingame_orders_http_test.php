<?php
// End-to-end over HTTP against dev/docker-compose.yml (php -S on :8080, migrated DB incl. 010).
declare(strict_types=1);
foreach (['Config','Domain','Database','Orders','OrderRules','StockReconciliation','BridgeTokens'] as $c) require __DIR__."/../backend/src/$c.php";
use Banklord\{Database,StockReconciliation,BridgeTokens};
$db=Database::connect(); $fail=0; $base=getenv('BANKLORD_TEST_BASE')?:'http://127.0.0.1:8080';
$ok=function(bool $c,string $m) use(&$fail){ if(!$c){$fail++; echo "FAIL: $m\n";} };
$http=function(string $method,string $url,string $token,string $body='') {
  $ctx=stream_context_create(['http'=>['method'=>$method,'ignore_errors'=>true,'content'=>$body,
    'header'=>"Authorization: Bearer $token\r\nContent-Type: text/plain; charset=utf-8\r\n"]]);
  $raw=file_get_contents($url,false,$ctx); preg_match('~ (\d{3}) ~',$http_response_header[0]??'',$m);
  return [(int)($m[1]??0), json_decode((string)$raw,true)];
};
$db->exec("INSERT INTO guilds (name,realm) VALUES ('Demo Guild','Everlook')"); $g=(int)$db->lastInsertId();
$mkUser=function(string $role) use($db,$g){ static $n=0;$n++;
  $db->prepare("INSERT INTO users (email,password_hash,display_name) VALUES (?,?,?)")->execute(["io$g-$n@x.invalid",'x',"U$n"]); $u=(int)$db->lastInsertId();
  $db->prepare("INSERT INTO guild_memberships (guild_id,user_id,role) VALUES (?,?,?)")->execute([$g,$u,$role]); return $u; };
$mkUser0=function(int $guild,string $role) use($db){ $db->prepare("INSERT INTO users (email,password_hash,display_name) VALUES (?,'x','Boss')")->execute(["boss$guild@x.invalid"]); $u=(int)$db->lastInsertId();
  $db->prepare("INSERT INTO guild_memberships (guild_id,user_id,role) VALUES (?,?,?)")->execute([$guild,$u,$role]); return $u; };
$manager=$mkUser('bank_manager'); $member=$mkUser('member');
// Stock via a confirmed scan.
$db->prepare("INSERT INTO stock_snapshots (guild_id,source,source_key,observed_at) VALUES (?,'banklord-savedvariables-v2',?,?)")->execute([$g,"window-v1-io-$g",gmdate('Y-m-d H:i:s',time()-60)]);
$sid=(int)$db->lastInsertId();
foreach ([[1,2589,'item:2589:0:0:0:0:0:0:0:0',20],[2,38938,'item:38938:0:0:0:0:0:0:0:0',3]] as [$slot,$item,$key,$qty])
  $db->prepare("INSERT INTO snapshot_source_lines (snapshot_id,tab_no,slot_no,wow_item_id,variant_key,item_link,item_name,quantity) VALUES (?,1,?,?,?,?,?,?)")->execute([$sid,$slot,$item,$key,'l',"Item $item",$qty]);
(new StockReconciliation($db))->confirm($g,$manager,$sid);
$tok=(new BridgeTokens($db))->issueMemberOrders($g,$member,'Test-PC')['token'];
$now=time(); $sv=function(array $outbox) {
  $rows=''; foreach($outbox as $o) $rows.="{[\"clientKey\"]=\"{$o[0]}\",[\"code\"]=\"{$o[1]}\",[\"character\"]=\"Testchar-Everlook\",[\"note\"]=\"\",[\"createdAt\"]={$o[2]},},";
  return "BanklordDB = {\n[\"orderOutbox\"] = {".$rows."},\n}\n"; };
$k1="ig-$now-abc123"; $code='BL1|2589,5,item:2589:0:0:0:0:0:0:0:0|38938,1,item:38938:0:0:0:0:0:0:0:0';
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/status",$tok);
$ok($st===200 && ($r['scope']??'')==='member.orders' && ($r['capabilities']??[])===['order_sync'],"status probe ($st)");
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$sv([[$k1,$code,$now],["ig-$now-zzz999",'BL1|99999,1,item:99999:0:0:0:0:0:0:0:0',$now]]));
$oid=$r['ingame_orders'][$k1]['order_id']??null;
$ok($st===200 && is_int($oid),"order created ($st) ".json_encode($r['ingame_orders']??$r));
$ok(($r['ingame_orders']["ig-$now-zzz999"]['error']??'')==='UNKNOWN_ITEM','unknown item rejected');
$ok(!isset($r['import']),'member token never stages scans');
$ok(($r['ingame_state']['orders'][0]['status']??'')==='submitted' && count($r['ingame_state']['orders'][0]['lines']??[])===2,'state shows order');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$sv([[$k1,$code,$now]]));
$ok(($r['ingame_orders'][$k1]['order_id']??0)===$oid,'re-upload is idempotent');
$c=$db->prepare('SELECT COUNT(*) FROM orders WHERE guild_id=? AND user_id=?');$c->execute([$g,$member]);
$ok((int)$c->fetchColumn()===1,'exactly one order stored');
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/state",$tok);
$ok($st===200 && ($r['ingame_state']['orders'][0]['id']??0)===$oid,'state endpoint');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,"BanklordDB = {[\"orderOutbox\"]={{[\"clientKey\"]=\"bad\"}}}");
$ok($st===200 && isset($r['ingame_orders']['_file']['error']),'malformed outbox reported, nothing created');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$sv([["ig-$now-broken",'BL1|kaputt',$now],[$k1,$code,$now]]));
$ok($st===200 && ($r['ingame_state']['outbox']["ig-$now-broken"]['error']??'')==='OUTBOX_ROW_INVALID' && ($r['ingame_orders'][$k1]['order_id']??0)===$oid,'one broken order gets an answer and does not hold back the others');
$ctx=stream_context_create(['http'=>['method'=>'POST','ignore_errors'=>true,'header'=>"Authorization: Bearer $tok\r\nContent-Type: application/json\r\n",
  'content'=>json_encode(['device'=>'DEMO-PC','companion'=>'0.5.0','addon'=>'0.6.1','updater'=>'0.9.5','x'=>'<script>'])]]);
$hb=json_decode((string)file_get_contents("$base/api/v1/bridge/guilds/$g/heartbeat",false,$ctx),true);
$row=$db->query("SELECT device,addon_version,updater_version FROM device_heartbeats WHERE guild_id=$g")->fetch();
$ok(($hb['ok']??false)===true && $row && $row['device']==='DEMO-PC' && $row['addon_version']==='0.6.1' && $row['updater_version']==='0.9.5','heartbeat stored');
// Bank manager in game: sees open orders with recipient, delivers and rejects by mail outbox.
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/state",$tok);
$ok(!array_key_exists('manage',$r['ingame_state']??[]) && !array_key_exists('history',$r['ingame_state']??[]) && !array_key_exists('activity',$r['ingame_state']??[]),'members get no manager view, history or log');
$c=$db->prepare("SELECT COUNT(*) FROM characters WHERE guild_id=? AND user_id=? AND name='Testchar' AND realm='Everlook'");$c->execute([$g,$member]);
$ok((int)$c->fetchColumn()===1,'in-game character linked to the account');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$sv([["ig-$now-second",'BL1|2589,2,item:2589:0:0:0:0:0:0:0:0',$now]]));
$oid2=$r['ingame_orders']["ig-$now-second"]['order_id']??0;
$mtok=(new BridgeTokens($db))->issueMemberOrders($g,$manager,'Bank-PC')['token'];
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/state",$mtok);
$m=$r['ingame_state']['manage']??[];
$ok(count($m)===2 && $m[0]['id']===$oid && $m[0]['recipient']==='Testchar-Everlook' && $m[0]['lines'][0]['qty']===5,'manager sees open orders '.json_encode($m));
$mv="BanklordDB = {[\"manageOutbox\"]={{[\"key\"]=\"ma-$now-aaaaaa\",[\"order\"]=$oid,[\"action\"]=\"deliver\"},{[\"key\"]=\"ma-$now-bbbbbb\",[\"order\"]=$oid2,[\"action\"]=\"reject\"}}}";
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$mtok,$mv);
$res=$r['ingame_state']['manage_results']??[];
$ok(($res["ma-$now-aaaaaa"]['status']??'')==='fulfilled' && ($res["ma-$now-bbbbbb"]['status']??'')==='rejected','deliver + reject '.json_encode($res));
$ok(($r['ingame_state']['manage']??null)===[],'no open orders left');
$h=$r['ingame_state']['history']??[];$okh=false;$okr=false;
foreach ($h as $x) { if ($x['id']===$oid && $x['status']==='fulfilled' && str_contains($x['summary'],'5×')) $okh=true; if ($x['id']===$oid2 && $x['status']==='rejected') $okr=true; }
$ok($okh && $okr,'manager gets the order history in game '.json_encode($h));
$acts=array_column($r['ingame_state']['activity']??[],'action');
$ok(in_array('order_deliver',$acts,true) && in_array('order_create',$acts,true),'manager gets the activity log in game '.json_encode($acts));
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$mtok,$mv);
$ok(($r['ingame_state']['manage_results']["ma-$now-aaaaaa"]['status']??'')==='fulfilled','deliver is idempotent');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,"BanklordDB = {[\"manageOutbox\"]={{[\"key\"]=\"ma-$now-cccccc\",[\"order\"]=$oid2,[\"action\"]=\"deliver\"}}}");
$ok(isset($r['ingame_state']['manage_results']["ma-$now-cccccc"]['error']),'members cannot deliver');
// Several guilds per PC: rows tagged for another guild wait; characters from game data get linked.
$tagged="BanklordDB = {[\"orderOutbox\"]={{[\"clientKey\"]=\"ig-$now-other1\",[\"code\"]=\"BL1|2589,1,item:2589:0:0:0:0:0:0:0:0\",[\"character\"]=\"Alt-Everlook\",[\"note\"]=\"\",[\"createdAt\"]=$now,[\"guild\"]=\"Andere Gilde\",[\"guildRealm\"]=\"Everlook\"}},"
  ."[\"characters\"]={[\"Mainchar-Everlook\"]={[\"guild\"]=\"Demo Guild\",[\"guildRealm\"]=\"Everlook\"},[\"Fremd-Everlook\"]={[\"guild\"]=\"Andere Gilde\",[\"guildRealm\"]=\"Everlook\"}}}";
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$tagged);
$ok(!isset($r['ingame_orders']["ig-$now-other1"]),'order tagged for another guild is left for that guild');
$ok(($r['ingame_state']['guild']['name']??'')==='Demo Guild','state names its guild');
$c=$db->prepare("SELECT GROUP_CONCAT(name ORDER BY name) FROM characters WHERE guild_id=? AND user_id=?");$c->execute([$g,$member]);
$ok($c->fetchColumn()==='Mainchar,Testchar','only characters of this guild are linked');
// Order accepted in game for a guild mate without Companion: managers only, never linked to their account.
$via=fn($k)=>"BanklordDB = {[\"orderOutbox\"]={{[\"clientKey\"]=\"ig-$now-$k\",[\"code\"]=\"BL1|2589,1,item:2589:0:0:0:0:0:0:0:0\",[\"character\"]=\"Gastchar-Everlook\",[\"note\"]=\"\",[\"createdAt\"]=$now,[\"via\"]=true}}}";
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$via('via001'));
$ok(($r['ingame_orders']["ig-$now-via001"]['error']??'')==='FORBIDDEN','members cannot order for others '.json_encode($r['ingame_orders']??null));
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$mtok,$via('via002'));
$vo=$r['ingame_orders']["ig-$now-via002"]['order_id']??0;
$ok($vo>0 && $db->query("SELECT recipient FROM orders WHERE id=$vo")->fetchColumn()==='Gastchar-Everlook','manager order goes to the member');
$ok((int)$db->query("SELECT COUNT(*) FROM characters WHERE guild_id=$g AND name='Gastchar'")->fetchColumn()===0,'character not linked to the manager');
$db->exec("UPDATE orders SET status='cancelled' WHERE id=$vo");
// Website order: recipient character is mandatory and must be the member's own.
$db->prepare("INSERT INTO users (email,password_hash,display_name) VALUES (?,?,'Web')")->execute(["web$g@x.invalid",password_hash('test-password-123',PASSWORD_DEFAULT)]);$web=(int)$db->lastInsertId();
$db->prepare("INSERT INTO guild_memberships (guild_id,user_id,role) VALUES (?,?,'member')")->execute([$g,$web]);
$jar='';$csrf='';
$s=function(string $method,string $path,?array $body=null,array $extra=[]) use(&$jar,&$csrf,$base){
  $h="Content-Type: application/json\r\n".($jar?"Cookie: $jar\r\n":'').($csrf?"X-CSRF-Token: $csrf\r\n":'').implode('',array_map(fn($k,$v)=>"$k: $v\r\n",array_keys($extra),$extra));
  $raw=file_get_contents($base.'/api/v1'.$path,false,stream_context_create(['http'=>['method'=>$method,'ignore_errors'=>true,'header'=>$h,'content'=>$body===null?'':json_encode($body)]]));
  foreach($http_response_header as $line) if(preg_match('/^Set-Cookie: ([^;]+)/i',$line,$m)) $jar=$m[1];
  preg_match('~ (\d{3}) ~',$http_response_header[0],$m);$j=json_decode((string)$raw,true);if(isset($j['csrf']))$csrf=$j['csrf'];return [(int)$m[1],$j];};
$s('GET','/session');$s('POST','/login',['email'=>"web$g@x.invalid",'password'=>'test-password-123']);
$stock=(int)$db->query("SELECT gs.id FROM guild_stock gs JOIN items i ON i.id=gs.item_id WHERE gs.guild_id=$g AND i.wow_item_id=2589")->fetchColumn();
$foreign=(int)$db->query("SELECT id FROM characters WHERE guild_id=$g AND name='Testchar'")->fetchColumn();
[$st,$r]=$s('POST',"/guilds/$g/orders",['lines'=>[['stock_id'=>$stock,'quantity'=>1]],'note'=>''],['Idempotency-Key'=>"web-$now-order1"]);
$ok($st===422 && ($r['error']??'')==='CHARACTER_REQUIRED','web order without character rejected');
[$st,$r]=$s('POST',"/guilds/$g/orders",['lines'=>[['stock_id'=>$stock,'quantity'=>1]],'note'=>'','character_id'=>$foreign],['Idempotency-Key'=>"web-$now-order2"]);
$ok($st===422,'another member\'s character rejected');
$db->prepare("INSERT INTO characters (guild_id,user_id,name,realm) VALUES (?,?,'Webchar','Everlook')")->execute([$g,$web]);$own=(int)$db->lastInsertId();
[$st,$r]=$s('POST',"/guilds/$g/orders",['lines'=>[['stock_id'=>$stock,'quantity'=>1]],'note'=>'','character_id'=>$own],['Idempotency-Key'=>"web-$now-order3"]);
$rc=$db->prepare('SELECT recipient FROM orders WHERE id=?');$rc->execute([$r['id']??0]);
$ok($st===200 && $rc->fetchColumn()==='Webchar-Everlook','web order stores chosen recipient');
// Joining by in-game confirmation: manager vouches, companion proves its key, welcome link sets the account.
$kp=sodium_crypto_sign_keypair();$pk=bin2hex(sodium_crypto_sign_publickey($kp));$sk=sodium_crypto_sign_secretkey($kp);
$claimFile=function(string $key,string $char,string $guildName) use($now){return "BanklordDB = {[\"claims\"]={[\"$key\"]={[\"character\"]=\"$char\",[\"guild\"]=\"$guildName\",[\"guildRealm\"]=\"Everlook\",[\"seen\"]=$now}}}";};
$json=function(string $method,string $path,?array $body=null) use($base){
  $raw=file_get_contents($base.'/api/v1'.$path,false,stream_context_create(['http'=>['method'=>$method,'ignore_errors'=>true,'header'=>"Content-Type: application/json\r\n",'content'=>$body===null?'':json_encode($body)]]));
  preg_match('~ (\d{3}) ~',$http_response_header[0],$m);return [(int)$m[1],json_decode((string)$raw,true)];};
[$st,$r]=$json('GET',"/claims/challenge?key=$pk");
$ok($st===200 && $r['nonce']===null,'unknown key has no claim yet');
$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,$claimFile($pk,'Neuling-Everlook','Demo Guild'));
[$st,$r]=$json('GET',"/claims/challenge?key=$pk");
$ok($r['nonce']===null,'a plain member cannot vouch');
$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$mtok,$claimFile($pk,'Neuling-Everlook','Andere Gilde'));
[$st,$r]=$json('GET',"/claims/challenge?key=$pk");
$ok($r['nonce']===null,'claims for another guild are ignored');
$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$mtok,$claimFile($pk,'Neuling-Everlook','Demo Guild'));
[$st,$r]=$json('GET',"/claims/challenge?key=$pk");$nonce=$r['nonce']??'';
$ok(is_string($nonce) && strlen($nonce)===64 && ($r['guilds'][0]['guild_id']??0)===$g,'manager vouch recorded '.json_encode($r));
$origin=preg_replace('~/+$~','',$base);
$bad=bin2hex(sodium_crypto_sign_detached("banklord-claim|https://evil.example|$nonce",$sk));
[$st,$r]=$json('POST','/claims/redeem',['key'=>$pk,'signature'=>$bad]);
$ok(($r['error']??'')==='CLAIM_SIGNATURE_INVALID','signature for another site rejected');
[$st,$r]=$json('GET',"/claims/challenge?key=$pk");$nonce=$r['nonce'];
$sig=bin2hex(sodium_crypto_sign_detached("banklord-claim|$origin|$nonce",$sk));
[$st,$r]=$json('POST','/claims/redeem',['key'=>$pk,'signature'=>$sig]);
$grant=$r['grants'][0]??[];
$ok($st===200 && str_starts_with($grant['token']??'','bl1_') && str_contains((string)($grant['welcome']??''),'#welcome='),'redeem grants token and welcome link '.json_encode($r));
[$st,$r]=$json('POST','/claims/redeem',['key'=>$pk,'signature'=>$sig]);
$ok(($r['error']??'')==='CLAIM_SIGNATURE_INVALID','nonce cannot be replayed');
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/status",$grant['token']);
$ok($st===200 && ($r['scope']??'')==='member.orders','granted token works');
$welcome=substr((string)$grant['welcome'],strpos((string)$grant['welcome'],'=')+1);
$jar='';$csrf='';$s('GET','/session');
[$st,$r]=$s('POST','/claims/complete',['welcome'=>$welcome,'email'=>"neu$g@example.org",'password'=>'short','display_name'=>'Neuling']);
$ok(($r['error']??'')==='WEAK_PASSWORD','weak password rejected');
[$st,$r]=$s('POST','/claims/complete',['welcome'=>$welcome,'email'=>"neu$g@example.org",'password'=>'a-long-test-password','display_name'=>'Neuling']);
$ok($st===200 && is_int($r['user_id']??null),'registration completed');
[$st,$r]=$s('POST','/claims/complete',['welcome'=>$welcome,'email'=>"neu2$g@example.org",'password'=>'a-long-test-password','display_name'=>'X']);
$ok(($r['error']??'')==='WELCOME_INVALID','welcome link works only once');
$jar='';$csrf='';$s('GET','/session');[$st]=$s('POST','/login',['email'=>"neu$g@example.org",'password'=>'a-long-test-password']);
$ok($st===200,'new member logs in with own password');
$v=$db->prepare("SELECT verification_status FROM characters WHERE guild_id=? AND name='Neuling'");$v->execute([$g]);
$ok($v->fetchColumn()==='verified','character confirmed in game is verified');
// Scans of a bank manager connected by in-game unlock (personal token) are staged and reconciled automatically.
$lua=function($v) use(&$lua){ if(is_array($v)){$o='{';foreach($v as $k=>$x)$o.=(is_int($k)?"[$k]":'["'.$k.'"]').'='.$lua($x).',';return $o.'}';}
  if(is_bool($v))return $v?'true':'false'; if(is_int($v))return (string)$v; return '"'.addcslashes((string)$v,"\"\\").'"'; };
$scanFile=function(int $count) use($lua){ $t=time(); $key='item:2589:0:0:0:0:0:0:0:0';
  $scan=['formatVersion'=>2,'source'=>'mop-classic-guildbank','guild'=>'Demo Guild','realm'=>'Everlook','mode'=>'all','quality'=>'unverified',
   'serverConfirmed'=>false,'capturedAt'=>$t-5,'scanStartedAt'=>$t-20,'totalTabs'=>1,'eligibleTabs'=>1,'scannedTabs'=>1,'skippedTabs'=>0,'failedTabs'=>0,
   'tabs'=>[1=>['tab'=>1,'tabName'=>'Eins','status'=>'captured','quality'=>'unverified','expectedSlots'=>98,'capturedAt'=>$t-10,
     'items'=>[['slot'=>1,'itemID'=>2589,'count'=>$count,'itemKey'=>$key,'itemLink'=>'|cffffffff|H'.$key.'|h[Leinenstoff]|h|r']]]],
   'errors'=>[],'occupiedSlots'=>1,'totalItemCount'=>$count,'items'=>[['itemKey'=>$key,'count'=>$count]]];
  return "BanklordDB = ".$lua(['schemaVersion'=>2,'fullScans'=>[1=>$scan]])."\n"; };
$mgr2=$mkUser('bank_manager'); $m2tok=(new BridgeTokens($db))->issueMemberOrders($g,$mgr2,'Bank-PC-2')['token'];
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/status",$m2tok);
$ok(in_array('scan_stage',$r['capabilities']??[],true),'manager personal token reports scan capability');
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$scanFile(17));
$ok(in_array($st,[200,201],true) && ($r['auto_reconcile']['status']??'')==='reconciled',"manager scan applied without any setup ($st) ".json_encode($r['auto_reconcile']??$r));
$same=$scanFile(16);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$same);
$ok(($r['auto_reconcile']['status']??'')==='reconciled','manager scan reconciled automatically: '.json_encode($r['auto_reconcile']??$r));
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$same);
$ok(($r['auto_reconcile']['status']??'')==='already_reconciled','same scan again is not booked twice: '.json_encode($r['auto_reconcile']??$r));
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,"BanklordDB = {[\"schemaVersion\"]=2,}\n");
$ok($st===200 && isset($r['scan_skipped']) && !isset($r['import']),'upload without scan still succeeds');
// Scan held back by the safety check (large drop): the order still reaches the bank manager.
$g2=$g; $db->exec("INSERT INTO guilds (name,realm) VALUES ('Demo Guild','Everlook')"); $g=(int)$db->lastInsertId();
$boss=$mkUser0($g,'bank_manager'); $btok=(new BridgeTokens($db))->issueMemberOrders($g,$boss,'Bank-PC-3')['token'];
$lvl=fn(string $file,int $level)=>str_replace('item:2589:0:0:0:0:0:0:0:0','item:2589::::::::'.$level.':::::',$file);
$ord=fn(string $file,string $key,int $level)=>preg_replace('/^BanklordDB = \{/','BanklordDB = {["orderOutbox"]={{["clientKey"]="'.$key.'",["code"]="BL1|2589,1,item:2589::::::::'.$level.':::::",["character"]="Main-Everlook",["note"]="",["createdAt"]='.$now.'}},',$file);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$btok,$ord("BanklordDB = {}\n","ig-$now-noscan",60));
$ok(($r['ingame_orders']["ig-$now-noscan"]['error']??'')==='UNKNOWN_ITEM','no scan at all: item unknown '.json_encode($r));
$db->exec("INSERT INTO items (wow_flavor,wow_item_id,variant_key,name) VALUES ('mop_classic',4306,'item:4306','Seidenstoff') ON DUPLICATE KEY UPDATE id=LAST_INSERT_ID(id)");
$db->prepare("INSERT INTO guild_stock (guild_id,item_id,physical_qty,confidence,observed_at) VALUES (?,?,500,'verified',UTC_TIMESTAMP()-INTERVAL 1 DAY)")->execute([$g,(int)$db->lastInsertId()]);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$btok,$ord($lvl($scanFile(9),1),"ig-$now-noscan",60));
$oidP=$r['ingame_orders']["ig-$now-noscan"]['order_id']??0;
$ok($oidP>0 && ($r['auto_reconcile']['reason']??'')==='AUTO_SCAN_LARGE_DECREASE' && in_array($oidP,array_column($r['ingame_state']['manage']??[],'id'),true),'order accepted although the scan is not released, and by a character of another level '.json_encode($r));
$q=$db->prepare('SELECT COUNT(*),SUM(gs.physical_qty) FROM guild_stock gs JOIN items i ON i.id=gs.item_id WHERE gs.guild_id=? AND i.wow_item_id=2589');$q->execute([$g]);
$ok($q->fetch(PDO::FETCH_NUM)==[1,0],'stock stays untouched until the scan is released');
$sid=(int)$r['import']['id'];(new StockReconciliation($db))->confirm($g,$boss,$sid);$q->execute([$g]);
$ok($q->fetch(PDO::FETCH_NUM)==[1,9],'released scan fills the same stock row');
$db->prepare('UPDATE guild_stock SET reserved_qty=4 WHERE guild_id=? AND physical_qty>=4')->execute([$g]);
$db->prepare("UPDATE stock_snapshots SET observed_at=observed_at-INTERVAL 60 SECOND WHERE guild_id=?")->execute([$g]);
$db->prepare("UPDATE guild_stock SET observed_at=observed_at-INTERVAL 60 SECOND WHERE guild_id=?")->execute([$g]);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$btok,$ord($lvl($scanFile(8),70),"ig-$now-noscan",60));
$ok(($r['ingame_orders']["ig-$now-noscan"]['order_id']??0)===$oidP,'sent again: same order');
$ok(($r['auto_reconcile']['status']??'')==='reconciled','next scan applied automatically '.json_encode($r['auto_reconcile']??$r));$q->execute([$g]);
$ok($q->fetch(PDO::FETCH_NUM)==[1,8],'scan of another character updates the reserved item instead of blocking');
$id=fn($k)=>StockReconciliation::itemIdentity($k);
$ok($id('item:5::::::::1:::::')===$id('item:5:0:0:0:0:0:0:77:60:71') && $id('item:5:9:::::::1')!==$id('item:5::::::::1') && $id('item:5::::::-12:7:1')!==$id('item:5::::::-12:8:1'),'level and serial ignored, enchantment and suffix kept');
$g=$g2;
// A refused scan never holds back the orders in the same file.
$withOrder=fn(string $file,string $key)=>preg_replace('/^BanklordDB = \{/','BanklordDB = {["orderOutbox"]={{["clientKey"]="'.$key.'",["code"]="BL1|2589,1,item:2589:0:0:0:0:0:0:0:0",["character"]="Main-Everlook",["note"]="",["createdAt"]='.$now.'}},',$file);
$old=str_replace([(string)(time()-5),(string)(time()-20),(string)(time()-10)],[(string)(time()-86405),(string)(time()-86420),(string)(time()-86410)],$scanFile(3));
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$withOrder($old,"ig-$now-oldsca"));
$ok($st===200 && ($r['scan_skipped']??'')==='SCAN_SUPERSEDED' && is_int($r['ingame_orders']["ig-$now-oldsca"]['order_id']??null),"older scan of a second account skipped, order kept ($st) ".json_encode($r));
$q=$db->prepare("INSERT INTO audit_events (guild_id,actor_user_id,action,entity_type,entity_id) VALUES (?,?,'scan.staged','stock_snapshot',1)");
for ($i=0;$i<120;$i++) $q->execute([$g,$manager]);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$withOrder($scanFile(19),"ig-$now-quota1"));
$ok($st===200 && ($r['scan_skipped']??'')==='IMPORT_QUOTA_REACHED' && is_int($r['ingame_orders']["ig-$now-quota1"]['order_id']??null),"daily scan limit does not block orders ($st) ".json_encode($r));
$ok(in_array($r['ingame_orders']["ig-$now-quota1"]['order_id']??0,array_column($r['ingame_state']['manage']??[],'id'),true),'the bank manager sees the order at once');
$db->prepare("UPDATE guild_memberships SET role='member' WHERE guild_id=? AND user_id=?")->execute([$g,$mgr2]);
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$m2tok,$scanFile(1));
$ok($st===200 && !isset($r['import']),'demoted manager scan ignored');
// A file from another WoW version (e.g. Retail) never reaches this guild.
[$st,$r]=$http('POST',"$base/api/v1/bridge/guilds/$g/imports",$tok,"BanklordDB = {\n[\"gameFlavor\"] = \"retail\",\n}");
$ok($st===409 && ($r['error']??'')==='GAME_VERSION_MISMATCH','file of another game version refused');
$db->prepare("UPDATE guild_memberships SET status='disabled' WHERE guild_id=? AND user_id=?")->execute([$g,$member]);
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/$g/state",$tok);
$ok($st===401,'disabled member token rejected');
[$st,$r]=$http('GET',"$base/api/v1/bridge/guilds/".($g+1000)."/state",$tok);
$ok($st===401,'token bound to its guild');
echo $fail?"FAILED ($fail)\n":"PASS: in-game orders over HTTP\n"; exit($fail?1:0);
