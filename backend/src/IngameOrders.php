<?php
declare(strict_types=1);
namespace Banklord;
use PDO;

/**
 * In-game orders: the addon queues the cart in BanklordDB.orderOutbox, the
 * companion uploads the SavedVariables file with the uploader's personal bridge
 * token. Orders are created for the TOKEN OWNER through Orders::create (same
 * rights, idempotency and audit as the website). The character name in the
 * file is informational only and never grants identity.
 */
final class IngameOrders {
    public const MAX_OUTBOX=10;
    private const STATE_ORDERS=20;
    private const STATE_LINES=12;

    public function __construct(private readonly PDO $db) {}

    /** @return list<array{client_key:string,code:string,character:string,note:string}> */
    public static function extract(string $savedVars): array {
        $data=(new SavedVariablesParser($savedVars))->parse();
        $rows=$data['orderOutbox']??[];
        if (!is_array($rows)) throw new \InvalidArgumentException('OUTBOX_INVALID');
        if (count($rows)>self::MAX_OUTBOX) throw new \InvalidArgumentException('OUTBOX_LIMIT');
        $out=[];
        foreach ($rows as $row) {
            $out[]=self::row($row);
        }
        return $out;
    }

    /** One outbox row, checked. */
    private static function row(mixed $row): array {
        if (!is_array($row)) throw new \InvalidArgumentException('OUTBOX_ROW_INVALID');
        $key=$row['clientKey']??null;$code=$row['code']??null;$char=$row['character']??'';$note=$row['note']??'';$at=$row['createdAt']??null;
        if (!is_string($key) || !preg_match('/^ig-[0-9]{6,12}-[a-z0-9]{6}$/D',$key)
          || !is_string($code) || !PeerRelay::validCode($code)
          || !is_string($char) || strlen($char)>80 || preg_match('/[|\x00-\x1f\x7f]/',$char)
          || !is_string($note) || strlen($note)>200 || preg_match('/[|\x00-\x1f\x7f]/',$note)
          || !is_int($at) || $at<time()-30*86400 || $at>time()+86400
          || (isset($row['urgent']) && !is_bool($row['urgent'])) || (isset($row['via']) && !is_bool($row['via']))) throw new \InvalidArgumentException('OUTBOX_ROW_INVALID');
        return ['client_key'=>$key,'code'=>$code,'character'=>$char,'note'=>$note,'guild'=>self::tag($row),'urgent'=>($row['urgent']??false)===true,'via'=>($row['via']??false)===true];
    }
    /** Readable rows of an outbox with errors, plus an answer for each broken row of this guild. */
    private static function salvage(string $savedVars, ?array $record): array {
        try { $rows=(new SavedVariablesParser($savedVars))->parse()['orderOutbox']??[]; } catch (\Throwable) { return [[],[]]; }
        $good=[];$bad=[];
        foreach (is_array($rows)?array_slice($rows,0,self::MAX_OUTBOX):[] as $row) {
            try { $good[]=self::row($row); }
            catch (\InvalidArgumentException) {
                $key=is_array($row)?($row['clientKey']??null):null;
                if (is_string($key) && preg_match('/^ig-[0-9]{6,12}-[a-z0-9]{6}$/D',$key) && self::forGuild(self::tag($row),$record)) $bad[$key]=['error'=>'OUTBOX_ROW_INVALID'];
            }
        }
        return [$good,$bad];
    }

    /** Guild tag of an outbox row: [name, realm] or null for untagged rows. */
    private static function tag(array $row): ?array {
        $g=$row['guild']??null;$r=$row['guildRealm']??'';
        if (!is_string($g) || $g==='' || strlen($g)>80 || !is_string($r) || strlen($r)>100) return null;
        return [$g,$r];
    }
    private static function norm(string $s): string { return mb_strtolower(str_replace([' ',"'",'-'],'',$s)); }
    /** True when a row belongs to this guild; rows for another guild wait for that guild's connection. */
    public static function forGuild(?array $tag, ?array $record): bool {
        if ($tag===null || $record===null) return true;
        // WoW Forever has no realms: the guild name alone identifies the guild.
        $anyRealm=$tag[1]==='' || ($record['wow_flavor']??'')==='forever';
        return self::norm($tag[0])===self::norm((string)$record['name']) && ($anyRealm || self::norm($tag[1])===self::norm((string)$record['realm']));
    }

