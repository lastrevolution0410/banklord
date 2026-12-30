<?php
declare(strict_types=1);
namespace Banklord;
use PDO;

/**
 * Wanted board: what members (or the bank) are looking for and who farms it.
 * Purely an agreement between players; it never changes stock or orders.
 */
final class Wanted
{
    public const DAYS=30;
    private const MAX_OPEN=20;
    private const MANAGERS=['bank_manager','officer','admin'];

    public function __construct(private readonly PDO $db) {}

    private function role(int $guild,int $user): string
    {
        $s=$this->db->prepare("SELECT role FROM guild_memberships WHERE guild_id=? AND user_id=? AND status='active'");
        $s->execute([$guild,$user]);$r=$s->fetchColumn();
        if ($r===false) throw new DomainError('FORBIDDEN');
        return (string)$r;
    }

    private static function clean(string $s,int $max): string
    {
        return mb_substr(trim((string)preg_replace('/[|\x00-\x1f\x7f]+/',' ',mb_scrub($s))),0,$max);
    }

    private static function quantity(mixed $q): int
    {
        if (!is_int($q) || $q<1 || $q>100000) throw new DomainError('INVALID_QUANTITY');
        return $q;
    }

    /** @template T @param callable():T $fn @return T */
    private function tx(callable $fn): mixed
    {
        if ($this->db->inTransaction()) return $fn();
        $this->db->beginTransaction();
        try { $r=$fn();$this->db->commit();return $r; }
        catch (\Throwable $e) { if ($this->db->inTransaction()) $this->db->rollBack();throw $e; }
    }

    /** Item id and name from a typed name or a pasted Wowhead link. @return array{0:?int,1:string} */
    public function resolveItem(int $guild,string $text,?int $itemId=null): array
    {
        $name=self::clean($text,120);$link=false;
        if (preg_match('~[/?&]item=([1-9][0-9]{0,8})(?:/([a-z0-9-]{2,100}))?~i',$text,$m)) {
            $itemId=(int)$m[1];$link=true;$name=isset($m[2])?self::clean(ucwords(str_replace('-',' ',$m[2])),120):'';
        }
        if ($itemId!==null && ($itemId<1 || $itemId>4294967295)) $itemId=null;
        // A typed name stays as typed; only a link (English) or a bare id is looked up.
        if ($itemId!==null && ($link || $name==='')) {
            $s=$this->db->prepare('SELECT i.name FROM items i JOIN guilds g ON g.wow_flavor=i.wow_flavor WHERE g.id=? AND i.wow_item_id=? ORDER BY i.id LIMIT 1');
            $s->execute([$guild,$itemId]);$known=$s->fetchColumn();
            if ($known!==false && (string)$known!=='') $name=self::clean((string)$known,120);
        } elseif ($itemId===null && $name!=='') {
            $s=$this->db->prepare('SELECT i.wow_item_id FROM items i JOIN guilds g ON g.wow_flavor=i.wow_flavor WHERE g.id=? AND i.name=? ORDER BY i.id LIMIT 1');
            $s->execute([$guild,$name]);$id=$s->fetchColumn();
            if ($id!==false) $itemId=(int)$id;
        }
        if (mb_strlen($name)<2) throw new DomainError('INVALID_WANTED_ITEM');
        return [$itemId,$name];
    }

