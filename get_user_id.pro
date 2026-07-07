;+
; Project     : SOHO - CDS     
;                   
; Name        : GET_USER_ID
;               
; Purpose     : return user name and host 
;               
; Category    : utility
;               
; Explanation : 
;               
; Syntax      : IDL> user_id=get_user_id()
;
; Inputs      : None
;               
; Outputs     : USER_ID, e.g. zarro@smmdac.nascom.nasa.gov
;               
; History     : 17-Aug-1996,  D M Zarro.  Written
;               7 -Jul-2026, Zarro (Retired) - Added Windows support         
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-            

function get_user_id,dummy

common get_user_id,last

if is_string(last) then return,last

os=os_family(/lower)
if os eq 'windows' then begin
 espawn,'echo %username%',output,/noshell
 if is_string(output) then last=strlowcase(output) else last='anonymous@unknown'
 return,last
endif

if os eq 'vms' then begin
 espawn, 'write sys$output f$getjpi(f$pid(pid), "username")',username
 user_id = trim(username) + '@' + getenv('UCX$INET_HOST')
endif else begin
 espawn, 'hostname', hostname,/noshell
 hostname=trim(hostname(0))
 if hostname eq '' then hostname='unknown'
 username=trim(chklog('LOGNAME'))
 if username eq '' then username='anonymous'
 user_id = username+ '@' + hostname
endelse

last=trim(user_id(0))
return,last
end