    /** Characters seen in game (BanklordDB.characters) that are in this guild get linked to the uploader. */
    public function syncCharacters(int $guild, int $user, string $savedVars, array $record): int {
        try { $data=(new SavedVariablesParser($savedVars))->parse(); } catch (\Throwable $e) { return 0; }
        $chars=$data['characters']??[];
        if (!is_array($chars)) return 0;
        $n=0;
        foreach (array_slice($chars,0,40,true) as $key=>$row) {
            if (!is_string($key) || !is_array($row) || strlen($key)>120) continue;
            if (!self::forGuild(self::tag($row)??['',''],$record)) continue;
            $this->rememberCharacter($guild,$user,$key);$n++;
        }
        return $n;
    }

    /** @return array<string,array{order_id?:int,error?:string}> keyed by client key */
    public function processOutbox(int $guild, int $user, string $savedVars, ?array $record=null): array {
        $bad=[];
        try { $entries=self::extract($savedVars); }
        catch (\InvalidArgumentException $e) {
            // One unreadable row must not hold back the others, and the player gets an answer.
            [$entries,$bad]=self::salvage($savedVars,$record);
            $bad=['_file'=>['error'=>$e->getMessage()]]+$bad;
        }
        $entries=array_values(array_filter($entries,fn($e)=>self::forGuild($e['guild'],$record)));
        $orders=new Orders($this->db);$results=$bad;
        $known=$this->db->prepare('SELECT id FROM orders WHERE guild_id=? AND user_id=? AND client_key=?');
        $role=$this->db->prepare("SELECT role FROM guild_memberships WHERE guild_id=? AND user_id=? AND status='active'");
        $role->execute([$guild,$user]);$manager=in_array($role->fetchColumn(),['admin','officer','bank_manager'],true);
        foreach ($entries as $entry) {
            // Accepted in game for a guild mate without Companion: managers only, and
            // that character is never linked to the manager's account.
            if ($entry['via'] && !$manager) {$results[$entry['client_key']]=['error'=>'FORBIDDEN'];continue;}
            // Already created: same answer, whatever the stock looks like by now.
            $known->execute([$guild,$user,$entry['client_key']]);$id=$known->fetchColumn();
            if ($id!==false) {$results[$entry['client_key']]=['order_id'=>(int)$id];continue;}
            $lines=[];$missing=null;
            foreach (explode('|',substr($entry['code'],4)) as $part) {
                [$itemId,$qty,$variant]=explode(',',$part,3);
                try { $stock=$this->stockFor($guild,(int)$itemId,$variant); }
                catch (DomainError $e) {$missing=$e->getMessage();break;}
                if ($stock===null) {$missing='UNKNOWN_ITEM';break;}
                $lines[]=['stock_id'=>$stock,'quantity'=>(int)$qty];
            }
            if ($missing!==null) {$results[$entry['client_key']]=['error'=>$missing];continue;}
            $note='Ingame'.($entry['character']!==''?' ('.$entry['character'].')':'').($entry['note']!==''?': '.$entry['note']:'');
            try {
                $id=$orders->create($guild,$user,$entry['client_key'],$lines,mb_substr($note,0,500),$entry['urgent']);
                $results[$entry['client_key']]=['order_id'=>$id];
                if ($entry['character']!=='') {
                    $this->db->prepare('UPDATE orders SET recipient=? WHERE id=? AND recipient IS NULL')->execute([$entry['character'],$id]);
                    if (!$entry['via']) $this->rememberCharacter($guild,$user,$entry['character']);
                }
            } catch (DomainError $e) {
                $results[$entry['client_key']]=['error'=>$e->getMessage()];
            }
        }
        return $results;
    }