    public function create(int $guild,int $user,string $item,mixed $quantity,string $note='',bool $forBank=false,?int $itemId=null): int
    {
        $role=$this->role($guild,$user);
        if ($forBank && !in_array($role,self::MANAGERS,true)) throw new DomainError('FORBIDDEN');
        $quantity=self::quantity($quantity);$note=self::clean($note,200);
        [$itemId,$name]=$this->resolveItem($guild,$item,$itemId);
        $this->expire($guild);
        return $this->tx(function() use ($guild,$user,$itemId,$name,$quantity,$note,$forBank) {
            // One row per person serialises parallel requests for the limit below.
            $this->db->prepare('SELECT user_id FROM guild_memberships WHERE guild_id=? AND user_id=? FOR UPDATE')->execute([$guild,$user]);
            if ($forBank) {
                // The bank asks once per item: a second click only updates the amount.
                $s=$this->db->prepare("SELECT id FROM guild_wanted WHERE guild_id=? AND for_bank=1 AND status='open' AND name=? AND wow_item_id<=>? LIMIT 1 FOR UPDATE");
                $s->execute([$guild,$name,$itemId]);$old=$s->fetchColumn();
                if ($old!==false) {
                    $sum=$this->db->prepare('SELECT COALESCE(SUM(quantity),0) FROM guild_wanted_claims WHERE wanted_id=?');$sum->execute([$old]);
                    $this->db->prepare('UPDATE guild_wanted SET quantity=?,expires_at=UTC_TIMESTAMP()+INTERVAL '.self::DAYS.' DAY WHERE id=?')->execute([max($quantity,(int)$sum->fetchColumn()),$old]);
                    return (int)$old;
                }
            }
            $c=$this->db->prepare("SELECT COUNT(*) FROM guild_wanted WHERE guild_id=? AND user_id=? AND status='open' AND for_bank=?");$c->execute([$guild,$user,$forBank?1:0]);
            if ((int)$c->fetchColumn()>=($forBank?100:self::MAX_OPEN)) throw new DomainError('WANTED_LIMIT');
            $this->db->prepare('INSERT INTO guild_wanted (guild_id,user_id,wow_item_id,name,quantity,note,for_bank,expires_at) VALUES (?,?,?,?,?,?,?,UTC_TIMESTAMP()+INTERVAL '.self::DAYS.' DAY)')
                ->execute([$guild,$user,$itemId,$name,$quantity,$note,$forBank?1:0]);
            $id=(int)$this->db->lastInsertId();
            Discord::queue($this->db,$guild,'wanted','🔎 '.($forBank?'Die Gildenbank':$this->name($user)).' sucht '.$quantity.'× '.$name.($note!==''?' – '.$note:'').'. Wer kann farmen?');
            return $id;
        });
    }

    private function name(int $user): string
    {
        $s=$this->db->prepare('SELECT display_name FROM users WHERE id=?');$s->execute([$user]);return (string)$s->fetchColumn();
    }

    private function lock(int $guild,int $id): array
    {
        $s=$this->db->prepare('SELECT * FROM guild_wanted WHERE guild_id=? AND id=? FOR UPDATE');$s->execute([$guild,$id]);
        $w=$s->fetch(PDO::FETCH_ASSOC);
        if (!$w) throw new DomainError('WANTED_NOT_FOUND');
        return $w;
    }

    private function notify(array $w,string $kind,int $actor): void
    {
        if ((int)$w['user_id']===$actor) return;
        $s=$this->db->prepare("INSERT INTO notifications (guild_id,user_id,kind,wanted_id) SELECT guild_id,user_id,?,? FROM guild_memberships WHERE guild_id=? AND user_id=? AND status='active'");
        $s->execute([$kind,$w['id'],$w['guild_id'],$w['user_id']]);
    }

    /** Sets the caller's share. 0 gives it back; what was handed in already stays. */
    public function claim(int $guild,int $user,int $id,mixed $quantity): void
    {
        $this->role($guild,$user);
        if (!is_int($quantity) || $quantity<0 || $quantity>100000) throw new DomainError('INVALID_QUANTITY');
        $this->tx(function() use ($guild,$user,$id,$quantity) {
            $w=$this->lock($guild,$id);
            if ($w['status']!=='open') throw new DomainError('WANTED_CLOSED');
            if ((int)$w['user_id']===$user && !(int)$w['for_bank']) throw new DomainError('WANTED_OWN');
            $s=$this->db->prepare('SELECT user_id,quantity,delivered_qty FROM guild_wanted_claims WHERE wanted_id=?');$s->execute([$id]);
            $others=0;$mine=null;
            foreach ($s->fetchAll(PDO::FETCH_ASSOC) as $c) if ((int)$c['user_id']===$user) $mine=$c; else $others+=(int)$c['quantity'];
            $free=max(0,(int)$w['quantity']-$others);
            if ($quantity>0 && $free===0) throw new DomainError('WANTED_TAKEN');
            $new=max(min($quantity,$free),(int)($mine['delivered_qty']??0));
            if ($new===0) { $this->db->prepare('DELETE FROM guild_wanted_claims WHERE wanted_id=? AND user_id=?')->execute([$id,$user]);return; }
            $this->db->prepare('INSERT INTO guild_wanted_claims (wanted_id,user_id,quantity) VALUES (?,?,?) ON DUPLICATE KEY UPDATE quantity=VALUES(quantity)')->execute([$id,$user,$new]);
            if ($mine===null) $this->notify($w,'wanted.claimed',$user);
        });
    }

