const API_VERSION="2025-01-01";
const base=env=>env.CASHFREE_BASE_URL||"https://sandbox.cashfree.com/pg";
export async function cashfreeRequest(env,path,options={}){
 if(!env.CASHFREE_APP_ID||!env.CASHFREE_SECRET_KEY)throw new Error("Cashfree sandbox credentials are not configured.");
 const response=await fetch(base(env)+path,{method:options.method||"GET",headers:{"x-client-id":env.CASHFREE_APP_ID,"x-client-secret":env.CASHFREE_SECRET_KEY,"x-api-version":env.CASHFREE_API_VERSION||API_VERSION,"content-type":"application/json","accept":"application/json"},body:options.body?JSON.stringify(options.body):undefined});
 const data=await response.json().catch(()=>({}));
 if(!response.ok)throw new Error("Cashfree API error ("+response.status+"): "+String(data.message||data.type||"request failed").slice(0,180));
 return data;
}
export async function verifyCashfreeWebhook(rawBody,timestamp,signature,secret){
 if(!rawBody||!timestamp||!signature||!secret)return false;
 const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
 const mac=await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(timestamp+rawBody));
 const expected=btoa(String.fromCharCode(...new Uint8Array(mac)));
 if(expected.length!==signature.length)return false;let diff=0;for(let i=0;i<expected.length;i++)diff|=expected.charCodeAt(i)^signature.charCodeAt(i);return diff===0;
}