    /**
     * Stock row for an ordered item. An item that is only in an uploaded scan nobody
     * has released yet gets an empty row: the order arrives and the bank manager
     * decides, while the stock itself still changes only through a released scan.
     */
    private function stockFor(int $guild, int $itemId, string $variant): ?int {
        $identity=StockReconciliation::itemIdentity($variant);
        $find=function() use ($guild,$itemId,$variant,$identity): ?int {
            $s=$this->db->prepare('SELECT gs.id,i.variant_key,CAST(gs.physical_qty AS SIGNED)-CAST(gs.reserved_qty AS SIGNED)-CAST(gs.viewonly_qty AS SIGNED) AS free
                FROM guild_stock gs JOIN items i ON i.id=gs.item_id WHERE gs.guild_id=? AND i.wow_item_id=? ORDER BY gs.id');
            $s->execute([$guild,$itemId]);$best=null;$rank=null;
            foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $row) {
                if (StockReconciliation::itemIdentity((string)$row['variant_key'])!==$identity) continue;
                $r=[max(0,(int)$row['free']),$row['variant_key']===$variant?1:0];
                if ($rank===null || $r>$rank) {$best=(int)$row['id'];$rank=$r;}
            }
            return $best;
        };
        if (($id=$find())!==null) return $id;
        $s=$this->db->prepare('SELECT l.snapshot_id,l.variant_key,l.item_name,l.tab_no FROM snapshot_source_lines l JOIN stock_snapshots s ON s.id=l.snapshot_id
            WHERE s.guild_id=? AND l.wow_item_id=? ORDER BY s.id DESC,l.tab_no,l.slot_no');
        $s->execute([$guild,$itemId]);
        $view=(new OrderRules($this->db))->get($guild)['viewonly_tabs'];$scan=null;$line=null;$hidden=false;
        foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $row) {
            if (StockReconciliation::itemIdentity((string)$row['variant_key'])!==$identity) continue;
            if ($scan!==null && $scan!==(int)$row['snapshot_id']) break;
            $scan=(int)$row['snapshot_id'];
            if (in_array((int)$row['tab_no'],$view,true)) $hidden=true; else {$line=$row;break;}
        }
        if ($line===null) {
            if ($hidden) throw new DomainError('VIEW_ONLY_STOCK');
            return null;
        }
        $this->db->beginTransaction();
        try {
            // Same lock as the scan release, so both never create the row at once.
            $g=$this->db->prepare('SELECT wow_flavor FROM guilds WHERE id=? FOR UPDATE');$g->execute([$guild]);$flavor=$g->fetchColumn();
            $id=$find();
            if ($id===null) {
                $this->db->prepare('INSERT INTO items (wow_flavor,wow_item_id,variant_key,name) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE id=LAST_INSERT_ID(id)')
                    ->execute([$flavor,$itemId,$line['variant_key'],$line['item_name']]);
                $this->db->prepare("INSERT INTO guild_stock (guild_id,item_id,confidence) VALUES (?,?,'unknown')")->execute([$guild,(int)$this->db->lastInsertId()]);
                $id=(int)$this->db->lastInsertId();
            }
            $this->db->commit();return $id;
        } catch (\Throwable $e) {if ($this->db->inTransaction()) $this->db->rollBack();throw $e;}
    }

    /** Links an in-game character ("Name-Realm") to the uploading account once. */
    public function rememberCharacter(int $guild, int $user, string $character): void {
        [$name,$realm]=array_pad(explode('-',$character,2),2,'');
        if (!Community::characterAllowed($name) || mb_strlen($realm)<2 || mb_strlen($realm)>100) return;
        Community::upgradeName($this->db,$guild,$name,$realm,$user);
        $this->db->prepare("INSERT IGNORE INTO characters (guild_id,user_id,name,realm) VALUES (?,?,?,?)")->execute([$guild,$user,$name,$realm]);
    }

