"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { getSupabase } from "@/lib/supabase/client";
export default function LoginPage(){
 const router=useRouter(); const [mode,setMode]=useState<"login"|"signup">("login");
 const [email,setEmail]=useState(""); const [password,setPassword]=useState(""); const [displayName,setDisplayName]=useState("");
 const [busy,setBusy]=useState(false); const [message,setMessage]=useState("");
 async function submit(e:React.FormEvent){e.preventDefault();setBusy(true);setMessage("");try{
  const supabase=getSupabase();
  if(mode==="signup"){
   const {data,error}=await supabase.auth.signUp({email,password,options:{data:{display_name:displayName||"Игрок"}}});
   if(error)throw error;
   if(!data.session){setMessage("Аккаунт создан. Проверь почту и подтверди адрес, затем войди.");return;}
  }else{const {error}=await supabase.auth.signInWithPassword({email,password});if(error)throw error;}
  router.push("/party");router.refresh();
 }catch(err){setMessage(err instanceof Error?err.message:"Не удалось выполнить вход.");}finally{setBusy(false)}}
 return <main className="auth-shell"><Link href="/" className="brand">крилл<span className="brand-dot">.</span></Link><section className="auth-card"><span className="eyebrow">ТВОЯ КОМАНДА ЖДЁТ</span><h1>{mode==="login"?"С возвращением.":"Залетай в Крилл."}</h1><p>Войди или создай аккаунт, чтобы играть с друзьями.</p><div className="tabs"><button className={mode==="login"?"tab active":"tab"} onClick={()=>setMode("login")}>Войти</button><button className={mode==="signup"?"tab active":"tab"} onClick={()=>setMode("signup")}>Регистрация</button></div><form onSubmit={submit}>{mode==="signup"&&<label>Имя в игре<input value={displayName} onChange={e=>setDisplayName(e.target.value)} maxLength={32} placeholder="Например, Морской ёж"/></label>}<label>Email<input type="email" required value={email} onChange={e=>setEmail(e.target.value)} placeholder="you@example.com"/></label><label>Пароль<input type="password" required minLength={8} value={password} onChange={e=>setPassword(e.target.value)} placeholder="Минимум 8 символов"/></label><button className="button button-primary" disabled={busy}>{busy?"Подожди…":mode==="login"?"Войти в игру":"Создать аккаунт"}</button></form>{message&&<p className="notice" role="status">{message}</p>}<Link className="back-link" href="/">← На главную</Link></section></main>
}
