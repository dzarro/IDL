;+
; Project     : VSO
;
; Name        : SOCK_DIRECTORY
;
; Purpose     : Search for all subdirectories under URL
;
; Category    : utility system sockets
;
; Syntax      : IDL> sock_directory,url,out
;
; Inputs      : URL = remote URL directory to search
;
; Outputs     : OUT = subdirectory names
;
; Keywords    : ERR = error string
;               COUNT = # of results
;
; History     : 20-December-2026, Zarro (Consultant/Retired) - written
;               
;-
pro sock_directory,url,out,count=count,err=err,_extra=extra

count=0 & out=''
err=''

sock_search,url,out,/directory,count=count,err=err,/no_check,/cache,_extra=extra

if (count eq 0) || is_string(err) then return

sout=out
for i=0,count-1 do begin
 if is_blank(sout[i]) then continue
 sock_directory,sout[i],dout,err=err,count=scount,_extra=extra
 if is_blank(err) && (scount gt 0) then begin
  if is_blank(dout) then continue
  out=[temporary(out),temporary(dout)]
  count=n_elements(out)
 endif
endfor

return & end
 