    /** @return list<array{key:string,order:int,action:string}> */
    public static function extractManage(string $savedVars): array {
        $data=(new SavedVariablesParser($savedVars))->parse();
        $rows=$data['manageOutbox']??[];
        if (!is_array($rows) || count($rows)>60) throw new \InvalidArgumentException('MANAGE_OUTBOX_INVALID');
        $out=[];
        foreach ($rows as $row) {
            $key=$row['key']??null;$order=$row['order']??null;$action=$row['action']??null;
            if (!is_string($key) || !preg_match('/^ma-[0-9]{6,12}-[a-z0-9]{6}$/D',$key) || !is_int($order) || $order<1
              || !in_array($action,['deliver','reject','cancel','approve'],true)) throw new \InvalidArgumentException('MANAGE_ROW_INVALID');
            // Partial delivery: only the listed items and amounts were mailed.
            $only=null;
            if (isset($row['lines'])) {
                if ($action!=='deliver' || !is_array($row['lines']) || !$row['lines'] || count($row['lines'])>12) throw new \InvalidArgumentException('MANAGE_ROW_INVALID');
                $only=[];
                foreach ($row['lines'] as $l) {
                    $item=is_array($l)?($l['itemId']??null):null;$qty=is_array($l)?($l['qty']??null):null;
                    if (!is_int($item) || $item<1 || !is_int($qty) || $qty<1 || $qty>1000000) throw new \InvalidArgumentException('MANAGE_ROW_INVALID');
                    $only[$item]=($only[$item]??0)+$qty;
                }
            }
            $out[]=['key'=>$key,'order'=>$order,'action'=>$action,'lines'=>$only,'guild'=>self::tag($row)];
        }
        return $out;
    }

    /** Bank manager actions queued in game (mail sent, order rejected). */
    public function processManage(int $guild, int $user, string $savedVars, ?array $record=null): array {
        try { $rows=self::extractManage($savedVars); }
        catch (\InvalidArgumentException $e) { return []; }
        $rows=array_filter($rows,fn($r)=>self::forGuild($r['guild'],$record));
        $orders=new Orders($this->db);$results=[];
        foreach ($rows as $r) {
            try {
                $status=match ($r['action']) {
                    'deliver'=>$orders->deliver($guild,$user,$r['order'],$r['key'],$r['lines']),
                    'reject'=>$orders->reject($guild,$user,$r['order']),
                    // Members cancel their own orders; Orders::cancel checks ownership or manager role.
                    'cancel'=>$orders->cancel($guild,$user,$r['order']),
                    'approve'=>$orders->approve($guild,$user,$r['order']),
                };
                $results[$r['key']]=['status'=>$status];
            } catch (DomainError $e) { $results[$r['key']]=['error'=>$e->getMessage()]; }
        }
        return $results;
    }

