const form=document.querySelector("#setupForm"),message=document.querySelector("#setupMessage"),button=document.querySelector("#setupSubmit");
form.addEventListener("submit",async event=>{
 event.preventDefault();
 message.textContent="";
 const data=Object.fromEntries(new FormData(form));
 if(data.password!==data.confirmPassword){message.textContent="Passwords do not match.";return}
 delete data.confirmPassword;
 if(data.password.length<12){message.textContent="Use a password of at least 12 characters.";return}
 button.disabled=true;button.textContent="Creating account…";
 try{
  const response=await fetch("/api/setup",{method:"POST",headers:{"content-type":"application/json"},credentials:"same-origin",body:JSON.stringify(data)});
  const result=await response.json();
  if(!response.ok)throw new Error(result.error||"Super Admin setup failed.");
  form.reset();
  message.textContent="Super Admin account created successfully. Redirecting to sign in…";
  setTimeout(()=>location.replace("auth.html"),1200);
 }catch(error){message.textContent=error.message}
 finally{button.disabled=false;button.textContent="Create Super Admin account"}
});