    /** The farmer handed in the whole share (guild bank or mail). */
    public function deliver(int $guild,int $user,int $id): void
    {
        $this->role($guild,$user);
        $this->tx(function() use ($guild,$user,$id) {
            $w=$this->lock($guild,$id);
            if ($w['status']==='done') return;
            if ($w['status']!=='open') throw new DomainError('WANTED_CLOSED');
            $u=$this->db->prepare('UPDATE guild_wanted_claims SET delivered_qty=quantity WHERE wanted_id=? AND user_id=? AND delivered_qty<quantity');$u->execute([$id,$user]);
            if ($u->rowCount()===0) throw new DomainError('WANTED_NOT_CLAIMED');
            $s=$this->db->prepare('SELECT COALESCE(SUM(delivered_qty),0) FROM guild_wanted_claims WHERE wanted_id=?');$s->execute([$id]);
            $done=(int)$s->fetchColumn()>=(int)$w['quantity'];
            if ($done) $this->db->prepare("UPDATE guild_wanted SET status='done',closed_at=UTC_TIMESTAMP() WHERE id=?")->execute([$id]);
            $this->notify($w,$done?'wanted.done':'wanted.delivered',$user);
        });
    }

    /** The requester has everything or no longer needs it; managers tidy up. */
    public function close(int $guild,int $user,int $id): void
    {
        $role=$this->role($guild,$user);
        $this->tx(function() use ($guild,$user,$id,$role) {
            $w=$this->lock($guild,$id);
            if ((int)$w['user_id']!==$user && !in_array($role,self::MANAGERS,true)) throw new DomainError('FORBIDDEN');
            if ($w['status']!=='open') return;
            $s=$this->db->prepare('SELECT COALESCE(SUM(delivered_qty),0) FROM guild_wanted_claims WHERE wanted_id=?');$s->execute([$id]);
            $this->db->prepare('UPDATE guild_wanted SET status=?,closed_at=UTC_TIMESTAMP() WHERE id=?')->execute([(int)$s->fetchColumn()>0?'done':'cancelled',$id]);
        });
    }

    public function expire(int $guild): void
    {
        $this->db->prepare("UPDATE guild_wanted SET status='expired',closed_at=UTC_TIMESTAMP() WHERE guild_id=? AND status='open' AND expires_at<UTC_TIMESTAMP()")->execute([$guild]);
    }