    /** Open orders of the guild for bank managers (null for other roles). */
    public function manageView(int $guild, int $user): ?array {
        $r=$this->db->prepare("SELECT role FROM guild_memberships WHERE guild_id=? AND user_id=? AND status='active'");
        $r->execute([$guild,$user]);$role=$r->fetchColumn();
        if (!in_array($role,['officer','bank_manager','admin'],true)) return null;
        $canApprove=in_array($role,['officer','admin'],true);
        $s=$this->db->prepare("SELECT o.id,o.status,o.needs_approval,o.priority,UNIX_TIMESTAMP(o.created_at) AS created,u.display_name AS requester,
            COALESCE(o.recipient,(SELECT CONCAT(c.name,'-',c.realm) FROM characters c WHERE c.guild_id=o.guild_id AND c.user_id=o.user_id AND c.verification_status<>'revoked' ORDER BY c.verification_status='verified' DESC,c.id LIMIT 1),'') AS recipient
            FROM orders o JOIN users u ON u.id=o.user_id
            WHERE o.guild_id=? AND o.status IN ('submitted','reserved','partial','partially_fulfilled') ORDER BY o.priority DESC,o.id LIMIT 40");
        $s->execute([$guild]);
        $l=$this->db->prepare("SELECT i.wow_item_id,i.name,ol.requested_qty,ol.approved_qty,ol.fulfilled_qty,ol.decision
            FROM order_lines ol JOIN guild_stock gs ON gs.id=ol.stock_id JOIN items i ON i.id=gs.item_id WHERE ol.order_id=? ORDER BY ol.id LIMIT 12");
        $out=[];
        foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $o) {
            $l->execute([(int)$o['id']]);$lines=[];
            foreach ($l->fetchAll(PDO::FETCH_ASSOC) as $line) {
                if ($line['decision']==='rejected') continue;
                $want=$line['decision']==='approved'?(int)$line['approved_qty']:(int)$line['requested_qty'];
                $open=$want-(int)$line['fulfilled_qty'];
                if ($open>0) $lines[]=['item_id'=>(int)$line['wow_item_id'],'name'=>mb_substr((string)$line['name'],0,80),'qty'=>$open];
            }
            // approval: 0 none, 1 waits for an officer, 2 waits and you may release it.
            if ($lines) $out[]=['id'=>(int)$o['id'],'status'=>(string)$o['status'],'created_at'=>(int)$o['created'],
                'approval'=>(int)$o['needs_approval']===1?($canApprove?2:1):0,'urgent'=>(int)$o['priority']===1,
                'requester'=>mb_substr((string)$o['requester'],0,60),'recipient'=>mb_substr((string)$o['recipient'],0,80),'lines'=>$lines];
        }
        return $out;
    }

    /** Last orders of the whole guild (any status) for the in-game order history. */
    public function historyView(int $guild): array {
        $s=$this->db->prepare("SELECT o.id,o.status,o.priority,UNIX_TIMESTAMP(o.created_at) AS created,UNIX_TIMESTAMP(o.updated_at) AS updated,
            u.display_name AS requester,COALESCE(o.recipient,'') AS recipient
            FROM orders o JOIN users u ON u.id=o.user_id WHERE o.guild_id=? ORDER BY o.id DESC LIMIT 40");
        $s->execute([$guild]);
        $l=$this->db->prepare('SELECT i.name,ol.requested_qty,ol.fulfilled_qty FROM order_lines ol JOIN guild_stock gs ON gs.id=ol.stock_id
            JOIN items i ON i.id=gs.item_id WHERE ol.order_id=? ORDER BY ol.id LIMIT 12');
        $out=[];
        foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $o) {
            $l->execute([(int)$o['id']]);$parts=[];$req=0;$ful=0;
            foreach ($l->fetchAll(PDO::FETCH_ASSOC) as $line) {
                $req+=(int)$line['requested_qty'];$ful+=(int)$line['fulfilled_qty'];
                $parts[]=(int)$line['requested_qty'].'× '.(string)$line['name'];
            }
            $out[]=['id'=>(int)$o['id'],'status'=>(string)$o['status'],'created_at'=>(int)$o['created'],'updated_at'=>(int)$o['updated'],
                'requester'=>mb_substr((string)$o['requester'],0,60),'recipient'=>mb_substr((string)$o['recipient'],0,80),
                'urgent'=>(int)$o['priority']===1,'requested'=>$req,'fulfilled'=>$ful,'summary'=>mb_substr(implode(', ',$parts),0,160)];
        }
        return $out;
    }

    /** Guild activity log (same events as the website's "Protokoll"), newest first. */
    public function activityView(int $guild): array {
        $s=$this->db->prepare("SELECT a.action,a.entity_id,UNIX_TIMESTAMP(a.created_at) AS at,a.details_json,u.display_name AS actor,ou.display_name AS owner
            FROM audit_events a LEFT JOIN users u ON u.id=a.actor_user_id
            LEFT JOIN orders o ON a.entity_type='order' AND o.id=a.entity_id AND o.guild_id=a.guild_id LEFT JOIN users ou ON ou.id=o.user_id
            WHERE a.guild_id=? ORDER BY a.id DESC LIMIT 60");
        $s->execute([$guild]);$out=[];
        foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $e) {
            $d=json_decode((string)($e['details_json']??''),true);
            $out[]=['action'=>substr(preg_replace('/[^a-z_]/','_',strtolower((string)$e['action'])),0,40),'entity_id'=>(int)$e['entity_id'],'at'=>(int)$e['at'],
                'actor'=>mb_substr((string)($e['actor']??''),0,60),'owner'=>mb_substr((string)($e['owner']??''),0,60),
                'changed'=>is_array($d) && is_int($d['changed_stocks']??null)?$d['changed_stocks']:-1];
        }
        return $out;
    }

    /** Compact own-order view written into the addon by the companion. */
    /** Restock shortfalls (target stock rules) for the in-game shopping list. */
    public function restockView(int $guild): array {
        $q=$this->db->prepare("SELECT i.wow_item_id,i.name,r.minimum_qty,r.target_qty,s.physical_qty,s.reserved_qty
            FROM guild_restock_rules r JOIN guild_stock s ON s.id=r.stock_id AND s.guild_id=r.guild_id JOIN items i ON i.id=s.item_id
            WHERE r.guild_id=? ORDER BY i.name LIMIT 200");
        $q->execute([$guild]);$out=[];
        foreach ($q->fetchAll(PDO::FETCH_ASSOC) as $r) {
            $have=max(0,(int)$r['physical_qty']-(int)$r['reserved_qty']);
            if ($have>=(int)$r['minimum_qty']) continue;
            $missing=(int)$r['target_qty']-$have;
            if ($missing>0) $out[]=['item_id'=>(int)$r['wow_item_id'],'name'=>mb_substr((string)$r['name'],0,80),'have'=>$have,'target'=>(int)$r['target_qty'],'missing'=>$missing];
            if (count($out)>=60) break;
        }
        return $out;
    }

    public function state(int $guild, int $user, array $outboxResults=[], array $manageResults=[]): array {
        $rulesObj=new OrderRules($this->db);
        $rulesObj->expire($guild);
        $rules=$rulesObj->get($guild);
        $s=$this->db->prepare('SELECT id,client_key,status,UNIX_TIMESTAMP(created_at) AS created FROM orders
            WHERE guild_id=? AND user_id=? ORDER BY id DESC LIMIT '.self::STATE_ORDERS);
        $s->execute([$guild,$user]);$orders=$s->fetchAll(PDO::FETCH_ASSOC);
        $l=$this->db->prepare('SELECT i.wow_item_id,i.name,ol.requested_qty,ol.approved_qty,ol.fulfilled_qty,ol.decision
            FROM order_lines ol JOIN guild_stock gs ON gs.id=ol.stock_id JOIN items i ON i.id=gs.item_id
            WHERE ol.order_id=? ORDER BY ol.id LIMIT '.self::STATE_LINES);
        $out=[];
        foreach ($orders as $o) {
            $l->execute([(int)$o['id']]);$lines=[];
            foreach ($l->fetchAll(PDO::FETCH_ASSOC) as $line) $lines[]=[
                'item_id'=>(int)$line['wow_item_id'],'name'=>mb_substr((string)$line['name'],0,80),
                'requested'=>(int)$line['requested_qty'],'approved'=>(int)$line['approved_qty'],
                'fulfilled'=>(int)$line['fulfilled_qty'],'decision'=>(string)$line['decision']];
            $out[]=['id'=>(int)$o['id'],'client_key'=>(string)$o['client_key'],'status'=>(string)$o['status'],
                'created_at'=>(int)$o['created'],'lines'=>$lines];
        }
        $outbox=[];
        foreach ($outboxResults as $key=>$r) if ($key!=='_file') $outbox[$key]=$r;
        $g=$this->db->prepare('SELECT name,realm FROM guilds WHERE id=?');$g->execute([$guild]);$gr=$g->fetch(PDO::FETCH_ASSOC)?:['name'=>'','realm'=>''];
        $state=['generated_at'=>time(),'guild'=>['name'=>(string)$gr['name'],'realm'=>(string)$gr['realm']],'orders'=>$out,'outbox'=>(object)$outbox,'manage_results'=>(object)$manageResults];
        $roleQ=$this->db->prepare("SELECT role FROM guild_memberships WHERE guild_id=? AND user_id=? AND status='active'");
        $roleQ->execute([$guild,$user]);$limit=OrderRules::limitFor($rules,(string)$roleQ->fetchColumn());
        $state['rules']=['viewonly_tabs'=>$rules['viewonly_tabs'],'expiry_days'=>$rules['expiry_days'],
            'weekly_limit'=>$limit,'weekly_used'=>$limit>0?$rulesObj->weeklyUsed($guild,$user):0];
        $manage=$this->manageView($guild,$user);
        if ($manage!==null) {
            $state['manage']=$manage;$state['restock']=$this->restockView($guild);
            $state['history']=$this->historyView($guild);$state['activity']=$this->activityView($guild);
        }
        return $state;
    }
}
