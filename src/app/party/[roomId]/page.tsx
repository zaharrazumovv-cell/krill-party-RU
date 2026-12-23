"use client";
import Link from "next/link";
import { useCallback,useEffect,useState } from "react";
import { useParams,useRouter } from "next/navigation";
import { ArrowLeft,Check,Copy,Play,Users } from "lucide-react";
import { getSupabase } from "@/lib/supabase/client";
type Room={id:string;code:string;name:string;host_id:string;max_players:number;turn_seconds:number;status:string};
type Player={user_id:string;seat_index:number;role:string;is_ready:boolean;is_connected:boolean;display_name:string};
export default function RoomPage(){
 const params=useParams<{roomId:string}>();const router=useRouter();const [room,setRoom]=useState<Room|null>(null);const [players,setPlayers]=useState<Player[]>([]);
 const [userId,setUserId]=useState<string|null>(null);const [notice,setNotice]=useState("");const [busy,setBusy]=useState(false);
 const load=useCallback(async()=>{const s=getSupabase();const [{data:{user}},{data:roomData,error:roomError}]=await Promise.all([s.auth.getUser(),s.from("rooms").select("*").eq("id",params.roomId).single()]);
 if(roomError)throw roomError;if(!roomData)throw new Error("Комната не найдена.");setRoom(roomData);setUserId(user?.id??null);
 const {data:members,error}=await s.from("room_players").select("user_id,seat_index,role,is_ready,is_connected").eq("room_id",params.roomId).order("seat_index");
 if(error)throw error;const ids=(members??[]).map(x=>x.user_id);const {data:profiles}=ids.length?await s.from("profiles").select("id,display_name").in("id",ids):{data:[]};
 const names=new Map((profiles??[]).map(p=>[p.id,p.display_name]));setPlayers((members??[]).map(x=>({...x,display_name:names.get(x.user_id)??"Игрок"})));
 },[params.roomId]);
 useEffect(()=>{void load().catch(e=>setNotice(e.message));const s=getSupabase();const channel=s.channel("room-"+params.roomId).on("postgres_changes",{event:"*",schema:"public",table:"room_players",filter:"room_id=eq."+params.roomId},()=>void load()).on("postgres_changes",{event:"*",schema:"public",table:"rooms",filter:"id=eq."+params.roomId},()=>void load()).subscribe();return()=>{void s.removeChannel(channel)}},[load,params.roomId]);
 async function ready(){setBusy(true);try{const p=players.find(x=>x.user_id===userId);const {error}=await getSupabase().rpc("set_ready",{p_room_id:params.roomId,p_ready:!p?.is_ready});if(error)throw error;await load()}catch(e){setNotice(e instanceof Error?e.message:"Не удалось обновить готовность.")}finally{setBusy(false)}}
 async function start(){setBusy(true);try{const {data,error}=await getSupabase().rpc("start_match",{p_room_id:params.roomId});if(error)throw error;router.push("/party/"+params.roomId+"/game")}catch(e){setNotice(e instanceof Error?e.message:"Не удалось начать матч.")}finally{setBusy(false)}}
 async function copy(){try{await navigator.clipboard.writeText(room?.code??"");setNotice("Код приглашения скопирован.")}catch{setNotice("Код комнаты: "+room?.code)}}
 if(!room)return <main className="party-shell"><p>{notice||"Загружаем комнату…"}</p><Link href="/party">Назад</Link></main>;
 const me=players.find(p=>p.user_id===userId);const isHost=room.host_id===userId;
 return <main className="party-shell"><nav className="nav party-nav"><Link href="/party" className="back-link"><ArrowLeft size={17}/> Все комнаты</Link><Link href="/" className="brand">крилл<span className="brand-dot">.</span></Link><span className="online-pill">КОМНАТА {room.code}</span></nav><section className="party-header"><div className="eyebrow"><span className="live-dot"/> ЛОББИ · {room.status==="waiting"?"ОЖИДАНИЕ":"МАТЧ"}</div><h1>{room.name}<br/><span>собираем команду.</span></h1><p>До {room.max_players} игроков · {room.turn_seconds} секунд на ход</p></section><section className="party-main"><div className="panel-heading"><div><span className="eyebrow">УЧАСТНИКИ</span><h2>{players.length}/{room.max_players} игроков</h2></div><button className="join-button" onClick={()=>void copy()}><Copy size={14}/> Код {room.code}</button></div><div className="room-list">{players.map((p,i)=><article className="room-row" key={p.user_id}><div className="room-avatar">{i+1}</div><div className="room-info"><strong>{p.display_name}{p.user_id===userId?" · это ты":""}</strong><span>{p.role==="host"?"Создатель комнаты":"Игрок"}</span></div><span className={p.is_ready?"status status-live":"status status-wait"}>{p.is_ready?"Готов":"Ожидает"}</span></article>)}</div><div className="room-actions">{me&&<button className="button button-quiet" disabled={busy} onClick={()=>void ready()}>{me.is_ready?<><Check size={16}/> Отменить готовность</>:"Я готов"}</button>}{isHost&&<button className="button button-primary" disabled={busy||players.length<2||players.some(p=>!p.is_ready)} onClick={()=>void start()}><Play size={16}/> Начать игру</button>}</div>{notice&&<div className="notice" role="status">{notice}</div>}</section></main>
}