    /** Open requests plus the caller's own ones finished in the last 7 days. */
    public function list(int $guild,int $user,int $limit=200): array
    {
        $role=$this->role($guild,$user);$this->expire($guild);
        $s=$this->db->prepare("SELECT w.*,UNIX_TIMESTAMP(w.created_at) AS created,u.display_name,
              COALESCE((SELECT CONCAT(c.name,'-',c.realm) FROM characters c WHERE c.guild_id=w.guild_id AND c.user_id=w.user_id AND c.verification_status<>'revoked' ORDER BY c.verification_status='verified' DESC,c.id LIMIT 1),'') AS recipient,
              COALESCE((SELECT SUM(GREATEST(CAST(gs.physical_qty AS SIGNED)-CAST(gs.reserved_qty AS SIGNED)-CAST(gs.viewonly_qty AS SIGNED),0)) FROM guild_stock gs JOIN items i ON i.id=gs.item_id WHERE gs.guild_id=w.guild_id AND i.wow_item_id=w.wow_item_id),0) AS in_bank
            FROM guild_wanted w JOIN users u ON u.id=w.user_id
            WHERE w.guild_id=? AND (w.status='open' OR (w.user_id=? AND w.status='done' AND w.closed_at>UTC_TIMESTAMP()-INTERVAL 7 DAY))
            ORDER BY w.status='open' DESC,w.id DESC LIMIT ".max(1,min($limit,300)));
        $s->execute([$guild,$user]);$rows=$s->fetchAll(PDO::FETCH_ASSOC);
        if (!$rows) return [];
        $ids=array_map(fn($r)=>(int)$r['id'],$rows);
        $c=$this->db->prepare('SELECT c.wanted_id,c.user_id,c.quantity,c.delivered_qty,u.display_name FROM guild_wanted_claims c JOIN users u ON u.id=c.user_id WHERE c.wanted_id IN ('.implode(',',array_fill(0,count($ids),'?')).') ORDER BY c.updated_at');
        $c->execute($ids);$claims=[];
        foreach ($c->fetchAll(PDO::FETCH_ASSOC) as $r) $claims[(int)$r['wanted_id']][]=$r;
        $out=[];
        foreach ($rows as $r) {
            $list=[];$claimed=0;$delivered=0;$my=0;$myDone=0;
            foreach ($claims[(int)$r['id']]??[] as $x) {
                $claimed+=(int)$x['quantity'];$delivered+=(int)$x['delivered_qty'];
                if ((int)$x['user_id']===$user) {$my=(int)$x['quantity'];$myDone=(int)$x['delivered_qty'];}
                $list[]=['name'=>mb_substr((string)$x['display_name'],0,60),'quantity'=>(int)$x['quantity'],'delivered'=>(int)$x['delivered_qty']];
            }
            $own=(int)$r['user_id']===$user;$bank=(int)$r['for_bank']===1;
            $out[]=['id'=>(int)$r['id'],'item_id'=>(int)$r['wow_item_id'],'name'=>(string)$r['name'],'quantity'=>(int)$r['quantity'],'note'=>(string)$r['note'],
                'for_bank'=>$bank,'status'=>(string)$r['status'],'created_at'=>(int)$r['created'],'expires_at'=>(string)$r['expires_at'],
                'requester'=>mb_substr((string)$r['display_name'],0,60),'recipient'=>$bank?'':mb_substr((string)$r['recipient'],0,80),
                // The bank's own stock is no hint for a request of the bank itself.
                'in_bank'=>$bank?0:(int)$r['in_bank'],'claimed'=>$claimed,'delivered'=>$delivered,'my_claim'=>$my,'my_delivered'=>$myDone,
                'own'=>$own,'can_close'=>$own || in_array($role,self::MANAGERS,true),'claims'=>$list];
        }
        return $out;
    }

    /** Actions queued in game (BanklordDB.wantedOutbox). @return array<string,array{status?:string,error?:string}> */
    public function processOutbox(int $guild,int $user,string $savedVars,array $record): array
    {
        try { $rows=(new SavedVariablesParser($savedVars))->parse()['wantedOutbox']??[]; } catch (\InvalidArgumentException $e) { return []; }
        if (!is_array($rows)) return [];
        $results=[];
        foreach (array_slice($rows,0,40) as $row) {
            $key=is_array($row)?($row['key']??null):null;
            if (!is_string($key) || !preg_match('/^wa-[0-9]{6,12}-[a-z0-9]{6}$/D',$key)) continue;
            $tag=is_string($row['guild']??null)?[$row['guild'],is_string($row['guildRealm']??null)?$row['guildRealm']:'']:null;
            // Without a guild the row could land on every connected website.
            if ($tag===null || !IngameOrders::forGuild($tag,$record)) continue;
            $s=$this->db->prepare('SELECT error FROM guild_wanted_actions WHERE guild_id=? AND user_id=? AND client_key=?');$s->execute([$guild,$user,$key]);
            $before=$s->fetchColumn();
            if ($before!==false) { $results[$key]=$before===''?['status'=>'ok']:['error'=>(string)$before];continue; }
            $error='';
            try {
                $this->tx(function() use ($guild,$user,$key,$row) {
                    $this->db->prepare('INSERT INTO guild_wanted_actions (guild_id,user_id,client_key) VALUES (?,?,?)')->execute([$guild,$user,$key]);
                    $id=is_int($row['id']??null)?$row['id']:0;
                    match ($row['action']??null) {
                        'create'=>$this->create($guild,$user,is_string($row['name']??null)?$row['name']:'',$row['quantity']??null,is_string($row['note']??null)?$row['note']:'',($row['bank']??false)===true,is_int($row['itemId']??null)?$row['itemId']:null),
                        'claim'=>$this->claim($guild,$user,$id,$row['quantity']??null),
                        'deliver'=>$this->deliver($guild,$user,$id),
                        'close'=>$this->close($guild,$user,$id),
                        default=>throw new DomainError('INVALID_WANTED_ACTION'),
                    };
                });
            } catch (DomainError $e) {
                $error=substr($e->getMessage(),0,40);
                $this->db->prepare('INSERT IGNORE INTO guild_wanted_actions (guild_id,user_id,client_key,error) VALUES (?,?,?,?)')->execute([$guild,$user,$key,$error]);
            }
            $results[$key]=$error===''?['status'=>'ok']:['error'=>$error];
        }
        $this->db->exec('DELETE FROM guild_wanted_actions WHERE created_at<UTC_TIMESTAMP()-INTERVAL 90 DAY');
        return $results;
    }

    /** Compact view for the addon. */
    public function stateView(int $guild,int $user): array
    {
        return array_map(function(array $w): array {
            $who=array_map(fn($c)=>$c['name'].' '.$c['quantity'].($c['delivered']>=$c['quantity']?' ✓':''),$w['claims']);
            unset($w['claims'],$w['expires_at']);
            $w['farmers']=mb_substr(str_replace('✓','(ok)',implode(', ',$who)),0,120);
            return $w;
        },$this->list($guild,$user,80));
    }
}
